# WebAssembly / Emscripten library and app packaging.
#
# Build steps live in mk/wasm/scripts/*.sh; pkg-config stubs in
# mk/wasm/pkgconfig/*.pc.in. This module only wires sources and env vars.
#
# Usage (from flake):
#   wasm = import ./nix/wasm.nix { inherit pkgs sdlSrc …; };
#   wasm.mkApp { … }
{ pkgs
, sdlSrc
, sdlVersion
, sdlImageSrc ? null
, sdlMixerSrc ? null
, libxmpSrc ? null
}:

let
  lib = pkgs.lib;
  pcDir = ../mk/wasm/pkgconfig;
  writePc = ../mk/wasm/scripts/write-pc.sh;
  installTree = ../mk/wasm/scripts/install-prefix-tree.sh;

  # --- SDL2 only -----------------------------------------------------------
  sdl2WasmLibs = pkgs.stdenv.mkDerivation {
    pname = "sdl2-wasm";
    version = sdlVersion;
    dontUnpack = true;
    dontConfigure = true;
    dontUseCmakeConfigure = true;
    nativeBuildInputs = [ pkgs.emscripten pkgs.cmake pkgs.python3 ];
    env = {
      SDL_SRC = "${sdlSrc}";
    };
    buildPhase = ''
      runHook preBuild
      bash ${../mk/wasm/scripts/build-sdl2.sh}
      runHook postBuild
    '';
    installPhase = ''
      runHook preInstall
      export OUT="$out"
      export REQUIRE_LIBS="libSDL2.a"
      bash ${installTree}
      if [ ! -f "$out/lib/libSDL2.a" ] && [ -d SDL2-src/include ]; then
        mkdir -p "$out/include"
        cp -a SDL2-src/include/. "$out/include/"
      fi
      if [ ! -f "$out/lib/libSDL2.a" ]; then
        echo "error: libSDL2.a missing after wasm SDL2 build" >&2
        exit 1
      fi
      OUT="$out" VERSION="${sdlVersion}" \
        TEMPLATE="${pcDir}/sdl2.pc.in" \
        DEST="$out/lib/pkgconfig/sdl2.pc" \
        bash ${writePc}
      runHook postInstall
    '';
  };

  # --- SDL2_image (depends on sdl2WasmLibs) --------------------------------
  sdl2Image = if sdlImageSrc == null then null else pkgs.stdenv.mkDerivation {
      pname = "sdl2-image-wasm";
      version = "2.8.2";
      dontUnpack = true;
      dontConfigure = true;
      dontUseCmakeConfigure = true;
      nativeBuildInputs = [ pkgs.emscripten pkgs.cmake pkgs.python3 ];
      env = {
        SDL_PREFIX = "${sdl2WasmLibs}";
        SDL_IMAGE_SRC = "${sdlImageSrc}";
      };
      buildPhase = ''
        runHook preBuild
        bash ${../mk/wasm/scripts/build-sdl2-image.sh}
        runHook postBuild
      '';
      installPhase = ''
        runHook preInstall
        export OUT="$out"
        export REQUIRE_LIBS="libSDL2_image.a"
        bash ${installTree}
        # Image prefix may have copied SDL2; keep only image artifacts.
        rm -f "$out/lib/libSDL2.a" "$out/lib/libSDL2main.a" 2>/dev/null || true
        if [ ! -f "$out/lib/libSDL2_image.a" ]; then
          echo "error: libSDL2_image.a missing after wasm SDL2_image build" >&2
          exit 1
        fi
        OUT="$out" VERSION="2.8.2" \
          TEMPLATE="${pcDir}/SDL2_image.pc.in" \
          DEST="$out/lib/pkgconfig/SDL2_image.pc" \
          bash ${writePc}
        runHook postInstall
      '';
    };

  # --- SDL2_mixer + libxmp (depends on sdl2WasmLibs) -----------------------
  sdl2Mixer = if sdlMixerSrc == null then null else pkgs.stdenv.mkDerivation {
      pname = "sdl2-mixer-wasm";
      version = "2.8.0";
      dontUnpack = true;
      dontConfigure = true;
      dontUseCmakeConfigure = true;
      nativeBuildInputs = [ pkgs.emscripten pkgs.cmake pkgs.python3 ];
      env = {
        SDL_PREFIX = "${sdl2WasmLibs}";
        SDL_MIXER_SRC = "${sdlMixerSrc}";
      } // lib.optionalAttrs (libxmpSrc != null) {
        LIBXMP_SRC = "${libxmpSrc}";
      };
      buildPhase = ''
        runHook preBuild
        bash ${../mk/wasm/scripts/build-sdl2-mixer.sh}
        runHook postBuild
      '';
      installPhase = ''
        runHook preInstall
        export OUT="$out"
        export REQUIRE_LIBS="libSDL2_mixer.a"
        bash ${installTree}
        rm -f "$out/lib/libSDL2.a" "$out/lib/libSDL2main.a" 2>/dev/null || true
        if [ ! -f "$out/lib/libSDL2_mixer.a" ]; then
          echo "error: libSDL2_mixer.a missing after wasm SDL2_mixer build" >&2
          exit 1
        fi
        # libxmp is optional (MOD path); pull it in if the mixer build produced it.
        if [ ! -f "$out/lib/libxmp.a" ]; then
          found=$(find . -name 'libxmp.a' -type f 2>/dev/null | head -1 || true)
          if [ -n "$found" ]; then
            cp -f "$found" "$out/lib/libxmp.a"
          fi
        fi
        OUT="$out" VERSION="2.8.0" \
          TEMPLATE="${pcDir}/SDL2_mixer.pc.in" \
          DEST="$out/lib/pkgconfig/SDL2_mixer.pc" \
          bash ${writePc}
        if [ -f "$out/lib/libxmp.a" ]; then
          # Link xmp when present (template has -lSDL2_mixer only).
          sed -i 's|-lSDL2_mixer|-lSDL2_mixer -lxmp|' "$out/lib/pkgconfig/SDL2_mixer.pc"
          OUT="$out" VERSION="4.6.0" \
            TEMPLATE="${pcDir}/libxmp.pc.in" \
            DEST="$out/lib/pkgconfig/libxmp.pc" \
            bash ${writePc}
        fi
        runHook postInstall
      '';
    };

  # Combined prefix for the game (and legacy attribute name).
  sdlWasmLibs = pkgs.symlinkJoin {
    name = "sdl2-wasm-libs-${sdlVersion}";
    paths =
      [ sdl2WasmLibs ]
      ++ lib.optional (sdl2Image != null) sdl2Image
      ++ lib.optional (sdl2Mixer != null) sdl2Mixer;
  };

  # Static zlib for wasm (lispreader / .gz levels). Offline — no -sUSE_ZLIB port.
  zlibWasmLibs = pkgs.stdenv.mkDerivation {
    pname = "zlib-wasm-libs";
    version = pkgs.zlib.version;

    dontUnpack = true;
    dontConfigure = true;
    nativeBuildInputs = [ pkgs.emscripten ];

    env = {
      ZLIB_SRC = "${pkgs.zlib.src}";
    };

    buildPhase = ''
      runHook preBuild
      bash ${../mk/wasm/scripts/build-zlib.sh}
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      export OUT="$out"
      export REQUIRE_LIBS="libz.a"
      bash ${installTree}
      if [ ! -f "$out/lib/libz.a" ]; then
        echo "error: libz.a missing after wasm zlib build" >&2
        exit 1
      fi
      OUT="$out" VERSION="${pkgs.zlib.version}" \
        TEMPLATE="${pcDir}/zlib.pc.in" \
        DEST="$out/lib/pkgconfig/zlib.pc" \
        bash ${writePc}
      runHook postInstall
    '';

    meta = with pkgs.lib; {
      description = "Static zlib built for wasm32-emscripten";
      license = licenses.zlib;
      platforms = platforms.linux;
    };
  };

  mkApp = {
    srcDir
  , appName
  , versionFull
  , dataDir ? null
  , enableSound ? false
  , enableGles2 ? true
  , enableAsyncify ? false
  , gitRev ? ""
  , sourceUrl ? ""
  , shell ? ../mk/wasm/shell.html
  }:
    let
      _ = { inherit gitRev sourceUrl; };
    in
    pkgs.stdenv.mkDerivation {
      pname = "${appName}-wasm";
      version = versionFull;

      dontUnpack = true;
      dontConfigure = true;
      dontUseCmakeConfigure = true;
      nativeBuildInputs = [ pkgs.emscripten pkgs.cmake pkgs.python3 pkgs.pkg-config ];

      env = {
        APP_NAME = appName;
        SRC_DIR = "${srcDir}";
        SDL_WASM_LIBS = sdlWasmLibs;
        ENABLE_SOUND = if enableSound then "1" else "0";
        ENABLE_GLES2 = if enableGles2 then "1" else "0";
        ENABLE_ASYNCIFY = if enableAsyncify then "1" else "0";
        PROJECT_VERSION_FULL = versionFull;
        GIT_REV = gitRev;
        WASM_SHELL = "${shell}";
        PKG_CONFIG_PATH = "${sdlWasmLibs}/lib/pkgconfig";
        ZLIB_WASM_LIBS = zlibWasmLibs;
      } // pkgs.lib.optionalAttrs (dataDir != null) {
        DATA_DIR = "${dataDir}";
      };

      buildPhase = ''
        runHook preBuild
        export EM_PKG_CONFIG_PATH="${sdlWasmLibs}/lib/pkgconfig"
        export PKG_CONFIG_PATH="${sdlWasmLibs}/lib/pkgconfig''${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}"
        bash ${../mk/wasm/scripts/build-app.sh}
        runHook postBuild
      '';

      installPhase = ''
        set -euo pipefail
        mkdir -p $out
        for f in ${appName}.html ${appName}.js ${appName}.wasm ${appName}.data; do
          if [ -f "$f" ]; then cp "$f" $out/; fi
        done
        if [ ! -f $out/${appName}.html ]; then
          find build -maxdepth 1 -type f \( -name '*.html' -o -name '*.js' -o -name '*.wasm' -o -name '*.data' \) \
            -exec cp {} $out/ \; || true
        fi
        if [ ! -f $out/${appName}.html ]; then
          echo "error: wasm app HTML missing ($out/${appName}.html)" >&2
          ls -la . build 2>/dev/null || true
          exit 1
        fi
        ls -la $out
      '';

      meta = with pkgs.lib; {
        description = "SuperTux Milestone 1 (WebAssembly / Emscripten)";
        license = licenses.gpl3Plus;
        platforms = platforms.linux;
      };
    };

  mkOpenBrowserApp = {
    pkg
  , appName
  , description ? "Serve and open the ${appName} wasm build in a browser"
  }: {
    type = "app";
    program = toString (pkgs.writeShellScript "serve-${appName}-wasm" ''
      set -euo pipefail
      export PKG=${pkg}
      export APP_NAME=${appName}
      export PATH=${pkgs.python3}/bin:${pkgs.xdg-utils}/bin:$PATH
      exec bash ${../mk/wasm/scripts/serve.sh}
    '');
    meta.description = description;
  };

in {
  inherit sdl2WasmLibs sdlWasmLibs zlibWasmLibs mkApp mkOpenBrowserApp;
  inherit sdl2Image sdl2Mixer;
}
