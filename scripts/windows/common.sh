#!/usr/bin/env bash
# Shared helpers for the MinGW-w64 / llvm-mingw Windows builds of Fentoy.
# Sourced by build_fentoy2disk.sh, build_plugson.sh and build_vlnk.sh.

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
OUT="$ROOT/INSTALL"
BUILD_ROOT="$ROOT/scripts/windows/.build"
mkdir -p "$BUILD_ROOT" "$OUT"

# Compiler settings. Override with environment variables to use a different
# MinGW-w64 toolchain (for example the distro packages on Ubuntu or MSYS2).
MINGW64_CC=${MINGW64_CC:-x86_64-w64-mingw32-gcc}
MINGW64_WINDRES=${MINGW64_WINDRES:-x86_64-w64-mingw32-windres}
MINGW32_CC=${MINGW32_CC:-i686-w64-mingw32-gcc}
MINGW32_WINDRES=${MINGW32_WINDRES:-i686-w64-mingw32-windres}
# llvm-mingw provides the ARM targets (aarch64-w64-mingw32, armv7-w64-mingw32).
LLVM_MINGW_BIN=${LLVM_MINGW_BIN:-}
ARM64_CC=${ARM64_CC:-${LLVM_MINGW_BIN:+$LLVM_MINGW_BIN/}aarch64-w64-mingw32-clang}
ARM64_WINDRES=${ARM64_WINDRES:-${LLVM_MINGW_BIN:+$LLVM_MINGW_BIN/}aarch64-w64-mingw32-windres}
ARM32_CC=${ARM32_CC:-${LLVM_MINGW_BIN:+$LLVM_MINGW_BIN/}armv7-w64-mingw32-clang}
ARM32_WINDRES=${ARM32_WINDRES:-${LLVM_MINGW_BIN:+$LLVM_MINGW_BIN/}armv7-w64-mingw32-windres}

need_tool() {
    command -v "$1" >/dev/null 2>&1 || {
        echo "error: required tool not found: $1" >&2
        exit 1
    }
}

# MinGW-w64 GCC auto-links its own default-manifest.o into GUI executables. It
# conflicts with our Common-Controls v6 manifest (embedded as resource 24), so
# disable it. The toolchain directory may require sudo on CI runners.
disable_default_manifest() {
    local cc=$1 dm
    dm=$("$cc" -print-file-name=default-manifest.o 2>/dev/null || true)
    if [ -n "$dm" ] && [ -f "$dm" ]; then
        if [ -w "$dm" ]; then
            mv -f "$dm" "$dm.disabled"
        elif [ -w "$(dirname "$dm")" ]; then
            mv -f "$dm" "$dm.disabled"
        elif [ "${FENTOY_CI:-0}" = "1" ] && command -v sudo >/dev/null 2>&1; then
            sudo mv -f "$dm" "$dm.disabled"
        fi
        echo "disabled default manifest: $dm"
    fi
}

# Convert a Windows resource script to UTF-8 with forward-slash paths so GNU
# windres works the same on Windows and Linux.
prepare_rc() {
    local src=$1 dst=$2 dir
    dir=$(dirname "$dst")
    mkdir -p "$dir"
    sed -e 's#\\\\#/#g' -e 's#\\#/#g' "$src" > "$dst"
}
