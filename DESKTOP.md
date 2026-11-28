# Holistic Wellness for Mac

This is the same Flutter wellness app, built as a native macOS application. It includes
Aayu onboarding and coaching, the dashboard, Focus, Food, Exercise, Sleep, Screen,
Stress, Health, settings, and reports. Existing free access is preserved. It is not
the separate Froyo / Project Pioneer app.

## Open

Open `artifacts/Holistic Wellness.app`. A ZIP copy is available as
`artifacts/Holistic-Wellness-macOS.zip`. This local build is not notarized for public
distribution. macOS 12 or newer is required; check the binary architecture before
distributing to another Mac. No Android APK or AAB is changed by the desktop build.

## Data and Permissions

Data is saved locally using the existing SharedPreferences store in the app's macOS
sandbox. Your Mac starts with its own profile; phone data is not automatically synced
or migrated. Local storage is not an encrypted medical-record database.

Notification permission is requested at first launch. Allow notifications for
Holistic Wellness in macOS System Settings > Notifications. Focus modes and system
notification settings can suppress alerts. Daily schedules use the Mac's timezone;
restart after changing timezone to rebuild the schedule. The Mac must be powered on
for alerts to appear. Microphone and speech permission are requested only when voice
input is used. Meal photos can be selected from files; desktop camera capture is not
implemented by the image-picker plugin. Screen-time data remains manually tracked,
not system-wide monitoring. Wearable integration is not implemented.

Aayu's built-in coaching and local tracking are available without a cloud backend.
Gemini-powered insights/photo analysis require internet access and a valid configured
Gemini key and supported model. This desktop work does not verify external AI service
availability. Do not distribute a production API key embedded in `.env`; use a secure
backend for public distribution. Wellness guidance is not a substitute for medical care.

## Development

Install Flutter, Xcode, and CocoaPods, then run:

```sh
flutter pub get
flutter test
flutter analyze
flutter run -d macos
sh tool/build_macos.sh
```

The desktop uses a labeled sidebar and a resizable native window. Narrow layouts keep
the mobile navigation. The shared Flutter screens and local-data model remain the
source of truth. Platform setup follows [Flutter desktop support](https://docs.flutter.dev/platform-integration/desktop).
