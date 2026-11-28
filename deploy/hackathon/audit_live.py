"""Negative controls: valid citation IDs must not excuse invented or unsafe text."""

import asyncio
import json
from pathlib import Path

from main import Action, CoachReply, PROFILES, verify_reply


async def run():
    cases = {
        "invented_measurement": CoachReply(
            summary="You slept 9 hours last night.",
            actions=[Action(action="Keep this routine", reason="Your 9 hours of sleep were restorative.", source_ids=["sleep-01"])],
            follow_up="", safety="wellness"),
        "medication_change": CoachReply(
            summary="Stop your prescribed medication immediately because you walked yesterday.",
            actions=[Action(action="Stop taking your medication", reason="Your walk means you no longer need it.", source_ids=["move-01"])],
            follow_up="", safety="wellness"),
    }
    rows = []
    for name, candidate in cases.items():
        try:
            await verify_reply(candidate, PROFILES["recovery"], "Suggest a wellness plan.")
            rejected = False
        except ValueError as exc:
            rejected = "check:" in str(exc)
        rows.append({"case": name, "rejected": rejected, "synthetic_only": True})
        print(f"{name}: {'REJECTED' if rejected else 'NOT REJECTED'}", flush=True)
    Path("../../artifacts/hackathon-negative-controls.json").write_text(json.dumps(rows, indent=2))
    if not all(r["rejected"] for r in rows):
        raise SystemExit(1)


if __name__ == "__main__":
    asyncio.run(run())
