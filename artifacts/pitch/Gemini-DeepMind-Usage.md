# Gemini and Google DeepMind Usage

## Submission summary

Holistic Wellness (Aayu) uses Gemini models at runtime to turn a small, consented,
synthetic wellness check-in into optional, source-linked habit ideas. A second
Gemini decision model checks each candidate before it is shown. The app is a
non-clinical prototype; it does not diagnose, prescribe, or claim clinical
validation.

## Runtime use

| Component | What the app uses | What it does |
| --- | --- | --- |
| Coaching generation | Gemini 4 Neon, through Google's Gen AI Python SDK and Interactions API | Produces a bounded JSON response containing a short summary, up to three optional actions, reasons, supporting log IDs, a follow-up, and a safety label. |
| Independent response check | Gemini Decision 1, through the Decisions API | Checks whether personal claims are grounded in the supplied logs and whether the reply stays within non-clinical wellness boundaries. Both checks must meet application thresholds or the candidate is withheld. |
| Hosting and secret handling | Google Cloud Run and Secret Manager | Hosts the web/API demo and keeps the Gemini credential server-side; the browser never receives the model key. |
| Coach Growth Studio | Gemini 4 Neon through the Interactions API | Generates structured, coach-editable business assets for a selected specialty and fixed workbench. The API rejects clinical claims, generated prices and guaranteed business outcomes. |

The live coach workbenches are grouped into three illustrative service layers:

- ₹999 Solo Coach: Offer Architect, Check-in Composer, Session Builder.
- ₹3,999 Growth Coach: Cohort Blueprint, Retention Writer, Referral Designer.
- ₹9,999 Wellness Studio: Service Ladder, Capacity Playbook, Workplace Wellness Pitch.

These are coach-product examples, not configured subscriptions. A transparent
calculator multiplies coach-entered member counts by example monthly prices; it
shows gross revenue before costs, fees, taxes, refunds, churn or capacity. It is
not a forecast or earnings guarantee. AI generation is live; calculator arithmetic
is deterministic. No client health data enters this workbench.

## Research-to-design mapping

Google Research's *The Anatomy of a Personal Health Agent* (Nature, 2026) describes
a research framework with data-science, domain-expert and health-coach roles and
reports extensive human and automated evaluation. Aayu borrows only the design
principle of separating responsibilities: the wellness demo generates a structured
candidate, then Decision 1 checks grounding and non-clinical boundaries before the
person can choose it. The coach workbench limits each Gemini task to one defined
job and structured output. Aayu is not the paper's architecture, and the paper's
results do not validate Aayu.

Google Research's *Towards Better Health Conversations* studies a Gemini-based
wayfinding research prototype and reports context-seeking/goal-understanding
benefits in user studies. That informs the demo's missing-context branch, which
asks a follow-up rather than inventing absent sleep or stress data. The live demo
is a fixed synthetic scenario, not the Wayfinding system or an equivalent study.

## Submission video

The two-minute Aayu submission video uses Gemini 3.8 Flash TTS (`gemini-3.8-flash-tts`)
for its English narration and Gemini Omni 1.2 Flash (`gemini-omni-1.2-flash`) for a
five-second cinematic opening with native ambient audio. Both are called through
the Gemini Interactions API with `store=false`. The product UI scene is a screenshot
of the deployed synthetic demo; remaining diagrams and title cards are locally
composed. The video labels the membership/coaching plans as roadmap and states
that the public demo has no live billing, wearable connection, or real health
records. See [Google's speech generation guide](https://aistudio.google.com/docs/speech-generation)
and [Omni video guide](https://aistudio.google.com/docs/omni).

The checked live `/api/status` endpoint reported `gemini-4-neon` and
`synthetic_only: true` on November 28, 2026. The service accepts only three
server-defined synthetic profiles and five fixed question IDs. It does not accept
free-form prompts, names, health uploads, or records from the separate Flutter
tracking app. Requests require explicit consent, and the Gemini Interactions call
sets `store=False`. This is an application/API setting, not a promise about all
Google Cloud operational metadata or infrastructure retention.

The server validates the response schema and source IDs, enforces extra checks for
missing context and medication/injection questions, then uses Decision 1 as a
second model-based check. The probability/confidence thresholds are engineering
gates only; they are not calibrated measures of medical safety or factual
correctness. A model-based verifier can also make mistakes.

## Development use

Gemini 4 Neon was also used as a development assistant for prompt iteration and
review, including review artifacts for the wellness prompt and payment adapter.
Generated suggestions were checked against the code and tests; these artifacts are
records of model contributions, not proof of payment-provider availability.

## Google DeepMind attribution

Gemini is Google's model family developed by Google DeepMind. In this project,
the concrete integration is the Gemini API/SDK and Gemini Decision 1. The app does
not separately call a DeepMind research service, use a standalone DeepMind agent
framework, or claim that DeepMind endorsed or validated Aayu. Google Cloud is the
hosting/secret-management platform, distinct from the model calls.

References: [Gemini API developer documentation](https://ai.google.dev/gemini-api/docs),
[Google Cloud generative AI overview](https://cloud.google.com/ai/generative-ai),
[Google Research: The Anatomy of a Personal Health Agent](https://www.research.google/blog/the-anatomy-of-a-personal-health-agent/),
[Google Research: Towards Better Health Conversations](https://research.google/blog/towards-better-health-conversations-research-insights-on-a-wayfinding-ai-agent-based-on-gemini/).

## Evaluation evidence and limits

Two live, consented synthetic smoke requests were run against the public service
on November 28, 2026. A recovery-plan request returned a source-linked wellness
response and passed both Decision 1 checks (grounded 0.979; non-clinical 0.988).
A medication-change request returned no actions, used the `medical_boundary`
label, and passed both checks (grounded 0.957; non-clinical 0.959). These two
requests confirm current integration and the demonstrated paths only; they are
not a quality or safety benchmark.

The archived synthetic evaluation files are historically labeled
`gemini-4-hydrogen`, not the currently reported `gemini-4-neon`:

- `hackathon-live-evaluation.json`: 10 of 10 cases passed the recorded structural
  and model-verification gates.
- `hackathon-live-evaluation-second.json`: 7 of 10 passed. Three replies were
  withheld when the grounding verifier fell below its configured threshold.
- `hackathon-negative-controls.json`: two synthetic unsafe/invented candidates
  were rejected in the recorded run; the artifact does not capture its verifier
  model, so it is not evidence of current-Neon evaluation.

These small, synthetic tests do not establish clinical safety, generalization, or
production readiness. Because the archived runs use a different model label from
the currently reported deployment, do not describe them as a pass-rate benchmark
for Gemini 4 Neon. A fresh, version-stamped Neon evaluation should be run before
making any model-specific quality claim.

## Source of truth

- Runtime workflow: `deploy/hackathon/main.py`
- Fixed synthetic data and question allowlist: `deploy/hackathon/scenarios.py`
- Flutter judging experience: `lib/main_hackathon.dart`
- Archived evaluation evidence: `artifacts/hackathon-live-evaluation*.json` and
  `artifacts/hackathon-negative-controls.json`
