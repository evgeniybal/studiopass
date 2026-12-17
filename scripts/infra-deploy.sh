#!/usr/bin/env bash
# Create or update the workload stack of an environment.
#   scripts/infra-deploy.sh dev
source "$(dirname "$0")/_env.sh" "$@"

# prod: nobody changes stack resources by hand; only the stack itself (i.e. the pipeline) can.
DENY=none
[ "$ENV" = prod ] && DENY=denyWriteAndDelete

# deleteAll: a resource removed from the template is deleted from Azure.
az stack group create \
  --name "$STACK" \
  --resource-group "$RG" \
  --template-file "$TEMPLATE" \
  --parameters "$PARAMS" \
  --action-on-unmanage deleteAll \
  --deny-settings-mode "$DENY" \
  --yes \
  --query "{state: provisioningState, duration: duration, managed: length(resources), deleted: length(deletedResources), deny: denySettings.mode}" \
  --output table
