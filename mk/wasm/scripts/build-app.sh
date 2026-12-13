#!/usr/bin/env bash
# Cross-compiles SuperTux Milestone 1 to wasm32 + HTML via emcmake.
# Expects (set by nix/wasm.nix):
#   APP_NAME         - binary/html basename (e.g. supertux-milestone1)
#   SRC_DIR          - repo root (contains CMakeLists.txt + src/)
#   SDL_WASM_LIBS    - prebuilt SDL3 prefix (include/ + lib/)
#   MEDIA_DIR        - SDL3_image and SDL3_mixer source tree with mk/media.cmake
#   ZLIB_WASM_LIBS   - prebuilt static zlib prefix (libz.a + zlib.h)
#   DATA_DIR         - optional path to data/ for --preload-file (may be absent)
#   ENABLE_SOUND     - 0|1 (default 0; uses SDL3_mixer with libxmp)
#   ENABLE_GLES2     - 0|1 (default 1 — WebGL via GLES2 path)
#   CMAKE_VERBOSE    - if 1, pass --verbose to cmake --build
#   PROJECT_VERSION_FULL - e.g. 0.1.5-dev+gabc1234 (CMake SUPERTUX_MILESTONE1_VERSION)
#   GIT_REV / SOURCE_URL - stamped into the HTML shell footer when present
set -euo pipefail

export EM_CACHE="${TMPDIR:-/tmp}/emcache"
mkdir -p "$EM_CACHE"

# Static zlib comes from flake output wasm-zlib-libs (see nix/wasm.nix).
ZLIB_PREFIX="${ZLIB_WASM_LIBS:-}"
if [ -n "$ZLIB_PREFIX" ] && [ -f "$ZLIB_PREFIX/lib/libz.a" ]; then
  echo "==> using prebuilt wasm zlib: $ZLIB_PREFIX"
else
  echo "WARNING: ZLIB_WASM_LIBS unset or incomplete — configure may fail on zlib.h"
  ZLIB_PREFIX=""
fi

APP_NAME="${APP_NAME:-supertux-milestone1}"
ENABLE_SOUND="${ENABLE_SOUND:-0}"
ENABLE_GLES2="${ENABLE_GLES2:-1}"

# ASYNCIFY: optional safety net for residual nested waits (fade/wait_for_event).
# Main path uses emscripten_set_main_loop + st_frame_delay() no-ops.
# Default OFF (ENABLE_ASYNCIFY=0); set enableAsyncify = true in mkApp if needed.
LINK_FLAGS=(
  # Fixed heap: Chrome/WebGL reject ArrayBufferView backed by a *resizable*
  # buffer (WASM memory with ALLOW_MEMORY_GROWTH). SuperTux M1 needs only
  # modest RAM (data ~18MB + textures); 128MB is ample and keeps the buffer
  # non-resizable so TextDecoder + texImage2D work without copies.
  "SHELL:-sINITIAL_MEMORY=134217728"
  "SHELL:-sALLOW_MEMORY_GROWTH=0"
  "SHELL:-sFULL_ES2=1"
  "SHELL:-sMIN_WEBGL_VERSION=1"
  "SHELL:-sMAX_WEBGL_VERSION=2"
  "SHELL:-sFORCE_FILESYSTEM=1"
  "SHELL:-sEXIT_RUNTIME=0"
  # IDBFS JS library (FS.mount(IDBFS, …) for config/saves). Without this,
  # runtime logs "IDBFS is not defined" and persistence is a no-op.
  "SHELL:-lidbfs.js"
  # Canvas resize + C main-loop pause/resume for mk/wasm/shell.html. Comma list (no JS-array
  # quotes) survives CMake separate_arguments(NATIVE_COMMAND).
  "SHELL:-sEXPORTED_FUNCTIONS=_main,_st_emscripten_canvas_resize,_st_emscripten_canvas_native,_emscripten_pause_main_loop,_emscripten_resume_main_loop,_st_emscripten_audio_pause,_st_emscripten_audio_resume"
  "SHELL:-sEXPORTED_RUNTIME_METHODS=ccall,cwrap,FS"
)
if [ "${ENABLE_ASYNCIFY:-0}" = 1 ]; then
  LINK_FLAGS+=("SHELL:-sASYNCIFY=1" "SHELL:-sASYNCIFY_STACK_SIZE=1048576")
  echo "==> ASYNCIFY enabled"
else
  echo "==> ASYNCIFY disabled (default; set enableAsyncify=true in mkApp if a path freezes)"
fi

# Work around TextDecoder rejecting resizable ArrayBuffers (WASM memory with
# ALLOW_MEMORY_GROWTH). Newer browsers throw:
#   Failed to execute 'decode' on 'TextDecoder': The provided ArrayBuffer value must not be resizable
# in UTF8ArrayToString / openat. Emscripten 6+ no longer allows TEXTDECODER=0,
# so patch TextDecoder.decode via --pre-js to copy into a fixed buffer.
TEXTDECODER_FIX="${SRC_DIR}/mk/wasm/js/textdecoder-resizable-fix.js"
if [ -f "$TEXTDECODER_FIX" ]; then
  LINK_FLAGS+=("--pre-js" "$TEXTDECODER_FIX")
  echo "==> TextDecoder resizable-buffer fix: $TEXTDECODER_FIX"
fi

if [ -n "${WASM_SHELL:-}" ] && [ -f "$WASM_SHELL" ]; then
  LINK_FLAGS+=("--shell-file" "$WASM_SHELL")
  echo "==> using HTML shell: $WASM_SHELL"
fi

PRELOAD=()
if [ -n "${DATA_DIR:-}" ] && [ -d "$DATA_DIR" ]; then
  # Mount game assets at /data in the virtual FS; runtime datadir = "/data".
  PRELOAD+=("--preload-file" "${DATA_DIR}@/data")
  echo "==> preloading data/ → /data"
else
  echo "==> no DATA_DIR — building without assets (title will fail at runtime)"
fi

PROJECT_VERSION_FULL="${PROJECT_VERSION_FULL:-}"
if [ -z "$PROJECT_VERSION_FULL" ] && [ -f "$SRC_DIR/VERSION" ]; then
  PROJECT_VERSION_FULL="$(head -1 "$SRC_DIR/VERSION" | tr -d '\r\n')"
fi
echo "==> PROJECT_VERSION_FULL=${PROJECT_VERSION_FULL:-"(unset)"}"

cmake_args=(
  -S "$SRC_DIR"
  -B build
  -DCMAKE_BUILD_TYPE=Release
  -DENABLE_SDL3=ON
  -DENABLE_OPENGL=ON
  -DENABLE_GLES2="$( [ "$ENABLE_GLES2" = 1 ] && echo ON || echo OFF )"
  -DENABLE_SOUND="$( [ "$ENABLE_SOUND" = 1 ] && echo ON || echo OFF )"
  -DDATA_PREFIX="/data"
  -DSDL3_DIR="$SDL_WASM_LIBS/lib/cmake/SDL3"
  -DMEDIA_DIR="$MEDIA_DIR"
  -DEMSCRIPTEN_LINK_FLAGS="${LINK_FLAGS[*]} ${PRELOAD[*]}"
)
if [ -n "$PROJECT_VERSION_FULL" ]; then
  cmake_args+=(-DPROJECT_VERSION_FULL="$PROJECT_VERSION_FULL")
fi
if [ -n "$ZLIB_PREFIX" ] && [ -d "$ZLIB_PREFIX" ]; then
  cmake_args+=(-DZLIB_ROOT="$ZLIB_PREFIX")
fi

echo "==> emcmake configure ${APP_NAME}"
emcmake cmake "${cmake_args[@]}"

verbose=()
if [ "${CMAKE_VERBOSE:-0}" = 1 ]; then
  verbose=(--verbose)
fi

echo "==> cmake --build"
cmake --build build --parallel "${NIX_BUILD_CORES:-${JOBS:-$(nproc)}}" "${verbose[@]}"

# Emscripten names the outputs after the CMake target (supertux-milestone1).
out_base="build/${APP_NAME}"
for ext in html js wasm data; do
  if [ -f "${out_base}.${ext}" ]; then
    cp "${out_base}.${ext}" .
  fi
done
# Older emscripten sometimes writes .js next to a non-suffixed binary.
if [ ! -f "${APP_NAME}.html" ] && [ -f "build/${APP_NAME}" ]; then
  # May already be an html shell from SUFFIX.
  ls -la build/ || true
fi

# Cache-bust the main script tag (locateFile covers .wasm/.data loaded from JS).
# {{{ SCRIPT }}} is expanded by emcc after our shell template, so the src has no query.
cache_v="${GIT_REV:-${PROJECT_VERSION_FULL:-dev}}"
if [ -f "${APP_NAME}.html" ] && [ -n "$cache_v" ]; then
  # Only rewrite the primary app .js reference; leave other scripts alone.
  sed -i "s|src=\"${APP_NAME}\\.js\"|src=\"${APP_NAME}.js?v=${cache_v}\"|g" "${APP_NAME}.html" || true
  echo "==> cache-bust script src with ?v=${cache_v}"
fi

ls -la "${APP_NAME}".* 2>/dev/null || ls -la build/
echo "==> wasm app build finished"
