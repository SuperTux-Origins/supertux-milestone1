#!/bin/bash
# SuperTux Milestone 1 — PortMaster launcher for R36S / ArkOS
#
# Sources PortMaster control.txt so SDL_GAMECONTROLLERCONFIG is set.
# Do not rewrite the shebang to a nix store path (device needs /bin/bash).

XDG_DATA_HOME=${XDG_DATA_HOME:-$HOME/.local/share}

if [ -d "/opt/system/Tools/PortMaster/" ]; then
  controlfolder="/opt/system/Tools/PortMaster"
elif [ -d "/opt/tools/PortMaster/" ]; then
  controlfolder="/opt/tools/PortMaster"
elif [ -d "$XDG_DATA_HOME/PortMaster/" ]; then
  controlfolder="$XDG_DATA_HOME/PortMaster"
else
  controlfolder="/roms/ports/PortMaster"
fi

source "$controlfolder/control.txt"
[ -f "${controlfolder}/mod_${CFW_NAME}.txt" ] && source "${controlfolder}/mod_${CFW_NAME}.txt"
get_controls

GAMEDIR="/$directory/ports/supertux-milestone1"
CONFDIR="$GAMEDIR/conf"

mkdir -p "$CONFDIR"
# SD/FAT copies can leave files non-writable for user "ark"
chmod -R u+rwX "$GAMEDIR" 2>/dev/null || true
cd "$GAMEDIR" || exit 1

if [ -w "$GAMEDIR" ]; then
  > "$GAMEDIR/log.txt" 2>/dev/null && exec > >(tee -a "$GAMEDIR/log.txt") 2>&1 || true
fi

export XDG_DATA_HOME="$CONFDIR"
export XDG_CONFIG_HOME="$CONFDIR"
export SDL_GAMECONTROLLERCONFIG="$sdl_controllerconfig"
export LD_LIBRARY_PATH="$GAMEDIR/libs${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"

# Native aarch64 SDL3 gamecontroller input — no gptokeyb needed.
pm_platform_helper "$GAMEDIR/supertux-milestone1" 2>/dev/null || true

# Force on-device data + config dirs (do not use any baked-in install prefix).
./supertux-milestone1 \
  --datadir "$GAMEDIR/data" \
  --userdir "$CONFDIR" \
  --fullscreen \
  "$@"
pm_finish 2>/dev/null || true
