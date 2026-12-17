#!/usr/bin/env bash
# Preview workload changes for an environment. Read-only.
#   scripts/infra-whatif.sh dev
source "$(dirname "$0")/_env.sh" "$@"

az bicep lint --file "$TEMPLATE"

# Stacks have no what-if in az CLI yet; a plain deployment what-if of the same template is the preview.
# It does not show what the stack would delete (resources removed from the template): see the stack's
# managed resources for that.
az deployment group what-if \
  --name "$STACK-whatif" \
  --resource-group "$RG" \
  --template-file "$TEMPLATE" \
  --parameters "$PARAMS"
