# Daily Foundations

## Available Tracking

All features below are free local tracking, not AI features or a clinical service. Open Daily Foundations from the dashboard, from the demo toolbar, or from Food, Exercise, Sleep or Stress.

- **Diet:** editable per-meal template of 100 g protein-rich food, 200 g raw vegetables/fruit, 200 g carbohydrate-rich food, 100 g cooked vegetables and 100 g curd/buttermilk. Log actual grams, view each food category's share of plate mass, reuse a template and delete a plate. Food weight is not grams of nutrient protein; no calories or nutrients are inferred from portion weight.
- **Activity:** editable 10,000-step starting goal, manual daily totals, read-only smartphone step sync, source/time labels and deletion of local step copies. Synced totals replace rather than add to manual values. Log strength sessions or a named sport and duration; review this week's strength sessions against an editable starting goal of three (the owner's intended range is two to three). Delete incorrect sessions and recalculate affected workout totals/records. New duration-only sessions do not estimate calories.
- **Sleep:** manually enter core, REM and deep minutes from a tracker/report. The app validates the sum and records total asleep minutes without fabricating stages from bedtime or adding awake time. Existing bedtime/wake-time entry remains available in Sleep. Differences between separately entered duration and stage totals are flagged, not silently corrected.
- **Nutrition:** apply an editable starting formula of 1 g dietary protein per kg body weight per day. Weight and the saved protein goal persist. Manual daily intake totals are available for fiber, calcium, iron, magnesium, zinc and vitamins C, D and B12, with explicit units and deletion. These are recorded intake values, not deficiency assessments or supplement recommendations. There is no comprehensive food-composition database in this version.
- **Mind:** record the daily meditation total and review the week. Saving twice replaces the total rather than doubling it; existing meditation timers, stress check-ins and reminders remain free.

Missing steps, sleep stages and nutrient totals are displayed as not logged, not invented zeros. The owner's targets are personal starting goals, not universal health requirements. Protein needs can differ with health conditions; users with kidney disease, pregnancy or prescribed diets should use their clinician/dietitian's targets.

## Smartphone Connection

Uses the pinned `health` 13.1.4 package with Android Health Connect and Apple HealthKit. Read-only steps are requested only after the user selects Sync Steps and confirms. No sleep, location, heart-rate, medical-record, write or background-health permissions are requested by this connector. Health-service totals may contain records from other apps/manual sources; the source label identifies the service, not a guaranteed phone sensor measurement. A missing/zero provider result does not overwrite an existing manual count.

Android has the required step permissions, activity recognition, fragment activity and Health Connect privacy-intent routing. iPhone has the HealthKit entitlement and read-use description; the connector requires **iOS 14 or later**, so the iOS minimum was raised from 12 to 14. Apple provisioning must include HealthKit. Health Connect/HealthKit require real-device permission, data-source and revocation tests before a release; a compiled debug APK is not proof of successful device sync. Play Console health-permission declarations and store privacy disclosures must match the integration before submission.

Browser and desktop versions use manual steps and clearly disable phone-only syncing. No synthetic or invented phone connection is shown. Imported steps and all new tracking records stay local; no tracking data is automatically shared with Gemini, Sarvam, payments or WhatsApp.

## Persistence and Privacy

Plate templates, plates, steps, provenance and micronutrients use the versioned `wellness_foundations_v1` preference record. Saves are serialized; changing days does not carry forward daily totals. Sleep, workouts, meditation, body weight and the existing protein goal reuse the original WellnessStore. JSON exports include the Foundations record. Shared preferences are local app storage, **not a claim of encrypted clinical-record storage**. A failed load blocks editing rather than silently replacing unreadable records.

## Community Availability

**Together we grow stronger** is the existing WhatsApp group's name, with the tagline **Together we are stronger**. The supplied screenshot shows admin-only posting. The app lists it as an admin-led community intended for free announcements, not a verified professional network. No invitation link was supplied, so it cannot yet join/enroll anyone.

A separate **Professional circle** is planned for Pro/Max, but not launched or sold as an available benefit. Hosting, moderator/owner approval, membership criteria, member consent and a secure invitation process remain required. No group was created, no message sent, no member list read and no private invitation published. Paid membership enforcement must be implemented before any real private community invitation is delivered.

## Verification

```sh
flutter analyze --no-pub
flutter test --reporter expanded
flutter build apk --debug
bash tool/build_hackathon.sh
```

Tests cover persistence/reload, known zero versus missing entries, replacement rather than duplicated sync totals, stale-day rejection, invalid portion/nutrient/stage inputs, weekly strength boundaries, workout deletion/records, and phone/desktop layout. Sync tests use a fake provider, not a real phone. Debug builds are development verification only; no new signed release APK/AAB or Play submission is produced by this work.

References: [Health package setup](https://pub.dev/packages/health/versions/13.1.4), [Android Health Connect setup](https://developer.android.com/health-and-fitness/health-connect/get-started), [Apple sleep stages](https://developer.apple.com/documentation/healthkit/hkcategoryvaluesleepanalysis), [NIDDK protein and kidney disease](https://www.niddk.nih.gov/-/media/Files/Health-Information/Health-Professionals/Kidney-Disease/ProteinTipsforPeopleCKD_EN.pdf).
