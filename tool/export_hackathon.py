"""Export a reproducible web-demo source bundle using an explicit allowlist."""

from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile

root = Path(__file__).resolve().parent.parent
files = [root / p for p in (
    ".gitignore", "pubspec.yaml", "pubspec.lock", "HACKATHON.md", "lib/main_hackathon.dart",
    "lib/screens/civic_grievance_screen.dart",
    "lib/screens/aayu_voice_intake_screen.dart",
    "test/civic_grievance_test.dart",
    "artifacts/pitch/Awaaz-Submission-Video.md",
    "test/aayu_voice_intake_test.dart",
    "test/hackathon_demo_test.dart", "tool/build_hackathon.sh", "tool/export_hackathon.py",
    "assets/images/wellness_icon.png", "assets/audio/README.md",
    "lib/screens/premium_screen.dart", "lib/screens/workspace_screen.dart", "lib/services/premium_api.dart",
    "lib/widgets/plan_comparison.dart", "test/plan_comparison_test.dart",
    "lib/services/premium_checkout.dart", "lib/services/premium_checkout_stub.dart",
    "lib/services/premium_checkout_web.dart", "test/premium_screen_test.dart",
    "FREEMIUM.md", "PRICING.md", "deploy/hackathon/premium.env.example",
    "FOUNDATIONS.md", "test/foundations_test.dart", "lib/models/foundation_entry.dart",
    "lib/models/wellness_entry.dart", "lib/services/foundation_store.dart",
    "lib/services/wellness_store.dart", "lib/services/step_sync_service.dart",
    "lib/screens/foundations_screen.dart", "lib/screens/health_privacy_screen.dart",
)]
files.extend((root / "web").rglob("*"))
files.extend((root / "deploy/hackathon").glob("*.py"))
files.extend((root / "deploy/hackathon").glob("requirements*.txt"))
files.extend(root / p for p in ("deploy/hackathon/Dockerfile", "deploy/hackathon/.gcloudignore"))
files.extend((root / "artifacts").glob("hackathon-*.json"))
files.extend(root / 'artifacts' / name for name in (
    'neon-paytm-implementation.json', 'neon-premium-review.json'))
output = root / "artifacts/Holistic-Wellness-Hackathon-Source.zip"
with ZipFile(output, "w", ZIP_DEFLATED) as archive:
    for path in sorted(set(files)):
        if path.is_file():
            archive.write(path, path.relative_to(root))
print(output)
