#!/usr/bin/env bash
# Build static SDL3 for wasm32 (project-agnostic).
#
# Env:
#   SDL_SRC     - SDL3 source tree (required)
#   PREFIX      - install prefix (default: $PWD/prefix)
#   NIX_BUILD_CORES / JOBS - parallel jobs
set -euo pipefail

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=../../scripts/common.sh
[ -f "$SCRIPT_DIR/../../scripts/common.sh" ] && . "$SCRIPT_DIR/../../scripts/common.sh"

export EM_CACHE="${TMPDIR:-/tmp}/emcache"
mkdir -p "$EM_CACHE"

PREFIX="${PREFIX:-$PWD/prefix}"
mkdir -p "$PREFIX/lib" "$PREFIX/include"

if [ -z "${SDL_SRC:-}" ]; then
  echo "error: SDL_SRC required" >&2
  exit 1
fi

echo "==> SDL3 static (wasm32) → $PREFIX"
cp -a "$SDL_SRC" SDL3-src
chmod -R u+w SDL3-src
mkdir -p build-sdl3
cd build-sdl3
emcmake cmake ../SDL3-src \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX="$PREFIX" \
  -DSDL_SHARED=OFF \
  -DSDL_STATIC=ON \
  -DSDL_TESTS=OFF -DSDL_EXAMPLES=OFF
cmake --build . --parallel "${NIX_BUILD_CORES:-${JOBS:-$(nproc)}}"
cmake --install .
