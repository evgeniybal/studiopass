#!/usr/bin/env bash
# Delete every resource of an environment. The resource group stays (it belongs to the platform layer).
#   scripts/infra-destroy.sh dev
source "$(dirname "$0")/_env.sh" "$@"

az stack group delete \
  --name "$STACK" \
  --resource-group "$RG" \
  --action-on-unmanage deleteAll \
  --yes

echo "Stack $STACK deleted. Resources left in $RG: $(az resource list -g "$RG" --query 'length(@)' -o tsv)"

# Part B adds: purge soft-deleted Key Vaults of this environment, so the name can be reused at once.
