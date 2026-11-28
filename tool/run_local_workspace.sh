#!/usr/bin/env bash
# Run the Holistic Wellness workspace on this computer with synthetic TEST accounts.
# Open http://127.0.0.1:8787/workspace/ once it starts. Stop with Ctrl+C.
set -euo pipefail
cd "$(dirname "$0")/../deploy/hackathon"
unset K_SERVICE
mkdir -p .local
PY="${PYTHON:-../../.venv/bin/python}"
SECRETS=.local/local-secrets.env
if [ ! -f "$SECRETS" ]; then
  "$PY" -c "import secrets; print('PLATFORM_REF_SECRET=' + secrets.token_hex(24)); print('PLATFORM_AUDIT_SALT=' + secrets.token_hex(24))" > "$SECRETS"
  chmod 600 "$SECRETS"
fi
set -a; . "$SECRETS"; set +a
export DATABASE_URL="sqlite:///$(pwd)/.local/workspace-demo.db"
# Placeholders so the premium store opens; real Firebase sign-in is not used locally.
export FIREBASE_PROJECT_ID=local-test FIREBASE_WEB_API_KEY=local-test
export PLATFORM_LOCAL_TEST_SIGN_IN=true PLATFORM_LOCAL_TEST_GENERATOR=true
export WELLNESS_ADMIN_UIDS= WELLNESS_COACH_UIDS= COACH_AI_ENABLED=false
if [ "${1:-}" = "--reset" ] || [ ! -f .local/workspace-demo.db ]; then
  "$PY" seed_local_demo.py --reset
fi
echo "Open http://127.0.0.1:8787/workspace/  (test accounts only; Ctrl+C to stop)"
exec "$PY" -m uvicorn main:app --host 127.0.0.1 --port 8787 --no-access-log
