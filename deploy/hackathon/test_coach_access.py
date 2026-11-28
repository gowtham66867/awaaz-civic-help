"""Earlier prototype scenarios, ported to the milestone 1 model.

Same intent as before: assignment never overrides consent, roles are server-enforced,
check-ins are validated, and AI drafts are review-only and source-checked.
"""

from test_platform_foundation import (OUTPUT, WS, _fake_model, as_user, assign, checkin,  # noqa: F401
                                      env, ref, share)


def test_assignment_never_overrides_client_consent(env):
    checkin(env, "alice", sleep_hours=7.5, movement_minutes=30, stress=2)
    assign(env, "alice")
    as_user(env, "coach-one")
    assert env.client.get(f"{WS}/clients").json() == {"clients": []}
    assert env.client.get(f"{WS}/clients/{ref('alice')}/checkin").status_code == 403
    assert env.client.post(f"{WS}/clients/{ref('alice')}/draft").status_code == 403
    share(env, "alice")
    as_user(env, "coach-one")
    assert env.client.get(f"{WS}/clients").json() == {"clients": [ref("alice")]}
    view = env.client.get(f"{WS}/clients/{ref('alice')}/checkin").json()
    assert view["checkin"]["sleep_hours"] == 7.5
    as_user(env, "alice")
    assert env.client.put(f"{WS}/consent", json={"share_checkin": False}).status_code == 200
    as_user(env, "coach-one")
    assert env.client.get(f"{WS}/clients/{ref('alice')}/checkin").status_code == 403


def test_legacy_share_switch_shares_only_original_three_fields(env):
    checkin(env, "alice", sleep_hours=7, stress=2, energy=4)
    as_user(env, "alice")
    env.client.put(f"{WS}/age", json={"confirmed_18_or_over": True})
    result = env.client.put(f"{WS}/consent", json={"share_checkin": True}).json()
    assert result["scopes"] == ["coach_view:sleep", "coach_view:movement", "coach_view:stress"]
    assert "ai_draft" not in result["scopes"]
    assign(env, "alice")
    as_user(env, "coach-one")
    view = env.client.get(f"{WS}/clients/{ref('alice')}/checkin").json()["checkin"]
    assert "energy" not in view and "energy" in view["not_shared"]


def test_roles_and_unassignment_are_server_enforced(env):
    checkin(env, "alice")
    share(env, "alice")
    assign(env, "alice")
    as_user(env, "owner")
    assert env.client.put(f"{WS}/consent", json={"share_checkin": True}).status_code == 403
    assert env.client.delete(f"{WS}/assignments/alice").status_code == 200
    as_user(env, "coach-one")
    assert env.client.get(f"{WS}/clients/{ref('alice')}/checkin").status_code == 403


def test_checkin_validation_and_me(env):
    as_user(env, "alice")
    assert env.client.put(f"{WS}/checkin", json={}).status_code == 422
    assert env.client.put(f"{WS}/checkin", json={"sleep_hours": 30}).status_code == 422
    assert env.client.put(f"{WS}/checkin", json={"stress": 3}).json()["shared"] is False
    assert env.client.get(f"{WS}/me").json() == {
        "role": "client", "is_test": False, "human_coaching_available": False,
        "coach_ai_drafts_enabled": False}


def test_coach_ai_draft_is_review_only(env, monkeypatch):
    checkin(env, "alice")
    share(env, "alice", ("coach_view:sleep", "coach_view:movement", "coach_view:stress", "ai_draft"))
    assign(env, "alice")
    as_user(env, "coach-one")
    assert env.client.post(f"{WS}/clients/{ref('alice')}/draft").status_code == 503
    _fake_model(monkeypatch, OUTPUT)
    result = env.client.post(f"{WS}/clients/{ref('alice')}/draft").json()
    assert result["draft_only"] is True and result["requires_human_review"] is True
    assert result["draft"]["actions"][0]["source_ids"] == ["movement"]
