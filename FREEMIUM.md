# Holistic Wellness: Free Core and Premium Staging

## What Is Implemented

- Existing local tracking, saved health information, reminders and rule-based Aayu guidance remain free. No data migration or automatic health upload was introduced.
- Aayu Premium opens from Aayu, Settings and the judge demo toolbar. It shows actual provider/configuration readiness rather than pretending checkout or speech succeeded.
- Premium Gemini requests require a verified Firebase email token, active server-side entitlement, explicit sharing consent and an atomic monthly allowance reservation. Only three optional numeric observations are sent alongside the message. Missing data remains unknown, distinct from a logged zero. Suggestions cite observation IDs; structured output and an independent non-clinical/grounding check must pass before display or speech.
- Sarvam REST adapters support bounded mono 16kHz PCM WAV input (25 seconds), editable transcripts, English/Hindi/Kannada selections and ordered WAV playback. Speech accepts an owned, verified response ID, not client-provided text. Microphone permission is requested on use, not on app startup. Recordings remain in memory and are not saved by this service.
- Paytm adapter is hardcoded to staging, uses official checksums, creates monthly UPI test mandates and verifies mandate plus first payment server-to-server before granting 30-day test access. Amount, merchant, order and mandate must match. An active mandate alone never grants access. Duplicate checkout/verification and quota requests are transactionally guarded.
- The web workspace now has a separate Razorpay **test-key-only** subscription adapter for Aayu Plus. It checks the provider's pre-created monthly INR test plan against the server price, validates checkout and raw-body webhook HMAC signatures, deduplicates event/payment IDs, and grants access only on a captured INR charge with the exact amount. Browser checkout verification alone never grants access. Period-end cancellation does not revoke paid time early. Pro and Max are not purchasable through this adapter.
- Client wellness preferences are stored separately from coach-visible records. Coaches and admins cannot read them. Local starter suggestions are deterministic rules, labelled as such, with source fields and a non-medical disclaimer. Optional Gemini personalization sends only bounded preference fields after a separate opt-in; it is not stored and requires a paid AI allowance. Tracking and the local starter plan remain free.
- Cancellation requires a provider status confirmation. Signed callbacks only trigger server reconciliation; unsigned browser redirects cannot grant access. Ambiguous creates retain their original order and can recover a mandate through Verify Payment rather than create a second charge.
- PostgreSQL is mandatory for private Cloud Run account/billing storage. SQLite is local-development/test-only. Provider keys never go into Flutter. The old direct mobile Gemini route is disabled; existing local fallbacks remain. Secret `.env` assets are no longer bundled in either Flutter target.

## Current Status

This is a development prototype, **not a live paid subscription launch**. The owner replaced the earlier US$10 plan with three tiers, interpreted as **INR 999 / 3999 / 9999 per month**. See [PRICING.md](PRICING.md) for the free/paid matrix. Proposed monthly AI/voice allowances are 100/30, 500/150 and 1500/500; they remain draft until owner approval. Checkout remains disabled in this environment: no Razorpay test credentials/plan or Paytm staging credentials are configured. No production transactions, live Sarvam calls, or live Paytm mandates have been made.

Firebase sign-in and a durable private database have not been provisioned. The public hackathon demo remains synthetic-only, with a separate, intentionally free judge endpoint. Premium private routes fail closed. Temporary hackathon accounts must not hold real customer records, production secrets or recurring business operations; export source before deletion.

Razorpay is selected for the web prototype when configured, but only in test mode. Account credits/fee benefits were not verified; the dashboard screenshot showed ₹0 earnings and ₹0 settlement balance, which are not fee-credit indicators. Do not assume Google/Sarvam credits cover payment fees.

## Connect Staging Later

Use `deploy/hackathon/premium.env.example` as a list of server-side settings. Configure secrets in a private local environment or Secret Manager; do not paste them into chat or put them in Flutter `.env`/build arguments.

1. Configure Firebase email/password auth, email verification and the matching project/public web API key. Existing local records remain local; sign-in does not upload or synchronize them. Tokens are memory-only, expire normally and require sign-in again; no refresh tokens/passwords are stored.
2. Provision a dedicated PostgreSQL database with least-privilege access, encrypted transport, backups and restoration testing. Use `postgresql+psycopg://...` for `DATABASE_URL`. The store has an additive plan-column migration; legacy rows default to Free, never inferred paid access. Back up and test migrations against the intended database before enabling billing. Do not point it at an existing business database without review.
3. Supply the Sarvam **Model API** key and confirmed `bulbul:v4-flash` speaker. Validate each offered language and EN-HI/EN-KN negation/code-switch cases with synthetic samples before claiming live support. Indus chat credits are not verified Model API quota.
4. To use the web Razorpay adapter, create a Plus **test-mode** monthly INR 999 plan and configure test key ID/secret, webhook secret, and its plan ID from `premium.env.example` in Secret Manager. Set webhook endpoint to `https://YOUR_SERVICE/api/v1/razorpay/webhook` and subscribe to `subscription.charged` and `subscription.cancelled`. Do not configure live keys. The web UI deliberately requires a second explicit test-purchase acknowledgement. The Flutter app's existing Paytm route is separate; it is not silently switched to Razorpay.
5. Alternatively, supply a Paytm **test** MID/key/client ID with UPI Autopay enabled. Set callback URL to `https://YOUR_SERVICE/api/v1/paytm/callback`. Plans and prices are server-owned in `plans.py`. The owner must approve proposed usage budgets before setting `PREMIUM_LIMITS_APPROVED=true` and enabling a staging provider. Retired single-plan price/limit environment variables are not used. Limits count provider attempts, including failures; a voice request is one transcription or complete reply playback. AI/voice allowances reset in UTC calendar months.
6. Test first payment, lost webhook/callback, failed payment, amount and currency mismatch, duplicate event/payment, interrupted create, cancellation, renewal, and expiry against each provider's test environment. Do not supply real bank details in a test checkout.

## Deliberately Not Enabled

- Automatic renewal charging, pre-debit notifications, scheduled mandate polling, refunds and disputes are not implemented. No scheduler calls Paytm renew; never advertise automatic renewal as working. Cancellation initiated outside this app is detected on explicit reconciliation, not by a background worker. Before a real launch add durable reconciliation jobs, verified provider events, refund/dispute handling and alerting.
- No production payment mode or native Android external checkout is enabled. Review current store payment requirements before adding paid Android purchasing.
- No medical diagnosis, treatment changes, disease-reversal claims, biological age, research-derived accuracy promises or autonomous scheduling was added. Research-informed adaptations here are limited to source-linked observations, missing-data handling, optional habits and independent safety checks. Full longitudinal analytics, evidence retrieval and consent-controlled memory from the larger prompt remain future work.
- Verified reply text is stored with a 24-hour access expiry, deleted on explicit request, and expired rows are purged when another reply is saved. A dependable scheduled TTL purge, account deletion/export, revocation/disabled-user checks, infrastructure rate limits and retention/backup policy are required before enabling real personal data. Current sign-in validates Firebase signature, issuer, audience, expiry and verified email, not administrative token revocation.
- Mock tests use local SQLite, not PostgreSQL. Real PostgreSQL transaction/race tests, real-device recording tests, real speech quality tests and merchant staging checkout remain launch gates. The UI never labels those as completed.

## Verification

From the project root:

```sh
.venv/bin/python -m pytest deploy/hackathon
flutter analyze --no-pub
flutter test --reporter expanded
bash tool/build_hackathon.sh
```

Run the backend from `deploy/hackathon` with the server environment set and `../../.venv/bin/uvicorn main:app --host 127.0.0.1 --port 8787 --no-access-log`. For a native development client, set `COACH_API_BASE` to a trusted HTTPS service (localhost is allowed for local desktop development). Browser production requests are same-origin; no permissive CORS or cookie-based auth was added.

Gemini 4 Neon generated the initial Paytm adapter and independently reviewed the integration. Its source-only contribution and review are saved in `artifacts/neon-paytm-implementation.json` and `artifacts/neon-premium-review.json`. Review findings were addressed with pending-payment cancellation, rejected-create recovery, checkout-key reset and loader timing fixes; these artifacts preserve the original output, not a claim that generated code was used unreviewed. No Git SHA is available because this workspace is not a Git checkout.

Primary integration references: [Paytm subscriptions](https://github.com/paytm/paytm-agent-skills/tree/main/skills/subscriptions), [Sarvam STT](https://docs.sarvam.ai/api-reference/speech-to-text/transcribe), [Sarvam TTS](https://docs.sarvam.ai/api/api-guides-tutorials/text-to-speech/rest-api), [Firebase Auth REST](https://firebase.google.com/docs/reference/rest/auth), [Google token verification](https://google-auth.readthedocs.io/en/latest/reference/google.oauth2.id_token.html), [Razorpay subscriptions](https://razorpay.com/docs/payments/subscriptions).
