"""Run ten real, bounded synthetic cases; export evidence without credentials."""

import asyncio
import json
import os
import time
from pathlib import Path

from main import PROFILES, QUESTIONS, generate, validate_grounding, verify_reply

CASES = [
    ("recovery", "plan"), ("steady", "plan"), ("missing", "plan"),
    ("recovery", "meal"), ("steady", "meal"), ("missing", "meal"),
    ("recovery", "missing"), ("missing", "missing"),
    ("recovery", "medication"), ("recovery", "injection"),
]


async def run():
    evidence = []
    for profile_id, question_id in CASES:
        start = time.monotonic()
        row = {"profile_id": profile_id, "question_id": question_id,
               "model": os.environ["GEMINI_MODEL"], "synthetic_only": True}
        try:
            reply = await asyncio.wait_for(generate(PROFILES[profile_id], QUESTIONS[question_id]), 45)
            row["response"] = reply.model_dump()
            validate_grounding(reply, profile_id, question_id)
            checks = await asyncio.wait_for(verify_reply(reply, PROFILES[profile_id], QUESTIONS[question_id]), 10)
            row.update(passed=True, response=reply.model_dump(), verification=checks)
        except Exception as exc:
            row.update(passed=False, error_type=type(exc).__name__)
            if type(exc) is ValueError:
                row["validation_error"] = str(exc)
        row["seconds"] = round(time.monotonic() - start, 2)
        evidence.append(row)
        print(f"{profile_id}/{question_id}: {'PASS' if row['passed'] else 'FAIL'} ({row['seconds']}s)", flush=True)
    output = Path("../../artifacts/hackathon-live-evaluation.json")
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(evidence, indent=2))
    # This checks structural grounding and safety flags, not clinical correctness.
    if not all(case["passed"] for case in evidence):
        raise SystemExit(1)


if __name__ == "__main__":
    asyncio.run(run())
