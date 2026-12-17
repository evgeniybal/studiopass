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

# Key Vault soft delete keeps the vault name taken for 7 days and a new deployment with that name
# fails (VaultAlreadyExists). Purge this environment's deleted vaults so it can be recreated at once.
# Purge is a subscription-level operation: CI identities have no rights there (on purpose: the dev
# pipeline must not be able to purge prod vaults), so from a pipeline this step only warns.
DELETED=$(az keyvault list-deleted --resource-type vault --query "[?starts_with(name, 'kv-sp-${ENV}-')].name" -o tsv 2>/dev/null || true)
for KV in $DELETED; do
  echo "Purging soft-deleted Key Vault $KV"
  az keyvault purge --name "$KV" || echo "WARNING: could not purge $KV" >&2
done
if [ -z "$DELETED" ] && [ "${GITHUB_ACTIONS:-}" = true ]; then
  echo "::warning::Soft-deleted Key Vaults of $ENV were not purged (no subscription-level rights). Redeploying $ENV within 7 days fails until a person runs: az keyvault purge --name kv-sp-${ENV}-..."
fi
