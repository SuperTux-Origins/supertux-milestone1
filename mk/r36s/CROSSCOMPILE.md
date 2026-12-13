# Cross-compiling SuperTux Milestone 1 for R36S (ArkOS)

**Target hardware:** R36S handheld — Rockchip **RK3326** (4× Cortex-A35), **640×480** panel, Mali-G31 GPU.  
**Typical firmware:** [ArkOS](https://github.com/christianhaitian/arkos) (and community R36S images / dArkOS). ArkOS is a **modified Ubuntu 19.10 (eoan)** userspace for Rockchip handhelds, with **both aarch64 and armhf** library trees.

Game logical resolution is already **640×480** (`ST_SCREEN_W` / `ST_SCREEN_H`). Do **not** enable `RES320X240` / `ENABLE_GP2X` for this device.

| Setting | Value |
|---------|--------|
| Backend | **SDL3** (`ENABLE_SDL3=ON`) |
| Renderer | **GLES2** (`ENABLE_GLES2=ON`) — Mali-G31 / libmali or Panfrost |
| Sound | SDL3_mixer when available (`ENABLE_SOUND=ON`) |
| ABI (preferred) | **aarch64-linux-gnu** |
| ABI (PortMaster-style) | **arm-linux-gnueabihf** (optional second package) |

---

## Device build

    nix build .#arkos-sysroot
    nix build .#supertux-milestone1-r36s
    nix build .#supertux-milestone1-r36s-portmaster
    nix build .#supertux-milestone1-r36s-portmaster-zip

Copy the ZIP to `ports/PortMaster/autoinstall/` or copy the PortMaster
tree to `/roms/ports/`.

`nix/r36s.nix` assembles an arm64 sysroot from hash-pinned Ubuntu Eoan
packages on old-releases.ubuntu.com. The compiler wrappers use the
Eoan glibc and GCC 9 C++ runtime so the executable can run on ArkOS.
No device dump or prebuilt sysroot tarball is needed.

SDL3 is built against the same sysroot with KMSDRM, EGL/GLES, ALSA and
evdev support. The PortMaster launcher adds the packaged `libs/` to
`LD_LIBRARY_PATH`. The library is a regular file named `libSDL3.so.0`
so it works on FAT. The device supplies its own graphics drivers.
SDL3_image, SDL3_mixer and libxmp are linked statically into the game.
The standalone prefix has `bin/`, `lib/` and `share/`. Keep them together.

For manual builds the CMake toolchain files expect a target sysroot
with development files for SDL3, SDL3_image and SDL3_mixer already
installed. The flake supplies these separately.

### Controls (required)

The SDL3 build only accepts **SDL gamepad** devices, not raw joysticks.
The R36S built-in pad (**GO-Super Gamepad**, vendor `0x484b` / product `0x1100`)
needs a gamepad mapping. Check the device list with `-v`.

**PortMaster path (recommended):** the packaged launcher sources
`control.txt` via `get_controls`, which sets `SDL_GAMECONTROLLERCONFIG` for
the current CFW/device (including GO-Super on R36S).

**Manual / SSH launch:** export a mapping before starting the binary, e.g.:

```bash
export SDL_GAMECONTROLLERCONFIG="190000004b4800000011000000010000,GO-Super Gamepad,a:b0,b:b1,back:b12,dpdown:b9,dpleft:b10,dpright:b11,dpup:b8,guide:b16,leftshoulder:b4,leftstick:b14,lefttrigger:b6,leftx:a0,lefty:a1,rightshoulder:b5,rightstick:b15,righttrigger:b7,rightx:a2,righty:a3,start:b13,x:b3,y:b2,platform:Linux,"
LD_LIBRARY_PATH="$PWD/libs" ./supertux-milestone1 --fullscreen -v
```

Confirm with `-v`: look for `[pad] … controller "GO-Super Gamepad"` (not
`joystick-only`). Defaults: A jump, B run/fire, Start menu, D-pad/stick move.

Do **not** rely on the system `gamecontrollerdb` alone when launching outside
PortMaster — many ArkOS sessions only inject the mapping through PortMaster’s
`control.txt`.

---

## Packaging scripts (Nix + plain shell)

PortMaster / share packaging is **not** embedded as heredocs in `nix/r36s.nix`.

| Path | Role |
|------|------|
| `mk/r36s/scripts/package-r36s-share.sh` | README + simple launcher into `share/supertux-milestone1/` |
| `mk/r36s/scripts/package-portmaster.sh` | PortMaster tree under `OUT/` |
| `mk/r36s/scripts/zip-portmaster.sh` | Versioned autoinstall zip |
| `mk/r36s/portmaster/` | Launcher, `port.json.in`, `gameinfo.xml`, README, licenses |
| `mk/r36s/README-R36S.txt`, `supertux-milestone1.sh` | Non-PortMaster share extras |

`SCREENSHOT_SRC` (flake: `./mk/r36s/portmaster/screenshot.png`) is **required** — missing
file fails the build (no 1×1 PNG placeholder).

Example outside Nix (after a sysroot-linked install prefix exists):

```bash
export R36S_PKG=/path/to/r36s-prefix
export OUT=/tmp/portmaster-out
export VERSION=0.1.5-dev+gabcdef
export SCREENSHOT_SRC=./mk/r36s/portmaster/screenshot.png
export PORTMASTER_SRC=./mk/r36s/portmaster
./mk/r36s/scripts/package-portmaster.sh
./mk/r36s/scripts/zip-portmaster.sh   # needs PORTMASTER_TREE=$OUT
```

---
