"""Bounded Gemini workbench for coaches packaging wellness services."""

import asyncio
import json
import os
import re
import time
from collections import deque
from typing import Literal

from fastapi import APIRouter, HTTPException
from pydantic import BaseModel, ConfigDict, Field

router = APIRouter(prefix="/api/coach-studio")
_requests: deque[float] = deque()
_slots = asyncio.Semaphore(2)

TIERS = {
    "plus": {
        "name": "Solo Coach",
        "price": 999,
        "tools": ["offer_architect", "checkin_composer", "session_builder"],
        "focus": "package repeatable one-to-one wellness support",
    },
    "pro": {
        "name": "Growth Coach",
        "price": 3999,
        "tools": ["cohort_blueprint", "retention_writer", "referral_designer"],
        "focus": "serve a small group with a clear recurring program",
    },
    "max": {
        "name": "Wellness Studio",
        "price": 9999,
        "tools": ["service_ladder", "capacity_playbook", "corporate_pitch"],
        "focus": "build a repeatable multi-offer coaching studio",
    },
}

PRACTICES = {
    "fitness": "fitness and everyday movement",
    "nutrition": "everyday nutrition habits",
    "sleep": "sleep routines and wind-down habits",
    "stress": "stress-management habits and meditation",
    "holistic": "whole-person lifestyle habits",
}

TOOLS = {
    "offer_architect": ("Offer Architect", "Turn your coaching specialty into a clear, repeatable one-to-one package."),
    "checkin_composer": ("Check-in Composer", "Create a short weekly client check-in that improves accountability without extra admin."),
    "session_builder": ("Session Builder", "Draft a reusable, adaptable session outline in your coaching specialty."),
    "cohort_blueprint": ("Cohort Blueprint", "Structure a small-group program with a weekly rhythm and shared milestones."),
    "retention_writer": ("Retention Writer", "Write a warm re-engagement sequence that invites a client back without pressure."),
    "referral_designer": ("Referral Designer", "Create an ethical referral moment and simple campaign for satisfied clients."),
    "service_ladder": ("Service Ladder", "Differentiate entry, group, and high-support coaching offers with clear boundaries."),
    "capacity_playbook": ("Capacity Playbook", "Design an onboarding and weekly delivery rhythm around a coach's stated capacity."),
    "corporate_pitch": ("Workplace Wellness Pitch", "Draft a concise, non-clinical workplace wellness program proposal."),
}


class StudioInput(BaseModel):
    model_config = ConfigDict(extra="forbid")
    tier: Literal["plus", "pro", "max"]
    tool_id: Literal[
        "offer_architect", "checkin_composer", "session_builder",
        "cohort_blueprint", "retention_writer", "referral_designer",
        "service_ladder", "capacity_playbook", "corporate_pitch",
    ]
    practice: Literal["fitness", "nutrition", "sleep", "stress", "holistic"]
    consent: Literal[True]


class StudioReply(BaseModel):
    model_config = ConfigDict(extra="forbid")
    title: str = Field(min_length=1, max_length=100)
    positioning: str = Field(min_length=1, max_length=300)
    deliverables: list[str] = Field(min_length=2, max_length=5)
    workflow: list[str] = Field(min_length=2, max_length=5)
    next_offer: str = Field(min_length=1, max_length=180)
    guardrail: str = Field(min_length=1, max_length=300)


def _validate_reply(reply: StudioReply):
    content = " ".join([
        reply.title, reply.positioning, *reply.deliverables,
        *reply.workflow, reply.next_offer, reply.guardrail,
    ]).lower()
    claims = re.finditer(r"\b(guarantee(?:d)?|cure|diagnos(?:e|is)|treat(?:ment)?|prescribe)\b", content)
    for claim in claims:
        prefix = content[max(0, claim.start() - 48):claim.start()]
        if not re.search(r"\b(no|not|never|without|cannot|can't|don't|doesn't)\b", prefix):
            raise ValueError("Unsupported outcome or clinical claim")
    if re.search(r"(?:₹|\brs\.?\s*)\s?\d|\b\d+\s?%", content):
        raise ValueError("Revenue promises and generated pricing are not allowed")


@router.get("/catalog")
def catalog():
    return {
        "tiers": [
            {"id": tier_id, **tier, "tools": [
                {"id": tool_id, "title": TOOLS[tool_id][0], "description": TOOLS[tool_id][1]}
                for tool_id in tier["tools"]
            ]}
            for tier_id, tier in TIERS.items()
        ],
        "practices": [{"id": key, "label": label} for key, label in PRACTICES.items()],
        "mode": "live_gemini_demo",
    }


@router.post("/generate")
async def generate(payload: StudioInput):
    if payload.tool_id not in TIERS[payload.tier]["tools"]:
        raise HTTPException(403, "Choose a tool included in this coach layer.")
    if not os.getenv("GEMINI_MODEL") or not os.getenv("GEMINI_API_KEY"):
        raise HTTPException(503, "The Gemini coach studio is not connected.")

    now = time.monotonic()
    while _requests and _requests[0] < now - 3600:
        _requests.popleft()
    if len(_requests) >= 24:
        raise HTTPException(429, "The coach studio demo is busy. Please try later.")
    _requests.append(now)

    tier = TIERS[payload.tier]
    tool_title, tool_description = TOOLS[payload.tool_id]
    practice = PRACTICES[payload.practice]
    instruction = (
        "Create a practical business-workflow draft for an independent wellness coach. "
        "Return only the requested JSON. Do not promise income, client results, retention, "
        "or health outcomes. Do not invent prices, revenue figures, testimonials, credentials, "
        "clinical evidence, or staff capacity. Never diagnose, treat, or prescribe. "
        "Use accessible language, respectful non-coercive marketing, and clear human review. "
        "No names, personal data, or client health records are supplied. This is a business "
        "template, not financial advice."
    )
    task = {
        "tier": tier["name"], "tier_focus": tier["focus"],
        "tool": tool_title, "tool_purpose": tool_description,
        "coach_specialty": practice,
        "request": "Create a useful first draft this coach can edit and deliver.",
    }
    try:
        async with _slots:
            from main import get_client
            result = await asyncio.wait_for(get_client().aio.interactions.create(
                api_version="v1", model=os.environ["GEMINI_MODEL"], store=False,
                system_instruction=instruction,
                input=json.dumps(task),
                response_format={"type": "text", "mime_type": "application/json",
                                 "schema": StudioReply.model_json_schema()},
                generation_config={"max_output_tokens": 1200, "thinking_level": "low"},
            ), 35)
        reply = StudioReply.model_validate_json(result.output_text)
        _validate_reply(reply)
    except Exception:
        raise HTTPException(502, "A safe coach-workflow draft was not available. Please retry.") from None

    return {
        **reply.model_dump(), "live": True, "provider": "Gemini",
        "model": os.environ["GEMINI_MODEL"], "tool_id": payload.tool_id,
        "tool_title": tool_title, "input_scope": "practice category only",
        "stored": False,
        "notice": "AI-generated business draft. Review and adapt it before using with clients.",
    }
