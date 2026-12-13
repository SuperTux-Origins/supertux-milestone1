#!/bin/bash
# Simple launcher next to data/ (non-PortMaster installs).
DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$DIR"
BIN="$DIR/../../bin/supertux-milestone1"
if [ ! -x "$BIN" ]; then BIN="$DIR/supertux-milestone1"; fi
# Without PortMaster control.txt, set SDL_GAMECONTROLLERCONFIG for GO-Super
# or the pad stays joystick-only (see mk/r36s/CROSSCOMPILE.md).
export LD_LIBRARY_PATH="$DIR/../../lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
exec "$BIN" --fullscreen "$@"
