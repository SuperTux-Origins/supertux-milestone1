#!/usr/bin/env bash
# Copy a build "prefix/" tree into $OUT, or create empty lib/include.
#
# Env: OUT required. Optional: REQUIRE_LIBS="libSDL2.a libfoo.a" — fail if missing.
set -euo pipefail

: "${OUT:?error: OUT required}"

mkdir -p "$OUT"
if [ -d prefix ]; then
  cp -a prefix/. "$OUT/"
else
  mkdir -p "$OUT/lib" "$OUT/include"
fi

if [ -n "${REQUIRE_LIBS:-}" ]; then
  for lib in $REQUIRE_LIBS; do
    if [ ! -f "$OUT/lib/$lib" ]; then
      # search build tree
      found=$(find . -name "$lib" -type f 2>/dev/null | head -1 || true)
      if [ -n "$found" ]; then
        mkdir -p "$OUT/lib"
        cp -f "$found" "$OUT/lib/$lib"
      else
        echo "error: required library not found: $lib" >&2
        exit 1
      fi
    fi
  done
fi
