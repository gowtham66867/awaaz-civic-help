"""Ownership, validation and explainability checks for client onboarding plans."""

from sqlalchemy import select
from test_platform_foundation import WS, as_user, env  # noqa: F401


def profile_payload(**overrides):
    return {"primary_goal":"strength", "food_pattern":"vegetarian", "raw_produce":True,
        "step_goal":10000, "strength_days":3, "favorite_activity":"sport",
        "meditation_minutes":8, "sleep_tracking":"manual", **overrides}


def test_profile_is_saved_for_client_and_returns_explainable_non_ai_plan(env, monkeypatch):
    import workspace_features
    as_user(env, "alice")
    result = env.client.put(f"{WS}/client/wellness-profile", json=profile_payload())
    assert result.status_code == 200, result.text
    body = result.json()
    assert body["saved"] and body["plan"]["ai_provider_used"] is False
    assert body["plan"]["generated_by"] == "deterministic_rules"
    assert all(item["why"] and item["source_ids"] for item in body["plan"]["items"])
    assert "not medical advice" in body["plan"]["disclaimer"].lower()
    reread = env.client.get(f"{WS}/client/wellness-profile").json()
    assert reread["profile"]["food_pattern"] == "vegetarian"
    assert any("dal" in item["suggestion"] for item in reread["plan"]["items"])


def test_profile_is_not_exposed_to_coach_or_admin(env):
    import platform_store as ps
    as_user(env, "alice")
    assert env.client.put(f"{WS}/client/wellness-profile", json=profile_payload()).status_code == 200
    as_user(env, "coach-one")
    assert env.client.get(f"{WS}/client/wellness-profile").status_code == 403
    as_user(env, "owner")
    assert env.client.get(f"{WS}/client/wellness-profile").status_code == 403
    with env.db.engine.connect() as conn:
        assert conn.execute(select(ps.wellness_profiles.c.client_uid)).scalar_one() == "alice"


def test_profile_validation_and_delete_only_affect_profile(env):
    as_user(env, "alice")
    invalid = env.client.put(f"{WS}/client/wellness-profile", json=profile_payload(step_goal=999999))
    assert invalid.status_code == 422
    saved = env.client.put(f"{WS}/client/wellness-profile", json=profile_payload())
    assert saved.status_code == 200
    env.client.put(f"{WS}/checkin", json={"sleep_hours":7})
    removed = env.client.delete(f"{WS}/client/wellness-profile")
    assert removed.json() == {"deleted":True}
    assert env.client.get(f"{WS}/client/wellness-profile").json() == {"profile":None,"plan":None}
    assert len(env.client.get(f"{WS}/checkins").json()["checkins"]) == 1
