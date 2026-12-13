#!/usr/bin/env bash
# Cross-build libmain for each ABI and package SDLActivity and assets.
set -euo pipefail
. "$(dirname "$0")/ndk.sh"
NDK="$(resolve_ndk)"
BT="$ANDROID_HOME/build-tools/$BUILD_TOOLS_VERSION"
PACKAGE_JAR="$ANDROID_HOME/platforms/android-$PACKAGE_PLATFORM/android.jar"

if [ -z "${GAME_SRC_DIR:-}" ] || [ ! -d "$GAME_SRC_DIR" ]; then
  echo "error: GAME_SRC_DIR must point at the game C++ source tree" >&2
  exit 1
fi

if [ -z "${GAME_DATA_DIR:-}" ] || [ ! -d "$GAME_DATA_DIR" ]; then
  echo "error: GAME_DATA_DIR must point at the Milestone 1 data/ tree" >&2
  echo "       (expected images/, levels/, etc. under that path)" >&2
  exit 1
fi

mkdir -p src
cp "$GAME_CMAKE" src/CMakeLists.txt
cp "$APP_DIR/AndroidManifest.xml" src/AndroidManifest.xml
cp -r "$APP_DIR/res" src/res
cp -r "$GAME_SRC_DIR" src/src

# Game data → APK assets/ (AssetManager root).
mkdir -p src/assets
cp -a "$GAME_DATA_DIR"/. src/assets/
# Nix store files are often 0444; aapt/zip need readable tree we can scan.
chmod -R u+rwX src

ASSET_COUNT=$(find src/assets -type f | wc -l)
ASSET_SIZE=$(du -sh src/assets | awk '{print $1}')
echo "Packaging $ASSET_COUNT asset files ($ASSET_SIZE) from $GAME_DATA_DIR"
if [ "$ASSET_COUNT" -lt 10 ]; then
  echo "error: asset tree looks empty (found $ASSET_COUNT files)" >&2
  ls -la src/assets >&2 || true
  exit 1
fi
# Probe a well-known path used by the game at startup.
if [ ! -f src/assets/images/status/letters-white.png ]; then
  echo "error: missing src/assets/images/status/letters-white.png" >&2
  echo "       is GAME_DATA_DIR a full Milestone 1 data/ tree?" >&2
  exit 1
fi

cp "$KEYSTORE" debug.keystore

for abi in $TARGET_ABIS; do
  cmake -S src -B "build-$abi" -G Ninja \
    -DCMAKE_TOOLCHAIN_FILE="$NDK/build/cmake/android.toolchain.cmake" \
    -DANDROID_ABI="$abi" -DANDROID_PLATFORM="android-$PACKAGE_PLATFORM" \
    -DCMAKE_BUILD_TYPE=Release -DPROJECT_VERSION_FULL="$SUPERTUX_VERSION" \
    -DSDL3_DIR="$SDL_ANDROID_LIBS/$abi/lib/cmake/SDL3" -DMEDIA_DIR="$MEDIA_DIR" \
    -DENABLE_GLES2=ON -DDATA_PREFIX=.
  cmake --build "build-$abi" --parallel "${NIX_BUILD_CORES:-4}"
done

mkdir -p out

# Package resources + manifest. Assets are added via zip below: old aapt's
# -A path has been unreliable with large trees in this pipeline.
"$BT/aapt" package -f \
  -M src/AndroidManifest.xml \
  -S src/res \
  -I "$PACKAGE_JAR" \
  -F out/base.apk

cp "$SDL_ANDROID_LIBS/dex/classes.dex" out/classes.dex
for abi in $TARGET_ABIS; do
  mkdir -p out/lib/"$abi"
  cp "build-$abi/libmain.so" "$SDL_ANDROID_LIBS/$abi/lib/libSDL3.so" out/lib/"$abi"/
done

( cd out && "$BT/aapt" add base.apk classes.dex )
( cd out && zip -r base.apk lib )

# Inject assets/ into the APK (same layout AssetManager expects).
# Run from src/ so paths inside the zip are assets/...
( cd src && zip -r -9 ../out/base.apk assets )
echo "APK contents (assets sample):"
#unzip -l out/base.apk | grep -E 'assets/(images|levels)/' | head -20
#ASSET_IN_APK=$(unzip -l out/base.apk | grep -c ' assets/' || true)
#echo "Asset entries in APK: $ASSET_IN_APK"
#if [ "${ASSET_IN_APK:-0}" -lt 10 ]; then
#  echo "error: APK still has almost no assets after zip inject" >&2
#  exit 1
#fi

"$BT/zipalign" -f 4 out/base.apk out/aligned.apk

"$BT/apksigner" sign \
  --ks debug.keystore --ks-pass pass:android --key-pass pass:android \
  --out "out/$APP_NAME.apk" out/aligned.apk

echo "Final APK size: $(du -h "out/$APP_NAME.apk" | awk '{print $1}')"
"$BT/aapt" dump badging "out/$APP_NAME.apk"
