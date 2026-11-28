import json
from types import SimpleNamespace

import pytest
from fastapi.testclient import TestClient

import main
import coach_studio

client = TestClient(main.app)


@pytest.fixture(autouse=True)
def reset(monkeypatch):
    coach_studio._requests.clear()
    monkeypatch.setenv("GEMINI_API_KEY", "test-placeholder")
    monkeypatch.setenv("GEMINI_MODEL", "test-model")


def payload(**overrides):
    return {"tier": "plus", "tool_id": "offer_architect",
            "practice": "fitness", "consent": True, **overrides}


def good_reply():
    return {
        "title": "Everyday Movement Coaching",
        "positioning": "A practical coaching rhythm for people building consistent movement habits.",
        "deliverables": ["A goal-setting session", "A weekly reflection"],
        "workflow": ["Agree on a small goal", "Review progress together"],
        "next_offer": "Offer a group program for clients who want shared accountability.",
        "guardrail": "Keep goals client-led and adapt activity to each person's comfort.",
    }


def mock_model(monkeypatch, output):
    class Interactions:
        async def create(self, **kwargs):
            assert kwargs["store"] is False
            assert "specialty" in kwargs["input"]
            return SimpleNamespace(output_text=json.dumps(output))

    class Client:
        aio = SimpleNamespace(interactions=Interactions())

    monkeypatch.setattr(main, "get_client", lambda: Client())


def test_catalog_lists_live_tool_workflows_for_each_layer():
    catalog = client.get("/api/coach-studio/catalog").json()
    assert [tier["price"] for tier in catalog["tiers"]] == [999, 3999, 9999]
    assert all(len(tier["tools"]) == 3 for tier in catalog["tiers"])
    assert catalog["mode"] == "live_gemini_demo"


def test_requires_consent_and_rejects_unbounded_fields():
    assert client.post("/api/coach-studio/generate", json=payload(consent=False)).status_code == 422
    assert client.post("/api/coach-studio/generate", json=payload(prompt="private client data")).status_code == 422


def test_tier_cannot_call_a_tool_from_another_layer():
    response = client.post("/api/coach-studio/generate",
                           json=payload(tool_id="corporate_pitch"))
    assert response.status_code == 403


def test_gemini_creates_structured_coach_draft_without_storing_prompt(monkeypatch):
    mock_model(monkeypatch, good_reply())
    response = client.post("/api/coach-studio/generate", json=payload())
    assert response.status_code == 200
    assert response.json()["live"] is True
    assert response.json()["stored"] is False
    assert response.json()["provider"] == "Gemini"
    assert response.headers["cache-control"] == "no-store"


def test_accepts_detailed_human_review_guardrail(monkeypatch):
    draft = good_reply()
    draft["guardrail"] = (
        "Review and customize scope, scheduling, and boundaries before sharing. "
        "This supports general movement habits and does not diagnose, treat, prescribe, "
        "or guarantee specific health outcomes."
    )
    assert len(draft["guardrail"]) > 180
    mock_model(monkeypatch, draft)
    response = client.post("/api/coach-studio/generate", json=payload())
    assert response.status_code == 200
    assert response.json()["guardrail"] == draft["guardrail"]


@pytest.mark.parametrize("field,value", [
    ("positioning", "Guaranteed 30% growth in one month."),
    ("guardrail", "This treatment cures stress."),
    ("next_offer", "Charge ₹9999 per month."),
])
def test_rejects_generated_promises_prices_and_clinical_claims(monkeypatch, field, value):
    draft = good_reply()
    draft[field] = value
    mock_model(monkeypatch, draft)
    response = client.post("/api/coach-studio/generate", json=payload())
    assert response.status_code == 502
    assert "guaranteed" not in response.text.lower()


def test_unconfigured_provider_never_returns_a_fake_draft(monkeypatch):
    monkeypatch.delenv("GEMINI_API_KEY")
    response = client.post("/api/coach-studio/generate", json=payload())
    assert response.status_code == 503


def test_coach_studio_rate_limit(monkeypatch):
    coach_studio._requests.extend([coach_studio.time.monotonic()] * 24)
    assert client.post("/api/coach-studio/generate", json=payload()).status_code == 429
