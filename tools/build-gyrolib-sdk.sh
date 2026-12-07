#!/usr/bin/env bash
# Build GyroLib and its patched SDL from pinned source, with the Russian settings panel.
# ARCH=x86 selects Win32. REBUILD=1 rebuilds GyroLib, SKIP_TESTS=1 skips running its tests.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
source "$ROOT/tools/gyrolib-sdk.sh"
TARGET_ARCH="${ARCH:-x64}"
case "$TARGET_ARCH" in
    x64) PLATFORM=x64; SDK="$GYROLIB_SDK" ;;
    x86) PLATFORM=Win32; SDK="$GYROLIB_SDK_X86" ;;
    *) echo "ARCH=$TARGET_ARCH: x64 or x86" >&2; exit 1 ;;
esac
FINGERPRINT="$(gyrolib_sdk_fingerprint "$TARGET_ARCH")"
STAMP="$SDK/.localized-build"
SDL_PREFIX="$SDK/third_party/SDL3"
if [ -z "${REBUILD:-}" ] && [ -f "$STAMP" ] && [ "$(cat "$STAMP")" = "$FINGERPRINT" ] &&
   [ -f "$SDK/bin/gyrolib.dll" ] && [ -f "$SDK/include/gyrolib/windows_panel_font.hpp" ] &&
   [ -f "$SDK/lib/cmake/GyroLib/GyroLibConfig.cmake" ] && [ -f "$SDL_PREFIX/cmake/SDL3Config.cmake" ]; then
    echo "have localized GyroLib $GYROLIB_VERSION $TARGET_ARCH SDK"
    exit 0
fi

PWSH="$(command -v pwsh)" || { echo "PowerShell 7 (pwsh) is required to generate the GyroLib localization." >&2; exit 1; }
CMAKE="${CMAKE:-$(find_windows_cmake)}"
W="$ROOT/build/gyrolib-sdk-$TARGET_ARCH"
BUILD="$W/gyrolib-${FINGERPRINT:0:16}"
SRC="$BUILD/source"
RU="$ROOT/tools/gyrolib-ru"

if [ ! -f "$GYROLIB_SRC/CMakeLists.txt" ]; then
    git -c advice.detachedHead=false clone -q --depth 1 --branch "v$GYROLIB_VERSION" \
        https://github.com/lud-berthe/GyroLib "$GYROLIB_SRC"
fi
GOT="$(git -C "$GYROLIB_SRC" rev-parse HEAD)"
[ "$GOT" = "$GYROLIB_COMMIT" ] || { echo "GyroLib source at $GOT, expected $GYROLIB_COMMIT" >&2; exit 1; }

# Keep the upstream clone untouched; a changed patch or catalog gets a fresh source and build directory.
mkdir -p "$BUILD"
if [ ! -f "$SRC/CMakeLists.txt" ]; then
    git -c advice.detachedHead=false clone -q --no-hardlinks "$GYROLIB_SRC" "$SRC"
fi
PATCHES=("$RU/0001-russian-ui.patch")
if [ "$TARGET_ARCH" = x86 ]; then PATCHES+=("$ROOT"/tools/gyrolib-x86/*.patch); fi
for patch in "${PATCHES[@]}"; do
    # Apply to the index so LF patches work even for GyroLib's CRLF PowerShell checkout.
    git -C "$SRC" apply --cached --reverse --check "$patch" 2>/dev/null ||
        git -C "$SRC" apply --cached "$patch"
done
git -C "$SRC" checkout-index -a -f
cp "$RU/ru.json" "$SRC/localization/ru.json"
"$PWSH" -NoProfile -File "$(cygpath -m "$SRC/tools/generate_localization.ps1")"

# Read the SDL tarball pin and patch order from the pinned GyroLib build script.
if [ ! -f "$SDL_PREFIX/cmake/SDL3Config.cmake" ] || [ ! -f "$SDL_PREFIX/.gyrolib-commit" ] ||
   [ "$(cat "$SDL_PREFIX/.gyrolib-commit")" != "$GYROLIB_COMMIT" ]; then
    PS1="$SRC/tools/build_sdl.ps1"
    SDL_URL="$(grep -oE "https://github.com/libsdl-org/SDL/releases/download/[^']+\.tar\.gz" "$PS1")"
    SDL_SHA="$(grep -oE "gyroExpected='[0-9A-Fa-f]{64}'" "$PS1" | cut -d"'" -f2 | tr 'A-F' 'a-f')"
    SDL_PATCHES="$(grep -oE "gyroPatches=@\([^)]*\)" "$PS1" | grep -oE "'[^']+'" | tr -d "'")"
    SDL_TAR="${SDL_URL##*/}"
    SDL_DL="$GYROLIB_DIR/downloads"
    SDL_WORK="$W/sdl-${GYROLIB_COMMIT:0:12}"
    SDL_SRC="$SDL_WORK/${SDL_TAR%.tar.gz}"
    mkdir -p "$SDL_WORK" "$SDL_DL"
    if [ ! -f "$SDL_DL/$SDL_TAR" ]; then
        DOWNLOAD="$(mktemp "$SDL_DL/$SDL_TAR.XXXXXXXX")"
        curl -fsSL -o "$DOWNLOAD" "$SDL_URL"
        printf '%s  %s\n' "$SDL_SHA" "$DOWNLOAD" | sha256sum --check
        mv -f "$DOWNLOAD" "$SDL_DL/$SDL_TAR"
    fi
    printf '%s  %s\n' "$SDL_SHA" "$SDL_DL/$SDL_TAR" | sha256sum --check
    tar -xzf "$SDL_DL/$SDL_TAR" -C "$SDL_WORK"
    for patch in $SDL_PATCHES; do
        # SDL's archive is not a git checkout. Stop git from using the enclosing Gyro4All repository.
        GIT_CEILING_DIRECTORIES="$(cygpath -m "$SDL_WORK")" git -C "$SDL_SRC" apply "$SRC/third_party/patches/$patch"
    done
    cp "$SRC/third_party/SDL/gyrolib_controls.h" "$SDL_SRC/src/joystick/hidapi/"
    cp "$SRC/third_party/SDL/gyrolib_mouse.h" "$SDL_SRC/src/video/windows/"
    "$CMAKE" -S "$SDL_SRC" -B "$SDL_WORK/build" -A "$PLATFORM" -DSDL_SHARED=ON -DSDL_STATIC=OFF \
        -DSDL_TEST_LIBRARY=OFF -DSDL_TESTS=OFF -DSDL_EXAMPLES=OFF "-DCMAKE_INSTALL_PREFIX=$(cygpath -m "$SDL_PREFIX")"
    "$CMAKE" --build "$SDL_WORK/build" --config Release --parallel 6
    "$CMAKE" --install "$SDL_WORK/build" --config Release
    printf '%s\n' "$GYROLIB_COMMIT" > "$SDL_PREFIX/.gyrolib-commit"
fi

"$CMAKE" -S "$SRC" -B "$BUILD/cmake" -A "$PLATFORM" "-DGL_POWERSHELL=$(cygpath -m "$PWSH")" \
    -DGL_SINGLE_DLL=ON -DGL_BUILD_SDL=ON -DGL_BUILD_PANEL=ON -DGL_BUILD_OVERLAY=ON \
    -DGL_USE_BUNDLED_SDL=OFF -DGL_BUILD_EXAMPLES=OFF -DGL_BUILD_TESTS=ON \
    "-DSDL3_DIR=$(cygpath -m "$SDL_PREFIX/cmake")" "-DCMAKE_INSTALL_PREFIX=$(cygpath -m "$SDK")"
"$CMAKE" --build "$BUILD/cmake" --config Release --parallel 6
if [ -z "${SKIP_TESTS:-}" ]; then
    GYROLIB_TEST_SCRATCH="$(cygpath -m "$ROOT/build")" \
        "$(dirname "$(command -v "$CMAKE")")/ctest" --test-dir "$BUILD/cmake" -C Release --output-on-failure
fi
mkdir -p "$SDK"
: > "$STAMP"
"$CMAKE" --install "$BUILD/cmake" --config Release
[ -f "$SDK/include/gyrolib/windows_panel_font.hpp" ] || { echo "Localized SDK header was not installed." >&2; exit 1; }
printf '%s\n' "$FINGERPRINT" > "$STAMP"
echo "Localized GyroLib $GYROLIB_VERSION $TARGET_ARCH SDK: $SDK"
