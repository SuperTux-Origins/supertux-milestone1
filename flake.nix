# SuperTux - Milestone 1
# Copyright (C) 2022 Ingo Ruhnke <grumbel@gmail.com>
#
# Permission is hereby granted, free of charge, to any person obtaining
# a copy of this software and associated documentation files (the
# "Software"), to deal in the Software without restriction, including
# without limitation the rights to use, copy, modify, merge, publish,
# distribute, sublicense, and/or sell copies of the Software, and to
# permit persons to whom the Software is furnished to do so, subject to
# the following conditions:
#
# The above copyright notice and this permission notice shall be
# included in all copies or substantial portions of the Software.
#
# THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND,
# EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF
# MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
# NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE
# LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION
# OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION
# WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

{
  description = "A 2D platform game featuring Tux the penguin (Milestone 1)";

  inputs = rec {
    nixpkgs.url = "github:NixOS/nixpkgs?ref=nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";

    tinycmmc.url = "github:grumbel/tinycmmc";
    tinycmmc.inputs.nixpkgs.follows = "nixpkgs";

    # libxmp for MOD/XM music (salcon.mod, theme.mod, credits.xm, …).
    libxmp-src = {
      url = "https://github.com/libxmp/libxmp/releases/download/libxmp-4.6.0/libxmp-4.6.0.tar.gz";
      flake = false;
    };

  };

  outputs = { self, nixpkgs, flake-utils, tinycmmc, libxmp-src }:
    # Linux only: nixpkgs has dropped x86_64-darwin; no Darwin targets here.
    flake-utils.lib.eachSystem [ "x86_64-linux" "aarch64-linux" ] (system:
      let
        pkgs = nixpkgs.legacyPackages.${system};
        lib = nixpkgs.lib;
        # Cross builds use SDL_image's stb backend and SDL_mixer's
        # built-in Vorbis decoder plus a statically linked libxmp.
        media = pkgs.runCommand "milestone1-media" {} ''
          mkdir -p $out
          cp -r ${pkgs.sdl3-image.src} $out/image
          cp -r ${pkgs.sdl3-mixer.src} $out/mixer
          chmod -R u+w $out/mixer
          mkdir -p $out/mixer/external/libxmp
          cp -r ${libxmp-src}/. $out/mixer/external/libxmp/
          cp ${./mk/media.cmake} $out/CMakeLists.txt
        '';
        isWin = pkgs.stdenv.hostPlatform.isWindows;
        versionBase = lib.strings.removeSuffix "\n" (builtins.readFile ./VERSION);
        gitRev = "${self.shortRev or self.dirtyShortRev or "dirty"}";
        # 0.1.5-dev.1234+ge9d65bb — -dev from VERSION, revCount monotone, shortRev identity
        version = "${versionBase}.${toString (self.revCount or 0)}+g${gitRev}";

        # ---- SuperTux derivation (native Linux) ----
        mkSuperTuxLinux = {
          useSDL3 ? true,
          useGLES2 ? false,
          enableDebug ? false,
          pname ? "supertux-milestone1",
        }:
          let
            effectiveSDL3 = useSDL3 || useGLES2;
          in
          pkgs.stdenv.mkDerivation rec {
            inherit pname version;
            src = lib.cleanSource ./.;
            enableParallelBuilding = true;
            dontStrip = true;
            separateDebugInfo = true;
            nativeBuildInputs = [
              pkgs.buildPackages.cmake
              pkgs.buildPackages.pkg-config
              pkgs.addDriverRunpath
            ];
            cmakeFlags = [
              "-DCMAKE_BUILD_TYPE=${if enableDebug then "Debug" else "RelWithDebInfo"}"
              "-DENABLE_SOUND=ON"
              "-DENABLE_OPENGL=ON"
              "-DENABLE_GLES2=${if useGLES2 then "ON" else "OFF"}"
              "-DENABLE_SDL3=${if effectiveSDL3 then "ON" else "OFF"}"
              "-DENABLE_DEBUG=${if enableDebug then "ON" else "OFF"}"
              "-DDATA_PREFIX=${placeholder "out"}/share/supertux-milestone1"
              "-DPROJECT_VERSION_FULL=${version}"
            ];
            buildInputs = (
              if effectiveSDL3 then [
                pkgs.sdl3 pkgs.sdl3-image pkgs.sdl3-mixer
              ] else [
                pkgs.SDL pkgs.SDL_image pkgs.SDL_mixer
              ]
            ) ++ [ pkgs.zlib ]
              ++ (if useGLES2 then [ pkgs.libGL pkgs.libglvnd ]
                  else if effectiveSDL3 then [ pkgs.libGL ]
                  else [ pkgs.libGL pkgs.libGLU ])
              ++ [ pkgs.libpng pkgs.libjpeg pkgs.libtiff ];
            postFixup = ''
              addDriverRunpath $out/bin/supertux-milestone1
            '';
            meta = with lib; {
              description = "SuperTux Milestone 1";
              license = licenses.gpl3Plus;
              platforms = platforms.linux;
              mainProgram = "supertux-milestone1";
            };
          };

        pkgSdl3 = mkSuperTuxLinux { useSDL3 = true; pname = "supertux-milestone1-sdl3"; };
        pkgSdl1 = mkSuperTuxLinux { useSDL3 = false; pname = "supertux-milestone1-sdl1"; };
        pkgSdl3Gles2 = mkSuperTuxLinux {
          useSDL3 = true; useGLES2 = true;
          pname = "supertux-milestone1-sdl3-gles2";
        };
        # Desktop SDL3 with ENABLE_DEBUG: -O0 -g3, extra warnings (see CMakeLists).
        pkgSdl3Debug = mkSuperTuxLinux {
          useSDL3 = true;
          enableDebug = true;
          pname = "supertux-milestone1-sdl3-debug";
        };

        # ---- Windows cross (from Linux only, same idea as android/wasm) ----
        mkWinCross = { crossPkgs, pname }:
          let
            game = crossPkgs.stdenv.mkDerivation {
              inherit pname version;
              src = lib.cleanSource ./.;
              enableParallelBuilding = true;
              dontStrip = true;
              separateDebugInfo = false;
              nativeBuildInputs = [
                crossPkgs.buildPackages.cmake
                crossPkgs.buildPackages.pkg-config
              ];
              cmakeFlags = [
                "-DCMAKE_BUILD_TYPE=RelWithDebInfo"
                "-DENABLE_SOUND=ON"
                "-DENABLE_OPENGL=ON"
                "-DENABLE_GLES2=OFF"
                "-DENABLE_SDL3=ON"
                "-DMEDIA_DIR=${media}"
                "-DDATA_PREFIX=${placeholder "out"}/share/supertux-milestone1"
                "-DPROJECT_VERSION_FULL=${version}"
              ];
              buildInputs = [ crossPkgs.sdl3 crossPkgs.zlib ];
              postFixup = ''
                mkdir -p $out/bin/
                find ${crossPkgs.windows.mcfgthreads} -iname "*.dll" -exec ln -sfv {} $out/bin/ \;
                find ${crossPkgs.stdenv.cc.cc} -iname "*.dll" -exec ln -sfv {} $out/bin/ \;
                test -f $out/bin/SDL3.dll
              '';
              meta = with lib; {
                description = "SuperTux Milestone 1 (${pname})";
                license = licenses.gpl3Plus;
                platforms = platforms.windows;
                mainProgram = "supertux-milestone1";
              };
            };
          in
          # Flat redistributable: .exe + DLLs + data/ at the root (pingus-style).
          pkgs.runCommand pname { } ''
            export GAME_PREFIX="${game}"
            export OUT="$out"
            bash ${./mk/win32/scripts/package-flat.sh}
          '';

        # Only define cross packages on Linux build hosts.
        win64Package = if isWin then null else mkWinCross {
          crossPkgs = pkgs.pkgsCross.mingwW64;
          pname = "supertux-milestone1-win32-x64";
        };
        win32Package = if isWin then null else mkWinCross {
          crossPkgs = pkgs.pkgsCross.mingw32;
          pname = "supertux-milestone1-win32-x86";
        };


        # ---- Linux-only: Android + wasm (must not eval on *-windows) ----
        linuxExtras =
          if isWin then { packages = {}; apps = {}; checks = {}; }
          else
          let
            androidPkgs = import nixpkgs {
              system = pkgs.stdenv.hostPlatform.system;
              config.allowUnfree = true;
              config.android_sdk.accept_license = true;
            };
            buildToolsVersion = "30.0.3";
            packagePlatform = "22";
            compilePlatform = "34";
            ndkVersion = "26.1.10909125";
            targetAbis = [ "armeabi-v7a" "arm64-v8a" ];
            androidSdk = (androidPkgs.androidenv.composeAndroidPackages {
              platformVersions = [ packagePlatform compilePlatform ];
              buildToolsVersions = [ buildToolsVersion ];
              includeNDK = true;
              inherit ndkVersion;
              includeEmulator = false;
              includeSources = false;
            }).androidsdk;
            gp2x = import ./nix/gp2x.nix {
              inherit (pkgs) lib stdenv stdenvNoCC fetchurl cmake pkg-config qemu file pkgsi686Linux bash binutils;
            };
            r36s = import ./nix/r36s.nix { inherit pkgs media; };
            # Build once; packages and PortMaster packaging both consume this.
            supertuxMilestone1R36s = r36s.mkSuperTuxR36s {
              src = lib.cleanSource ./.;
              inherit version;
              pname = "supertux-milestone1-r36s";
            };
            supertuxMilestone1R36sPortMaster = r36s.mkSuperTuxR36sPortMaster {
              r36sPkg = supertuxMilestone1R36s;
              inherit version;
              pname = "supertux-milestone1-r36s-portmaster";
              screenshotSrc = ./mk/r36s/portmaster/screenshot.png;
            };
            android = import ./nix/android.nix {              pkgs = androidPkgs;
              sdlSrc = pkgs.sdl3.src;
              sdlVersion = pkgs.sdl3.version;
              inherit media;
              inherit androidSdk buildToolsVersion packagePlatform compilePlatform targetAbis;
            };
            wasm = import ./nix/wasm.nix {
              inherit pkgs;
              inherit media;
              sdlSrc = pkgs.sdl3.src;
              sdlVersion = pkgs.sdl3.version;
            };
            wasmDataDir =
              if builtins.pathExists ./data then ./data
              else throw "data/ missing — required for wasm package (incomplete checkout)";
            gitDate =
              if self ? lastModifiedDate then builtins.substring 0 8 self.lastModifiedDate
              else "00000000";
            androidApkName = "supertux-milestone1-${gitDate}-${gitRev}.apk";
          in {
            packages = {
              open2x-sysroot = gp2x.open2xSysroot;
              openwiz-sysroot = gp2x.openwizSysroot;
              arkos-sysroot = r36s.arkosSysroot;
              supertux-milestone1-gp2x = gp2x.mkSuperTuxGp2x {
                src = lib.cleanSource ./.;
                inherit version;
                pname = "supertux-milestone1-gp2x";
              };
              supertux-milestone1-wiz = gp2x.mkSuperTuxWiz {
                src = lib.cleanSource ./.;
                inherit version;
                pname = "supertux-milestone1-wiz";
              };
              # aarch64 SDL3+GLES2 linked against Ubuntu Eoan packages.
              # See mk/r36s/CROSSCOMPILE.md and nix/r36s.nix.
              supertux-milestone1-r36s = supertuxMilestone1R36s;
              # PortMaster-ready tree: launcher + data + metadata for /roms/ports.
              #   nix build .#supertux-milestone1-r36s-portmaster
              #   cp -a result/* /roms/ports/
              supertux-milestone1-r36s-portmaster = supertuxMilestone1R36sPortMaster;
              # Single zip for PortMaster autoinstall:
              #   nix build .#supertux-milestone1-r36s-portmaster-zip
              #   → result/supertux-milestone1-<version>.zip → ports/PortMaster/autoinstall/
              supertux-milestone1-r36s-portmaster-zip = r36s.mkSuperTuxR36sPortMasterZip {
                portMasterPkg = supertuxMilestone1R36sPortMaster;
                inherit version;
                pname = "supertux-milestone1-r36s-portmaster-zip";
              };
              android-sdl-libs = android.sdlAndroidLibs;
              supertux-milestone1-android = android.mkApk {
                appName = "supertux-milestone1";
                appDir = ./mk/android/app;
                outApkName = androidApkName;
                keystore = ./mk/android/keystore/debug.keystore;
                gameSrcDir = ./src;
                gameDataDir = ./data;
                gameVersion = version;
              };
              wasm-sdl3 = wasm.sdl3WasmLibs;
              wasm-sdl-libs = wasm.sdlWasmLibs;
              wasm-zlib-libs = wasm.zlibWasmLibs;
              supertux-milestone1-wasm = wasm.mkApp {
                appName = "supertux-milestone1";
                srcDir = ./.;
                dataDir = wasmDataDir;
                enableSound = true;
                enableGles2 = true;
                enableAsyncify = false;
                versionFull = version;
                gitRev = gitRev;
                sourceUrl = "https://github.com/SuperTux-Origins/supertux-milestone1";
              };
            };
            apps = {
              install-android-supertux-milestone1 = android.mkInstallApp {
                pkg = android.mkApk {
                  appName = "supertux-milestone1";
                  appDir = ./mk/android/app;
                  outApkName = androidApkName;
                  keystore = ./mk/android/keystore/debug.keystore;
                  gameSrcDir = ./src;
                  gameDataDir = ./data;
                  gameVersion = version;
                };
                apkFileName = androidApkName;
              };
              supertux-milestone1-wasm = wasm.mkOpenBrowserApp {
                pkg = wasm.mkApp {
                  appName = "supertux-milestone1";
                  srcDir = ./.;
                  dataDir = wasmDataDir;
                  enableSound = true;
                  enableGles2 = true;
                  enableAsyncify = false;
                  versionFull = version;
                  gitRev = gitRev;
                  sourceUrl = "https://github.com/SuperTux-Origins/supertux-milestone1";
                };
                appName = "supertux-milestone1";
              };
            };
            checks = {
              open2x-sysroot = gp2x.open2xSysroot;
              openwiz-sysroot = gp2x.openwizSysroot;
              arkos-sysroot = r36s.arkosSysroot;
              supertux-milestone1-gp2x = gp2x.mkSuperTuxGp2x {
                src = lib.cleanSource ./.;
                inherit version;
                pname = "supertux-milestone1-gp2x";
              };
              supertux-milestone1-wiz = gp2x.mkSuperTuxWiz {
                src = lib.cleanSource ./.;
                inherit version;
                pname = "supertux-milestone1-wiz";
              };
              supertux-milestone1-r36s = supertuxMilestone1R36s;
              android-sdl-libs = android.sdlAndroidLibs;
              supertux-milestone1-android = android.mkApk {
                appName = "supertux-milestone1";
                appDir = ./mk/android/app;
                outApkName = androidApkName;
                keystore = ./mk/android/keystore/debug.keystore;
                gameSrcDir = ./src;
                gameDataDir = ./data;
                gameVersion = version;
              };
              wasm-sdl-libs = wasm.sdlWasmLibs;
              supertux-milestone1-wasm = wasm.mkApp {
                appName = "supertux-milestone1";
                srcDir = ./.;
                dataDir = wasmDataDir;
                enableSound = true;
                enableGles2 = true;
                enableAsyncify = false;
                versionFull = version;
                gitRev = gitRev;
                sourceUrl = "https://github.com/SuperTux-Origins/supertux-milestone1";
              };
            };
          };

        # Wine runner (helloworld-fireos nix/windows.nix mkRunApp pattern).
        # wineWow64Packages (Wine 10+): single `wine` binary; temp WINEPREFIX each run.
        # Wine runner — logic in mk/win32/scripts/run-wine.sh
        mkWineApp = pkg: name: description: {
          type = "app";
          program = toString (pkgs.writeShellScript name ''
            export PKG=${pkg}
            export WINE=${pkgs.wineWow64Packages.stable}/bin/wine
            export PATH=${pkgs.wineWow64Packages.stable}/bin:$PATH
            exec bash ${./mk/win32/scripts/run-wine.sh} "$@"
          '');
          meta.description = description;
        };
        # archTag is the Windows target label (e.g. win32-x64), not the build system.
        mkWin32Zip = pkg: name: archTag: pkgs.runCommand "${name}-${archTag}-zip" {
            nativeBuildInputs = [ pkgs.zip ];
          } ''
            export PKG="${pkg}"
            export OUT="$out"
            export NAME="${name}"
            export VERSION="${version}"
            export ARCH_TAG="${archTag}"
            bash ${./mk/win32/scripts/zip-redistributable.sh}
          '';


        # Lightweight output shape checks (used by checks.*).
        mkSanity = name: pkg: script:
          pkgs.runCommand "check-${name}" {
            nativeBuildInputs = [ pkgs.file pkgs.binutils ];
          } ''
            set -euo pipefail
            echo "== sanity: ${name} =="
            ${script}
            mkdir -p "$out"
            echo ok > "$out/result"
          '';

      in rec {
        packages = {
          default = pkgSdl3;
          supertux-milestone1-sdl3 = pkgSdl3;
        } // lib.optionalAttrs (!isWin) {
          # Native Linux + Windows cross under the *build* system (like android/wasm).
          supertux-milestone1-sdl1 = pkgSdl1;
          supertux-milestone1-sdl3-gles2 = pkgSdl3Gles2;
          # SDL3 + ENABLE_DEBUG (unoptimized, extra warnings).
          supertux-milestone1-sdl3-debug = pkgSdl3Debug;
          supertux-milestone1-win32-x64 = win64Package; # mingwW64 → x86_64 PE
          supertux-milestone1-win32-x86 = win32Package; # mingw32  → i686 PE
          supertux-milestone1-win32-x64-zip = mkWin32Zip win64Package "supertux-milestone1" "win32-x64";
          supertux-milestone1-win32-x86-zip = mkWin32Zip win32Package "supertux-milestone1" "win32-x86";
        } // linuxExtras.packages;

        checks = {
          # Always build the default native package.
          supertux-milestone1-sdl3 = pkgSdl3;
          sanity-sdl3 = mkSanity "sdl3" pkgSdl3 ''
            test -x ${pkgSdl3}/bin/supertux-milestone1
            file ${pkgSdl3}/bin/supertux-milestone1 | grep -qi 'elf\|executable'
            test -d ${pkgSdl3}/share/supertux-milestone1 || test -d ${pkgSdl3}/share
          '';
        } // lib.optionalAttrs (!isWin) {
          supertux-milestone1-sdl1 = pkgSdl1;
          supertux-milestone1-sdl3-gles2 = pkgSdl3Gles2;
          supertux-milestone1-win32-x64 = win64Package;
          supertux-milestone1-win32-x86 = win32Package;
          supertux-milestone1-win32-x64-zip = mkWin32Zip win64Package "supertux-milestone1" "win32-x64";
          supertux-milestone1-win32-x86-zip = mkWin32Zip win32Package "supertux-milestone1" "win32-x86";

          sanity-sdl1 = mkSanity "sdl1" pkgSdl1 ''
            test -x ${pkgSdl1}/bin/supertux-milestone1
            file ${pkgSdl1}/bin/supertux-milestone1 | grep -qi 'elf\|executable'
          '';
          sanity-sdl3-gles2 = mkSanity "sdl3-gles2" pkgSdl3Gles2 ''
            test -x ${pkgSdl3Gles2}/bin/supertux-milestone1
            file ${pkgSdl3Gles2}/bin/supertux-milestone1 | grep -qi 'elf\|executable'
          '';
          # Win packages are flat: .exe + DLLs (+ data/) at the root.
          sanity-win64 = mkSanity "win64" win64Package ''
            test -f ${win64Package}/supertux-milestone1.exe \
              || ls ${win64Package}/*.exe >/dev/null
            file ${win64Package}/supertux-milestone1.exe 2>/dev/null \
              | grep -qi 'PE32+\|MS Windows' \
              || file ${win64Package}/*.exe | grep -qi 'PE32+\|MS Windows'
            ls ${win64Package}/*.dll >/dev/null
          '';
          sanity-win32 = mkSanity "win32" win32Package ''
            test -f ${win32Package}/supertux-milestone1.exe \
              || ls ${win32Package}/*.exe >/dev/null
            file ${win32Package}/supertux-milestone1.exe 2>/dev/null \
              | grep -qi 'PE32\|MS Windows' \
              || file ${win32Package}/*.exe | grep -qi 'PE32\|MS Windows'
            ls ${win32Package}/*.dll >/dev/null
          '';
        } // linuxExtras.checks
          // lib.optionalAttrs (!isWin) {
          # Android / wasm shape checks (packages live in linuxExtras).
          sanity-android = mkSanity "android" packages.supertux-milestone1-android ''
            apk=$(find ${packages.supertux-milestone1-android} -name '*.apk' | head -1)
            test -n "$apk"
            test -s "$apk"
            # APK is a zip; must start with PK.
            test "$(od -An -tx1 -N2 "$apk" | tr -d ' \n')" = "504b"
          '';
          sanity-wasm = mkSanity "wasm" packages.supertux-milestone1-wasm ''
            test -f ${packages.supertux-milestone1-wasm}/supertux-milestone1.html \
              || test -f ${packages.supertux-milestone1-wasm}/index.html \
              || ls ${packages.supertux-milestone1-wasm}/*.html >/dev/null
            ls ${packages.supertux-milestone1-wasm}/*.wasm >/dev/null
            ls ${packages.supertux-milestone1-wasm}/*.js >/dev/null
          '';
          sanity-gp2x = mkSanity "gp2x" packages.supertux-milestone1-gp2x ''
            bin=${packages.supertux-milestone1-gp2x}/bin/supertux-milestone1.gpe
            test -x "$bin"
            file "$bin" | grep -qi 'ARM\|arm'
            readelf -h "$bin" | grep -q 'soft'
          '';
          sanity-wiz = mkSanity "wiz" packages.supertux-milestone1-wiz ''
            bin=${packages.supertux-milestone1-wiz}/bin/supertux-milestone1.gpe
            test -x "$bin"
            file "$bin" | grep -qi 'ARM\|arm'
          '';
        };

        apps = {
          default = {
            type = "app";
            program = "${pkgSdl3}/bin/supertux-milestone1";
            meta.description = "SuperTux Milestone 1 (SDL3)";
          };
          supertux-milestone1-sdl3 = {
            type = "app";
            program = "${pkgSdl3}/bin/supertux-milestone1";
            meta.description = "SuperTux Milestone 1 (SDL3)";
          };
          supertux-milestone1-sdl3-debug = {
            type = "app";
            program = "${pkgSdl3Debug}/bin/supertux-milestone1";
            meta.description = "SuperTux Milestone 1 (SDL3, ENABLE_DEBUG)";
          };
        } // lib.optionalAttrs (!isWin) {
          supertux-milestone1-sdl1 = {
            type = "app";
            program = "${pkgSdl1}/bin/supertux-milestone1";
            meta.description = "SuperTux Milestone 1 (SDL 1.2)";
          };
          supertux-milestone1-sdl3-gles2 = {
            type = "app";
            program = "${pkgSdl3Gles2}/bin/supertux-milestone1";
            meta.description = "SuperTux Milestone 1 (SDL3 + OpenGL ES 2.0)";
          };
          supertux-milestone1-win32-x64 = mkWineApp win64Package
            "supertux-milestone1-win32-x64-wine"
            "SuperTux Milestone 1 (Win64 via Wine, temp WINEPREFIX)";
          supertux-milestone1-win32-x86 = mkWineApp win32Package
            "supertux-milestone1-win32-x86-wine"
            "SuperTux Milestone 1 (Win32 via Wine, temp WINEPREFIX)";
        } // linuxExtras.apps;
      }
    );
}
