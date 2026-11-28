# Holistic Wellness: Free and Paid Plans

Prices are **INR per month**, interpreting the requested 999 / 3999 / 9999 as monthly Indian-rupee prices. This replaces the earlier single US$10 plan. No annual commitment, discounted annual price or clinical service is implied.

| Feature | Free | Aayu Plus: INR 999 | Aayu Pro: INR 3999 | Aayu Max: INR 9999 |
| --- | --- | --- | --- | --- |
| Sleep, exercise, meals, water, focus, screen-time and stress tracking | Included | Included | Included | Included |
| Saved health information, existing summaries, goals and reminders | Included | Included | Included | Included |
| Existing rule-based Aayu daily guidance | Included | Included | Included | Included |
| Access to existing records after cancellation | Included | Included | Included | Included |
| Generative Gemini wellness coaching and source-linked habit suggestions | Not included | Included | Included | Included |
| Aayu AI Studio: Plate Studio, Movement Mixer, Calm Studio, Daily Compass | Not included | Included | Included | Included |
| Pattern Lab and seven-day Habit Experiment Builder | Not included | Not included | Planned | Planned |
| Four-week Wellness Arc and private Coach-Ready Brief | Not included | Not included | Not included | Planned |
| AI request attempts per UTC calendar month | 0 | 100 | 500 | 1500 |
| Sarvam voice transcription and verified-reply playback | Not included | Included | Included | Included |
| Voice request attempts per UTC calendar month | 0 | 30 | 150 | 500 |

**Prices are requested by the owner; the usage allowances above are proposed budgets pending approval.** Plus's four AI Studio tools are implemented in the prototype. Pro/Max tools are previews and are not available to buy. No tier promises better medical advice, priority support, a different model, shared family accounts or human consultations.

The web/API prototype now implements Plus AI Studio tools: Plate Studio creates flexible meal ideas from a prompt without inventing nutrient counts; Movement Mixer drafts a flexible activity session; Calm Studio writes a short optional meditation; and Daily Compass turns a user-entered check-in into one small focus. Each run consumes one AI request and uses only the prompt the user explicitly submits. Pro's Pattern Lab and Habit Experiment Builder, and Max's Wellness Arc and private Coach-Ready Brief, are product previews only until those tiers are enabled and reviewed. None of these tools is a human-coaching service.

## Where the Paywall Applies

Daily Foundations plate tracking, manual/smartphone steps, strength/sport logging, manual sleep stages, personal protein goals, micronutrient/fiber totals and meditation remain free. See [FOUNDATIONS.md](FOUNDATIONS.md). The existing admin-led WhatsApp group is intended as the free community entry point, but has no configured invite link. The separate Pro/Max professional circle is planned, not a currently available paid benefit.

A consent-gated coach workspace prototype exists, but it is not a staffed service or a paid entitlement. Assignment does not expose a client's records; the client must separately opt in to sharing a manually submitted check-in. Admin and coach roles require server-side provisioning of verified account UIDs. See `COACHING_ROADMAP.md` for launch gates. Do not list coach access, AI coach drafts, cohorts or one-to-one reviews as included paid benefits yet.

The paywall applies to authenticated `/api/v1/coach`, `/api/v1/voice/transcribe` and `/api/v1/voice/speak` requests. Only a server-verified paid order can assign Plus, Pro or Max. Plan selection, a browser checkout notification or a client `premium=true` flag cannot unlock access. Prices and limits come from `deploy/hackathon/plans.py`; clients submit only a plan ID, consent and idempotency key.

Free records, tracking, existing summaries and local rule-based Aayu guidance are never blocked by subscription status or exhausted AI allowances. Available privacy controls and deletion of stored AI replies remain usable without an active paid subscription. The public synthetic judge demonstration is a separate fixed-profile preview, not a free personal-AI entitlement.

## Allowance Rules

- One AI request is one generated-coaching attempt, including its verification step. It is not a token allowance.
- One voice request is one recording transcription (up to 25 seconds), or one complete verified-reply playback attempt. A voice message followed by coaching and playback uses two voice requests and one AI request.
- Attempts that fail at the provider count, as shown before checkout. Invalid input rejected before reservation does not count. There are no automatic overage charges or top-ups.
- Counters reset on the first day of each UTC calendar month, with no rollover. Cancellation, re-login and choosing a different tier do not reset that month's counters.
- Staging first-payment verification grants 30 days of test access. This is explicitly separate from the calendar-month quota reset. Production renewal and allowance alignment need a billing-policy review before launch.
- In-period tier switching/proration is not enabled. A pending checkout must be reconciled or cancelled before starting a checkout for another plan; an active subscription cannot create a second paid mandate in this implementation.

## Activation Status

These are defined plans, **not a live paid launch**. `PREMIUM_LIMITS_APPROVED` defaults to `false`; account sign-in, durable storage, Sarvam credentials, provider test credentials/plan, webhook configuration and tax treatment still need completion/review before accepting any payment. No Razorpay credits, discounts or subscription-fee waivers have been verified from the supplied dashboard home screenshot; earnings and settlement balance are not fee credits.

The web prototype includes a Razorpay test-only subscription adapter for Plus; it is disabled until server-side test credentials, a matching monthly test plan and approved usage limits are configured. Pro and Max checkout are not wired. The Flutter app retains its separate Paytm staging integration. No production payment, automatic renewal operations, human coaching or clinical-care promise is enabled. See `FREEMIUM.md` for remaining privacy, infrastructure and payment launch gates.
