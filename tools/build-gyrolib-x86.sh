#!/usr/bin/env bash
# Compatibility entry point for the Win32 GyroLib SDK.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ARCH=x86 exec bash "$ROOT/tools/build-gyrolib-sdk.sh"
