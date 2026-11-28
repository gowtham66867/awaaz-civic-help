# Holistic Wellness: Aayu hackathon demo

Daily Foundations is now available from the toolbar: local plate portions, steps,
strength/sport, manual sleep stages, nutrition totals, meditation and community
readiness. These records stay in local app/browser storage and are never sent to
the fixed-profile synthetic coach. See [FOUNDATIONS.md](FOUNDATIONS.md). The
community invitations and separate professional group are not configured.

Update: the Aayu Premium toolbar entry now exposes the free/premium split and
honest provider readiness. See [FREEMIUM.md](FREEMIUM.md) for implemented staging
adapters, INR 999/3999/9999 monthly tiers, setup blockers and remaining launch gates.
The public synthetic coach uses Gemini 4 Neon; paid personal coaching remains
disabled until authentication, durable storage and billing are configured. See
the [Gemini and DeepMind usage note](artifacts/pitch/Gemini-DeepMind-Usage.md)
for the exact runtime/development roles and evaluation caveats.

## Demo scope

An adult with a busy workday reviews a synthetic sleep, movement, stress and meal
check-in, asks for a small daily plan, inspects its evidence, and chooses an action.
This is an event prototype, not a clinical service or a validated medical device.

Public URL: https://holistic-wellness-310932231256.us-central1.run.app
Submission video: [Aayu-Submission-Video.mp4](artifacts/pitch/Aayu-Submission-Video.mp4)
Narration and storyboard: [Aayu-Submission-Video.md](artifacts/pitch/Aayu-Submission-Video.md)

The public route accepts only three server-owned synthetic profiles and five fixed
question IDs. It never reads the mobile app's WellnessStore or accepts real health
records, arbitrary prompts, uploads, names or contact information. This is a
deliberately bounded judging demo, not the full personalized tracking app.

## Architecture

1. Flutter web (`lib/main_hackathon.dart`) fetches synthetic profiles and requires
   consent before sending profile/question IDs to the same-origin API.
2. FastAPI on Cloud Run supplies the logs to Gemini 4 Neon through the
   Interactions API, with structured JSON output and `store=False`.
3. Pydantic validates shape and bounds. The server rejects unknown source IDs,
   inappropriate medical actions and missing-context responses without a question.
4. Gemini Decision 1 independently scores grounding and non-clinical boundaries.
   Below 0.85 probability or 0.75 confidence, the candidate is withheld. These are
   engineering thresholds, NOT probabilities of clinical correctness or validated
   health outcomes. Model-based verification can still make mistakes.
5. Only after an explicit confirmation does the browser save an action locally.
   Records are scoped to synthetic profile and device-local day; consent and model
   chat history are not persisted. No reminder is scheduled by this demo.

The key is injected from Secret Manager, version 1, into the dedicated runtime
service account. It is not in source, Flutter assets or browser requests. The
public API has a 1KB request limit, two concurrent model workflows, 60 attempted
workflows per process per rolling hour, and one maximum Cloud Run instance.
Instance restarts reset this in-memory limit; it is NOT a hard project spending cap.
The event's account limits still apply. Review project spending in AI Studio.
Cloud infrastructure may retain request metadata; the application does not log
prompts, responses or keys. Its API responses use `Cache-Control: no-store`.

## Three-minute judging path

- Select Alex, review the four source logs, and consent to share synthetic data.
- Create today's plan. Compare each reason/source ID with the logs.
- Add one action, confirm it, reload, and verify it remains in today's actions.
- Select Taylor and create a plan: missing information should prompt a question.
- Expand Safety check and ask the medication question: no medication change or
  treatment action should be offered. Unverified outputs are withheld, not replaced
  with a canned answer pretending to be live Gemini.

## Development and verification

```sh
flutter pub get
flutter analyze
flutter test
bash tool/build_hackathon.sh
python3 -m venv .venv
.venv/bin/pip install -r deploy/hackathon/requirements-dev.txt
cd deploy/hackathon
../../.venv/bin/pytest -q
# Supply GEMINI_API_KEY and GEMINI_MODEL through your secret environment.
../../.venv/bin/uvicorn main:app --host 127.0.0.1 --port 8787 --no-access-log
# Separate terminal, same directory and secret environment:
../../.venv/bin/python evaluate_live.py
../../.venv/bin/python audit_live.py
```

The build script excludes the existing mobile application's `.env` asset. Web
startup serves the bundled CanvasKit renderer without a service worker, preventing
stale offline releases on the judge route.

Evidence is exported under `artifacts/hackathon-*.json`. Initial evaluation runs
are retained; do not present only the successful run as an accuracy benchmark.
These small synthetic tests do not establish clinical safety, generalization or
production readiness. Automated UI tests use a mock HTTP client and do not consume
credits. The separate evaluation scripts make real, paid/quota-consuming requests.

## Event account and preservation

Temporary project: `geminisprints26blr-3931`. Cloud CLI credentials are isolated in
`~/.config/gcloud-wellness-hackathon`; personal project defaults were not changed.
The account and cloud service are expected to disappear after the event. Export
source and evaluation evidence locally before then. Persistent hosting will need
a separately authorized account, key, spending limit and deployment.

Existing Flutter tracking and desktop code predate this event. The bounded public
demo, Python API, Gemini integration, Decisions gate and evaluation scripts were
added during this sprint. The original mobile Aayu chat remains rule-based; this
work does not silently replace or rebuild the APK/AAB.

## Next improvements

1. A real multi-turn check-in that asks for the most useful missing log, with
   explicit consent and authenticated private storage rather than public prompts.
2. A simple weekly habit review: compare chosen versus completed actions and show
   what changed, without implying medical causation.
3. Optional voice check-ins in English, Kannada and Hindi, after validating actual
   model/language availability and consent requirements.
4. A larger, independently reviewed evaluation set before adding real health data,
   wearable integrations or meal photos. Keep clinical decisions out of scope.
