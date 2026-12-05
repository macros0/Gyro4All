# Sourced by build/deploy scripts: the GyroLib SDK this project builds and ships with.
GYROLIB_VERSION=1.4.0
GYROLIB_COMMIT=32fb2f169f07a207c366f1c6cb6e0d714bc7e53a
GYROLIB_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GYROLIB_DIR="$GYROLIB_ROOT/third_party/GyroLib-$GYROLIB_VERSION"
GYROLIB_SRC="$GYROLIB_DIR/src"
# Keep the localized SDKs separate from caches of the original SDKs.
GYROLIB_SDK="$GYROLIB_DIR/sdk-ru/GyroLib-$GYROLIB_VERSION-sdk-windows-x64"
GYROLIB_SDK_X86="$GYROLIB_DIR/sdk-ru/GyroLib-$GYROLIB_VERSION-sdk-windows-x86"

gyrolib_sdk_fingerprint() (
    cd "$GYROLIB_ROOT" || exit 1
    local inputs=(tools/gyrolib-sdk.sh tools/build-gyrolib-sdk.sh tools/gyrolib-ru/ru.json
                  tools/gyrolib-ru/0001-russian-ui.patch)
    if [ "$1" = x86 ]; then inputs+=(tools/gyrolib-x86/*.patch); fi
    sha256sum "${inputs[@]}" | sha256sum | cut -d' ' -f1
)

# Use the CMake on PATH or the one included with Visual Studio.
find_windows_cmake() {
    if command -v cmake >/dev/null; then
        command -v cmake
        return
    fi
    local vswhere vsdir
    vswhere="$(cygpath -u "$(printenv 'ProgramFiles(x86)')")/Microsoft Visual Studio/Installer/vswhere.exe"
    vsdir="$("$vswhere" -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 \
        -property installationPath | tr -d '\r')"
    [ -n "$vsdir" ] || { echo "No Visual Studio with MSVC found (or set CMAKE to cmake.exe)." >&2; return 1; }
    printf '%s\n' "$(cygpath -u "$vsdir")/Common7/IDE/CommonExtensions/Microsoft/CMake/CMake/bin/cmake.exe"
}
