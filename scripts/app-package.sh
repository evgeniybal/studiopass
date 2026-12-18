#!/usr/bin/env bash
# Build one service into a deployable zip. Build once: cd.yml runs this once per commit and every
# environment gets the same artifact.
#   scripts/app-package.sh web    ->  out/web.zip
set -euo pipefail

APP="${1:-}"
case "$APP" in
  web) PROJECT=src/StudioPass.Web ;;
  *)
    echo "usage: $(basename "$0") web" >&2
    exit 1
    ;;
esac

cd "$(dirname "$0")/.."
rm -rf "out/$APP" "out/$APP.zip"
dotnet publish "$PROJECT" --configuration Release --output "out/$APP"

# Files at the root of the archive (zip deploy expects that). python3 is on every machine and runner.
(cd "out/$APP" && python3 -m zipfile -c "../$APP.zip" .)
echo "out/$APP.zip"
