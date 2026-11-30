#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
FLUTTER="${FLUTTER:-flutter}"
"$FLUTTER" build web --release --target lib/main_hackathon.dart --pwa-strategy=none
mkdir -p deploy/hackathon/site
# Never ship backend secret files in the public demo.
rsync -a --delete --exclude='.env' build/web/ deploy/hackathon/site/
python3 - <<'PY'
from pathlib import Path

index = Path("deploy/hackathon/site/index.html")
html = index.read_text()
html = html.replace('content="Holistic Wellness with Aayu."', 'content="Awaaz Civic Help: a Kannada and English voice-first civic grievance demo."')
html = html.replace('content="Holistic Wellness"', 'content="Awaaz Civic Help"')
html = html.replace("<title>Holistic Wellness</title>", "<title>Awaaz Civic Help</title>")
index.write_text(html)
PY
test ! -e deploy/hackathon/site/assets/.env
"$FLUTTER" build web --release --target lib/main.dart --base-href /app/ --pwa-strategy=none --output deploy/hackathon/site/app
test ! -e deploy/hackathon/site/app/assets/.env
