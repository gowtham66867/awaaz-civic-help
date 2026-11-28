"""Server-owned settings for the consented coach platform.

Every owner decision (D1-D13 in artifacts/Holistic-Wellness-Coach-Platform-Prompt.md)
is read from the environment with a documented default, so it can be changed
without a code edit. Values are read on each call so tests and operators can
change them without restarting.
"""

import hashlib
import os

# Check-in fields a client can share, and the database column behind each one.
FIELD_COLUMNS = {
    "sleep": "sleep_hours",
    "movement": "movement_minutes",
    "stress": "stress_1_5",
    "energy": "energy_1_5",
    "available_time": "available_minutes",
    "context_text": "context_text",
}
FIELDS = tuple(FIELD_COLUMNS)
COACH_VIEW_SCOPES = tuple(f"coach_view:{field}" for field in FIELDS)
SCOPES = frozenset(COACH_VIEW_SCOPES) | {"ai_draft", "cohort_aggregate"}

NOTICE_VERSION = 1
NOTICE_TEXT = (
    "Holistic Wellness consent notice v1. You choose each item separately. "
    "coach_view:<field> lets your assigned coach see that check-in field. "
    "ai_draft lets the fields you share be sent to an AI provider so your coach "
    "can prepare a draft; your coach reviews every draft and nothing is sent to you automatically. "
    "cohort_aggregate lets your check-in counts (not values) appear in group reports "
    "only when at least the minimum group size is met. If a note you write may describe "
    "an urgent safety concern, you are shown emergency guidance and your assigned coach is "
    "alerted; the note's words are shown to them only if you share notes. You can change or withdraw "
    "consent at any time; withdrawal takes effect on the next request."
)
# The earlier single switch shared sleep, movement and stress only. Kept so the
# existing workspace screen keeps working; it never grants AI or cohort scopes.
LEGACY_NOTICE_TEXT = "Share my check-in (sleep, movement, stress) with my assigned coach."
LEGACY_SCOPES = ("coach_view:sleep", "coach_view:movement", "coach_view:stress")

ROLES = ("client", "coach", "admin")
STAFF_ROLES = ("coach", "admin")


def notice_hash(text=NOTICE_TEXT):
    return hashlib.sha256(text.encode()).hexdigest()


def _int(name, default, low=0, high=10**6):
    try:
        value = int(os.getenv(name, default))
    except ValueError:
        return default
    return min(max(value, low), high)


def settings():
    """Current values of every owner decision. Listed in the implementation report."""
    return {
        "D1_followup_days": _int("PLATFORM_FOLLOWUP_DAYS", 7, 1, 90),
        "D2_min_group_size": _int("PLATFORM_MIN_GROUP_SIZE", 10, 5, 1000),
        "D3_draft_pending_days": _int("PLATFORM_DRAFT_PENDING_DAYS", 14, 1, 90),
        "D3_draft_rejected_days": _int("PLATFORM_DRAFT_REJECTED_DAYS", 7, 1, 90),
        "D3_draft_after_unassign_days": _int("PLATFORM_DRAFT_AFTER_UNASSIGN_DAYS", 30, 1, 365),
        "D4_checkin_retention": "until client deletion",
        "M1_checkin_purge_after_delete_days": _int("PLATFORM_CHECKIN_PURGE_DAYS", 30, 1, 365),
        "D5_audit_days": _int("PLATFORM_AUDIT_DAYS", 365, 30, 3650),
        "D6_revocation": "coach loses check-in and draft access immediately",
        "D7_narrowed_consent": "unshared fields hidden, including history",
        "D8_dual_roles": "not allowed",
        "D9_default_capacity": _int("PLATFORM_DEFAULT_CAPACITY", 25, 1, 500),
        "D10_context_max_chars": _int("PLATFORM_CONTEXT_MAX", 280, 0, 1000),
        "D11_draft_delivery": "copy only, no in-app messaging",
        "D12_staff_mfa_required": os.getenv("PLATFORM_STAFF_MFA_REQUIRED", "true") != "false",
        "D12_staff_revocation_check": os.getenv("STAFF_REVOCATION_CHECK", "firebase_admin"),
        "D13_min_age": 18,
    }


def platform_blockers():
    """Missing server secrets that the platform needs. Empty list means configured."""
    missing = []
    if len(os.getenv("PLATFORM_REF_SECRET", "")) < 32:
        missing.append("Masked-reference secret (PLATFORM_REF_SECRET, 32+ chars)")
    if len(os.getenv("PLATFORM_AUDIT_SALT", "")) < 32:
        missing.append("Audit pseudonymisation salt (PLATFORM_AUDIT_SALT, 32+ chars)")
    return missing


def bootstrap_uids(name):
    return [item.strip() for item in os.getenv(name, "").split(",") if item.strip()]
