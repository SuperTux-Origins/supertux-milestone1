SuperTux Milestone 1 — R36S / ArkOS (sysroot-linked)
====================================================

Binary: bin/supertux-milestone1
  SDL3 + GLES2, linked against the ArkOS aarch64 sysroot.

Deploy bin/, lib/ and share/ together. Run the launcher under share/supertux-milestone1/.

Controls (important)
--------------------
SDL3 only opens mapped gamepad devices. The R36S GO-Super Gamepad is
often joystick-only unless SDL_GAMECONTROLLERCONFIG is set.

  Preferred: nix build .#supertux-milestone1-r36s-portmaster
  and install under /roms/ports/ (launcher sources PortMaster control.txt).

  Manual: export the GO-Super mapping, then run with -v and confirm
  "[pad] … controller" (not "joystick-only"). See mk/r36s/CROSSCOMPILE.md.
