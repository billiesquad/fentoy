#!/usr/bin/env bash
# Build FentoyPlugson for Windows with MinGW-w64 (x86/x64).
#
# Usage: scripts/windows/build_plugson.sh [x64|x86|all]
set -euo pipefail
. "$(dirname "$0")/common.sh"

TARGETS=${1:-all}
PSRC="$ROOT/Plugson/src"
PRES="$ROOT/Plugson/vs/FentoyPlugson/FentoyPlugson"
INCS=("-I$PSRC/Core" "-I$PSRC/Web" "-I$PSRC/Lib/fat_io_lib" "-I$PSRC/Lib/libhttp/include"
      "-I$PSRC/Lib/xz-embedded/linux/include" "-I$PSRC/Lib/xz-embedded/linux/include/linux"
      "-I$PSRC/Lib/xz-embedded/userspace" "-I$PRES")
SRCS=("$PSRC/Core/fentoy_crc32.c" "$PSRC/Core/fentoy_disk.c" "$PSRC/Core/fentoy_disk_windows.c"
      "$PSRC/Core/fentoy_json.c" "$PSRC/Core/fentoy_log.c" "$PSRC/Core/fentoy_md5.c"
      "$PSRC/Core/fentoy_utf.c" "$PSRC/Core/fentoy_util.c" "$PSRC/Core/fentoy_util_windows.c"
      "$PSRC/Lib/fat_io_lib/fat_access.c" "$PSRC/Lib/fat_io_lib/fat_cache.c"
      "$PSRC/Lib/fat_io_lib/fat_filelib.c" "$PSRC/Lib/fat_io_lib/fat_format.c"
      "$PSRC/Lib/fat_io_lib/fat_misc.c" "$PSRC/Lib/fat_io_lib/fat_string.c"
      "$PSRC/Lib/fat_io_lib/fat_table.c" "$PSRC/Lib/fat_io_lib/fat_write.c"
      "$PSRC/Lib/libhttp/include/civetweb.c" "$PSRC/Lib/xz-embedded/linux/lib/decompress_unxz.c"
      "$PSRC/main_windows.c" "$PSRC/Web/fentoy_http.c")
LIBS=(-Wl,--allow-multiple-definition -lws2_32 -lcomctl32 -lole32 -loleaut32 -luuid
      -ladvapi32 -luser32 -lgdi32 -lshell32 -lcomdlg32 -lwinspool -static -s)

build_one() {
    local name=$1 cc=$2 wr=$3 res=$4 manifest=$5 out=$6
    local dir="$BUILD_ROOT/plugson-$name"
    rm -rf "$dir"
    mkdir -p "$dir"
    need_tool "$cc"
    need_tool "$wr"
    disable_default_manifest "$cc"

    prepare_rc "$PRES/FentoyPlugson.rc" "$dir/FentoyPlugson.rc"
    printf '1 24 "%s"\n' "$manifest" > "$dir/manifest.rc"

    ( cd "$PRES" && "$wr" -I "$PRES" -I "$PRES/Res" -i "$dir/FentoyPlugson.rc" -o "$dir/res.o" -O coff --codepage=65001 )
    ( cd "$PRES" && "$wr" -I "$PRES" -i "$dir/manifest.rc" -o "$dir/man.o" -O coff )

    "$cc" -O2 -DNDEBUG -DUNICODE -D_UNICODE -DINIT= -DSTATIC=static -DWIN32 -D_WINDOWS \
        "${INCS[@]}" "${SRCS[@]}" "$dir/res.o" "$dir/man.o" \
        -o "$dir/$out" -mwindows "${LIBS[@]}"
    cp -f "$dir/$out" "$OUT/$out"
    echo "built $OUT/$out ($(wc -c < "$OUT/$out") bytes)"
}

case "$TARGETS" in
    all|x64|x86) ;;
    *) echo "usage: $0 [x64|x86|all]" >&2; exit 2 ;;
esac

if [ "$TARGETS" = all ] || [ "$TARGETS" = x64 ]; then
    build_one x64 "$MINGW64_CC" "$MINGW64_WINDRES" res64.o Res/Plugson64.manifest FentoyPlugson_X64.exe
fi
if [ "$TARGETS" = all ] || [ "$TARGETS" = x86 ]; then
    build_one x86 "$MINGW32_CC" "$MINGW32_WINDRES" res32.o Res/Plugson32.manifest FentoyPlugson.exe
fi
