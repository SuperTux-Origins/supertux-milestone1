#!/usr/bin/env bash
# Write a pkg-config file from mk/wasm/pkgconfig/*.pc.in
#
# Env:
#   OUT or PREFIX  - install prefix (written into the .pc)
#   TEMPLATE       - path to .pc.in
#   DEST           - output .pc path (e.g. $OUT/lib/pkgconfig/sdl3.pc)
#   VERSION        - version string for @VERSION@
set -euo pipefail

PREFIX="${OUT:-${PREFIX:-}}"
: "${PREFIX:?error: OUT or PREFIX required}"
: "${TEMPLATE:?error: TEMPLATE required (path to .pc.in)}"
: "${DEST:?error: DEST required (output .pc path)}"
: "${VERSION:?error: VERSION required}"

if [ ! -f "$TEMPLATE" ]; then
  echo "error: template not found: $TEMPLATE" >&2
  exit 1
fi

mkdir -p "$(dirname "$DEST")"
# Escape PREFIX for sed if it contains special chars — use | delimiter
sed -e "s|@PREFIX@|${PREFIX}|g" -e "s|@VERSION@|${VERSION}|g" \
  "$TEMPLATE" > "$DEST"
echo "==> wrote $DEST"
