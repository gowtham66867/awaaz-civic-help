# Wellness Flutter

AI-powered holistic wellness companion for Android, iOS, and macOS.

The native Mac app and build instructions are documented in [DESKTOP.md](DESKTOP.md).

## Implemented Features

- Aayu conversational onboarding chatbot that replaces static onboarding with an 8-exchange chat flow, typing animation, chips, multi-select answers, voice input for name capture, profile summary, and sign-up CTAs.
- Post-onboarding Aayu Coach tab with chat-style guidance, quick prompts, condition-specific nutrition replies, and urgent-risk escalation copy.
- Condition-specific Week 1 Day 1 program engine for type 2 diabetes, PCOS/PCOD, thyroid, weight loss, and general wellness.
- Dashboard with wellness score, Aayu condition-program tracker, daily goal rings, weekly trend chart, 12-week habit heatmap, streaks, quick logging, gamification, AI insights, and the new readiness briefing.
- Readiness briefing that converts sleep, stress, screen time, exercise, and mood into a Ready/Steady/Recover/Rest recommendation.
- Focus and meditation tracking with Pomodoro settings, session history, distraction count, and flow score.
- Food tracking with meals, calories, macros, hydration, eating window, weekly eating-window chart, and photo-ready meal entries.
- Exercise tracking with sessions, calories, workout plans, personal records, and rest-day detection.
- Sleep tracking with stages, sleep score, sleep debt, chronotype, and suggested bedtime.
- Screen-time wellness with screen quality, eye breaks, detox challenges, and weekly usage trends.
- Stress logging with notes, recent stress history, and AI stress insight support.
- Health area for appointments, health reports, metrics, and reminders.
- Free access without a subscription or paywall.
- Settings for goals, notification toggles, profile, export actions, and plan status.
- Local persistence via SharedPreferences, resumable Aayu onboarding progress, JSON/CSV export, local notifications, and offline connectivity banner.

## Test Coverage

The Flutter test suite covers:

- Wellness entry defaults and JSON roundtrip.
- Goal defaults and JSON roundtrip.
- Wellness score calculation, progress guards, streaks, weekly averages, and readiness recommendations.
- Gamification levels, XP thresholds, and level progress.
- Desktop navigation, notification destination mapping, and health profile reload.
- Persisted focus timer session loading.

Run:

```sh
flutter test
```

## Build

Android:

```sh
flutter build apk --release
```

iOS:

```sh
flutter build ios --release
```

iOS release builds require Xcode signing configuration on macOS.
