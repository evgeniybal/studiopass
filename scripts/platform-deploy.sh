#!/usr/bin/env bash
# Platform layer (subscription scope): resource groups, budget; later policy and CI identities.
# Run by a human with Owner rights, rarely. CI never runs this.
#
#   BUDGET_CONTACT_EMAIL=you@example.com scripts/platform-deploy.sh whatif
#   BUDGET_CONTACT_EMAIL=you@example.com scripts/platform-deploy.sh deploy
set -euo pipefail

MODE="${1:-whatif}"
STACK=studiopass-platform
LOCATION=germanywestcentral
TEMPLATE=infra/platform/main.bicep
PARAMS=infra/platform/main.bicepparam

cd "$(dirname "$0")/.."
: "${BUDGET_CONTACT_EMAIL:?Set BUDGET_CONTACT_EMAIL (budget alerts recipient)}"

az bicep lint --file "$TEMPLATE"

case "$MODE" in
  whatif)
    # Stacks have no what-if in az CLI yet; a plain deployment what-if of the same template is the preview.
    az deployment sub what-if \
      --name "$STACK-whatif" \
      --location "$LOCATION" \
      --template-file "$TEMPLATE" \
      --parameters "$PARAMS"
    ;;
  deploy)
    # detachAll: removing something from the template only detaches it; platform resources are never auto-deleted.
    az stack sub create \
      --name "$STACK" \
      --location "$LOCATION" \
      --template-file "$TEMPLATE" \
      --parameters "$PARAMS" \
      --action-on-unmanage detachAll \
      --deny-settings-mode none
    ;;
  *)
    echo "usage: $0 [whatif|deploy]" >&2
    exit 1
    ;;
esac
