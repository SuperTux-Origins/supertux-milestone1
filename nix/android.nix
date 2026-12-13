# SDL3 Android libraries and APK packaging.
{ pkgs
, sdlSrc
, sdlVersion
, media
, androidSdk
, buildToolsVersion
, packagePlatform
, compilePlatform
, targetAbis
}:

let
  targetAbisStr = pkgs.lib.concatStringsSep " " targetAbis;

  nativeTools = with pkgs; [ androidSdk jdk17 gnumake cmake ninja ];
  sdlAndroidLibs = pkgs.stdenvNoCC.mkDerivation {
    pname = "sdl3-android-libs";
    version = sdlVersion;
    dontUnpack = true;
    dontConfigure = true;
    dontFixup = true;
    nativeBuildInputs = nativeTools;
    env = {
      BUILD_TOOLS_VERSION = buildToolsVersion;
      COMPILE_PLATFORM = compilePlatform;
      PACKAGE_PLATFORM = packagePlatform;
      SDL_SRC = "${sdlSrc}";
      TARGET_ABIS = targetAbisStr;
    };

    buildPhase = ''
      runHook preBuild
      export ANDROID_HOME=${androidSdk}/libexec/android-sdk
      bash ${../mk/android/scripts}/build-sdl-libs.sh
      runHook postBuild
    '';

    installPhase = ''
      mkdir -p $out/dex
      cp classes/classes.dex $out/dex/
      cp -r prefix/. $out/
    '';
  };

  mkApk = {
    appName,
    appDir,
    outApkName,
    keystore,
    # SuperTux (and similar): C++ sources live outside appDir.
    gameSrcDir ? null,
    # Optional game data directory packaged as APK assets.
    gameDataDir ? null,
    # Full version for SUPERTUX_MILESTONE1_VERSION (e.g. 0.1.5-dev+gabc1234).
    gameVersion ? "0.1.5-dev",
  }:
    pkgs.stdenvNoCC.mkDerivation {
      pname = appName;
      version = gameVersion;

      dontUnpack = true;
      dontConfigure = true;
      nativeBuildInputs = nativeTools ++ [ pkgs.zip pkgs.unzip ];

      env = {
        BUILD_TOOLS_VERSION = buildToolsVersion;
        PACKAGE_PLATFORM = packagePlatform;
        APP_NAME = appName;
        APP_DIR = "${appDir}";
        MEDIA_DIR = media;
        GAME_CMAKE = "${../CMakeLists.txt}";
        SDL_ANDROID_LIBS = sdlAndroidLibs;
        KEYSTORE = "${keystore}";
        SUPERTUX_VERSION = gameVersion;
      } // pkgs.lib.optionalAttrs (gameSrcDir != null) {
        GAME_SRC_DIR = "${gameSrcDir}";
      } // (
        if gameDataDir == null then
          throw "mkApk: gameDataDir is required for SuperTux Android APK"
        else {
          GAME_DATA_DIR = "${gameDataDir}";
        }
      );

      buildPhase = ''
        runHook preBuild
        export ANDROID_HOME=${androidSdk}/libexec/android-sdk
        TARGET_ABIS=${pkgs.lib.escapeShellArg targetAbisStr} \
          bash ${../mk/android/scripts}/build-apk.sh
        runHook postBuild
      '';

      installPhase = ''
        mkdir -p $out
        cp out/${appName}.apk $out/${outApkName}
      '';
    };

  mkInstallApp = { pkg, apkFileName, description ? "Install ${apkFileName} to a connected Android device via adb" }: {
    type = "app";
    program = toString (pkgs.writeShellScript "adb-install-${apkFileName}" ''
      exec ${pkgs.android-tools}/bin/adb install -r ${pkg}/${apkFileName}
    '');
    meta.description = description;
  };
in {
  inherit sdlAndroidLibs mkApk mkInstallApp;
}
