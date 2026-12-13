# WebAssembly packaging

- **`shell.html`** — Emscripten HTML shell (`{{{ SCRIPT }}}`, `@versionFull@` …).
- **`scripts/build-sdl3.sh`** — static SDL3.
- **`mk/media.cmake`** builds SDL3_image, SDL3_mixer and libxmp with the game.
- **`scripts/build-zlib.sh`**, **`build-app.sh`**, **`serve.sh`**.

Nix glue: `nix/wasm.nix`.

Preferred: `nix build .#supertux-milestone1-wasm`


## Packaging helpers

| Path | Role |
|------|------|
| `mk/wasm/scripts/build-*.sh` | Cross-build SDL3 / image / mixer / zlib / app |
| `mk/wasm/scripts/write-pc.sh` | Emit `.pc` from `mk/wasm/pkgconfig/*.pc.in` |
| `mk/wasm/scripts/install-prefix-tree.sh` | Install `prefix/` into `$OUT`, optionally require libs |
| `mk/wasm/pkgconfig/*.pc.in` | Templates (`@PREFIX@`, `@VERSION@`) |

`nix/wasm.nix` only sets env and calls these scripts; missing libraries fail the build.
