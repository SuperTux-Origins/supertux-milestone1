#!/usr/bin/env bash
# Run a flat Windows SuperTux package under Wine (temp WINEPREFIX).
#
# Env:
#   PKG     - package directory containing the .exe and DLLs
#   WINE    - path to wine binary (default: wine on PATH)
#   WINEARCH - default win64
set -euo pipefail

: "${PKG:?error: PKG required (flat Windows package dir)}"

WINE="${WINE:-wine}"
if ! command -v "$WINE" >/dev/null 2>&1 && [ ! -x "$WINE" ]; then
  echo "error: wine not found: $WINE" >&2
  exit 1
fi

export WINEPREFIX="${WINEPREFIX:-$(mktemp -d)}"
export WINEARCH="${WINEARCH:-win64}"
export WINEDLLOVERRIDES="${WINEDLLOVERRIDES:-mscoree,mshtml=}"
# Prefer colocated SDL2.dll over Wine's built-in.
export WINEDLLOVERRIDES="SDL2=n,$WINEDLLOVERRIDES"

cleanup() {
  # Only remove temp prefixes we created under /tmp
  case "$WINEPREFIX" in
    /tmp/*) rm -rf "$WINEPREFIX" ;;
  esac
}
trap cleanup EXIT

"$WINE" wineboot --init >/dev/null 2>&1 || true

cd "$PKG"
exe=
for c in supertux-milestone1.exe *.exe; do
  if [ -f "$c" ]; then exe="$c"; break; fi
done
if [ -z "$exe" ]; then
  echo "error: no .exe found in $PKG" >&2
  exit 1
fi

exec "$WINE" "./$exe" "$@"
