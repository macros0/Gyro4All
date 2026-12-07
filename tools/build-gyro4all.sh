#!/usr/bin/env bash
# Builds Gyro4All (winmm.dll) against the localized GyroLib SDK, rebuilding the SDK when its inputs change.
# ARCH=x86 selects the 32-bit build (build/Gyro4All-x86).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
source "$ROOT/tools/gyrolib-sdk.sh"
SRC="$ROOT/src"
case "${ARCH:-x64}" in
  x64) B="$ROOT/build/Gyro4All"; PLATFORM=x64; SDK="$GYROLIB_SDK" ;;
  x86) B="$ROOT/build/Gyro4All-x86"; PLATFORM=Win32; SDK="$GYROLIB_SDK_X86" ;;
  *) echo "ARCH=${ARCH}: x64 or x86"; exit 1 ;;
esac
CMAKE="${CMAKE:-$(find_windows_cmake)}"
CMAKE="$CMAKE" bash "$ROOT/tools/build-gyrolib-sdk.sh"
# A new GyroLib, or a cache configured from another source folder (an older layout, or a copied checkout): reconfigure.
if ! grep -q "GyroLib-$GYROLIB_VERSION" "$B/CMakeCache.txt" 2>/dev/null ||
   ! grep -qiF "CMAKE_HOME_DIRECTORY:INTERNAL=$(cygpath -m "$SRC")" "$B/CMakeCache.txt" 2>/dev/null; then rm -rf "$B"; fi
"$CMAKE" -S "$SRC" -B "$B" -A "$PLATFORM" \
  "-DGyroLib_DIR=$(cygpath -m "$SDK/lib/cmake/GyroLib")" \
  "-DSDL3_DIR=$(cygpath -m "$SDK/third_party/SDL3/cmake")" >/dev/null
"$CMAKE" --build "$B" --config Release 2>&1 | grep -E "error|warning C|-> " | sed -E 's/\[C:.*\]//'
