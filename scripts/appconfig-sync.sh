#!/usr/bin/env bash
# Write App Configuration key-values of an environment (data plane, Entra ID).
# Called by scripts/infra-deploy.sh after the stack, so cd.yml and a local deploy do the same thing.
# Needs App Configuration Data Owner: the pipeline identities get it from the platform, the developer in dev.
#   scripts/appconfig-sync.sh dev
source "$(dirname "$0")/_env.sh" "$@"

OUTPUTS=$(az stack group show --name "$STACK" --resource-group "$RG" --query outputs -o json)
ENDPOINT=$(jq -r '.appConfigEndpoint.value' <<<"$OUTPUTS")
VAULT_URI=$(jq -r '.keyVaultUri.value' <<<"$OUTPUTS") # ends with "/"

# A new role assignment may take a few minutes to apply: retry instead of failing the deployment.
retry() {
  local attempt
  for attempt in 1 2 3 4 5; do
    "$@" >/dev/null && return 0
    echo "  attempt $attempt failed, retrying in 30 s" >&2
    sleep 30
  done
  return 1
}

echo "App Configuration: $ENDPOINT"

retry az appconfig kv set --endpoint "$ENDPOINT" --auth-mode login --yes \
  --key "Web:Greeting" --value "StudioPass скоро откроется ($ENV)"
echo "  Web:Greeting"

# A Key Vault reference: App Configuration stores only the secret URI (no version = always the latest);
# the app reads the secret itself with its own identity (Key Vault Secrets User on the vault).
retry az appconfig kv set-keyvault --endpoint "$ENDPOINT" --auth-mode login --yes \
  --key "Web:DemoSecret" --secret-identifier "${VAULT_URI}secrets/demo-secret"
echo "  Web:DemoSecret -> Key Vault reference"
