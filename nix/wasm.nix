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
, media
}:

let
  lib = pkgs.lib;
  pcDir = ../mk/wasm/pkgconfig;
  writePc = ../mk/wasm/scripts/write-pc.sh;
  installTree = ../mk/wasm/scripts/install-prefix-tree.sh;

  # --- SDL3 only -----------------------------------------------------------
  sdl3WasmLibs = pkgs.stdenv.mkDerivation {
    pname = "sdl3-wasm";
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
      bash ${../mk/wasm/scripts/build-sdl3.sh}
      runHook postBuild
    '';
    installPhase = ''
      runHook preInstall
      export OUT="$out"
      export REQUIRE_LIBS="libSDL3.a"
      bash ${installTree}
      runHook postInstall
    '';
  };

  sdlWasmLibs = sdl3WasmLibs;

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
        MEDIA_DIR = media;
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
  inherit sdl3WasmLibs sdlWasmLibs zlibWasmLibs mkApp mkOpenBrowserApp;
}
