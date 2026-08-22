#!/usr/bin/env bash
# Zip a PortMaster tree for autoinstall (ports/PortMaster/autoinstall/).
#
#   PORTMASTER_TREE=/path/to/tree \
#   OUT=/path/to/out \
#   VERSION=0.1.5-dev+gabcdef \
#   ./zip-portmaster.sh
#
# Produces: $OUT/supertux-milestone1-${VERSION}.zip
set -euo pipefail

: "${PORTMASTER_TREE:?error: PORTMASTER_TREE must point at the PortMaster package root}"
: "${OUT:?error: OUT must be the output directory}"
: "${VERSION:?error: VERSION must be set}"

need_zip() {
  command -v zip >/dev/null 2>&1 || {
    echo "error: zip not found in PATH" >&2
    exit 1
  }
}
need_zip

if [ ! -d "$PORTMASTER_TREE" ]; then
  echo "error: PortMaster tree not found: $PORTMASTER_TREE" >&2
  exit 1
fi

zipName="supertux-milestone1-${VERSION}.zip"
mkdir -p "$OUT"
( cd "$PORTMASTER_TREE" && zip -r -9 "$OUT/$zipName" . )
echo "==> wrote $OUT/$zipName"
