#!/usr/bin/env bash
# Deploy one service to an environment, then smoke-test it.
#   scripts/app-deploy.sh web dev [out/web.zip]    (no zip: build it first with app-package.sh)
# Authenticates with an Entra ID token: publishing passwords (basic auth) are disabled in Bicep.
set -euo pipefail

APP="${1:-}"
ZIP="${3:-}"
[ "$APP" = web ] || { echo "usage: $(basename "$0") web dev|prod [zip]" >&2; exit 1; }
source "$(dirname "$0")/_env.sh" "${2:-}"

if [ -z "$ZIP" ]; then
  scripts/app-package.sh "$APP"
  ZIP="out/$APP.zip"
fi

OUTPUTS=$(az stack group show --name "$STACK" --resource-group "$RG" --query outputs -o json)
WEB=$(jq -r '.webName.value' <<<"$OUTPUTS")
HOST=$(jq -r '.webHostName.value' <<<"$OUTPUTS")

echo "Deploying $ZIP to $WEB"
# --track-status: wait until the new version has started, so a broken build fails the deployment.
az webapp deploy --resource-group "$RG" --name "$WEB" --src-path "$ZIP" --type zip --track-status true -o none

# Smoke test: the app is up and reads its configuration. /api/status never returns secret values.
for attempt in 1 2 3 4 5 6; do
  if curl -fsS -m 20 "https://$HOST/health" >/dev/null; then
    echo "https://$HOST/api/status:"
    curl -fsS -m 30 "https://$HOST/api/status"
    echo
    exit 0
  fi
  echo "  /health not ready (attempt $attempt), retrying in 20 s" >&2
  sleep 20
done
echo "Smoke test failed: https://$HOST/health" >&2
exit 1
