"""Create synthetic TEST accounts and data for trying the workspace on this computer.

Every account is marked is_test=1 and every cohort is labelled "Test". Run only
against a dedicated local SQLite file; it refuses to run on Cloud Run or PostgreSQL.

    python seed_local_demo.py --reset
"""

import argparse
import json
import os
import random
import sys
import time
from pathlib import Path

from sqlalchemy import insert

if os.getenv("K_SERVICE"):
    sys.exit("Refusing to seed test data on Cloud Run.")
url = os.getenv("DATABASE_URL", "")
if not url.startswith("sqlite:///") or ".local" not in url:
    sys.exit("Set DATABASE_URL to a local SQLite file under deploy/hackathon/.local/ first.")

parser = argparse.ArgumentParser()
parser.add_argument("--reset", action="store_true", help="delete the local test database first")
args = parser.parse_args()
path = Path(url[len("sqlite:///"):])
if args.reset and path.exists():
    path.unlink()
path.parent.mkdir(parents=True, exist_ok=True)

import platform_config as cfg  # noqa: E402
import platform_store as ps  # noqa: E402
from premium_store import Store  # noqa: E402

db = Store(url)
rng = random.Random(27)
now = time.time()
DAY = 86400
FIRST = ["Ananya", "Rohan", "Meera", "Kabir", "Isha", "Vikram", "Sana", "Dev", "Lakshmi", "Arav",
         "Nisha", "Farhan", "Tara", "Joseph", "Priyanka", "Aditya", "Zoya", "Harish", "Kavya", "Samuel",
         "Divya", "Nikhil", "Fatima", "Karthik", "Riya", "Manoj", "Asha", "Imran", "Neha", "Suresh"]
NOTES = ["Busy week at work.", "Slept late because of a deadline.", "Felt good after a walk.",
         "Travelling for work.", "Kids were unwell, short on time.", "Started a new routine.", ""]


def user(conn, uid, role, name=None, age=1):
    conn.execute(insert(ps.users).values(uid=uid, role=role, status="active", display_name=name,
                                         is_test=1, age_confirmed=age, created_at=now - 60 * DAY))


with db.engine.begin() as conn:
    if conn.execute(ps.users.select().where(ps.users.c.is_test == 1)).first():
        sys.exit("Test data already exists. Use --reset to recreate it.")
    user(conn, "test-admin", "admin", "Program admin")
    coaches = [("test-coach-priya", "Priya Sharma", "Certified health and wellness coach (test profile)", 12, "pilot"),
               ("test-coach-arjun", "Arjun Rao", "Fitness coach, habit coaching training (test profile)", 10, "not_staffed")]
    for uid, name, qual, capacity, status in coaches:
        user(conn, uid, "coach", None)
        conn.execute(insert(ps.coach_profiles).values(coach_uid=uid, public_name=name,
                     qualification_summary=qual, capacity=capacity, accepting=1, service_status=status))

    clients = []
    for i, first in enumerate(FIRST):
        uid = f"test-client-{i + 1:02d}"
        clients.append(uid)
        user(conn, uid, "client", first, age=0 if i == 29 else 1)
        inactive = i in (5, 17, 23)
        for week in range(6):
            if rng.random() > 0.55:
                continue
            for _ in range(rng.randint(1, 3)):
                ago = week * 7 + rng.randint(0, 6)
                if inactive and ago < 12:
                    continue
                stamp = now - ago * DAY - rng.randint(0, 40000)
                fields = {
                    "sleep_hours": round(rng.uniform(5, 8.5) * 4) / 4 if rng.random() > 0.15 else None,
                    "movement_minutes": rng.choice([0, 10, 15, 20, 25, 30, 40, 45, 60]) if rng.random() > 0.2 else None,
                    "stress_1_5": rng.randint(1, 5) if rng.random() > 0.1 else None,
                    "energy_1_5": rng.randint(1, 5) if rng.random() > 0.3 else None,
                    "available_minutes": rng.choice([10, 15, 20, 30, 45]) if rng.random() > 0.4 else None,
                    "context_text": rng.choice(NOTES) or None if rng.random() > 0.6 else None,
                }
                conn.execute(insert(ps.checkins).values(
                    id=ps.new_id(), client_uid=uid, submitted_at=stamp,
                    local_date=time.strftime("%Y-%m-%d", time.localtime(stamp)), tz_offset_minutes=330,
                    source="self_reported", **fields))

    # A recent note that the safety scan flags (synthetic) for Kabir (client 04).
    flagged = ps.new_id()
    conn.execute(insert(ps.checkins).values(
        id=flagged, client_uid="test-client-04", submitted_at=now - 3 * 3600,
        local_date=time.strftime("%Y-%m-%d", time.localtime(now - 3 * 3600)), tz_offset_minutes=330,
        sleep_hours=5.5, stress_1_5=5, context_text="Had chest pain on my walk this morning and felt faint.",
        source="self_reported"))
    conn.execute(insert(ps.safety_flags).values(id=ps.new_id(), client_uid="test-client-04",
                                                checkin_id=flagged, kind="emergency", at=now - 3 * 3600))

    all_fields = [f"coach_view:{f}" for f in cfg.FIELDS]
    for i, uid in enumerate(clients):
        if i in (27, 28, 29):        # three clients share nothing
            continue
        scopes = list(all_fields) if i % 4 else [s for s in all_fields if s != "coach_view:context_text"]
        if i < 16:
            scopes.append("ai_draft")
        if i < 24:
            scopes.append("cohort_aggregate")
        conn.execute(insert(ps.consents).values(
            id=ps.new_id(), client_uid=uid, version=cfg.NOTICE_VERSION, scopes=json.dumps(sorted(scopes)),
            notice_text_hash=cfg.notice_hash(), granted_at=now - 40 * DAY + i * 3600))

    plan = {"test-coach-priya": clients[0:12], "test-coach-arjun": clients[12:20]}
    for coach, members in plan.items():
        for uid in members:
            conn.execute(insert(ps.assignments).values(id=ps.new_id(), client_uid=uid, coach_uid=coach,
                         assigned_at=now - 45 * DAY, assigned_by="test-admin"))
            if rng.random() < 0.6:   # some earlier reviews
                conn.execute(insert(ps.coach_reviews).values(id=ps.new_id(), coach_uid=coach,
                             client_uid=uid, at=now - rng.randint(2, 9) * DAY))

    big, small = ps.new_id(), ps.new_id()
    conn.execute(insert(ps.cohorts).values(id=big, name="Test cohort — October intake", is_test=1, created_at=now - 50 * DAY))
    conn.execute(insert(ps.cohorts).values(id=small, name="Test cohort — small pilot group", is_test=1, created_at=now - 30 * DAY))
    for uid in clients[0:26]:
        conn.execute(insert(ps.cohort_members).values(id=ps.new_id(), cohort_id=big, client_uid=uid, joined_at=now - 50 * DAY))
    for uid in clients[26:30]:
        conn.execute(insert(ps.cohort_members).values(id=ps.new_id(), cohort_id=small, client_uid=uid, joined_at=now - 30 * DAY))
    ps.write_audit(conn, "system", "system", "seed_local_test_data", detail={"count": len(clients)})

print(f"Seeded {len(clients)} test clients, 2 test coaches and 1 test admin into {path}")
