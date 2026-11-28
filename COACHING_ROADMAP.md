# Holistic Wellness coaching roadmap

This is a delivery plan, not a list of launched benefits. Basic tracking remains free.
The public Cloud Run service is a temporary hackathon demo; do not send personal
health records to its synthetic coach endpoint.

## Current capabilities

| Capability | Current state |
| --- | --- |
| Meal portions and manual calories/macros | Local tracking; photo can be attached for preview, but AI photo estimation is not connected. |
| Steps, exercise and sport | Manual logs; read-only native step sync awaits real-device validation. |
| Sleep and meditation | Manual logs; sleep stages are not inferred. |
| Reminders | Native local notifications; browser push is not implemented. |
| AI and Sarvam voice | Server adapters and guarded premium API; real sign-in, durable storage, provider credentials and approved limits are missing. |
| Human coach | No staffed service, role-based workspace or review process yet. |
| Community | Admin-led group identified; invitation and separate professional circle unavailable. |

## Build order

1. **Reliable foundation:** fix record persistence, date/time boundaries, permissions,
   export and deletion. Track whether a value is measured, user-estimated or missing.
   Do not silently convert a missing value into zero or a preset calorie count.
2. **Meals and energy:** offer a verified food source for ingredients and portions,
   including Indian dishes. Let users correct every estimate. Only show photo-based
   calorie/macronutrient ranges after the paid, consented server analysis is working.
   Do not infer nutrients from a food-weight plate template.
3. **Adaptive routines:** generate optional 5-, 15- and 30-minute workout choices
   from availability, equipment, last activity and user preferences. Keep strength
   progression editable; avoid unsupported injury or recovery claims.
4. **Check-ins and mindfulness:** use concise daily self-reports and recorded
   behaviour to suggest a minimum viable day. Provide guided meditation sessions
   with a real timer and completion log. Respect notification quiet hours, opt-in
   and browser/OS capability boundaries.
5. **Premium AI:** authenticated, quota-limited Gemini calls on the server only.
   Send the minimum consented facts. Structured output must identify source records,
   missing context and safety boundaries; let users reject or edit each suggestion.
   Sarvam voice requires explicit microphone and transmission consent.
6. **Human coach workspace:** verified coach identity and role-based access;
   client-specific consent and revocation; a queue of due check-ins; AI-generated
   *draft* summaries with source links, uncertainty and missing-data markers;
   editable meal/workout/meditation plan drafts; audit trail and escalation routes.
   AI must never publish a coach message or make a clinical decision on its own.
7. **Pro/Max launch:** recruit qualified staff, define scope, response times,
   capacity and complaint handling, then pilot the service. Do not charge for
   community or human review before access and staffing are real.

## Suggested plan boundaries

- **Free:** unlimited user-owned tracking, goals, exports and simple local rules.
- **Plus (draft INR 999/month):** consented AI reviews, plan suggestions and voice,
  within approved limits; no human service claim.
- **Pro (draft INR 3999/month):** Plus plus facilitated cohort and defined human
  habit-plan review, only after staffing and member access exist.
- **Max (draft INR 9999/month):** Pro plus named qualified coach and scheduled
  one-to-one reviews with explicit service levels, only after a staffed pilot.

Price, inclusions and limits are proposals; checkout remains disabled. Validate
value, retention and unit economics before enabling payments.
