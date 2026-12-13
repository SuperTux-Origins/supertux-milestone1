# SuperTux Milestone 1 — TODO

Progress tracker for CMake migration and SDL3 port. Update this file as work lands.

**Scope:** make the engine build and run on SDL3; fix crashes and hard failures.
**Not in scope:** gameplay balance, level-design features, UI redesign, or legacy handheld polish. See `AGENTS.md` → Project goals.

## Legend

- `[ ]` pending
- `[~]` in progress
- `[x]` done
- `[!]` blocked / needs decision

---

## Phase 0 — Documentation & inventory

- [x] Document project state (`AGENTS.md`)
- [x] Create this `TODO.md`
- [x] Package the tracked `data/` directory on each target
- [x] Inventory Autotools options (`configure.ac`: debug, gprof, OpenGL, silence, GP2X, 320x240, touchscreen, static)

---

## Phase 1 — CMake build system

Goal: replace Autotools as the supported way to build; default remains **SDL 1.2**.

- [x] Root `CMakeLists.txt` (project, version, options, executable)
- [x] List all engine sources (including optional sound sources)
- [x] Find SDL, SDL_image; optional SDL_mixer; optional OpenGL
- [x] Define `VERSION`, `DATA_PREFIX`, `NOOPENGL` / `NOSOUND` as appropriate
- [x] Install rules for binary + desktop/icon files (data install optional / documented)
- [x] Smoke-compile SDL1 via `nix build` (CMake + platform_sdl1, warnings only; install succeeded with data/)
- [x] Document CMake options in `AGENTS.md` / this file
- [x] Install rules + optional `data/` install when present
- [x] `DATA_PREFIX` cache variable aligned with old `$datadir/supertux-milestone1` idea
- [x] `flake.nix` packages for **SDL1** and **SDL3** (CMake-based) + `devShells`

### CMake options

| Option | Default | Meaning |
|--------|---------|---------|
| `ENABLE_SOUND` | ON | Link mixer; else `-DNOSOUND` |
| `ENABLE_OPENGL` | ON | Allow GL path; else `-DNOOPENGL` |
| `ENABLE_GLES2` | OFF | OpenGL ES 2.0 shader path (`USE_GLES2`); forces OpenGL+SDL3 |
| `ENABLE_SDL3` | ON | Compile `platform_sdl3.cpp` + `USE_SDL3` |
| `DATA_PREFIX` | `${CMAKE_INSTALL_PREFIX}/share/supertux-milestone1` | Compile-time data root |

### Flake packages

| Attribute | Backend |
|-----------|---------|
| `supertux-milestone1-sdl3` / `default` | SDL3 |
| `supertux-milestone1-sdl1` | SDL 1.2 |
| `supertux-milestone1-sdl3-gles2` | SDL3 + OpenGL ES 2.0 |
| `devShells.*` | same attribute names as packages |

Out of scope for initial CMake: GP2X, RES320X240, TSCONTROL, gprof, forced static link.

---

## Phase 2 — Platform abstraction (prepare SDL3 without breaking SDL1)

Goal: one CMake switch (`ENABLE_SDL3`) picks backend implementations; **gameplay code stays free of SDL-version ifdefs**.

### Design

Thin layer in `src/platform*.{h,cpp}`:

1. **Video / window** — init, caption, present, shutdown
2. **Surfaces / images** — still mostly SDL_Surface + IMG_* (shared API shape)
3. **Events / input** — `ST_GetKeyState` helper in `platform_config.h`; further event mapping TBD
4. **Time** — `SDL_GetTicks` / `SDL_Delay` (compatible)
5. **Audio** — still direct mixer for now (SDL1 vs SDL3 mixer headers selected via USE_SDL3)

### Tasks

- [x] Sketch API headers (`platform.h`, `platform_config.h`)
- [x] SDL1 backend: `platform_sdl1.cpp` (SetVideoMode / Flip / GL swap)
- [x] Route `st_video_setup` / `flipscreen` / `updatescreen` through platform
- [x] CMake: `ENABLE_SDL3` selects `platform_sdl1.cpp` vs `platform_sdl3.cpp`
- [x] SDL3 compatibility shims in `platform_config.h` (SDLKey, DisplayFormat*, SetAlpha, GetKeyState, Flip, UpdateRect, EnableKeyRepeat, WM icon)
- [x] Route headers/sources through `platform_config.h` instead of raw `SDL.h`
- [x] `st_set_color_key` helper for colour-key flag differences
- [x] `platform_set_icon` on both backends
- [x] Ensure full game still links on SDL1 (nix build); runtime playtest still manual
- [x] Smoke-compile ENABLE_SDL3=ON — links and installs (nix build .#supertux-milestone1-sdl3  # or .#default / .#supertux-milestone1)
- [x] Event helpers: `st_key_ascii`, `st_event_wheel_up/down`, `st_event_mouse_xy`
- [x] menu.cpp / button.cpp use event helpers (no keysym.unicode / button 4–5)
- [x] Remaining event edge cases: joy hat bits; SDL3 focus-loss releases player keys; menu TEXTINPUT
- [x] Launch SDL3 with game data, load music, and exercise the title menu.

---

## Phase 3 — SDL3 backend

- [x] Make SDL3 the default and keep SDL 1.2 for GP2X and Wiz.
- [x] Build R36S SDL3 with the Eoan arm64 sysroot and package it under libs/.
- [x] Use SDL3 gamepad IDs, window events, texture scaling and mixer tracks.
- [x] Check the title demo and keyboard menus with software and desktop GL.
- [ ] Verify audio, touch and controls on Android and R36S hardware.

- [x] Initial `platform_sdl3.cpp` (window + renderer / GL context)
- [x] Compat layer so most engine files compile against SDL3 headers (shims)
- [x] **Software backbuffer:** own stable `st_backbuffer`; stream to an SDL texture
- [x] SDL3_image / SDL3_mixer: MIX_Init, dedicated music and effect tracks, MIX_Quit
- [x] Menu / slot text input under SDL3: `SDL_StartTextInput`, `SDL_TEXTINPUT` in menu, `st_key_ascii` shift fallback
- [x] Joy hat: menu + worldmap use `SDL_HAT_*` bit flags; menu hat left/right
- [x] OpenGL-on-SDL3: GL attributes + compatibility profile; letterboxed viewport from drawable size
- [x] Fullscreen / present: fullscreen → windowed; software letterbox scale; video re-init falls back instead of exit
- [x] **GLES2 optional path** (`ENABLE_GLES2`): ES 2.0 context, `gles2_renderer` shader quads, texture upload without `GL_UNPACK_ROW_LENGTH` / `GL_RGB10_A2`; desktop immediate-mode GL retained when GLES2 is off
- [ ] Smoke playtest with `data/`: title demo, one level, worldmap, pause menu, options, quit — SDL1, SDL3, and GLES2
- [ ] Joystick/gamepad smoke — see **Phase 8** (all platforms)
- [x] Wire Android APK to GLES2 renderer (default; `USE_GLES2` + `-lGLESv2`; software fallback)

## Phase 3b — Crash / correctness fixes (worth doing)

These are engine bugs that can crash, corrupt timers, or hide bad data. Not gameplay features.

- [x] **`st_get_ticks` while paused** (`timer.cpp`): frozen clock = `st_pause_count - st_pause_ticks` while paused
- [x] **Nested tileset load** (`TileManager::load_tileset`): `replace` flag; nested forms merge without wiping parent tiles
- [x] **`TileManager::get` fallback**: missing ids return null; null-checks in world brick/box and fish water tile
- [x] **CMake OpenGL/GLU link block**: explicit nesting; GLU only for SDL1
- [x] **TSCONTROL:** `old_mouse_y = screen->h` (was `screen->w`)
- [x] **Menu backspace:** do not write before start of empty text field (`delete_character` / `i > 0`)

---

## Phase 4 — Cleanup

- [ ] Remove or gate dead GP2X-only branches **only if** they obstruct the platform layer or SDL3 build
- [ ] Drop Autotools from “supported” docs once CMake+SDL1 is verified
- [x] Single-source `VERSION` file → CMake `PROJECT_VERSION_FULL` / `SUPERTUX_MILESTONE1_VERSION`; flake appends `+g<rev>`
- [ ] Optional: CI compile job (SDL1 and SDL3)
- [x] Gameloop: missing `break` after menu-mode KEYDOWN (fell through to joy start)
- [x] Gameloop: release movement keys on SDL3 focus loss / minimize

---

## Known constraints

- **No `data/` in this tree** — cannot fully playtest without external assets.
- Codebase is pre-C++11 style; platform layer should not force a style rewrite of the entire game.
- SDL3 desktop and WebGL title screens verified. Physical handheld tests remain open.
- Fixed 15-row level height and other Milestone 1 limits are **by design** — do not expand for content reasons.
- Music may leak across transitions (`music_manager` / SDL_mixer lifetime); fix only if it causes crashes or severe resource exhaustion during normal play.

---

## Explicitly out of scope (do not put on this list)

- New gameplay mechanics, enemy behavior changes, scoring tweaks
- Level or worldmap design / new tiles for design reasons
- Camera “feel”, back-scroll polish, UI/UX redesign
- Rewriting the engine in modern C++, or Renderer migration without a crash/SDL3 need
- Supporting or enhancing GP2X / 320×240 / touchscreen unless requested

---

## Completed log

| Date | Item |
|------|------|
| 2026-07-30 | AGENTS.md, TODO.md, initial CMakeLists.txt |
| 2026-07-30 | Platform layer sketch; setup/screen use platform_present |
| 2026-07-30 | flake.nix: CMake builds, `sdl1` + `sdl` packages and devShells |
| 2026-07-30 | SDL compat shims; headers use platform_config; color-key helper |
| 2026-07-30 | Event helpers for text input + mouse wheel; video re-init safety |
| 2026-07-30 | Confirmed SDL1 nix build success; libpng/jpeg in flake; texture return warnings |
| 2026-07-30 | Fix SDL: CaptureScreen, format->alpha, const keystate |
| 2026-07-30 | SDL build success; silence format/fread warnings |
| 2026-07-30 | Harden TileManager/IMG_Init after SDL runtime SEGV |
| 2026-07-31 | Scope: SDL + crash fixes only; filed Phase 3b issues; AGENTS goals section |
| 2026-07-31 | Fix pause ticks; nested tileset merge; tile get null; CMake GL link; SDL backbuffer |
| 2026-07-31 | SDL text input, Mix_Init, joy-hat bits, menu backspace, TSCONTROL mouse y |
| 2026-07-31 | SDL fullscreen fallbacks, letterbox present, GL viewport, safe video re-init |
| 2026-07-31 | Fix KEYDOWN fallthrough; SDL focus-loss key release; VERSION 0.1.4 |
| 2026-07-31 | VERSION file as sole source; CMake/flake/SUPERTUX_MILESTONE1_VERSION |
| 2026-07-31 | Silence -Wformat-truncation in dsubdirs/dfiles (PATH_MAX + path_join) |
| 2026-07-31 | Android APK target: nix/android.nix, android/, SDL+image stb, NOSOUND/NOOPENGL |
| 2026-07-31 | GLES2 renderer: ENABLE_GLES2, gles2_renderer, gl_compat.h; flake gles2 package |
| 2026-07-31 | Android default renderer: GLES2 (Android.mk USE_GLES2, manifest glEsVersion 0x20000) |
| 2026-07-31 | Android menu stuck-DOWN: open (not assumed joystick); menu/joy debug logs; AGENTS diagnose-first |
| 2026-07-31 | Touch→logical letterbox map; no StartTextInput at boot; Android fullscreen theme |

---

## Phase 5 — WebAssembly (Emscripten)

Goal: ship a browser build patterned on the helloworld-fireos reference
(`apk/` in the agent workspace): offline SDL3 static libs, `emcmake` of the
existing CMake tree, `nix run .#supertux-milestone1-wasm` serves over HTTP.

**In scope:** compile + present title/level with SDL3 + GLES2/WebGL; package
`data/` via `--preload-file` when present.  
**Out of scope:** gameplay changes; full mixer/MOD stack on day one; replacing
ASYNCIFY with a perfect main-loop refactor before first paint.

### Design (mirrors `apk/nix/wasm.nix`)

| Piece | Role |
|-------|------|
| `nix/wasm.nix` | `sdlWasmLibs` + `mkApp` + `mkOpenBrowserApp` |
| `mk/wasm/scripts/build-sdl3.sh` | emcmake SDL3 static |
| `nix/scripts/build-wasm-app.sh` | emcmake game; ASYNCIFY + WebGL link flags |
| CMake `SDL3_DIR` / `EMSCRIPTEN` | skip pkg-config system GLES; `.html` suffix |
| Flake | `wasm-sdl-libs`, `supertux-milestone1-wasm` package + app |

Nested loops (`title()`, `GameSession::run()`, `WorldMap::display()`) used
blocking `while` + `SDL_Delay`. Browsers need a single frame callback
(`emscripten_set_main_loop`). **ASYNCIFY is off by default** (`ENABLE_ASYNCIFY=0`);
the frame pump is the supported path. Optional ASYNCIFY remains only as a safety net.

### Tasks

- [x] Add `nix/wasm.nix` + `mk/media.cmake` + `build-wasm-app.sh`
- [x] CMake: `SDL3_DIR`, Emscripten link options, no system GLESv2 on wasm
- [x] Flake packages: `wasm-sdl-libs`, `supertux-milestone1-wasm`
- [x] Flake app: `supertux-milestone1-wasm` (local HTTP server + open browser)
- [x] `nix build .#wasm-sdl-libs` — static `libSDL3.a`
- [x] `nix build .#supertux-milestone1-wasm` — full link OK (html/js/wasm + preloaded .data)
- [x] Runtime datadir on wasm: `/data` preload + `emscripten_prepare_paths`;
      `open_game_file` tries `/data/<rel>` on MEMFS
- [x] First browser smoke: canvas paints (even without full `data/`)
- [x] With `data/`: title screen → start game → one level → quit
- [x] IDBFS for config/saves under `/home/web_user` (survive reload)
- [x] Replace ASYNCIFY with real frame pump (title / session / worldmap / confirm / text)
  - [x] Extract `GameSession::frame()` / `WorldMap::frame()` (busy loops call them)
  - [x] Extract `title_frame()` (+ init/shutdown); `title()` calls the loop
  - [x] Top-level `app_loop` state machine (TITLE / WORLDMAP / SESSION) + `emscripten_set_main_loop`
  - [x] Hand-off from load-game + worldmap enter-level (no nested run/display when `app_loop_active`)
  - [x] Contrib subset levels via `app_request_session(subset, levelnb, ST_GL_PLAY)`
  - [~] Frame remaining dialogs (confirm, credits, high scores, editor)
    - [x] `confirm_dialog_begin/frame/result`
    - [x] `display_text_file_begin/frame/end` (credits / intro)
    - [x] Wire app_loop screens for confirm + credits (no nested calls)
    - [x] High scores frame helpers (`save_hs_begin/frame`)
    - [x] Hide level editor on Emscripten; skip intro under app_loop
  - [x] Drop ASYNCIFY by default (`enableAsyncify = false`); re-enable if residual waits freeze
    - [x] `st_frame_delay()` no-op under `app_loop_active()`
- [x] Wire SDL3_mixer + libxmp into `mk/media.cmake` / `wasm.nix` / flake
  - [ ] Check audible playback in browsers with `enableSound = true`
  - Default app still `enableSound = false` until playtested
- [x] Document `nix build` / `nix run` wasm targets in `AGENTS.md` / README

### Flake attributes (Phase 5)

| Attribute | Meaning |
|-----------|---------|
| `wasm-sdl-libs` | Cached SDL3 static wasm libs |
| `supertux-milestone1-wasm` | package: `.html` / `.js` / `.wasm` (+ `.data` if preloaded) |
| `apps.supertux-milestone1-wasm` | serve package over HTTP and open browser |

### Known blockers

- **No `data/` in thin trees** — preload skipped; runtime will miss assets.
- **Audio** — mixer+libxmp build path wired; default app still `ENABLE_SOUND=OFF` until playtested.
- **C++98 + emscripten** — should work; watch for missing POSIX (`access`, paths).

---

## Phase 6 — Unified frame pump (ASYNCIFY removal parity)

**Goal:** The non-blocking frame architecture used on WASM becomes the shared
code path for all platforms. Desktop busy loops remain as thin wrappers around
the same `frame()` APIs. No reliance on ASYNCIFY for correct behaviour.

**Audit (2026-08-04):** With `ENABLE_ASYNCIFY=0`, interactive shell paths
(title / worldmap / session / confirm / text) are frame-driven and do **not**
freeze. Residual gaps are **skipped wait durations** and **skipped post-level
story text**, not main-loop hangs.

### Architecture (sound under `app_loop`)

| Path | Under WASM `app_loop` | Status |
|------|----------------------|--------|
| Title | `title_frame()` once per tick | OK |
| Worldmap | `get_input` / draw per tick | OK |
| Level play | `GameSession::frame()` per tick (not `run()`) | OK |
| Credits | `app_request_text_scroll` → TEXT screen | OK |
| Delete slot confirm | `app_request_delete_slot` → CONFIRM screen | OK |
| Load / start worldmap | `app_request_worldmap` | OK |
| Enter level from map | `app_request_session` | OK |
| Contrib levels | `app_request_session` | OK |
| Level editor | Not offered on Emscripten | OK |
| Startup intro (`draw_intro`) | Skipped when `app_loop_active()` | OK (no freeze) |

**Guards already in place:** `st_frame_delay()` no-op under `app_loop_active()`;
`wait_for_event()` single-poll under app_loop; blocking wrappers avoided on
main WASM menu paths.

### Residual behaviour gaps (not freezes)

1. **Level intro** — frame-driven `OVERLAY_INTRO` (min 1s / max 3s). Fixed
   playfield blip before intro (`begin_run` + mid-frame `restart_level`).
2. **Game over / result screens** (`drawendscreen`, `drawresultscreen`) —
   same pattern with 2–5 s waits → instant flash.
3. **Worldmap level extro + credits** — native path runs blocking
   `display_text_file` after `session.run()`; WASM `app_finish_session`
   never queues that sequence.
4. **High score name entry** (`save_hs` busy loop) — unused on current WASM
   play path; would freeze if called mid-`app_loop`.
5. **Native-only busy loops** — safe if never entered under Emscripten main:
   `GameSession::run()`, `title()`, `confirm_dialog()`, `display_text_file()`,
   `leveleditor()`, `high_scores` wrapper.
6. **`fadeout()`** — one frame of “Loading…”; fine without ASYNCIFY.
7. **Demo level in title** — frame-based, no nested `run()` — OK.

### Freeze risk

| Risk | Severity |
|------|----------|
| Main title / map / play / credits / confirm | **Low** — frame-driven |
| Accidental `confirm_dialog` / `display_text_file` / `save_hs` / `session.run()` while `app_loop_active()` | **High if triggered** — avoided on menu paths |
| Level intro / game-over **duration** | Behaviour gap, not a freeze |
| Worldmap end **extro/credits** | Missing feature on WASM, not a freeze |

### Tasks

- [x] Frame-based **level intro** (timer + input skip; works under app_loop and desktop `run()`)
- [x] Frame-based **game-over / result** overlays (same pattern as intro)
- [x] On session finish in `app_loop`, if level has `extro_filename`, queue
      `app_request_text_scroll` (then credits) instead of dropping them
- [x] Shared frame pump on desktop (`app_run` + `app_frame`; same state machine as wasm)
- [x] Guard blocking wrappers under `app_loop_active()` (`save_hs`, `confirm_dialog`, `display_text_file`)
- [x] Keep OpenGL forced on WASM; leave ASYNCIFY **off** by default
- [x] Document unified loop in `AGENTS.md`

### Freeze risk summary (policy)

Diagnose before fixing; do not re-enable ASYNCIFY for parity. Prefer timer +
`APP_SCREEN_*` / session overlay states. ASYNCIFY is a last-resort safety net only.

---

## Phase 7 — Display / input polish (desktop + wasm)

Work landed while unifying the frame pump; keep checked as regressions are found.

- [x] Resizable SDL3 window; letterbox scale of fixed 640×480 (aspect preserved)
- [x] Desktop OpenGL: offscreen 640×480 FBO + single letterbox present (same model as GLES2)
- [x] Software present: SDL_Renderer only (no GetWindowSurface mix); Smooth graphics via scale mode
- [x] Options **Smooth graphics** (`use_texture_filtering`, config `texture_filter`) — GL sprites + frame upscale + software renderer
- [x] Fix OpenGL option toggle double-free (`platform_video_shutdown` must not key off flipped `use_gl`)
- [x] Wasm HTML fullscreen: hide page chrome so canvas is not cropped; Esc still exits browser FS
- [x] Menu keys: F1 and Tab act like Esc (browser FS steals Esc)
- [x] Android NDK: build `app_loop.cpp`; fix `use_texture_filtering` linkage in `gles2_renderer.cpp`

---

## Phase 8 — Joystick / gamepad support

**Status:** SDL3 uses `SDL_Gamepad`; SDL1 keeps classic `SDL_Joystick`. Dual-event residual (JOY* + CONTROLLER*) is handled so raw JOYBUTTON cannot blind-HIT menus and in-level JOYHAT works as a d-pad fallback.

| Mechanism | Present? | Notes |
|-----------|----------|--------|
| SDL3 `SDL_Gamepad` | **Yes** | Standard mapping; `game_controller` global; hot-plug add/remove |
| SDL1 `SDL_Joystick` | **Yes** | Axes/buttons + Options “Joystick Setup” (when a stick is open) |
| Start/Back → pause/menu | Yes | GameController Start/Back; SDL1 start button |
| In-level + worldmap | Yes | Controller events (SDL3) / JOY* (SDL1) |
| Options remap | Yes | SDL1 Joystick Setup; SDL3 Gamepad Setup (buttons + analog dead zone) |
| Dual movement | Yes | D-Pad buttons (remappable) + LEFTX/LEFTY analog (dead zone) |
| Analog dead zone | Yes | `gamecontroller_keymap.analog_dead_zone` (default 16000), Left/Right in menu |
| Wasm / Android physical pad | **Smoke-test** | Same GameController path when the OS exposes a mapped pad |

### Tasks

- [x] SDL3: `SDL_Gamepad` init/open; session + worldmap event mapping; hot-plug
- [x] SDL1: keep joystick path; show **Joystick Setup** in Options when a stick is open
- [x] SDL3 Gamepad Setup: D-Pad vs analog movement sections; configurable analog dead zone
- [x] Keyboard can navigate Joystick/Gamepad Setup (arrows/Enter; device binds fields)
- [ ] Document observed behaviour after smoke tests (this section)
- [ ] **Desktop Linux (SDL3):** plug in a pad — move, jump, action, start/pause on title, worldmap, and in-level
- [ ] **Desktop Linux (SDL1):** same smoke if a stick is available
- [ ] **Desktop GLES2 build:** same as SDL3
- [ ] **Windows (MinGW packages):** same smoke with an XInput/DirectInput pad
- [ ] **Android:** physical Bluetooth/USB gamepad (not only on-screen touch controls)
- [ ] **Wasm:** browser gamepad (Chrome/Firefox); note if SDL never sees axes without extra flags
- [ ] Confirm Options joystick setup menus are reachable and persist to config on non-GP2X builds
- [ ] Hot-plug: open/close joystick on add/remove if smoke tests show “plugin after start” fails

---

| Date | Item |
|------|------|
| 2026-08-05 | Central st_filter_event (gamepad hot-plug + touch/menu) for all main PollEvent pumps |
| 2026-08-05 | SDL GameController picker GUI (Options → Gamepad Setup → Select Controller) |
| 2026-08-05 | SDL gamepad: stop residual JOYBUTTON menu HIT; JOYHAT fallback in-level/worldmap; ignore raw JOY when controller open |
| 2026-08-04 | Gamepad menu: Analog submenu; stick nav uses dead zone + edge detect (ignore raw JOYAXIS) |
| 2026-08-04 | Gamepad: D-Pad + analog movement sections, analog dead zone, keyboard nav in setup |
| 2026-08-04 | Phase 7 display polish; Phase 8 joystick/gamepad inventory + smoke-test matrix |
| 2026-08-04 | ASYNCIFY removal audit → Phase 6; frame intro/end; unified app_run desktop+wasm |
| 2026-08-03 | Phase 5 scaffold: wasm.nix, scripts, CMake EMSCRIPTEN/SDL_ROOT, flake targets |
| 2026-08-03 | Emscripten datadir/userdir + open_game_file /data; SDL wasm install prefix |
| 2026-08-03 | Fix wasm SDL_image: pass SDL_LIBRARY/INCLUDE_DIR to PrivateSDL finder |
| 2026-08-03 | First successful `nix build .#supertux-milestone1-wasm` (zlib via emconfigure; ASYNCIFY; data preload) |
| 2026-08-03 | IDBFS mount + sync on startup / saveconfig / worldmap savegame |
| 2026-08-03 | Extract GameSession::frame + WorldMap::frame (ASYNCIFY exit path) |
| 2026-08-03 | Extract title_frame / title_init / title_shutdown |
| 2026-08-03 | app_loop: Emscripten TITLE/WORLDMAP/SESSION state machine + main_loop |
| 2026-08-03 | Split wasm zlib into flake output `wasm-zlib-libs` |
| 2026-08-03 | app_request_session(subset, levelnb, mode); contrib subset non-blocking |
| 2026-08-03 | Extract confirm_dialog + display_text_file frame helpers |
| 2026-08-03 | Emscripten: no level editor menu; skip intro; save_hs frames |
| 2026-08-03 | st_frame_delay; optional ENABLE_ASYNCIFY=0 for wasm link |
| 2026-08-03 | ASYNCIFY off by default (mkApp enableAsyncify=false) |
| 2026-08-03 | Custom wasm HTML shell; non-blocking wait_for_event/fade under app_loop |
| 2026-08-03 | IDBFS syncfs without Asyncify.handleSleep (ASYNCIFY-off safe) |
| 2026-08-03 | Wasm SDL_mixer + libxmp in build-wasm-sdl-libs; flake wires sources; CMake links libxmp |

---

### Scene fades (Phase 6)

- [x] Frame-driven black fade (`app_fade_*`) under app_loop (desktop + WASM)
- [x] Worldmap ↔ level session: fade out before switch, fade in on arrival
- [x] Session exit → map/title: fade out last frame, fade in destination
- [x] Title → worldmap/session and story-text → worldmap: fade out/in
- [x] Legacy `fade()` / `fadeout()` kick frame-driven path when `app_loop_active()`
- [ ] Optional: image-based fade (historic `fade(surface,…)`) as multi-frame overlay

## GP2X / Wiz cross-compile (Open2x / OpenWiz)

Primary reason SDL 1.2 remains supported. Details: `mk/gp2x/CROSSCOMPILE.md`.

- [x] Document Open2x / OpenWiz toolchains, libs, soft-float, packaging
- [x] CMake `ENABLE_GP2X` / `ENABLE_RES320X240` + force SDL1 / no GL
- [x] `OPEN2X_ROOT` / `OPENWIZ_ROOT` SDL 1.2 sysroot discovery
- [x] Toolchain files `mk/gp2x/toolchain-open2x.cmake`, `toolchain-openwiz.cmake`
- [x] Nix flake target `supertux-milestone1-gp2x` (Open2x toolchain + libpack fetch)
- [x] CMake/Open2x link order (shared SDL preferred; static .gpe optional)
- [x] GP2X JoystickKeymap: x/y/dead_zone for shared menu/config paths
- [ ] Device smoke test on real GP2X hardware
- [ ] Optional static `.gpe` link recipe (lib order: image, SDL, png, jpeg, z, pthread, m)
- [ ] Optional mikmod when `ENABLE_SOUND=ON` under `GP2X`
- [ ] Nix package gated on toolchain path (optional)

---


---

## Media / packaging art

PortMaster and store listings. Title menu capture is already wired; remaining shots are optional polish.

**Done**
- [x] Title-screen screenshot (640×480) → `mk/r36s/portmaster/screenshot.png` + `media/title-screen.png` (PortMaster `screenshot.png` / `cover.png`, ES `gameinfo.xml`)
- [x] Project logo/icon → `supertux-milestone1.png` (flake branding; not used as PortMaster cover anymore)
- [x] In-game window icon → `data/images/icon.png` (runtime)
- [x] Android launcher mipmaps → `mk/android/app/res/mipmap-*/ic_launcher.png`

**Still wanted**
- [ ] In-level **gameplay** screenshot (640×480 preferred) — Tux mid-action; better PortMaster/catalog “action” art than the menu alone
- [ ] **Worldmap** screenshot (640×480) — optional second gallery / README image
- [ ] Square **app icon** 512×512 (or 256×256) — Flathub / other stores if we publish there
- [ ] GitHub / OpenGraph **banner** (~1280×640) — social preview for the repo
- [ ] Optional: separate PortMaster **cover** vs **screenshot** (currently one image fills both)

**Not needed for current flake targets:** GP2X-specific art, wasm-specific art, Windows `.ico` (uses in-game icon).


## Robustness audit (SEGFAULT / error handling)

From in-depth code audit. Goal: no SIGSEGV on corrupt/missing data in release (NDEBUG).

### Critical
- [x] Shared lisp root helper (`lisp_expect_symbol_root` / `lisp_element_symbol`)
- [x] Harden `worldmap.cpp` tile/map loaders (no bare `lisp_symbol(lisp_car(...))`)
- [x] Harden `tile.cpp` tileset loader (same)
- [x] Harden `configfile.cpp` — type checks, always `fclose` + `lisp_free` on error paths
- [x] Worldmap `TileManager::get` — range check + null-safe (no assert-only)
- [x] `anim_speed <= 0` guard in `Tile::draw` / `draw_stretched`

### High
- [x] Reject `width <= 0` (and absurd upper bound) in `Level::load`
- [x] Clamp world draw tile indices to valid `[0, width)` / `y ∈ [0,15)`
- [x] Menu `MN_CONTROLFIELD` bind: null-check `int_p` before write

### Medium / follow-up
- [x] Replace tileset/worldmap `assert(0)` on wrong root with log + soft fail or `st_abort`
- [x] Optional: `GameSession` soft-fail on bad level instead of process exit mid-play
