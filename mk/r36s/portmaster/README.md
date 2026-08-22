## SuperTux Milestone 1 (R36S / ArkOS)

Native **aarch64** build linked against the ArkOS sysroot (SDL2 + GLES2).

### Install

1. Copy `SuperTux Milestone 1.sh` and the `supertux-milestone1/` directory to `/roms/ports/` on the device, **or**
2. Zip this folder and place the zip in `ports/PortMaster/autoinstall/`, then open PortMaster once.

### Controls (required)

This build uses **SDL2 GameController** only. The R36S built-in **GO-Super
Gamepad** does not expose a mapping by default when the binary is started
outside PortMaster; you will see:

    Warning: Joystick(s) present but none have a gamecontroller mapping.

**This PortMaster launcher** sources `control.txt` (`get_controls`) so
`SDL_GAMECONTROLLERCONFIG` is set for the device. Launch via EmulationStation
**Ports** (or the `.sh` script), not by running the binary alone over SSH
without that env.

If you must run the binary directly, export a GO-Super mapping first (see
`mk/r36s/CROSSCOMPILE.md`) and use `-v` until the log shows
`[pad] … controller "GO-Super Gamepad"`.

In-game defaults: D-pad / left stick move, **A** jump, **B** run/fire, **Start** menu.

### Credits

Thanks to the SuperTux developers and the PortMaster / ArkOS communities.
