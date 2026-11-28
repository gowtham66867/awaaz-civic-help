#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
FLUTTER="${FLUTTER:-flutter}"
"$FLUTTER" build web --release --target lib/main_hackathon.dart --pwa-strategy=none
mkdir -p deploy/hackathon/site
# Never ship backend secret files in the public demo.
rsync -a --delete --exclude='.env' build/web/ deploy/hackathon/site/
test ! -e deploy/hackathon/site/assets/.env
"$FLUTTER" build web --release --target lib/main.dart --base-href /app/ --pwa-strategy=none --output deploy/hackathon/site/app
test ! -e deploy/hackathon/site/app/assets/.env
