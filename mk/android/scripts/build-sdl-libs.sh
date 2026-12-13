#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Ingo Ruhnke <grumbel@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Build one SDL3 prefix per ABI, plus SDLActivity for the APK.
set -euo pipefail

# shellcheck source=ndk.sh
. "$(dirname "$0")/ndk.sh"
NDK="$(resolve_ndk)"
echo "==> NDK=$NDK"
BT="$ANDROID_HOME/build-tools/$BUILD_TOOLS_VERSION"
COMPILE_JAR="$ANDROID_HOME/platforms/android-$COMPILE_PLATFORM/android.jar"

for abi in $TARGET_ABIS; do
  cmake -S "$SDL_SRC" -B "build-$abi" -G Ninja \
    -DCMAKE_TOOLCHAIN_FILE="$NDK/build/cmake/android.toolchain.cmake" \
    -DANDROID_ABI="$abi" -DANDROID_PLATFORM="android-$PACKAGE_PLATFORM" \
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$PWD/prefix/$abi" \
    -DSDL_SHARED=ON -DSDL_STATIC=OFF -DSDL_TESTS=OFF -DSDL_EXAMPLES=OFF
  cmake --build "build-$abi" --parallel "${NIX_BUILD_CORES:-4}"
  cmake --install "build-$abi"
done

mkdir -p javasrc classes
cp -r "$SDL_SRC"/android-project/app/src/main/java/org javasrc/org
javac -encoding UTF-8 --release 8 -classpath "$COMPILE_JAR" -d classes $(find javasrc -name '*.java')
"$BT/d8" --output classes --min-api "$PACKAGE_PLATFORM" $(find classes -name '*.class')
