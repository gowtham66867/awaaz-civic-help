#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
flutter build macos --release
mkdir -p artifacts
ditto "build/macos/Build/Products/Release/Holistic Wellness.app" "artifacts/Holistic Wellness.app"
ditto -c -k --sequesterRsrc --keepParent "artifacts/Holistic Wellness.app" "artifacts/Holistic-Wellness-macOS.zip"
printf '\nDesktop app: %s/artifacts/Holistic Wellness.app\n' "$PWD"
