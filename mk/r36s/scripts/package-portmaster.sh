#!/usr/bin/env bash
# Assemble a PortMaster-ready tree for SuperTux Milestone 1 (R36S / ArkOS).
#
# Usable from Nix (nix/r36s.nix) or a plain shell after a cross build:
#
#   R36S_PKG=/path/to/r36s-prefix \
#   OUT=/path/to/out \
#   VERSION=0.1.5-dev+gabcdef \
#   SCREENSHOT_SRC=/path/to/mk/r36s/portmaster/screenshot.png \
#   PORTMASTER_SRC=/path/to/mk/r36s/portmaster \
#   ./package-portmaster.sh
#
# Required env:
#   R36S_PKG        - prefix with lib/libSDL3.so.0, bin/supertux-milestone1 and share/supertux-milestone1/
#   OUT             - output directory (created)
#   VERSION         - version string (substituted into port.json)
#   SCREENSHOT_SRC  - PNG used as screenshot.png / cover.png (must exist)
#   PORTMASTER_SRC  - directory with launcher, templates, README, licenses/
#
# Optional:
#   PORT_DIR_NAME   - default: supertux-milestone1
#   SCRIPT_NAME     - default: SuperTux Milestone 1.sh
set -euo pipefail

: "${R36S_PKG:?error: R36S_PKG must point at the R36S package prefix}"
: "${OUT:?error: OUT must be set to the output directory}"
: "${VERSION:?error: VERSION must be set (e.g. 0.1.5-dev+gabcdef)}"
: "${SCREENSHOT_SRC:?error: SCREENSHOT_SRC must point at a PNG cover image}"
: "${PORTMASTER_SRC:?error: PORTMASTER_SRC must point at mk/r36s/portmaster}"

PORT_DIR_NAME="${PORT_DIR_NAME:-supertux-milestone1}"
SCRIPT_NAME="${SCRIPT_NAME:-SuperTux Milestone 1.sh}"

BIN="$R36S_PKG/bin/supertux-milestone1"
DATA_SRC="$R36S_PKG/share/supertux-milestone1"
LAUNCHER_SRC="$PORTMASTER_SRC/$SCRIPT_NAME"
PORT_JSON_IN="$PORTMASTER_SRC/port.json.in"
GAMEINFO_IN="$PORTMASTER_SRC/gameinfo.xml.in"

if [ ! -x "$BIN" ] && [ ! -f "$BIN" ]; then
  echo "error: binary not found: $BIN" >&2
  exit 1
fi
if [ ! -d "$DATA_SRC" ]; then
  echo "error: game data not found: $DATA_SRC" >&2
  exit 1
fi
if [ ! -f "$SCREENSHOT_SRC" ]; then
  echo "error: screenshot PNG not found: $SCREENSHOT_SRC" >&2
  exit 1
fi
if [ ! -d "$PORTMASTER_SRC" ]; then
  echo "error: PortMaster asset dir not found: $PORTMASTER_SRC" >&2
  exit 1
fi
if [ ! -f "$LAUNCHER_SRC" ]; then
  echo "error: launcher not found: $LAUNCHER_SRC" >&2
  exit 1
fi
if [ ! -f "$PORT_JSON_IN" ]; then
  echo "error: port.json template not found: $PORT_JSON_IN" >&2
  exit 1
fi
if [ ! -f "$GAMEINFO_IN" ]; then
  echo "error: gameinfo.xml template not found: $GAMEINFO_IN" >&2
  exit 1
fi

root="$OUT"
gamedir="$root/$PORT_DIR_NAME"
mkdir -p "$gamedir/data" "$gamedir/licenses" "$gamedir/conf"

install -m755 "$BIN" "$gamedir/supertux-milestone1"

# Game data (CMake DATA_PREFIX was share/supertux-milestone1).
cp -a "$DATA_SRC/." "$gamedir/data/"
install -Dm755 "$R36S_PKG/lib/libSDL3.so.0" "$gamedir/libs/libSDL3.so.0"
chmod -R u+w "$gamedir/data" || true
rm -f "$gamedir/data/supertux-milestone1.sh" \
      "$gamedir/data/README-R36S.txt" 2>/dev/null || true

# Cover / screenshot — required; no silent placeholder.
cp -f "$SCREENSHOT_SRC" "$root/screenshot.png"
cp -f "$SCREENSHOT_SRC" "$root/cover.png"
cp -f "$SCREENSHOT_SRC" "$gamedir/cover.png"

# Static PortMaster metadata and launcher
cp -f "$PORTMASTER_SRC/licenses/README.txt" "$gamedir/licenses/README.txt"
cp -f "$LAUNCHER_SRC" "$root/$SCRIPT_NAME"
chmod +x "$root/$SCRIPT_NAME"
cp -f "$PORTMASTER_SRC/README.md" "$root/README.md"

# Templates: substitute version / launcher / port dir / title
TITLE="${TITLE:-SuperTux Milestone 1}"
subst() {
  sed -e "s|@VERSION@|${VERSION}|g" \
      -e "s|@SCRIPT_NAME@|${SCRIPT_NAME}|g" \
      -e "s|@PORT_DIR_NAME@|${PORT_DIR_NAME}|g" \
      -e "s|@TITLE@|${TITLE}|g" \
      "$1" > "$2"
}
subst "$PORT_JSON_IN" "$root/port.json"
subst "$GAMEINFO_IN" "$root/gameinfo.xml"

echo "==> PortMaster tree ready under $OUT"
