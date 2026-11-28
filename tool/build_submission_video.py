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
TMP = OUT / ".video-work"
SCREEN = TMP / "live-checkin.png"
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
        "title": "A little more than tracking.",
        "eyebrow": "HOLISTIC WELLNESS",
        "body": "Turn everyday signals into one small, meaningful next step.",
        "tag": "Aayu · a more considered wellness companion",
        "voice": "Most wellness apps collect numbers. Holistic Wellness helps turn everyday signals into one small next step.",
        "layout": "hero",
    },
    {
        "title": "A check-in with context.",
        "eyebrow": "THE LIVE DEMO · SYNTHETIC PROFILE",
        "body": "Sleep, a walk, stress, and breakfast. Four source logs, together.",
        "tag": "Alex is a synthetic demo profile",
        "voice": "Meet Aayu. In this live submission demo, Alex is synthetic. A short night, a twenty-minute walk, a self-reported stress check, and breakfast form the context.",
        "layout": "screen",
    },
    {
        "title": "A suggestion should earn trust.",
        "eyebrow": "TWO-LAYER AI REVIEW",
        "body": "Gemini 4 Neon proposes optional, source-linked habit ideas. Gemini Decision 1 checks grounding and non-clinical boundaries.",
        "tag": "Consent first · human choice always",
        "voice": "With consent, Gemini 4 Neon turns those four source logs into practical, optional habit ideas. Gemini Decision 1 independently checks whether a suggestion is grounded and stays within non-clinical boundaries. If context is missing, Aayu asks. If a question crosses into medical advice, Aayu steps back.",
        "layout": "flow",
    },
    {
        "title": "Whole-person wellness, one day at a time.",
        "eyebrow": "THE HOLISTIC FOUNDATION",
        "body": "Bring the habits that shape a day into one steady practice.",
        "tag": "Consistency over perfection",
        "voice": "The wider Holistic Wellness vision brings food, movement, sleep, stress, and community into one steady practice. Track what matters to you, and make progress without demanding perfection.",
        "layout": "foundations",
    },
    {
        "title": "Together, we grow stronger.",
        "eyebrow": "A HUMAN-CENTRED ROADMAP",
        "body": "Transparent membership tiers. AI-assisted coach tools. Human coaching for people who want deeper support.",
        "tag": "Roadmap direction · not live in this demo",
        "voice": "Together, we grow stronger. The roadmap explores transparent membership tiers, AI-assisted tools for coaches, and human coaching for people who want deeper support. Those are future capabilities, not live features in this submission demo.",
        "layout": "roadmap",
    },
    {
        "title": "Bounded by design.",
        "eyebrow": "WHAT IS LIVE TODAY",
        "body": "Synthetic profiles. Consent before sharing. Device-local demo choices. No real health records, live payments, or wearable connections.",
        "tag": "Wellness support, not diagnosis or treatment",
        "voice": "Today, the public prototype is deliberately bounded: synthetic profiles, consent before sharing, device-local demo choices, and no real health records, live payments, or wearable connections. It is a considered starting point for wellness that feels personal and keeps small steps in view.",
        "layout": "guardrails",
    },
    {
        "title": "Together, we grow stronger.",
        "eyebrow": "HOLISTIC WELLNESS · AAYU",
        "body": "Explore the live submission demo.",
        "tag": "holistic-wellness-310932231256.us-central1.run.app",
        "voice": "Holistic Wellness. Together, we grow stronger. Explore the live demo at holistic-wellness-310932231256.us-central1.run.app.",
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
        if layout == "screen":
            im = Image.open(SCREEN).convert("RGB").resize((W, H), Image.Resampling.LANCZOS)
            d = ImageDraw.Draw(im)
            d.rounded_rectangle((720, 30, 1115, 94), radius=24, fill=FOREST)
            d.text((750, 50), "SYNTHETIC DEMO", font=font(21, True), fill=WHITE)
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
    if layout not in ("hero", "closing", "screen"):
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
    if not SCREEN.exists():
        raise SystemExit("Live synthetic demo screenshot is missing; capture the verified public dashboard before building.")

    print("Generating Gemini narration clips...", flush=True)
    audio = [generate_audio(i, item["voice"]) for i, item in enumerate(SCENES)]
    print("Generating a short Gemini Omni opening...", flush=True)
    opener = generate_omni_opening()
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
