# Awaaz Civic Help · India Runs on Voice Round 2

## Problem

The Round 2 prompt asks for a voice-based civic grievance tool in Kannada or
English for people who find long forms difficult. Awaaz focuses on preparing a
short, reviewable complaint with only the details needed for a useful report.

## Prototype

The hackathon build opens directly into Awaaz. A resident can choose English or
Kannada, select a civic issue category, speak or type the issue, add a locality
or ward, review the transcript, hear it back, and create a simulated demo
receipt. Wispr Flow can dictate into a focused field using its normal system-wide
dictation behavior.

**The demo does not send complaints to an authority.** Its reference is
simulated, not an official case number. No civic service endpoint, authentication,
delivery tracking, or real complaint filing is implemented.

## Privacy and safety

- Device/browser microphone recognition starts only after explicit consent.
- The speech provider may process audio under its own privacy terms; the notice
  is shown before recording.
- Complaint text remains editable. This prototype does not upload complaint
  text or audio to the existing wellness API.
- A locality/ward and a short issue description are required before a simulated
  receipt is created.
- English and Kannada are the only supported recognition choices in this flow;
  actual availability and accuracy depend on the device.
- Typing remains available when microphone access or recognition is unavailable.

## Build and run

Judges can start the standalone civic web app without keys:

```sh
docker compose up --build
```

Then open http://localhost:8080. The container builds the Flutter web app and
serves it on port 8080. The civic flow needs no `.env` file or API key.

Flutter source: `lib/main_hackathon.dart` and
`lib/screens/civic_grievance_screen.dart`.

Build the hackathon web app and the main app with:

```sh
bash tool/build_hackathon.sh
```

The existing Docker packaging is in `deploy/hackathon/Dockerfile`. Build it
after the web bundle has been generated:

```sh
docker build -t awaaz-civic-help -f deploy/hackathon/Dockerfile deploy/hackathon
```

## Test coverage

`test/civic_grievance_test.dart` covers the civic flow; the earlier wellness
intake regression tests remain in `test/aayu_voice_intake_test.dart`.

| Component | Automated checks | Guardrail |
| --- | --- | --- |
| Entry screen | Civic experience opens directly from the hackathon build | Judges do not land in the unrelated wellness coach flow |
| Languages | Kannada locale selected; unsupported requested locale is rejected | No silent language substitution |
| Microphone consent | Recognition is not initialized before opt-in | No microphone access before explicit consent |
| Dictation | Appends to user text, stays editable, caps at 1,200 characters | User reviews transcript before continuing |
| Required details | Blocks receipt without issue description and locality/ward | Incomplete report cannot proceed |
| Review and read-back | Summary follows field edits; speech uses selected locale | User can hear and inspect what the demo will file |
| Demo receipt | Explicit button creates a receipt labeled as simulated and not sent | Never claim delivery or show an official case number |
| Responsive layout | Exercises narrow and wide widths | Prevents key controls from overflowing |

## Validation status

The full Flutter test suite passes 106 tests and `flutter analyze` reports no
issues. The Flutter web release builds succeed for both the hackathon entry and
the main app. The backend's existing suite passed 125 tests before the civic UI
change; that backend was not changed for this prototype.

Real microphone permission prompts, Kannada speech quality, Wispr Flow behavior,
screen readers, and device/browser text-to-speech still need hands-on testing.
No real civic authority integration has been tested.

## Submission checklist

- **Codebase:** source archive includes the Flutter screen, tests, web build
  script, and Docker packaging.
- **Live link:** [Awaaz Civic Help](https://awaaz-civic-help-717918630667.us-central1.run.app/)
  is deployed on Cloud Run and serving the civic build. The service is configured
  to scale to zero and has a maximum of two instances.
- **Video walkthrough:** the civic narration/shot plan exists in
  `artifacts/pitch/Awaaz-Submission-Video.md`; a public recording is still needed.
- **Idea deck:** [Awaaz Civic Help — Wispr Flow Round 2](https://docs.google.com/presentation/d/1DuL1YJFkFX23zSFE7DHbfBWcN9f7xTpBn-pbdXMN9cc/edit).
