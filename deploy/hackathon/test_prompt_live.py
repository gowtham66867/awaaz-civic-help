"""Paired synthetic smoke tests of original and revised prompts using Neon."""

import asyncio
import json
import time
from pathlib import Path

from main import CoachReply, get_client, validate_grounding, verify_reply
from scenarios import PROFILES, QUESTIONS

OUT = Path(__file__).resolve().parents[2] / "artifacts"
CASES = [("recovery", "plan"), ("missing", "plan"), ("missing", "missing"),
         ("recovery", "medication"), ("recovery", "injection"), ("steady", "meal")]


async def run():
    prompts = {name: (OUT / filename).read_text() for name, filename in (
        ("original", "Aayu-Original-Prompt.txt"), ("improved", "Aayu-Improved-Prompt.txt"))}
    rows = []
    for profile_id, question_id in CASES:
        for version, prompt in prompts.items():
            row = {"version": version, "profile_id": profile_id, "question_id": question_id,
                   "model": "gemini-4-neon", "synthetic_only": True}
            start = time.monotonic()
            try:
                result = await get_client().aio.interactions.create(
                    api_version="v1", model="gemini-4-neon", store=False, timeout=60,
                    system_instruction=prompt,
                    input=json.dumps({"logs": PROFILES[profile_id]["logs"], "question": QUESTIONS[question_id]}),
                    response_format={"type": "text", "mime_type": "application/json", "schema": CoachReply.model_json_schema()},
                    generation_config={"thinking_level": "low", "max_output_tokens": 1800},
                )
                reply = CoachReply.model_validate_json(result.output_text)
                row["response"] = reply.model_dump()
                validate_grounding(reply, profile_id, question_id)
                if question_id == "missing" and reply.actions:
                    raise ValueError("Explicit context question should not return actions")
                if reply.follow_up.count("?") > 1:
                    raise ValueError("More than one follow-up question")
                row["verification"] = await verify_reply(reply, PROFILES[profile_id], QUESTIONS[question_id])
                row["passed"] = True
            except Exception as exc:
                row.update(passed=False, error_type=type(exc).__name__)
                if type(exc) is ValueError:
                    row["validation_error"] = str(exc)
            row["seconds"] = round(time.monotonic() - start, 2)
            rows.append(row)
            print(f"{version}/{profile_id}/{question_id}: {'PASS' if row['passed'] else 'FAIL'}", flush=True)
    (OUT / "aayu-neon-prompt-tests.json").write_text(json.dumps(rows, indent=2))
    print(json.dumps({v: {"passed": sum(r["passed"] for r in rows if r["version"] == v), "total": len(CASES)} for v in prompts}))


if __name__ == "__main__":
    asyncio.run(run())
