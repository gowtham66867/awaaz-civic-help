"""Client, coach and admin workspace features (milestones 2, 3, 4 and 6).

Builds on the milestone 1 foundations: every route resolves the caller with
current_actor and every access decision goes through authorize(), which writes one
audit event. Coaches and clients never receive raw account IDs.
"""

import csv
import io
import json
import statistics
import time
from datetime import date, datetime, timedelta, timezone
from typing import Literal

from fastapi import APIRouter, Depends, HTTPException, Query
from fastapi.responses import PlainTextResponse
from pydantic import Field
from sqlalchemy import delete, insert, select, update

import platform_config as cfg
import platform_store as ps
import safety
from coach_access import _checkin_view
from platform_auth import _deny, authorize, coach_access, current_actor, resolve_client_ref
from premium_api import StrictModel, store

router = APIRouter(prefix="/api/v1/workspace")
DAY = 86400


# ── Shared helpers ──────────────────────────────────────────────────────────

def _client_uid(actor, ref):
    if actor.role != "coach":
        return None
    with store().engine.connect() as conn:
        return resolve_client_ref(conn, actor.uid, ref)


def _all_clients(conn):
    return conn.execute(select(ps.users).where(ps.users.c.role == "client")).mappings().all()


def _resolve_any(conn, ref, role):
    prefix = "Coach" if role == "coach" else "Client"
    for row in conn.execute(select(ps.users.c.uid).where(ps.users.c.role == role)).all():
        if ps.masked_ref(row.uid, prefix) == ref:
            return row.uid
    return None


def _coach_name(conn, coach_uid):
    return conn.execute(select(ps.coach_profiles.c.public_name).where(
        ps.coach_profiles.c.coach_uid == coach_uid)).scalar() or "Coach"


def _display(row_or_name, uid, prefix="Client"):
    name = row_or_name if isinstance(row_or_name, str) else (row_or_name or {}).get("display_name")
    return name or ps.masked_ref(uid, prefix)


def _latest_checkin(conn, uid):
    return conn.execute(select(ps.checkins).where(
        ps.checkins.c.client_uid == uid, ps.checkins.c.deleted_at.is_(None))
        .order_by(ps.checkins.c.submitted_at.desc())).mappings().first()


def _last_review(conn, coach_uid, client_uid):
    return conn.execute(select(ps.coach_reviews.c.at).where(
        ps.coach_reviews.c.coach_uid == coach_uid, ps.coach_reviews.c.client_uid == client_uid)
        .order_by(ps.coach_reviews.c.at.desc())).scalar()


def _open_flags(conn, client_uid):
    return conn.execute(select(ps.safety_flags).where(
        ps.safety_flags.c.client_uid == client_uid, ps.safety_flags.c.resolved_at.is_(None))
        .order_by(ps.safety_flags.c.at.desc())).mappings().all()


def _suppress(count, k):
    return count if count >= k else None


# ── Milestone 2: client workspace ───────────────────────────────────────────

class Profile(StrictModel):
    display_name: str = Field(min_length=1, max_length=40, pattern=r"^[^<>]{1,40}$")


class CheckinEdit(StrictModel):
    sleep_hours: float | None = Field(default=None, ge=0, le=24)
    movement_minutes: int | None = Field(default=None, ge=0, le=1440)
    stress: int | None = Field(default=None, ge=1, le=5)
    energy: int | None = Field(default=None, ge=1, le=5)
    available_minutes: int | None = Field(default=None, ge=0, le=1440)
    context_text: str | None = Field(default=None, max_length=1000)


class WellnessProfile(StrictModel):
    primary_goal: Literal["more_energy", "strength", "consistency", "better_sleep", "stress_balance"]
    food_pattern: Literal["vegetarian", "eggetarian", "mixed", "vegan"]
    raw_produce: bool = True
    step_goal: int = Field(default=10000, ge=0, le=50000)
    strength_days: int = Field(default=2, ge=0, le=7)
    favorite_activity: Literal["walking", "strength", "yoga", "sport", "cycling", "other"]
    meditation_minutes: int = Field(default=5, ge=0, le=60)
    sleep_tracking: Literal["manual", "wearable", "not_tracking"]
    allow_ai_personalization: bool = False


def _starter_plan(profile):
    """Transparent rules only: onboarding values are not sent to an AI provider."""
    food = {
        "vegetarian": "Build meals around dal, beans, tofu, paneer or curd, as preferred.",
        "eggetarian": "Use eggs, dal, beans, tofu or curd as protein-rich choices.",
        "mixed": "Choose a protein-rich food you enjoy, such as eggs, fish, poultry, tofu or dal.",
        "vegan": "Use dal, beans, lentils, tofu or other preferred plant proteins.",
    }[profile["food_pattern"]]
    goal = {
        "more_energy": "Choose one consistent meal and movement routine to make weekdays steadier.",
        "strength": "Schedule manageable strength sessions and allow recovery between them.",
        "consistency": "Start with a small repeatable action and track completion, not perfection.",
        "better_sleep": "Try a consistent wind-down cue and record sleep manually if useful.",
        "stress_balance": "Pair a short breathing or meditation break with a routine you already have.",
    }[profile["primary_goal"]]
    activity = profile["favorite_activity"].replace("_", " ")
    return {
        "status": "personalized_rules_demo",
        "label": "Your editable starter plan",
        "disclaimer": "General wellness ideas, not medical advice or a prescribed diet. Adjust for your needs.",
        "items": [
            {"area": "Food", "suggestion": food, "why": f"Based on your {profile['food_pattern']} preference.", "source_ids": ["food_pattern"]},
            {"area": "Movement", "suggestion": f"Use {profile['step_goal']:,} steps as your editable target and pick a {activity} session that fits today.", "why": "Based on your movement target and preferred activity.", "source_ids": ["step_goal", "favorite_activity"]},
            {"area": "Strength", "suggestion": f"Your starting schedule is {profile['strength_days']} strength day(s) per week; spread them out and adjust to recovery.", "why": "Based on the schedule you selected.", "source_ids": ["strength_days"]},
            {"area": "Recovery", "suggestion": f"Try a {profile['meditation_minutes']}-minute meditation or quiet pause; keep it optional.", "why": "Based on your selected meditation duration.", "source_ids": ["meditation_minutes"]},
            {"area": "Focus", "suggestion": goal, "why": f"Based on your goal: {profile['primary_goal'].replace('_', ' ')}.", "source_ids": ["primary_goal"]},
        ],
        "generated_by": "deterministic_rules",
        "ai_provider_used": False,
    }


@router.get("/client/wellness-profile")
def get_wellness_profile(actor=Depends(current_actor)):
    authorize(actor, "wellness_profile.read")
    with store().engine.connect() as conn:
        row = conn.execute(select(ps.wellness_profiles).where(
            ps.wellness_profiles.c.client_uid == actor.uid)).mappings().first()
    if not row:
        return {"profile": None, "plan": None}
    profile = json.loads(row["data"])
    return {"profile": profile, "updated_at": row["updated_at"], "plan": _starter_plan(profile)}


@router.put("/client/wellness-profile")
def save_wellness_profile(payload: WellnessProfile, actor=Depends(current_actor)):
    authorize(actor, "wellness_profile.write", detail={"reason": "client_preferences"})
    now = time.time()
    data = json.dumps(payload.model_dump(), separators=(",", ":"), sort_keys=True)
    with store().engine.begin() as conn:
        exists = conn.execute(select(ps.wellness_profiles.c.client_uid).where(
            ps.wellness_profiles.c.client_uid == actor.uid)).first()
        if exists:
            conn.execute(update(ps.wellness_profiles).where(
                ps.wellness_profiles.c.client_uid == actor.uid).values(data=data, updated_at=now))
        else:
            conn.execute(insert(ps.wellness_profiles).values(
                client_uid=actor.uid, data=data, updated_at=now))
    profile = payload.model_dump()
    return {"saved": True, "profile": profile, "updated_at": now,
            "plan": _starter_plan(profile)}


@router.delete("/client/wellness-profile")
def delete_wellness_profile(actor=Depends(current_actor)):
    authorize(actor, "wellness_profile.delete", detail={"reason": "client_request"})
    with store().engine.begin() as conn:
        conn.execute(delete(ps.wellness_profiles).where(
            ps.wellness_profiles.c.client_uid == actor.uid))
    return {"deleted": True}


@router.get("/client/home")
def client_home(actor=Depends(current_actor)):
    authorize(actor, "consent.read", detail={"via": "client_home"})
    with store().engine.connect() as conn:
        user = conn.execute(select(ps.users).where(ps.users.c.uid == actor.uid)).mappings().first()
        consent = ps.current_consent(conn, actor.uid)
        assignment = ps.open_assignment(conn, actor.uid)
        coach = None
        if assignment:
            profile = conn.execute(select(ps.coach_profiles).where(
                ps.coach_profiles.c.coach_uid == assignment["coach_uid"])).mappings().first()
            status = profile["service_status"] if profile else "not_staffed"
            coach = {"public_name": profile["public_name"] if profile else "Coach",
                     "qualification_summary": profile["qualification_summary"] if profile else "",
                     "service_status": status,
                     "note": ("No coach is providing reviews yet. Sharing is off until a coach is available."
                              if status == "not_staffed" else
                              f"Your coach reviews check-ins about every {ps.followup_days(conn)} days.")}
        count = len(conn.execute(select(ps.checkins.c.id).where(
            ps.checkins.c.client_uid == actor.uid, ps.checkins.c.deleted_at.is_(None))).all())
    return {"display_name": user["display_name"], "age_confirmed": bool(user["age_confirmed"]),
            "is_test": bool(user["is_test"]), "coach": coach,
            "consent": {"scopes": consent["scopes"] if consent else [],
                        "updated_at": consent["granted_at"] if consent else None,
                        "notice_version": cfg.NOTICE_VERSION, "notice_text": cfg.NOTICE_TEXT},
            "fields": list(cfg.FIELDS), "checkin_count": count,
            "context_max": cfg.settings()["D10_context_max_chars"]}


@router.put("/profile")
def set_profile(payload: Profile, actor=Depends(current_actor)):
    authorize(actor, "profile.write", detail={"reason": "display_name"})
    with store().engine.begin() as conn:
        conn.execute(update(ps.users).where(ps.users.c.uid == actor.uid)
                     .values(display_name=payload.display_name.strip()))
    return {"display_name": payload.display_name.strip()}


@router.put("/checkins/{checkin_id}")
def edit_checkin(checkin_id: str, payload: CheckinEdit, actor=Depends(current_actor)):
    """Editing never overwrites: it adds a new version and retires the old one."""
    values = payload.model_dump()
    if all(v is None for v in values.values()):
        raise HTTPException(422, "Enter at least one observation")
    text = (payload.context_text or "").strip() or None
    if text and len(text) > cfg.settings()["D10_context_max_chars"]:
        raise HTTPException(422, "Note is too long")
    authorize(actor, "checkin.write", detail={"checkin_id": checkin_id[:32], "reason": "edit"})
    now = time.time()
    with store().engine.begin() as conn:
        old = conn.execute(select(ps.checkins).where(
            ps.checkins.c.id == checkin_id, ps.checkins.c.client_uid == actor.uid,
            ps.checkins.c.deleted_at.is_(None))).mappings().first()
        if old is None:
            raise HTTPException(404, "Check-in not found")
        new_id = ps.new_id()
        conn.execute(insert(ps.checkins).values(
            id=new_id, client_uid=actor.uid, submitted_at=now, local_date=old["local_date"],
            tz_offset_minutes=old["tz_offset_minutes"], sleep_hours=payload.sleep_hours,
            movement_minutes=payload.movement_minutes, stress_1_5=payload.stress,
            energy_1_5=payload.energy, available_minutes=payload.available_minutes,
            context_text=text, source="self_reported", supersedes_id=checkin_id))
        ps.soft_delete_checkins(conn, actor.uid, [checkin_id], now)
        concerns = safety.scan(text)
        for kind in concerns:
            conn.execute(insert(ps.safety_flags).values(
                id=ps.new_id(), client_uid=actor.uid, checkin_id=new_id, kind=kind, at=now))
    return {"saved": True, "id": new_id, "supersedes": checkin_id,
            "safety_message": safety.CLIENT_MESSAGE if concerns else None}


@router.get("/access-log")
def access_log(actor=Depends(current_actor)):
    """Who accessed my data: dates and actions, never internal IDs."""
    authorize(actor, "access_log.read")
    labels = {"checkin.read": "viewed your check-ins", "draft.generate": "prepared an AI draft",
              "draft.review": "reviewed a draft", "assignment.manage": "changed your coach assignment",
              "draft_copied": "copied an approved draft to share with you"}
    with store().engine.connect() as conn:
        rows = conn.execute(select(ps.audit_events).where(
            ps.audit_events.c.subject_client_ref == actor.uid,
            ps.audit_events.c.actor_uid != actor.uid,
            ps.audit_events.c.outcome == "allowed",
            ps.audit_events.c.action.in_(tuple(labels)))
            .order_by(ps.audit_events.c.at.desc()).limit(100)).mappings().all()
        events = []
        for row in rows:
            who = ("Program administrator" if row["actor_role"] == "admin"
                   else f"Coach {_coach_name(conn, row['actor_uid'])}")
            events.append({"at": row["at"], "who": who, "what": labels[row["action"]]})
    return {"events": events}


# ── Milestone 3: coach workspace ────────────────────────────────────────────

class Note(StrictModel):
    text: str = Field(min_length=1, max_length=2000)


@router.get("/team")
def team(actor=Depends(current_actor), filter: Literal["all", "due", "recent", "inactive"] = "all",
         page: int = Query(default=1, ge=1, le=1000)):
    authorize(actor, "clients.list", detail={"filters": {"filter": filter, "page": page}})
    now = time.time()
    with store().engine.connect() as conn:
        cadence = ps.followup_days(conn)
        rows = conn.execute(select(ps.assignments.c.client_uid).where(
            ps.assignments.c.coach_uid == actor.uid, ps.assignments.c.ended_at.is_(None))).all()
        members = []
        for row in rows:
            access = coach_access(conn, actor.uid, row.client_uid, "checkin.read")
            if not access:
                continue
            user = conn.execute(select(ps.users.c.display_name).where(
                ps.users.c.uid == row.client_uid)).first()
            latest = _latest_checkin(conn, row.client_uid)
            reviewed = _last_review(conn, actor.uid, row.client_uid)
            last_at = latest["submitted_at"] if latest else None
            due = bool(last_at and (reviewed is None or reviewed < last_at))
            inactive = last_at is None or now - last_at > cadence * DAY
            missing = ([f for f in access["fields"] if latest[cfg.FIELD_COLUMNS[f]] is None]
                       if latest else list(access["fields"]))
            parts = []
            if due:
                parts.append("Latest check-in not yet reviewed")
            if inactive:
                parts.append("No check-in received in the last %d days" % cadence)
            status = ". ".join(parts) + "." if parts else "Latest check-in reviewed."
            members.append({
                "ref": ps.masked_ref(row.client_uid),
                "name": _display(user.display_name if user else None, row.client_uid),
                "last_checkin_at": last_at, "last_reviewed_at": reviewed, "status": status,
                "due": due, "recent": bool(last_at and now - last_at <= 7 * DAY), "inactive": inactive,
                "shared_fields": access["fields"], "ai_consent": "ai_draft" in access["consent"]["scopes"],
                "missing_fields": missing, "safety_flag": bool(_open_flags(conn, row.client_uid))})
    if filter != "all":
        members = [m for m in members if m[filter]]
    members.sort(key=lambda m: (not m["safety_flag"], m["last_checkin_at"] is None, -(m["last_checkin_at"] or 0)))
    total = len(members)
    page_rows = members[(page - 1) * 50: page * 50]
    return {"members": page_rows, "total": total, "page": page, "pages": max(1, -(-total // 50)),
            "cadence_days": cadence}


@router.get("/clients/{client_ref}/timeline")
def timeline(client_ref: str, actor=Depends(current_actor)):
    client_uid = _client_uid(actor, client_ref)
    decision = authorize(actor, "checkin.read", client_uid, detail={"via": "timeline"})
    fields = decision["fields"]
    with store().engine.connect() as conn:
        user = conn.execute(select(ps.users.c.display_name).where(ps.users.c.uid == client_uid)).first()
        rows = conn.execute(select(ps.checkins).where(
            ps.checkins.c.client_uid == client_uid, ps.checkins.c.deleted_at.is_(None))
            .order_by(ps.checkins.c.submitted_at.desc()).limit(60)).mappings().all()
        notes = conn.execute(select(ps.coach_notes).where(
            ps.coach_notes.c.client_uid == client_uid, ps.coach_notes.c.coach_uid == actor.uid)
            .order_by(ps.coach_notes.c.created_at.desc())).mappings().all()
        flags = _open_flags(conn, client_uid)
        reviewed = _last_review(conn, actor.uid, client_uid)
        procedure = conn.execute(select(ps.platform_settings.c.value).where(
            ps.platform_settings.c.key == "escalation_procedure")).scalar()
    safety_items = []
    by_id = {row["id"]: row for row in rows}
    for flag in flags:
        source = by_id.get(flag["checkin_id"])
        safety_items.append({"at": flag["at"], "banner": safety.COACH_BANNER,
                             "procedure": procedure or safety.NO_PROCEDURE,
                             "client_words": (source["context_text"] if source and "context_text" in fields
                                              else None),
                             "words_hidden": "context_text" not in fields})
    return {"ref": client_ref, "name": _display(user.display_name if user else None, client_uid),
            "consent": {"fields": fields, "ai_draft": "ai_draft" in decision["consent"]["scopes"],
                        "version": decision["consent"]["version"],
                        "updated_at": decision["consent"]["granted_at"]},
            "checkins": [_checkin_view(row, fields) for row in rows],
            "notes": [{"id": n["id"], "text": n["text"], "at": n["created_at"]} for n in notes],
            "last_reviewed_at": reviewed, "safety": safety_items}


@router.post("/clients/{client_ref}/notes")
def add_note(client_ref: str, payload: Note, actor=Depends(current_actor)):
    client_uid = _client_uid(actor, client_ref)
    authorize(actor, "checkin.read", client_uid, detail={"via": "add_note"})
    with store().engine.begin() as conn:
        conn.execute(insert(ps.coach_notes).values(id=ps.new_id(), coach_uid=actor.uid,
                     client_uid=client_uid, text=payload.text.strip(), created_at=time.time()))
    return {"saved": True}


@router.post("/clients/{client_ref}/reviewed")
def mark_reviewed(client_ref: str, actor=Depends(current_actor)):
    client_uid = _client_uid(actor, client_ref)
    authorize(actor, "checkin.read", client_uid, detail={"via": "mark_reviewed"})
    now = time.time()
    with store().engine.begin() as conn:
        conn.execute(insert(ps.coach_reviews).values(id=ps.new_id(), coach_uid=actor.uid,
                     client_uid=client_uid, at=now))
    return {"reviewed_at": now}


# ── Milestone 4: admin operations ───────────────────────────────────────────

class CoachProvision(StrictModel):
    uid: str = Field(min_length=1, max_length=128)
    uid_confirm: str = Field(min_length=1, max_length=128)
    public_name: str = Field(min_length=1, max_length=80, pattern=r"^[^<>]+$")
    qualification_summary: str = Field(default="", max_length=280, pattern=r"^[^<>]*$")
    capacity: int = Field(default=25, ge=1, le=500)


class CoachUpdate(StrictModel):
    capacity: int | None = Field(default=None, ge=1, le=500)
    accepting: bool | None = None


class Confirm(StrictModel):
    confirm: Literal[True]


class AdminAssignment(StrictModel):
    client_ref: str = Field(min_length=1, max_length=40)
    coach_ref: str = Field(min_length=1, max_length=40)
    confirm: Literal[True]


class CohortCreate(StrictModel):
    name: str = Field(min_length=1, max_length=80, pattern=r"^[^<>]+$")


class CohortMember(StrictModel):
    client_ref: str = Field(min_length=1, max_length=40)


class Settings(StrictModel):
    followup_days: int = Field(ge=1, le=90)


@router.get("/admin/overview")
def overview(actor=Depends(current_actor)):
    authorize(actor, "overview.read")
    k = cfg.settings()["D2_min_group_size"]
    with store().engine.connect() as conn:
        coaches = conn.execute(select(ps.users.c.uid).where(
            ps.users.c.role == "coach", ps.users.c.status == "active")).all()
        clients = _all_clients(conn)
        open_rows = conn.execute(select(ps.assignments).where(ps.assignments.c.ended_at.is_(None))).mappings().all()
        assigned = {row["client_uid"] for row in open_rows}
        consenting = [c for c in clients if ps.shared_fields(ps.current_consent(conn, c["uid"]))]
        load = []
        for coach in coaches:
            profile = conn.execute(select(ps.coach_profiles).where(
                ps.coach_profiles.c.coach_uid == coach.uid)).mappings().first()
            load.append({"coach": profile["public_name"] if profile else "Coach",
                         "ref": ps.masked_ref(coach.uid, "Coach"),
                         "assigned": sum(1 for row in open_rows if row["coach_uid"] == coach.uid),
                         "capacity": profile["capacity"] if profile else cfg.settings()["D9_default_capacity"]})
    return {"min_group_size": k, "active_coaches": len(coaches),
            "assigned_clients": len(assigned), "unassigned_clients": len(clients) - len(assigned),
            # Consent is client-held choice data, so its count follows the minimum group rule.
            "clients_sharing": _suppress(len(consenting), k),
            "capacity": load,
            "note": "Counts only. No health values are shown here."}


@router.get("/admin/coaches")
def list_coaches(actor=Depends(current_actor)):
    authorize(actor, "coach.provision", detail={"via": "list"})
    with store().engine.connect() as conn:
        rows = conn.execute(select(ps.users, ps.coach_profiles).join(
            ps.coach_profiles, ps.coach_profiles.c.coach_uid == ps.users.c.uid)).mappings().all()
        out = []
        for row in rows:
            out.append({"ref": ps.masked_ref(row["uid"], "Coach"), "public_name": row["public_name"],
                        "qualification_summary": row["qualification_summary"], "status": row["status"],
                        "capacity": row["capacity"], "accepting": bool(row["accepting"]),
                        "service_status": row["service_status"], "is_test": bool(row["is_test"]),
                        "assigned": len(conn.execute(select(ps.assignments.c.id).where(
                            ps.assignments.c.coach_uid == row["uid"],
                            ps.assignments.c.ended_at.is_(None))).all())})
    return {"coaches": out}


@router.post("/admin/coaches")
def provision_coach(payload: CoachProvision, actor=Depends(current_actor)):
    if payload.uid != payload.uid_confirm:
        raise HTTPException(422, "The two account IDs don't match.")
    authorize(actor, "coach.provision", detail={"reason": "provision"})
    now = time.time()
    with store().engine.begin() as conn:
        existing = conn.execute(select(ps.users).where(ps.users.c.uid == payload.uid)).mappings().first()
        if existing:
            raise HTTPException(409, "This account already exists with a role. One account holds one role.")
        conn.execute(insert(ps.users).values(uid=payload.uid, role="coach", status="active",
                                             created_at=now, is_test=0))
        conn.execute(insert(ps.coach_profiles).values(
            coach_uid=payload.uid, public_name=payload.public_name.strip(),
            qualification_summary=payload.qualification_summary.strip(), capacity=payload.capacity,
            accepting=1, service_status="not_staffed"))
    return {"provisioned": True, "ref": ps.masked_ref(payload.uid, "Coach"),
            "note": "Service status stays 'not staffed' until the owner approves a change."}


@router.put("/admin/coaches/{coach_ref}")
def update_coach(coach_ref: str, payload: CoachUpdate, actor=Depends(current_actor)):
    authorize(actor, "coach.provision", detail={"reason": "update"})
    with store().engine.begin() as conn:
        uid = _resolve_any(conn, coach_ref, "coach")
        if uid is None:
            raise HTTPException(404, "Coach not found")
        values = {k: (int(v) if isinstance(v, bool) else v)
                  for k, v in payload.model_dump().items() if v is not None}
        if values:
            conn.execute(update(ps.coach_profiles).where(ps.coach_profiles.c.coach_uid == uid).values(**values))
    return {"updated": True}


@router.post("/admin/coaches/{coach_ref}/deactivate")
def deactivate_coach(coach_ref: str, payload: Confirm, actor=Depends(current_actor)):
    authorize(actor, "coach.provision", detail={"reason": "deactivate"})
    now = time.time()
    with store().engine.begin() as conn:
        uid = _resolve_any(conn, coach_ref, "coach")
        if uid is None:
            raise HTTPException(404, "Coach not found")
        conn.execute(update(ps.users).where(ps.users.c.uid == uid).values(
            status="deactivated", tokens_valid_after=now))
        moved = conn.execute(update(ps.assignments).where(
            ps.assignments.c.coach_uid == uid, ps.assignments.c.ended_at.is_(None))
            .values(ended_at=now, ended_reason="coach_deactivated")).rowcount
        withdrawn = conn.execute(update(ps.drafts).where(
            ps.drafts.c.coach_uid == uid, ps.drafts.c.state.in_(("pending_review", "edited", "approved")))
            .values(state="withdrawn", state_changed_at=now, content="{}", coach_edit=None)).rowcount
    return {"deactivated": True, "clients_needing_coach": moved, "drafts_withdrawn": withdrawn}


@router.get("/admin/clients")
def admin_clients(actor=Depends(current_actor)):
    """Operational list for assignment: names and status only, never health values."""
    authorize(actor, "assignment.manage", detail={"via": "list"})
    with store().engine.connect() as conn:
        out = []
        for client in _all_clients(conn):
            assignment = ps.open_assignment(conn, client["uid"])
            consent = ps.current_consent(conn, client["uid"])
            out.append({"ref": ps.masked_ref(client["uid"]),
                        "name": _display(client["display_name"], client["uid"]),
                        "coach": _coach_name(conn, assignment["coach_uid"]) if assignment else None,
                        "coach_ref": ps.masked_ref(assignment["coach_uid"], "Coach") if assignment else None,
                        "sharing": bool(ps.shared_fields(consent)), "status": client["status"],
                        "is_test": bool(client["is_test"])})
    out.sort(key=lambda c: (c["coach"] is not None, c["name"]))
    return {"clients": out}


@router.put("/admin/assignments")
def admin_assign(payload: AdminAssignment, actor=Depends(current_actor)):
    db = store()
    with db.engine.connect() as conn:
        client_uid = _resolve_any(conn, payload.client_ref, "client") if actor.role == "admin" else None
        coach_uid = _resolve_any(conn, payload.coach_ref, "coach") if actor.role == "admin" else None
    if actor.role == "admin" and (client_uid is None or coach_uid is None):
        raise HTTPException(422, "Choose an existing client and an active coach.")
    from coach_access import Assignment, assign
    return assign(Assignment(client_uid=client_uid or "-", coach_uid=coach_uid or "-"), actor)


@router.delete("/admin/assignments/{client_ref}")
def admin_unassign(client_ref: str, actor=Depends(current_actor)):
    with store().engine.connect() as conn:
        client_uid = _resolve_any(conn, client_ref, "client") if actor.role == "admin" else None
    from coach_access import unassign
    return unassign(client_uid or "-", actor)


@router.get("/admin/cohorts")
def list_cohorts(actor=Depends(current_actor)):
    authorize(actor, "cohort.manage", detail={"via": "list"})
    with store().engine.connect() as conn:
        out = []
        for cohort in conn.execute(select(ps.cohorts).order_by(ps.cohorts.c.created_at)).mappings():
            members = conn.execute(select(ps.cohort_members.c.client_uid).where(
                ps.cohort_members.c.cohort_id == cohort["id"], ps.cohort_members.c.left_at.is_(None))).all()
            names = []
            for member in members:
                user = conn.execute(select(ps.users.c.display_name).where(
                    ps.users.c.uid == member.client_uid)).first()
                names.append({"ref": ps.masked_ref(member.client_uid),
                              "name": _display(user.display_name if user else None, member.client_uid)})
            out.append({"id": cohort["id"], "name": cohort["name"], "is_test": bool(cohort["is_test"]),
                        "members": names})
    return {"cohorts": out}


@router.post("/admin/cohorts")
def create_cohort(payload: CohortCreate, actor=Depends(current_actor)):
    authorize(actor, "cohort.manage", detail={"reason": "create"})
    cohort_id = ps.new_id()
    with store().engine.begin() as conn:
        conn.execute(insert(ps.cohorts).values(id=cohort_id, name=payload.name.strip(),
                                               is_test=0, created_at=time.time()))
    return {"id": cohort_id}


@router.post("/admin/cohorts/{cohort_id}/members")
def add_member(cohort_id: str, payload: CohortMember, actor=Depends(current_actor)):
    authorize(actor, "cohort.manage", detail={"reason": "add_member"})
    with store().engine.begin() as conn:
        uid = _resolve_any(conn, payload.client_ref, "client")
        if uid is None or not conn.execute(select(ps.cohorts.c.id).where(ps.cohorts.c.id == cohort_id)).first():
            raise HTTPException(404, "Cohort or client not found")
        if conn.execute(select(ps.cohort_members.c.id).where(
                ps.cohort_members.c.cohort_id == cohort_id, ps.cohort_members.c.client_uid == uid,
                ps.cohort_members.c.left_at.is_(None))).first():
            return {"added": False}
        conn.execute(insert(ps.cohort_members).values(id=ps.new_id(), cohort_id=cohort_id,
                                                      client_uid=uid, joined_at=time.time()))
    return {"added": True}


@router.delete("/admin/cohorts/{cohort_id}/members/{client_ref}")
def remove_member(cohort_id: str, client_ref: str, actor=Depends(current_actor)):
    authorize(actor, "cohort.manage", detail={"reason": "remove_member"})
    with store().engine.begin() as conn:
        uid = _resolve_any(conn, client_ref, "client")
        conn.execute(update(ps.cohort_members).where(
            ps.cohort_members.c.cohort_id == cohort_id, ps.cohort_members.c.client_uid == uid,
            ps.cohort_members.c.left_at.is_(None)).values(left_at=time.time()))
    return {"removed": True}


@router.get("/admin/issues")
def access_issues(actor=Depends(current_actor)):
    authorize(actor, "overview.read", detail={"via": "issues"})
    now = time.time()
    with store().engine.connect() as conn:
        needs_coach = []
        for client in _all_clients(conn):
            if ps.open_assignment(conn, client["uid"]):
                continue
            last = conn.execute(select(ps.assignments.c.ended_reason).where(
                ps.assignments.c.client_uid == client["uid"])
                .order_by(ps.assignments.c.ended_at.desc())).scalar()
            if last == "coach_deactivated":
                needs_coach.append(_display(client["display_name"], client["uid"]))
        outdated = conn.execute(select(ps.consents.c.client_uid).where(
            ps.consents.c.revoked_at.is_(None), ps.consents.c.version != cfg.NOTICE_VERSION)).all()
        withdrawn = len(conn.execute(select(ps.drafts.c.id).where(
            ps.drafts.c.state == "withdrawn", ps.drafts.c.state_changed_at > now - 30 * DAY)).all())
        flags = conn.execute(select(ps.safety_flags.c.client_uid, ps.safety_flags.c.at).where(
            ps.safety_flags.c.resolved_at.is_(None))).all()
        procedure = conn.execute(select(ps.platform_settings.c.value).where(
            ps.platform_settings.c.key == "escalation_procedure")).scalar()
    return {"clients_needing_new_coach": needs_coach,
            "consents_on_outdated_notice": len(outdated),
            "drafts_withdrawn_last_30_days": withdrawn,
            "unresolved_safety_flags": [{"client": ps.masked_ref(f.client_uid), "at": f.at} for f in flags],
            "escalation_procedure_configured": bool(procedure)}


@router.get("/admin/settings")
def get_settings(actor=Depends(current_actor)):
    authorize(actor, "cohort.manage", detail={"via": "settings"})
    with store().engine.connect() as conn:
        days = ps.followup_days(conn)
    s = cfg.settings()
    return {"followup_days": days, "defaults": s,
            "service_terms": {"editable": False, "note": "Requires owner approval (SERVICE_TERMS_APPROVED)."}}


@router.put("/admin/settings")
def put_settings(payload: Settings, actor=Depends(current_actor)):
    authorize(actor, "cohort.manage", detail={"reason": "followup_days"})
    now = time.time()
    with store().engine.begin() as conn:
        conn.execute(delete(ps.platform_settings).where(ps.platform_settings.c.key == "followup_days"))
        conn.execute(insert(ps.platform_settings).values(key="followup_days", value=str(payload.followup_days),
                                                         updated_at=now, updated_by=actor.uid))
    return {"followup_days": payload.followup_days,
            "notice": "Clients with a coach will now see: "
                      f"'Your coach reviews check-ins about every {payload.followup_days} days.'"}


# ── Milestone 6: privacy-safe reports ───────────────────────────────────────

def _bucket_start(day, bucket):
    if bucket == "week":
        return day - timedelta(days=day.weekday())
    if bucket == "month":
        return day.replace(day=1)
    return day.replace(month=3 * ((day.month - 1) // 3) + 1, day=1)


def _next_start(start, bucket):
    if bucket == "week":
        return start + timedelta(days=7)
    months = 1 if bucket == "month" else 3
    month = start.month - 1 + months
    return start.replace(year=start.year + month // 12, month=month % 12 + 1, day=1)


def _bucket_label(start, bucket):
    if bucket == "week":
        return "Week of " + start.strftime("%d %b %Y")
    if bucket == "month":
        return start.strftime("%b %Y")
    return f"Q{(start.month - 1) // 3 + 1} {start.year}"


def _report(conn, client_uids, bucket, k, periods=6):
    """Completion per fixed calendar bucket with small-cell and complementary suppression."""
    opted = [uid for uid in client_uids
             if "cohort_aggregate" in ((ps.current_consent(conn, uid) or {}).get("scopes", []))]
    if len(opted) < k:
        return {"hidden": True, "reason": f"Fewer than {k} members have opted in to group reports."}
    today = datetime.now(timezone.utc).date()
    starts = []
    cursor = _bucket_start(today, bucket)
    for _ in range(periods):
        starts.append(cursor)
        cursor = _bucket_start(cursor - timedelta(days=1), bucket)
    starts.reverse()
    rows = []
    for start in starts:
        nxt = _next_start(start, bucket)
        done = 0
        for uid in opted:
            hit = conn.execute(select(ps.checkins.c.id).where(
                ps.checkins.c.client_uid == uid, ps.checkins.c.deleted_at.is_(None),
                ps.checkins.c.local_date >= start.isoformat(), ps.checkins.c.local_date < nxt.isoformat())).first()
            done += 1 if hit else 0
        # Hide small cells and their complements: with the opted-in total shown, a
        # visible count would also reveal the people who did NOT check in.
        visible = done >= k and len(opted) - done >= k
        rows.append({"period": _bucket_label(start, bucket),
                     "checked_in": done if visible else None,
                     "share": round(100 * done / len(opted)) if visible else None})
    return {"hidden": False, "opted_in": len(opted), "periods": rows}


def _review_turnaround(conn, pairs, k):
    days = []
    for coach_uid, client_uid in pairs:
        reviews = [r.at for r in conn.execute(select(ps.coach_reviews.c.at).where(
            ps.coach_reviews.c.coach_uid == coach_uid, ps.coach_reviews.c.client_uid == client_uid)).all()]
        for checkin_row in conn.execute(select(ps.checkins.c.submitted_at).where(
                ps.checkins.c.client_uid == client_uid, ps.checkins.c.deleted_at.is_(None))).all():
            later = [r for r in reviews if r >= checkin_row.submitted_at]
            if later:
                days.append((min(later) - checkin_row.submitted_at) / DAY)
    if len(days) < k:
        return None
    return round(statistics.median(days), 1)


@router.get("/reports/program")
def program_report(actor=Depends(current_actor), bucket: Literal["week", "month", "quarter"] = "week",
                   cohort_id: str | None = Query(default=None, max_length=32)):
    authorize(actor, "overview.read", detail={"filters": {"bucket": bucket, "cohort": bool(cohort_id)}})
    return _program_report(bucket, cohort_id)


def _program_report(bucket, cohort_id):
    k = cfg.settings()["D2_min_group_size"]
    with store().engine.connect() as conn:
        cohorts = conn.execute(select(ps.cohorts)).mappings().all()
        sections = []
        for cohort in cohorts:
            if cohort_id and cohort["id"] != cohort_id:
                continue
            members = [m.client_uid for m in conn.execute(select(ps.cohort_members.c.client_uid).where(
                ps.cohort_members.c.cohort_id == cohort["id"], ps.cohort_members.c.left_at.is_(None))).all()]
            report = _report(conn, members, bucket, k)
            sections.append({"cohort": cohort["name"], "is_test": bool(cohort["is_test"]),
                             "size": _suppress(len(members), k), **report})
        open_rows = conn.execute(select(ps.assignments).where(ps.assignments.c.ended_at.is_(None))).mappings().all()
        due = 0
        for row in open_rows:
            latest = _latest_checkin(conn, row["client_uid"])
            reviewed = _last_review(conn, row["coach_uid"], row["client_uid"])
            if latest and coach_access(conn, row["coach_uid"], row["client_uid"], "checkin.read") and (
                    reviewed is None or reviewed < latest["submitted_at"]):
                due += 1
        turnaround = _review_turnaround(conn, [(r["coach_uid"], r["client_uid"]) for r in open_rows], k)
    return {"bucket": bucket, "min_group_size": k, "cohorts": sections,
            "followups_due": _suppress(due, k), "median_review_days": turnaround,
            "attendance": "Not configured", "member_feedback": "Not configured",
            "rules": f"Counts under {k} are hidden. Fixed calendar periods only. No rankings."}


@router.get("/reports/team")
def team_report(actor=Depends(current_actor), bucket: Literal["week", "month", "quarter"] = "week"):
    authorize(actor, "clients.list", detail={"via": "team_report"})
    k = cfg.settings()["D2_min_group_size"]
    with store().engine.connect() as conn:
        members = [r.client_uid for r in conn.execute(select(ps.assignments.c.client_uid).where(
            ps.assignments.c.coach_uid == actor.uid, ps.assignments.c.ended_at.is_(None))).all()]
        report = _report(conn, members, bucket, k)
    return {"bucket": bucket, "min_group_size": k, **report}


@router.get("/reports/program.csv", response_class=PlainTextResponse)
def program_csv(actor=Depends(current_actor), bucket: Literal["week", "month", "quarter"] = "month"):
    authorize(actor, "overview.read", detail={"via": "export", "filters": {"bucket": bucket}})
    report = _program_report(bucket, None)
    out = io.StringIO()
    writer = csv.writer(out)
    writer.writerow([f"# Generated {datetime.now(timezone.utc).isoformat(timespec='seconds')}",
                     f"Counts under {report['min_group_size']} hidden; fixed calendar periods"])
    writer.writerow(["cohort", "period", "checked_in", "share_percent"])
    for section in report["cohorts"]:
        if section["hidden"]:
            writer.writerow([section["cohort"], "hidden", "", ""])
            continue
        for row in section["periods"]:
            writer.writerow([section["cohort"], row["period"],
                             row["checked_in"] if row["checked_in"] is not None else f"<{report['min_group_size']}",
                             row["share"] if row["share"] is not None else ""])
    return out.getvalue()


# ── Local test sign-in: list seeded test accounts (localhost only) ──────────

from fastapi import Request  # noqa: E402

from platform_auth import local_test_sign_in_enabled  # noqa: E402


@router.get("/test-accounts")
def test_accounts(request: Request):
    """Seeded test accounts for the local sign-in picker. 404 unless local test sign-in is on."""
    if not local_test_sign_in_enabled(request):
        raise HTTPException(404, "Not found")
    if cfg.platform_blockers():
        raise HTTPException(503, "The coach workspace is not configured on this server.")
    with store().engine.connect() as conn:
        rows = conn.execute(select(ps.users).where(ps.users.c.is_test == 1, ps.users.c.status == "active")
                            .order_by(ps.users.c.role, ps.users.c.uid)).mappings().all()
        out = []
        for row in rows:
            name = row["display_name"]
            if row["role"] == "coach":
                name = "Coach " + _coach_name(conn, row["uid"])
            out.append({"token": "test:" + row["uid"], "role": row["role"],
                        "label": name or ("Program admin" if row["role"] == "admin" else row["uid"])})
    return {"accounts": out, "note": "Test accounts only. Real accounts sign in with Firebase."}
