#!/usr/bin/env bash
# Zip a flat Windows package as name-version-archTag.zip
#
# Env:
#   PKG       - package directory
#   OUT       - output directory for the zip
#   NAME      - basename (e.g. supertux-milestone1)
#   VERSION   - version string
#   ARCH_TAG  - e.g. win32-x64
set -euo pipefail

: "${PKG:?error: PKG required}"
: "${OUT:?error: OUT required}"
: "${NAME:?error: NAME required}"
: "${VERSION:?error: VERSION required}"
: "${ARCH_TAG:?error: ARCH_TAG required}"

command -v zip >/dev/null 2>&1 || {
  echo "error: zip not found in PATH" >&2
  exit 1
}

if [ ! -d "$PKG" ]; then
  echo "error: package dir not found: $PKG" >&2
  exit 1
fi

mkdir -p "$OUT"
WORKDIR=$(mktemp -d)
trap 'rm -rf "$WORKDIR"' EXIT

cp --no-preserve=mode,ownership --recursive "$PKG"/. "$WORKDIR"/
(
  cd "$WORKDIR"
  zip -r "$OUT/${NAME}-${VERSION}-${ARCH_TAG}.zip" .
)

echo "==> wrote $OUT/${NAME}-${VERSION}-${ARCH_TAG}.zip"
