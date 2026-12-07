#!/usr/bin/env bash
# Fetches MinHook, ImGui and Vulkan-Headers and builds the pinned, localized GyroLib SDKs for x64 and x86.
# Reuses existing dependencies and SDKs whose build inputs match.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TP="$ROOT/third_party"
mkdir -p "$TP"

clone() {  # url, tag, folder
    if [ -d "$TP/$3" ]; then echo "have $3"; return; fi
    git -c advice.detachedHead=false clone -q --depth 1 --branch "$2" "$1" "$TP/$3"
    echo "cloned $3"
}
clone https://github.com/TsudaKageyu/minhook v1.3.4 minhook-1.3.4
clone https://github.com/ocornut/imgui v1.92.9b imgui-1.92.9b
clone https://github.com/KhronosGroup/Vulkan-Headers v1.4.309 Vulkan-Headers-1.4.309

ARCH=x64 bash "$ROOT/tools/build-gyrolib-sdk.sh"
ARCH=x86 bash "$ROOT/tools/build-gyrolib-sdk.sh"
