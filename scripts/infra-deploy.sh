#!/usr/bin/env bash
# Create or update the workload stack of an environment.
#   scripts/infra-deploy.sh dev
source "$(dirname "$0")/_env.sh" "$@"

# prod: nobody changes stack resources by hand; only the stack itself and the principals in
# DENY_EXCLUDED_PRINCIPALS (the prod pipeline identity, set by cd.yml) can.
DENY=none
EXCLUDED=()
if [ "$ENV" = prod ]; then
  DENY=denyWriteAndDelete
  if [ -n "${DENY_EXCLUDED_PRINCIPALS:-}" ]; then
    EXCLUDED=(--deny-settings-excluded-principals "$DENY_EXCLUDED_PRINCIPALS")
  fi
fi

# deleteAll: a resource removed from the template is deleted from Azure.
az stack group create \
  --name "$STACK" \
  --resource-group "$RG" \
  --template-file "$TEMPLATE" \
  --parameters "$PARAMS" \
  --action-on-unmanage deleteAll \
  --deny-settings-mode "$DENY" \
  "${EXCLUDED[@]}" \
  --yes \
  --query "{state: provisioningState, duration: duration, managed: length(resources), deleted: length(deletedResources), deny: denySettings.mode}" \
  --output table

# Configuration is data, not infrastructure: written after the stack, through the data plane.
"$(dirname "$0")/appconfig-sync.sh" "$ENV"
