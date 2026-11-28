#!/usr/bin/env python3
"""Build a narrated, evidence-faithful Aayu hackathon video."""

import base64
import json
import os
import subprocess
import sys
import urllib.error
import urllib.request
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "artifacts/pitch"
TMP = OUT / ".coach-video-work"
VIDEO = OUT / "Aayu-Submission-Video.mp4"
API = "https://generativelanguage.googleapis.com/v1beta/interactions"
KEY = os.environ.get("GEMINI_API_KEY")
W, H = 1920, 1080

INK = "#12332e"
FOREST = "#123e37"
MINT = "#dff5e8"
PAPER = "#f7f7f0"
WHITE = "#ffffff"
TEAL = "#0a8f78"
LIME = "#b8dc71"
CORAL = "#f17c5b"
MUTED = "#5c726c"

SCENES = [
    {
        "title": "Coach expertise, packaged to grow.",
        "eyebrow": "HOLISTIC WELLNESS · AAYU",
        "body": "Turn a coach's knowledge into clearer offers and more repeatable client care.",
        "tag": "Together, we grow stronger.",
        "voice": "Wellness coaches do not need one more dashboard. They need a better way to turn their expertise into repeatable client experiences, without losing the human relationship at the center.",
        "layout": "hero",
    },
    {
        "title": "One studio. A service ladder.",
        "eyebrow": "COACH GROWTH STUDIO · LIVE GEMINI DEMO",
        "body": "Model a coaching offer mix, then create a coach-ready business draft with Gemini.",
        "tag": "Specialty and tool choice only · no client records",
        "voice": "In the live Coach Growth Studio, a coach can explore three service layers, adjust the example client mix, and see transparent gross monthly revenue arithmetic. The calculation is only an illustration, before costs, taxes, fees, churn, or capacity. It is not a forecast or a promise.",
        "layout": "coach_studio",
    },
    {
        "title": "Three layers. Nine practical workbenches.",
        "eyebrow": "GEMINI 4 NEON · STRUCTURED DRAFTS",
        "body": "Solo: offers, check-ins, sessions. Growth: cohorts, retention, referrals. Studio: service ladder, capacity, workplace pitch.",
        "tag": "The coach edits and owns every draft",
        "voice": "The Solo Coach layer helps package one-to-one services, create simple check-ins, and draft reusable sessions. Growth Coach adds cohort design, thoughtful client re-engagement, and referral ideas. Wellness Studio helps shape a service ladder, plan delivery capacity, and pitch a workplace program. Each workbench makes a live Gemini call and returns a structured first draft for the coach to review.",
        "layout": "coach_tools",
    },
    {
        "title": "Research informs the design. People stay in control.",
        "eyebrow": "GOOGLE RESEARCH · GOOGLE DEEPMIND",
        "body": "Modular tasks. Context before confident advice. Structured output and human review.",
        "tag": "Research is inspiration, not product validation",
        "voice": "Google Research's Anatomy of a Personal Health Agent explores distinct data, domain, and coaching roles. Towards Better Health Conversations studies how useful context-seeking can make conversations more relevant. Aayu borrows these design ideas narrowly: separate generation from review, ask when a wellness demo lacks context, and keep the coach responsible for what gets delivered. Those studies do not validate Aayu or promise better business results.",
        "layout": "research",
    },
    {
        "title": "Grow the practice. Keep the human at the heart.",
        "eyebrow": "AAYU · HOLISTIC WELLNESS",
        "body": "Clearer offers. Repeatable workflows. More room for thoughtful coaching.",
        "tag": "holistic-wellness-310932231256.us-central1.run.app",
        "voice": "Aayu helps coaches spend less time starting from a blank page and more time shaping thoughtful client experiences. Try the live Coach Growth Studio at holistic-wellness-310932231256.us-central1.run.app. Together, we grow stronger.",
        "layout": "closing",
    },
]


def call_api(payload):
    req = urllib.request.Request(
        API,
        data=json.dumps(payload).encode(),
        headers={"Content-Type": "application/json", "x-goog-api-key": KEY},
    )
    try:
        with urllib.request.urlopen(req, timeout=240) as res:
            return json.loads(res.read())
    except urllib.error.HTTPError as exc:
        detail = exc.read().decode(errors="replace")
        raise RuntimeError(f"Gemini API returned HTTP {exc.code}: {detail[:600]}") from None


def font(size, bold=False):
    choices = (
        ["/System/Library/Fonts/Supplemental/Arial Bold.ttf", "/Library/Fonts/Arial Bold.ttf"]
        if bold else
        ["/System/Library/Fonts/Supplemental/Arial.ttf", "/Library/Fonts/Arial.ttf"]
    )
    for name in choices:
        if Path(name).exists():
            return ImageFont.truetype(name, size=size)
    return ImageFont.load_default()


def wrap(draw, text, fnt, width):
    lines, line = [], ""
    for word in text.split():
        candidate = (line + " " + word).strip()
        if draw.textbbox((0, 0), candidate, font=fnt)[2] <= width:
            line = candidate
        else:
            if line:
                lines.append(line)
            line = word
    if line:
        lines.append(line)
    return lines


def text_block(draw, text, xy, fnt, fill, width, gap=16):
    x, y = xy
    for line in wrap(draw, text, fnt, width):
        draw.text((x, y), line, font=fnt, fill=fill)
        y += fnt.size + gap
    return y


def card(draw, box, fill=WHITE, outline=None, radius=28, width=2):
    draw.rounded_rectangle(box, radius=radius, fill=fill, outline=outline, width=width)


def base_scene(index, scene):
    im = Image.new("RGB", (W, H), PAPER)
    d = ImageDraw.Draw(im)
    # Restrained brand ribbon and a small leaf-like mark.
    d.rectangle((0, 0, W, 16), fill=TEAL)
    d.ellipse((124, 82, 174, 132), fill=TEAL)
    d.ellipse((139, 92, 164, 120), fill=LIME)
    d.text((198, 91), "AAYU", font=font(24, True), fill=INK)
    d.text((1680, 95), f"{index + 1:02d} / {len(SCENES):02d}", font=font(21, True), fill=MUTED)
    return im, d


def render_scene(index, scene):
    im, d = base_scene(index, scene)
    layout = scene["layout"]
    if layout == "hero":
        d.rectangle((0, 16, W, H), fill=FOREST)
        d.text((140, 168), scene["eyebrow"], font=font(23, True), fill=LIME)
        text_block(d, scene["title"], (140, 262), font(78, True), WHITE, 1200, 12)
        text_block(d, scene["body"], (146, 493), font(36), "#d7e8e0", 970, 14)
        d.rounded_rectangle((140, 775, 840, 845), radius=32, fill="#21544b")
        d.text((176, 795), scene["tag"], font=font(24, True), fill=WHITE)
        # Decorative low-key habit rhythm: not a clinical graph.
        for j, h in enumerate([105, 162, 128, 206, 184, 254, 220, 292, 266]):
            x = 1230 + j * 62
            d.rounded_rectangle((x, 855 - h, x + 34, 855), radius=16, fill=LIME if j in (2, 6) else "#3b7769")
        d.text((1230, 883), "SMALL STEPS. REAL LIFE.", font=font(20, True), fill="#d7e8e0")
    else:
        d.text((140, 192), scene["eyebrow"], font=font(21, True), fill=TEAL)
        text_block(d, scene["title"], (140, 252), font(54, True), INK, 1640, 10)
        text_block(d, scene["body"], (144, 384), font(28), MUTED, 1500, 10)
        if layout == "coach_studio":
            # Accurate storyboard recreation of the live Flutter studio UI.
            d.rectangle((0, 155, W, H), fill="#eef4f0")
            d.text((120, 188), "Coach Growth Studio", font=font(25, True), fill=INK)
            d.text((120, 250), "Build a coaching business clients can grow with", font=font(33, True), fill=INK)
            d.text((122, 302), "Clear offers  ·  Repeatable delivery  ·  More time for coaching", font=font(21), fill=MUTED)
            card(d, (120, 366, 735, 890), FOREST, radius=20)
            d.text((152, 398), "Illustrative monthly offer mix", font=font(25, True), fill=WHITE)
            d.text((152, 438), "Adjust sample client counts", font=font(18), fill="#d7e8e0")
            mix = [("Solo Coach", "INR 999 / mo", "20 clients", "INR 19,980", TEAL),
                   ("Growth Coach", "INR 3,999 / mo", "8 clients", "INR 31,992", "#287B91"),
                   ("Wellness Studio", "INR 9,999 / mo", "2 clients", "INR 19,998", "#b58a22")]
            for i, (name, price, count, gross, color) in enumerate(mix):
                yy = 505 + i * 94
                d.ellipse((154, yy + 3, 170, yy + 19), fill=color)
                d.text((190, yy - 2), name, font=font(20, True), fill=WHITE)
                d.text((190, yy + 30), f"{price}     {count}", font=font(17), fill="#d7e8e0")
                d.text((535, yy + 7), gross, font=font(17, True), fill=LIME)
            d.line((154, 806, 697, 806), fill="#66867c", width=2)
            d.text((154, 829), "Illustrative gross / month", font=font(17, True), fill=WHITE)
            d.text((510, 821), "INR 71,970", font=font(25, True), fill=LIME)
            d.text((152, 864), "Before costs, taxes, fees, refunds, churn, and capacity.", font=font(13), fill="#d7e8e0")
            card(d, (770, 366, 1800, 890), WHITE, outline="#d8e5dc", radius=20)
            d.text((810, 398), "Gemini business workbench", font=font(25, True), fill=INK)
            d.rounded_rectangle((1515, 390, 1748, 436), radius=20, fill=MINT)
            d.text((1544, 402), "LIVE AI DEMO", font=font(16, True), fill=TEAL)
            d.text((810, 468), "Choose your growth layer", font=font(21, True), fill=INK)
            for i, (label, price, color) in enumerate([
                ("Solo Coach", "INR 999", TEAL),
                ("Growth Coach", "INR 3,999", "#287B91"),
                ("Wellness Studio", "INR 9,999", "#b58a22"),
            ]):
                x = 810 + i * 310
                card(d, (x, 510, x + 280, 580), "#f7faf8", outline="#d8e5dc", radius=12)
                d.ellipse((x + 18, 533, x + 34, 549), fill=color)
                d.text((x + 46, 519), label, font=font(17, True), fill=INK)
                d.text((x + 46, 545), price, font=font(15), fill=MUTED)
            d.text((810, 625), "Coach workflow", font=font(17, True), fill=MUTED)
            card(d, (810, 656, 1748, 716), "#fbfcfb", outline="#cad8d0", radius=10)
            d.text((838, 673), "Offer Architect  ·  Check-in Composer  ·  Session Builder", font=font(17), fill=INK)
            d.text((810, 750), "Your specialty", font=font(17, True), fill=MUTED)
            card(d, (810, 780, 1748, 838), "#fbfcfb", outline="#cad8d0", radius=10)
            d.text((838, 796), "Fitness and everyday movement", font=font(18), fill=INK)
            d.text((810, 856), "Only specialty + tool choice go to Gemini. Coach reviews every draft.", font=font(15), fill=TEAL)
        elif layout == "flow":
            labels = [("01", "YOUR LOGS", "Sleep · movement · stress · meal"), ("02", "GEMINI 4 NEON", "Optional next-step ideas"), ("03", "DECISION 1", "Grounding + safety check")]
            xs = [155, 730, 1305]
            for i, (num, head, detail) in enumerate(labels):
                card(d, (xs[i], 570, xs[i] + 440, 795), MINT if i != 1 else "#e7f1ce", outline="#c2d7ca", radius=24)
                d.text((xs[i] + 28, 600), num, font=font(21, True), fill=TEAL)
                d.text((xs[i] + 28, 646), head, font=font(26, True), fill=INK)
                text_block(d, detail, (xs[i] + 28, 701), font(21), MUTED, 375, 7)
                if i < 2:
                    d.line((xs[i] + 456, 682, xs[i] + 548, 682), fill=CORAL, width=6)
                    d.polygon([(xs[i] + 548, 682), (xs[i] + 527, 668), (xs[i] + 527, 696)], fill=CORAL)
            d.text((155, 866), scene["tag"], font=font(22, True), fill=TEAL)
        elif layout == "coach_tools":
            layers = [
                ("INR 999", "SOLO COACH", ["Offer Architect", "Check-in Composer", "Session Builder"], GREEN),
                ("INR 3,999", "GROWTH COACH", ["Cohort Blueprint", "Retention Writer", "Referral Designer"], "#287B91"),
                ("INR 9,999", "WELLNESS STUDIO", ["Service Ladder", "Capacity Playbook", "Workplace Pitch"], "#b58a22"),
            ]
            for i, (price, name, tools, color) in enumerate(layers):
                x = 135 + i * 570
                card(d, (x, 535, x + 500, 850), WHITE, outline="#d8e5dc", radius=22)
                d.rounded_rectangle((x, 770, x + 500, 850), radius=22, fill=color)
                d.rectangle((x, 770, x + 500, 794), fill=color)
                d.text((x + 28, 794), price, font=font(27, True), fill=WHITE)
                d.text((x + 28, 750), name, font=font(18, True), fill=TEAL)
                for j, tool in enumerate(tools):
                    yy = 700 - j * 52
                    d.ellipse((x + 30, yy, x + 46, yy + 16), fill=[TEAL, CORAL, "#b58a22"][i])
                    d.text((x + 62, yy - 5), tool, font=font(22, True), fill=INK)
            d.text((135, 905), scene["tag"], font=font(20, True), fill=TEAL)
        elif layout == "research":
            cards = [
                (155, "PERSONAL HEALTH AGENT", "Modular roles", "Separate the jobs: interpret, check, coach.", TEAL),
                (1005, "BETTER HEALTH CONVERSATIONS", "Context-seeking", "Ask a useful question before guessing.", CORAL),
            ]
            for x, eyebrow, title, detail, color in cards:
                card(d, (x, 570, x + 690, 815), WHITE, outline="#d8e5dc", radius=24)
                d.text((x + 30, 610), eyebrow, font=font(18, True), fill=color)
                d.text((x + 30, 670), title, font=font(32, True), fill=INK)
                text_block(d, detail, (x + 30, 730), font(22), MUTED, 590, 8)
            d.text((155, 880), scene["tag"], font=font(21, True), fill=CORAL)
            d.text((155, 925), "Research inspires design; it does not validate Aayu.", font=font(18, True), fill=MUTED)
        elif layout == "foundations":
            labels = [("FOOD", "Build a plate that fits your day"), ("MOVEMENT", "Steps, strength, and sport"), ("SLEEP", "Notice routines and recovery"), ("STRESS", "Make room for a pause"), ("COMMUNITY", "Progress is stronger together")]
            x0, y = 145, 575
            for i, (head, detail) in enumerate(labels):
                x = x0 + i * 335
                card(d, (x, y, x + 305, 780), WHITE, outline="#d8e5dc", radius=22)
                d.ellipse((x + 24, y + 25, x + 78, y + 79), fill=["#dcefcf", "#d7eee9", "#e4e9f7", "#f9e2d6", "#efe2f2"][i])
                d.text((x + 30, y + 30), str(i + 1), font=font(24, True), fill=INK)
                d.text((x + 24, y + 100), head, font=font(20, True), fill=TEAL)
                text_block(d, detail, (x + 24, y + 142), font(20), MUTED, 250, 8)
            d.text((145, 850), scene["tag"], font=font(22, True), fill=TEAL)
        elif layout == "roadmap":
            features = [("₹999", "AI habit companion", "Roadmap"), ("₹3,999", "Coach-assisted plan", "Roadmap"), ("₹9,999", "Human-led support", "Roadmap")]
            for i, (price, name, state) in enumerate(features):
                x = 160 + i * 550
                card(d, (x, 565, x + 475, 815), WHITE, outline="#d8e5dc", radius=22)
                d.text((x + 30, 594), price, font=font(44, True), fill=INK)
                text_block(d, name, (x + 31, 663), font(23, True), TEAL, 400, 6)
                d.rounded_rectangle((x + 30, 745, x + 174, 790), radius=20, fill="#f8e7de")
                d.text((x + 51, 753), state, font=font(17, True), fill="#9b4e37")
            d.text((160, 865), scene["tag"], font=font(22, True), fill=CORAL)
        elif layout == "guardrails":
            points = ["Synthetic profiles only", "Consent before sharing", "No diagnosis or treatment", "No live billing or wearable links"]
            for i, label in enumerate(points):
                x = 160 + (i % 2) * 810
                y = 570 + (i // 2) * 145
                card(d, (x, y, x + 725, y + 106), WHITE, outline="#d8e5dc", radius=22)
                d.ellipse((x + 28, y + 26, x + 82, y + 80), fill=MINT)
                d.text((x + 42, y + 35), "✓", font=font(29, True), fill=TEAL)
                d.text((x + 108, y + 34), label, font=font(25, True), fill=INK)
            d.text((160, 890), scene["tag"], font=font(22, True), fill=TEAL)
        elif layout == "closing":
            d.rectangle((0, 16, W, H), fill=FOREST)
            d.text((140, 200), scene["eyebrow"], font=font(23, True), fill=LIME)
            text_block(d, scene["title"], (140, 300), font(71, True), WHITE, 1470, 10)
            text_block(d, scene["body"], (145, 475), font(34), "#d7e8e0", 1050, 8)
            card(d, (140, 650, 1390, 750), "#21544b", radius=24)
            d.text((180, 681), scene["tag"], font=font(26, True), fill=WHITE)
            d.text((142, 834), "Together, we grow stronger.", font=font(27, True), fill=LIME)
    # Repeat the brand footer on pale scenes.
    if layout not in ("hero", "closing"):
        d.line((140, 1000, 1780, 1000), fill="#d7e3dc", width=2)
        d.text((140, 1013), "HOLISTIC WELLNESS  ·  SYNTHETIC DEMO", font=font(16, True), fill=MUTED)
    path = TMP / f"scene-{index:02d}.png"
    im.save(path, quality=96)
    return path


def generate_audio(index, text):
    path = TMP / f"voice-{index:02d}.wav"
    if path.exists() and path.stat().st_size > 1024:
        return path
    interaction = call_api({
        "model": "gemini-3.8-flash-tts",
        "input": [{"type": "user_input", "content": [{
            "type": "text", "text": text,
            "annotations": [{"type": "speech_metadata", "style": "warm, confident, clear, measured, natural Indian English; premium documentary narration"}],
        }]}],
        "response_format": {"type": "audio"},
        "generation_config": {"speech_config": [{"voice": "Kore"}]},
        "store": False,
    })
    audio = interaction.get("output_audio", {}).get("data")
    if not audio:
        audio = next((part.get("data") for step in interaction.get("steps", []) if step.get("type") == "model_output" for part in step.get("content", []) if part.get("type") == "audio"), None)
    if not audio:
        raise RuntimeError(f"Gemini TTS returned no audio for scene {index + 1}")
    path.write_bytes(base64.b64decode(audio))
    return path


def generate_omni_opening():
    path = TMP / "omni-opening.mp4"
    if path.exists() and path.stat().st_size > 1024:
        return path
    interaction = call_api({
        "model": "gemini-omni-1.2-flash",
        "input": "Premium, naturalistic 5-second 16:9 cinematic establishing shot for an Indian holistic wellness brand: an Indian professional in their 30s takes a calm morning walk in a green Bengaluru park at first light, candid profile, unhurried pace, authentic everyday clothing, sunlight through leaves, gentle camera drift, refined documentary cinematography, rich forest-green and warm sunrise tones, subtle film grain. No phone screen, no medical equipment, no logos, no text, no claims, no dramatic body transformation. Ambient birds only.",
        "response_format": {"type": "video", "aspect_ratio": "16:9", "resolution": "720p", "duration": "5s"},
        "store": False,
    })
    video = interaction.get("output_video", {}).get("data")
    if not video:
        video = next((part.get("data") for step in interaction.get("steps", []) if step.get("type") == "model_output" for part in step.get("content", []) if part.get("type") == "video"), None)
    if not video:
        raise RuntimeError("Gemini Omni returned no opening video")
    path.write_bytes(base64.b64decode(video))
    return path


def duration(path):
    raw = subprocess.check_output(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "default=nw=1:nk=1", str(path)])
    return float(raw.strip())


def run(cmd):
    subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def main():
    if not KEY:
        raise SystemExit("GEMINI_API_KEY is not configured. Retrieve it from the authorized Secret Manager account and retry.")
    TMP.mkdir(parents=True, exist_ok=True)
    print("Generating Gemini narration clips...", flush=True)
    audio = [generate_audio(i, item["voice"]) for i, item in enumerate(SCENES)]
    print("Reusing the existing Gemini Omni opening...", flush=True)
    existing_opener = OUT / ".video-work" / "omni-opening.mp4"
    opener = existing_opener if existing_opener.exists() else generate_omni_opening()
    print("Rendering designed storyboard frames...", flush=True)
    images = [render_scene(i, item) for i, item in enumerate(SCENES)]

    clips = []
    for i, (img, wav) in enumerate(zip(images, audio)):
        aud_dur = duration(wav)
        total = aud_dur + 0.5
        clip = TMP / f"slide-{i:02d}.mp4"
        # Gentle image movement plus short fades gives still product moments life.
        frames = max(1, round(total * 30))
        vf = (f"zoompan=z='min(zoom+0.00008,1.018)':d=1:s={W}x{H}:fps=30,"
              f"fade=t=in:st=0:d=0.32,fade=t=out:st={max(0, total - 0.32):.3f}:d=0.32,format=yuv420p")
        run(["ffmpeg", "-y", "-loop", "1", "-i", str(img), "-i", str(wav), "-t", f"{total:.3f}",
             "-vf", vf, "-af", "afade=t=in:st=0:d=0.18,afade=t=out:st=" + f"{max(0, aud_dur - 0.2):.3f}:d=0.18", "-r", "30", "-c:v", "libx264", "-preset", "veryfast", "-crf", "19", "-c:a", "aac", "-b:a", "160k", "-ar", "48000", "-ac", "2", "-shortest", str(clip)])
        clips.append(clip)

    # The generated cinematic opener is placed before the narrated first slide.
    opening = TMP / "opening.mp4"
    run(["ffmpeg", "-y", "-i", str(opener), "-t", "5", "-vf", f"scale={W}:{H}:force_original_aspect_ratio=increase,crop={W}:{H},fps=30,format=yuv420p", "-c:v", "libx264", "-preset", "veryfast", "-crf", "19", "-c:a", "aac", "-b:a", "160k", "-ar", "48000", "-ac", "2", "-shortest", str(opening)])
    # Add the short generated visual lead-in, then product scenes with narration.
    ordered_clips = [opening, *clips]
    listing = TMP / "clips.txt"
    listing.write_text("".join(f"file '{clip.as_posix()}'\n" for clip in ordered_clips))
    run(["ffmpeg", "-y", "-f", "concat", "-safe", "0", "-i", str(listing), "-c", "copy", "-movflags", "+faststart", str(VIDEO)])
    print(json.dumps({"video": str(VIDEO), "duration_seconds": round(duration(VIDEO), 1), "size_mb": round(VIDEO.stat().st_size / 1_000_000, 1), "voice_model": "gemini-3.8-flash-tts", "video_model": "gemini-omni-1.2-flash"}))


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"Video build failed: {exc}", file=sys.stderr)
        raise
