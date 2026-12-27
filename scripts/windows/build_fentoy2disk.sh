#!/usr/bin/env bash
# Build Fentoy2Disk for Windows with MinGW-w64 (x86/x64) and llvm-mingw (ARM/ARM64).
#
# Usage: scripts/windows/build_fentoy2disk.sh [x64|x86|arm64|arm|all]
# Environment:
#   MINGW64_CC / MINGW64_WINDRES   x86_64-w64-mingw32 toolchain
#   MINGW32_CC / MINGW32_WINDRES   i686-w64-mingw32 toolchain
#   LLVM_MINGW_BIN                 directory with aarch64-/armv7-w64-mingw32-clang
#   FENTOY_CI=1                    allow sudo to disable default-manifest.o
set -euo pipefail
. "$(dirname "$0")/common.sh"

TARGETS=${1:-all}
SRC="$ROOT/Fentoy2Disk/Fentoy2Disk"

INCS=(-Ishim -I. -Ifat_io_lib '-Iff14/source'
      '-Ixz-embedded-20130513/linux/include' '-Ixz-embedded-20130513/linux/include/linux'
      '-Ixz-embedded-20130513/userspace' -IRes)
SRCS=(AlertSuppress.c crc32.c DiskService.c DiskService_diskpart.c DiskService_vds_stub.c
      DiskService_wmsa.c
      fat_io_lib/fat_access.c fat_io_lib/fat_cache.c fat_io_lib/fat_filelib.c
      fat_io_lib/fat_format.c fat_io_lib/fat_misc.c fat_io_lib/fat_string.c
      fat_io_lib/fat_table.c fat_io_lib/fat_write.c
      ff14/source/diskio.c ff14/source/ff.c ff14/source/ffsystem.c ff14/source/ffunicode.c
      Language.c PartDialog.c PhyDrive.c process.c Utility.c Fentoy2Disk.c
      FentoyJson.c fentoy_cli.c WinDialog.c
      xz-embedded-20130513/linux/lib/decompress_unxz.c YesDialog.c)
LIBS=(-Wl,--allow-multiple-definition -lws2_32 -lpsapi -lcomctl32 -lshlwapi -lole32
      -ladvapi32 -luser32 -lgdi32 -lshell32 -loleaut32 -luuid -lcomdlg32 -lwinspool
      -lsetupapi -loleacc)

build_one() {
    local name=$1 cc=$2 wr=$3 defs=$4 res=$5 manifest=$6 out=$7
    local dir="$BUILD_ROOT/f2d-$name"
    rm -rf "$dir"
    mkdir -p "$dir"
    need_tool "$cc"
    need_tool "$wr"
    disable_default_manifest "$cc"

    prepare_rc "$SRC/Fentoy2Disk.rc" "$dir/Fentoy2Disk.rc"
    printf '1 24 "%s"\n' "$manifest" > "$dir/manifest.rc"

    ( cd "$SRC" && "$wr" -I "$SRC" -I "$SRC/Res" -i "$dir/Fentoy2Disk.rc" -o "$dir/res.o" -O coff --codepage=65001 )
    ( cd "$SRC" && "$wr" -I "$SRC" -i "$dir/manifest.rc" -o "$dir/man.o" -O coff )

    ( cd "$SRC" && "$cc" -O2 -DNDEBUG -DUNICODE -D_UNICODE $defs \
        -DFATFS_INC_FORMAT_SUPPORT=0 -DSTATIC=static -DINIT= -DWIN32 -D_WINDOWS \
        "${INCS[@]}" "${SRCS[@]}" "$dir/res.o" "$dir/man.o" \
        -o "$dir/$out" -mwindows -s "${LIBS[@]}" )
    cp -f "$dir/$out" "$OUT/$out"
    echo "built $OUT/$out ($(wc -c < "$OUT/$out") bytes)"
}

case "$TARGETS" in
    all|x64|x86|arm64|arm) ;;
    *) echo "usage: $0 [x64|x86|arm64|arm|all]" >&2; exit 2 ;;
esac

if [ "$TARGETS" = all ] || [ "$TARGETS" = x64 ]; then
    build_one x64 "$MINGW64_CC" "$MINGW64_WINDRES" '-DVTARCH_X64 -DVTBIT=64' \
        res64.o Res/Fentoy2Disk64.manifest Fentoy2Disk_X64.exe
fi
if [ "$TARGETS" = all ] || [ "$TARGETS" = x86 ]; then
    build_one x86 "$MINGW32_CC" "$MINGW32_WINDRES" '-DVTARCH_X86 -DVTBIT=32' \
        res32.o Res/Fentoy2Disk32.manifest Fentoy2Disk.exe
fi
if [ "$TARGETS" = all ] || [ "$TARGETS" = arm64 ]; then
    build_one arm64 "$ARM64_CC" "$ARM64_WINDRES" '-DVTARCH_ARM64 -DVTBIT=64' \
        res_arm64.o Res/Fentoy2DiskArm64.manifest Fentoy2Disk_ARM64.exe
fi
if [ "$TARGETS" = all ] || [ "$TARGETS" = arm ]; then
    build_one arm "$ARM32_CC" "$ARM32_WINDRES" '-DVTARCH_ARM -DVTBIT=32' \
        res_arm.o Res/Fentoy2DiskArm.manifest Fentoy2Disk_ARM.exe
fi
