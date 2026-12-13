## SuperTux Milestone 1 (R36S / ArkOS)

Native **aarch64** build linked against the ArkOS sysroot (SDL3 + GLES2).

### Install

1. Copy `SuperTux Milestone 1.sh` and the `supertux-milestone1/` directory to `/roms/ports/` on the device, **or**
2. Zip this folder and place the zip in `ports/PortMaster/autoinstall/`, then open PortMaster once.

### Controls (required)

This build uses SDL3 gamepads. The built-in GO-Super pad needs a mapping.
The launcher adds the bundled SDL3 library in `libs/` to `LD_LIBRARY_PATH`.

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
