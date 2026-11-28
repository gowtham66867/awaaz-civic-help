"""Milestones 2-7: client, coach, admin, drafts, reports, plans and local test sign-in."""

import json
import time

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import insert, select, update

import main
import platform_auth
import platform_config as cfg
import platform_store as ps
from test_platform_foundation import (WS, as_user, assign, audit_rows, checkin, env, ref,  # noqa: F401
                                      share)

ALL = tuple(f"coach_view:{f}" for f in cfg.FIELDS)


def mark_test(e, *uids):
    with e.db.engine.begin() as conn:
        conn.execute(update(ps.users).where(ps.users.c.uid.in_(uids)).values(is_test=1))


# ── Local test sign-in ──────────────────────────────────────────────────────

def test_local_test_sign_in_is_limited_to_test_accounts_and_localhost(env, monkeypatch):
    monkeypatch.setenv("PLATFORM_LOCAL_TEST_SIGN_IN", "true")
    for key in ("FIREBASE_PROJECT_ID", "FIREBASE_WEB_API_KEY", "DATABASE_URL"):
        monkeypatch.setenv(key, "local")
    checkin(env, "alice")  # creates alice as a normal (non-test) client via the override
    main.app.dependency_overrides.clear()
    local = TestClient(main.app, base_url="http://127.0.0.1")
    remote = TestClient(main.app, base_url="http://example.com")
    token = {"Authorization": "Bearer test:alice"}
    assert local.get(f"{WS}/me", headers=token).status_code == 401  # real account, not a test one
    mark_test(env, "alice")
    assert local.get(f"{WS}/me", headers=token).json()["role"] == "client"
    assert remote.get(f"{WS}/me", headers=token).status_code == 401
    assert remote.get(f"{WS}/test-accounts").status_code == 404
    assert len(local.get(f"{WS}/test-accounts").json()["accounts"]) >= 1
    monkeypatch.setenv("K_SERVICE", "cloud-run")
    assert local.get(f"{WS}/me", headers=token).status_code in (401, 503)  # refused, never accepted
    assert local.get(f"{WS}/test-accounts").status_code == 404


# ── Client workspace (M2) ───────────────────────────────────────────────────

def test_safety_note_shows_guidance_and_flags_for_coach(env):
    share(env, "alice", ALL)
    as_user(env, "alice")
    r = env.client.put(f"{WS}/checkin", json={"stress": 5, "context_text": "Chest pain since this morning"})
    assert "emergency services" in r.json()["safety_message"]
    assign(env, "alice")
    as_user(env, "coach-one")
    team = env.client.get(f"{WS}/team").json()["members"]
    assert team[0]["safety_flag"] is True
    flag = env.client.get(f"{WS}/clients/{ref('alice')}/timeline").json()["safety"][0]
    assert flag["client_words"] == "Chest pain since this morning"
    assert "No escalation procedure" in flag["procedure"]
    dump = json.dumps(audit_rows(env))
    assert "Chest pain" not in dump


def test_safety_words_hidden_when_notes_not_shared(env):
    share(env, "alice", ("coach_view:stress",))
    as_user(env, "alice")
    env.client.put(f"{WS}/checkin", json={"stress": 5, "context_text": "I want to hurt myself"})
    assign(env, "alice")
    as_user(env, "coach-one")
    flag = env.client.get(f"{WS}/clients/{ref('alice')}/timeline").json()["safety"][0]
    assert flag["client_words"] is None and flag["words_hidden"] is True


def test_edit_creates_new_version_and_access_log_has_no_ids(env):
    old = checkin(env, "alice", sleep_hours=6)
    as_user(env, "alice")
    new = env.client.put(f"{WS}/checkins/{old}", json={"sleep_hours": 7}).json()
    assert new["supersedes"] == old
    assert [c["sleep_hours"] for c in env.client.get(f"{WS}/checkins").json()["checkins"]] == [7]
    share(env, "alice")
    assign(env, "alice")
    as_user(env, "coach-one")
    env.client.get(f"{WS}/clients/{ref('alice')}/timeline")
    as_user(env, "alice")
    log = env.client.get(f"{WS}/access-log").json()["events"]
    assert log and log[0]["who"].startswith("Coach ")
    assert "coach-one" not in json.dumps(log)


# ── Coach workspace (M3) ────────────────────────────────────────────────────

def test_team_due_filter_and_review(env):
    checkin(env, "alice")
    share(env, "alice")
    assign(env, "alice")
    checkin(env, "bob")
    assign(env, "bob")              # bob hasn't consented: not listed
    as_user(env, "coach-one")
    team = env.client.get(f"{WS}/team").json()
    assert [m["ref"] for m in team["members"]] == [ref("alice")]
    assert env.client.get(f"{WS}/team?filter=due").json()["total"] == 1
    env.client.post(f"{WS}/clients/{ref('alice')}/reviewed")
    assert env.client.get(f"{WS}/team?filter=due").json()["total"] == 0
    assert "lazy" not in json.dumps(team).lower() and "unmotivated" not in json.dumps(team).lower()


def test_notes_are_private_to_their_author(env):
    checkin(env, "alice")
    share(env, "alice")
    assign(env, "alice")
    as_user(env, "coach-one")
    env.client.post(f"{WS}/clients/{ref('alice')}/notes", json={"text": "Ask about sleep"})
    assign(env, "alice", "coach-two")
    as_user(env, "coach-two")
    assert env.client.get(f"{WS}/clients/{ref('alice')}/timeline").json()["notes"] == []


# ── Admin (M4) ──────────────────────────────────────────────────────────────

def test_provisioning_requires_matching_ids_and_one_role(env):
    checkin(env, "alice")
    as_user(env, "owner")
    body = {"uid": "new-coach", "uid_confirm": "new-coch", "public_name": "Nina"}
    assert env.client.post(f"{WS}/admin/coaches", json=body).status_code == 422
    assert env.client.post(f"{WS}/admin/coaches", json={**body, "uid_confirm": "new-coach"}).status_code == 200
    assert env.client.post(f"{WS}/admin/coaches", json={**body, "uid": "alice", "uid_confirm": "alice"}).status_code == 409
    coaches = env.client.get(f"{WS}/admin/coaches").json()["coaches"]
    assert any(c["public_name"] == "Nina" and c["service_status"] == "not_staffed" for c in coaches)
    assert "new-coach" not in json.dumps(coaches)


def test_deactivating_a_coach_moves_clients_and_withdraws_drafts(env):
    cid = checkin(env, "alice")
    share(env, "alice")
    assign(env, "alice")
    with env.db.engine.begin() as conn:
        conn.execute(insert(ps.drafts).values(
            id="d1", client_uid="alice", coach_uid="coach-one", created_at=time.time(),
            expires_at=time.time() + 999, consent_version=1, input_checkin_ids=json.dumps([cid]),
            state="pending_review", state_changed_at=time.time(), content='{"_fields":["sleep"]}'))
    as_user(env, "owner")
    coach_ref = ps.masked_ref("coach-one", "Coach")
    result = env.client.post(f"{WS}/admin/coaches/{coach_ref}/deactivate", json={"confirm": True}).json()
    assert result == {"deactivated": True, "clients_needing_coach": 1, "drafts_withdrawn": 1}
    issues = env.client.get(f"{WS}/admin/issues").json()
    assert len(issues["clients_needing_new_coach"]) == 1
    as_user(env, "coach-one")
    assert env.client.get(f"{WS}/team").status_code == 403


def test_admin_views_never_contain_health_values(env):
    checkin(env, "alice", sleep_hours=6.25, context_text="SECRETNOTE")
    share(env, "alice", ALL)
    assign(env, "alice")
    as_user(env, "owner")
    for path in ("/admin/overview", "/admin/clients", "/admin/coaches", "/admin/issues",
                 "/admin/cohorts", "/reports/program", "/audit"):
        body = env.client.get(WS + path).text
        assert "6.25" not in body and "SECRETNOTE" not in body, path


def test_admin_assignment_by_reference_requires_confirmation(env):
    checkin(env, "alice")
    as_user(env, "owner")
    body = {"client_ref": ref("alice"), "coach_ref": ps.masked_ref("coach-one", "Coach")}
    assert env.client.put(f"{WS}/admin/assignments", json=body).status_code == 422
    assert env.client.put(f"{WS}/admin/assignments", json={**body, "confirm": True}).status_code == 200
    as_user(env, "coach-one")
    assert env.client.put(f"{WS}/admin/assignments", json={**body, "confirm": True}).status_code == 403


# ── Drafts (M5) via the local test generator ───────────────────────────────

@pytest.fixture
def drafting(env, monkeypatch):
    monkeypatch.setenv("PLATFORM_LOCAL_TEST_SIGN_IN", "true")
    monkeypatch.setenv("PLATFORM_LOCAL_TEST_GENERATOR", "true")
    env.client.base_url = "http://127.0.0.1"
    checkin(env, "alice", sleep_hours=6, movement_minutes=20, stress=3)
    checkin(env, "alice", sleep_hours=7.5, movement_minutes=30, stress=2)
    share(env, "alice", ALL + ("ai_draft",))
    assign(env, "alice")
    as_user(env, "coach-one")
    return env


def test_draft_lifecycle_requires_review_and_audits_copy(drafting):
    e = drafting
    created = e.client.post(f"{WS}/clients/{ref('alice')}/drafts")
    assert created.status_code == 200, created.text
    draft_id = created.json()["draft_id"]
    draft = e.client.get(f"{WS}/drafts/{draft_id}").json()
    assert draft["generator"] == "local_test" and draft["state"] == "pending_review"
    assert all(set(s["source_ids"]) <= set(draft["evidence"]) for s in draft["draft"]["observed"])
    assert e.client.post(f"{WS}/drafts/{draft_id}/copy").status_code == 409
    assert e.client.post(f"{WS}/drafts/{draft_id}/approve", json={}).status_code == 422
    assert e.client.post(f"{WS}/drafts/{draft_id}/approve", json={"checked_against_records": True}).status_code == 200
    text = e.client.post(f"{WS}/drafts/{draft_id}/copy").json()["text"]
    assert "What I noticed" in text
    assert "draft_copied" in [r["action"] for r in audit_rows(e)]
    as_user(e, "coach-two")
    assert e.client.get(f"{WS}/drafts/{draft_id}").status_code == 403


def test_narrowed_consent_withdraws_draft(drafting):
    e = drafting
    draft_id = e.client.post(f"{WS}/clients/{ref('alice')}/drafts").json()["draft_id"]
    share(e, "alice", ("coach_view:stress", "ai_draft"))
    as_user(e, "coach-one")
    view = e.client.get(f"{WS}/drafts/{draft_id}").json()
    assert view["state"] == "withdrawn" and "draft" not in view


def test_edits_cannot_add_clinical_wording(drafting):
    e = drafting
    draft_id = e.client.post(f"{WS}/clients/{ref('alice')}/drafts").json()["draft_id"]
    content = e.client.get(f"{WS}/drafts/{draft_id}").json()["draft"]
    content["follow_up_questions"] = ["Shall I prescribe something?"]
    assert e.client.put(f"{WS}/drafts/{draft_id}", json=content).status_code == 422


def test_safety_flag_blocks_draft_generation(drafting):
    e = drafting
    as_user(e, "alice")
    e.client.put(f"{WS}/checkin", json={"stress": 5, "context_text": "I fainted at work"})
    as_user(e, "coach-one")
    r = e.client.post(f"{WS}/clients/{ref('alice')}/drafts").json()
    assert r["safety_flag"] is True and "draft_id" not in r


def test_contract_checks_reject_unsupported_numbers_and_one_date_changes():
    import coach_drafts as cd
    records = [{"id": "a.sleep", "local_date": "2026-11-20", "field": "sleep", "value": 6, "unit": "hours"},
               {"id": "b.sleep", "local_date": "2026-11-21", "field": "sleep", "value": 7, "unit": "hours"}]
    base = {"observed": [{"text": "Sleep was 6 hours on 2026-11-20.", "source_ids": ["a.sleep"]}],
            "changes": [], "missing": [], "uncertainty": [], "follow_up_questions": [],
            "habit_ideas": [], "safety": "none"}
    cd.check_draft(cd.DraftOutput.model_validate(base), records, [])
    cases = [
        ({"observed": [{"text": "Sleep was 9 hours.", "source_ids": ["a.sleep"]}]}, "number_not_in_records"),
        ({"observed": [{"text": "Sleep was 6 hours.", "source_ids": ["zzz"]}]}, "unknown_source"),
        ({"changes": [{"text": "Sleep changed.", "source_ids": ["a.sleep"]}]}, "change_needs_two_dates"),
        ({"observed": [{"text": "You enjoy sleeping 6 hours.", "source_ids": ["a.sleep"]}]}, "banned_phrase"),
    ]
    for change, code in cases:
        with pytest.raises(ValueError, match=code):
            cd.check_draft(cd.DraftOutput.model_validate({**base, **change}), records, [])


# ── Reports (M6) ────────────────────────────────────────────────────────────

def _cohort(e, members, opted):
    as_user(e, "owner")
    cohort_id = e.client.post(f"{WS}/admin/cohorts", json={"name": "C"}).json()["id"]
    for uid in members:
        checkin(e, uid, stress=2)
        if uid in opted:
            share(e, uid, ("coach_view:stress", "cohort_aggregate"))
        as_user(e, "owner")
        e.client.post(f"{WS}/admin/cohorts/{cohort_id}/members", json={"client_ref": ref(uid)})
    return cohort_id


def test_small_cohorts_and_complementary_cells_are_hidden(env):
    members = [f"c{i:02d}" for i in range(12)]
    _cohort(env, members, members)
    as_user(env, "owner")
    report = env.client.get(f"{WS}/reports/program").json()["cohorts"][0]
    # 12 opted in and all 12 checked in this week: showing 12 would reveal every member,
    # and the complement (0) is under 10, so the cell is hidden.
    assert report["hidden"] is False and report["periods"][-1]["checked_in"] is None
    assert env.client.get(f"{WS}/reports/program?bucket=custom").status_code == 422
    csv_text = env.client.get(f"{WS}/reports/program.csv").text
    assert "Counts under 10 hidden" in csv_text


def test_cohort_under_minimum_is_hidden(env):
    members = [f"s{i}" for i in range(4)]
    _cohort(env, members, members)
    as_user(env, "owner")
    assert env.client.get(f"{WS}/reports/program").json()["cohorts"][0]["hidden"] is True
    as_user(env, "coach-one")
    assert env.client.get(f"{WS}/reports/program").status_code == 403


# ── Plans (M7) ──────────────────────────────────────────────────────────────

def test_plan_catalog_marks_pro_and_max_as_planned(env):
    plans = {p["id"]: p for p in env.client.get("/api/v1/config").json()["plans"]}
    assert plans["pro"]["available"] is False and plans["max"]["available"] is False
    assert "Planned" in plans["pro"]["comparison"]["status"]
    assert "Price not final" in plans["max"]["price_label"]
    assert plans["free"]["comparison"]["status"] == "Available"
