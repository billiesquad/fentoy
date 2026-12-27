#!/usr/bin/env bash
# Build FentoyVlnk for Windows (x86_64) with MinGW-w64.
#
# Usage: scripts/windows/build_vlnk.sh [x64]
set -euo pipefail
. "$(dirname "$0")/common.sh"

TARGETS=${1:-x64}
case "$TARGETS" in x64|all) ;; *) echo "usage: $0 [x64]" >&2; exit 2 ;; esac

VSRC="$ROOT/Vlnk/src"
VRES="$ROOT/Vlnk/vs/FentoyVlnk/FentoyVlnk"
DIR="$BUILD_ROOT/vlnk-x64"
rm -rf "$DIR"
mkdir -p "$DIR"
need_tool "$MINGW64_CC"
need_tool "$MINGW64_WINDRES"
disable_default_manifest "$MINGW64_CC"

prepare_rc "$VRES/FentoyVlnk.rc" "$DIR/FentoyVlnk.rc"
printf '1 24 "Res/Vlnk64.manifest"\n' > "$DIR/manifest.rc"

( cd "$VRES" && "$MINGW64_WINDRES" -I "$VRES" -I "$VRES/Res" -i "$DIR/FentoyVlnk.rc" -o "$DIR/res.o" -O coff --codepage=65001 )
( cd "$VRES" && "$MINGW64_WINDRES" -I "$VRES" -i "$DIR/manifest.rc" -o "$DIR/man.o" -O coff )

"$MINGW64_CC" -O2 -DNDEBUG -DUNICODE -D_UNICODE -DWIN32 -D_WINDOWS \
    -I"$VSRC" -I"$VRES" "$VSRC/crc32.c" "$VSRC/main_windows.c" "$VSRC/vlnk.c" \
    "$DIR/res.o" "$DIR/man.o" -o "$DIR/FentoyVlnk.exe" -mwindows -static -s \
    -Wl,--allow-multiple-definition -lcomdlg32 -lshell32 -luser32 -lgdi32 -lcomctl32 \
    -ladvapi32 -lole32
cp -f "$DIR/FentoyVlnk.exe" "$OUT/FentoyVlnk.exe"
echo "built $OUT/FentoyVlnk.exe ($(wc -c < "$OUT/FentoyVlnk.exe") bytes)"
