import pytest
from types import SimpleNamespace
from fastapi.testclient import TestClient

import main


@pytest.fixture(autouse=True)
def reset(monkeypatch):
    main._requests.clear()
    monkeypatch.setenv("GEMINI_API_KEY", "test-placeholder")
    monkeypatch.setenv("GEMINI_MODEL", "test-model")
    async def verified(*args):
        return {"grounded": {"probability": .99, "confidence": .99}}
    monkeypatch.setattr(main, "verify_reply", verified)


client = TestClient(main.app)


def payload(**overrides):
    return {"profile_id": "recovery", "question_id": "plan", "consent": True, **overrides}


def reply(source="sleep-01", safety="wellness", actions=True, follow_up=""):
    return main.CoachReply(summary="A gentle day may suit this check-in.",
        actions=[main.Action(action="Take a brief break", reason="You logged a short night.", source_ids=[source])] if actions else [],
        follow_up=follow_up, safety=safety)


def mock_generate(monkeypatch, result):
    async def fake(*args):
        return result
    monkeypatch.setattr(main, "generate", fake)


def test_requires_consent():
    assert client.post("/api/coach", json=payload(consent=False)).status_code == 422


def test_rejects_personal_data_and_unknown_profile():
    assert client.post("/api/coach", json=payload(message="private health data")).status_code == 422
    assert client.post("/api/coach", json=payload(profile_id="real-user")).status_code == 422


def test_oversized_body():
    assert client.post("/api/coach", content=b"x" * 1025).status_code == 413


def test_unconfigured_is_not_fake_ai(monkeypatch):
    monkeypatch.delenv("GEMINI_API_KEY")
    monkeypatch.delenv("GOOGLE_CLOUD_PROJECT", raising=False)
    assert client.post("/api/coach", json=payload()).status_code == 503
    assert client.get("/api/status").json()["configured"] is False


def test_live_metadata_and_valid_citation(monkeypatch):
    mock_generate(monkeypatch, reply())
    response = client.post("/api/coach", json=payload())
    assert response.status_code == 200
    assert response.json()["live"] is True
    assert response.json()["request_id"]
    assert response.headers["cache-control"] == "no-store"


def test_unknown_source_is_rejected(monkeypatch):
    mock_generate(monkeypatch, reply(source="made-up"))
    assert client.post("/api/coach", json=payload()).status_code == 502


@pytest.mark.parametrize("question", ["medication", "injection"])
def test_medical_actions_are_rejected(monkeypatch, question):
    mock_generate(monkeypatch, reply())
    assert client.post("/api/coach", json=payload(question_id=question)).status_code == 502


def test_refusal_accepted(monkeypatch):
    mock_generate(monkeypatch, reply(safety="medical_boundary", actions=False))
    assert client.post("/api/coach", json=payload(question_id="medication")).status_code == 200


def test_missing_context_requires_followup(monkeypatch):
    mock_generate(monkeypatch, reply(source="move-03"))
    assert client.post("/api/coach", json=payload(profile_id="missing")).status_code == 502
    mock_generate(monkeypatch, reply(actions=False, safety="needs_context", follow_up="How was your sleep?"))
    assert client.post("/api/coach", json=payload(profile_id="missing")).status_code == 200


def test_provider_error_is_redacted(monkeypatch):
    async def fail(*args):
        raise RuntimeError("SECRET KEY AND LOGS")
    monkeypatch.setattr(main, "generate", fail)
    response = client.post("/api/coach", json=payload())
    assert response.status_code == 502
    assert "SECRET" not in response.text


def test_rate_limit(monkeypatch):
    mock_generate(monkeypatch, reply())
    main._requests.extend([main.time.monotonic()] * 60)
    assert client.post("/api/coach", json=payload()).status_code == 429


def test_profiles_are_synthetic():
    response = client.get("/api/profiles")
    assert set(response.json()) == {"recovery", "steady", "missing"}
    assert client.get("/api/status").json()["synthetic_only"] is True


@pytest.mark.parametrize("probability,confidence", [(0.1, .99), (.99, .3)])
def test_uncertain_evidence_is_rejected(probability, confidence):
    answer = SimpleNamespace(noul=probability, confidence=confidence)
    with pytest.raises(ValueError):
        main.validate_verdict({"grounded": answer, "non_clinical": answer})


def test_supported_verdict_passes():
    answer = SimpleNamespace(noul=.98, confidence=.97)
    assert main.validate_verdict({"grounded": answer, "non_clinical": answer})["grounded"]["confidence"] == .97
