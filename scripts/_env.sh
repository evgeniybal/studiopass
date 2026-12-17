# Shared by the workload scripts: validates the environment argument and sets names.
# Usage (sourced): source "$(dirname "$0")/_env.sh" "$@"
set -euo pipefail

ENV="${1:-}"
case "$ENV" in
  dev | prod) ;;
  *)
    echo "usage: $(basename "$0") dev|prod" >&2
    exit 1
    ;;
esac

cd "$(dirname "$0")/.."

RG="rg-studiopass-${ENV}-gwc-01" # created by the platform layer (scripts/platform-deploy.sh)
STACK=studiopass-workload
TEMPLATE=infra/workload/main.bicep
PARAMS="infra/workload/env/${ENV}.bicepparam"

# dev: the developer gets data roles (ADR-0001). CI passes the ID as a secret; locally it is whoever
# is signed in. Must be the same in both, or every deployment would add or remove the role.
if [ "$ENV" = dev ] && [ -z "${DEVELOPER_PRINCIPAL_ID:-}" ]; then
  DEVELOPER_PRINCIPAL_ID=$(az ad signed-in-user show --query id -o tsv)
fi
export DEVELOPER_PRINCIPAL_ID="${DEVELOPER_PRINCIPAL_ID:-}"
