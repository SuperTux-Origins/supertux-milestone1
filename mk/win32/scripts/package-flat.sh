#!/usr/bin/env bash
# Stage a MinGW SuperTux install into a flat redistributable tree:
#   $OUT/supertux-milestone1.exe  $OUT/*.dll  $OUT/data/
#
# Env:
#   GAME_PREFIX  - cmake install prefix (bin/*.exe, bin/*.dll, share/...)
#   OUT          - output directory
set -euo pipefail

: "${GAME_PREFIX:?error: GAME_PREFIX required}"
: "${OUT:?error: OUT required}"

mkdir -p "$OUT/data"

exe=
if [ -f "$GAME_PREFIX/bin/supertux-milestone1.exe" ]; then
  exe="$GAME_PREFIX/bin/supertux-milestone1.exe"
else
  # shellcheck disable=SC2012
  exe=$(ls "$GAME_PREFIX"/bin/*.exe 2>/dev/null | head -1 || true)
fi
if [ -z "$exe" ] || [ ! -f "$exe" ]; then
  echo "error: no .exe under $GAME_PREFIX/bin" >&2
  ls -la "$GAME_PREFIX/bin" 2>/dev/null || true
  exit 1
fi
cp -v "$exe" "$OUT/"

# Runtime DLLs next to the binary (MinGW + SDL).
shopt -s nullglob
dlls=("$GAME_PREFIX"/bin/*.dll)
if [ ${#dlls[@]} -eq 0 ]; then
  echo "error: no DLLs under $GAME_PREFIX/bin" >&2
  exit 1
fi
cp -vL "${dlls[@]}" "$OUT/"

if [ ! -d "$GAME_PREFIX/share/supertux-milestone1" ]; then
  echo "error: game data missing: $GAME_PREFIX/share/supertux-milestone1" >&2
  exit 1
fi
cp -a "$GAME_PREFIX/share/supertux-milestone1/." "$OUT/data/"

echo "==> flat Windows package under $OUT"
ls -la "$OUT"
