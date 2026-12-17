#!/usr/bin/env bash
# Preview workload changes for an environment. Read-only.
#   scripts/infra-whatif.sh dev
source "$(dirname "$0")/_env.sh" "$@"

az bicep lint --file "$TEMPLATE"

# Stacks have no what-if in az CLI yet; a plain deployment what-if of the same template is the preview.
# It does not show what the stack would delete (resources removed from the template): see the stack's
# managed resources for that.
#
# ProviderNoRbac: full validation, but only READ permission is checked on each resource. The default
# ("Provider") checks write permission as if deploying, so the PR identity would need Contributor.
az deployment group what-if \
  --name "$STACK-whatif" \
  --validation-level ProviderNoRbac \
  --resource-group "$RG" \
  --template-file "$TEMPLATE" \
  --parameters "$PARAMS"

# The pretty output above hides what what-if could NOT evaluate: a nested deployment (module) that
# fails to evaluate is dropped from the result silently. The JSON result carries the reasons.
az deployment group what-if \
  --name "$STACK-whatif" \
  --validation-level ProviderNoRbac \
  --resource-group "$RG" \
  --template-file "$TEMPLATE" \
  --parameters "$PARAMS" \
  --no-pretty-print \
  --query "{status: status, error: error, diagnostics: diagnostics}" \
  -o json >"${TMPDIR:-/tmp}/whatif-diagnostics.json"
if jq -e '.error != null or ((.diagnostics // []) | length) > 0' "${TMPDIR:-/tmp}/whatif-diagnostics.json" >/dev/null; then
  echo
  echo "What-if diagnostics (some changes may be missing above):"
  jq -r '(.error | select(. != null) | "ERROR \(.code): \(.message)"),
         (.diagnostics // [] | .[] | "\(.level) \(.code): \(.message) [\(.target // "")]")' \
    "${TMPDIR:-/tmp}/whatif-diagnostics.json"
fi
