#!/bin/sh
# Fully unpack the built release artifacts and run the upstream-string scanner
# (scripts/scan_tree.py) over everything inside them, including compressed
# xz members, the cpio initrd, the LiveCD squashfs modules and the EFI image.
#
# Usage: scripts/scan_artifacts.sh <dist-dir> <work-dir>
#
# <dist-dir> must contain fentoy-*-linux.tar.gz, fentoy-*-windows.zip and
# fentoy-*-livecd.iso. Requires: tar, unzip, xorriso, cpio, unsquashfs, xz,
# mtools (mcopy/mdir) and python3. Exits non-zero when anything suspicious is
# found or an archive cannot be unpacked.
set -eu

if [ $# -lt 2 ]; then
    echo "usage: $0 <dist-dir> <work-dir>" >&2
    exit 2
fi

DIST=$(cd "$1" && pwd)
WORK=$2
HERE=$(cd "$(dirname "$0")" && pwd)
SCAN="$HERE/scan_tree.py"

for tool in tar unzip xorriso cpio unsquashfs xz python3 mcopy mdir; do
    command -v "$tool" >/dev/null 2>&1 || { echo "error: missing required tool: $tool" >&2; exit 1; }
done

TARBALL=$(ls "$DIST"/fentoy-*-linux.tar.gz 2>/dev/null | head -n 1)
ZIPBALL=$(ls "$DIST"/fentoy-*-windows.zip 2>/dev/null | head -n 1)
ISO=$(ls "$DIST"/fentoy-*-livecd.iso 2>/dev/null | head -n 1)
[ -n "$TARBALL" ] && [ -n "$ZIPBALL" ] && [ -n "$ISO" ] || {
    echo "error: expected fentoy-*-{linux.tar.gz,windows.zip,livecd.iso} in $DIST" >&2
    exit 1
}

rm -rf "$WORK"
mkdir -p "$WORK/linux" "$WORK/windows" "$WORK/iso" "$WORK/initrd" "$WORK/efi_img" "$WORK/squashfs"

echo "== unpacking $(basename "$TARBALL")"
tar -xzf "$TARBALL" -C "$WORK/linux"

echo "== unpacking $(basename "$ZIPBALL")"
unzip -q "$ZIPBALL" -d "$WORK/windows"

echo "== unpacking $(basename "$ISO")"
xorriso -osirrox on -indev "$ISO" -extract / "$WORK/iso" > "$WORK/xorriso.log" 2>&1 || {
    cat "$WORK/xorriso.log" >&2
    echo "error: failed to extract ISO" >&2
    exit 1
}

# The LiveCD initrd is an uncompressed newc cpio archive with xzm squashfs modules.
INITRD=$(find "$WORK/iso" -type f -name initrd | head -n 1)
if [ -z "$INITRD" ]; then
    echo "error: initrd not found inside ISO" >&2
    exit 1
fi
# Device nodes in the initrd cannot be created by a non-root user; tolerate that
# specific cpio error and fail on anything else.
cpio_rc=0
( cd "$WORK/initrd" && cpio -idmu --quiet --no-absolute-filenames < "$INITRD" ) 2> "$WORK/cpio.err" || cpio_rc=$?
if grep -v 'Cannot mknod' "$WORK/cpio.err" | grep -q .; then
    cat "$WORK/cpio.err" >&2
    echo "error: cpio failed to extract initrd (rc=$cpio_rc)" >&2
    exit 1
fi
if [ "$cpio_rc" -ne 0 ] && ! grep -q 'Cannot mknod' "$WORK/cpio.err"; then
    cat "$WORK/cpio.err" >&2
    echo "error: cpio failed to extract initrd (rc=$cpio_rc)" >&2
    exit 1
fi
XZM_COUNT=0
for xzm in "$WORK"/initrd/*.xzm; do
    [ -f "$xzm" ] || continue
    name=$(basename "$xzm" .xzm)
    unsquashfs -n -no-xattrs -d "$WORK/squashfs/$name" "$xzm" >> "$WORK/unsquashfs.log" 2>&1 || {
        cat "$WORK/unsquashfs.log" >&2
        echo "error: failed to extract squashfs module $xzm" >&2
        exit 1
    }
    XZM_COUNT=$((XZM_COUNT + 1))
done
if [ "$XZM_COUNT" -eq 0 ]; then
    echo "error: no .xzm modules found in initrd" >&2
    exit 1
fi
echo "== extracted $XZM_COUNT squashfs module(s) from initrd"

# The EFI boot image is a FAT filesystem; extract it with mtools.
EFI_IMG=$(find "$WORK/iso" -type f -name 'efi.img' | head -n 1)
if [ -z "$EFI_IMG" ]; then
    echo "error: efi.img not found inside ISO" >&2
    exit 1
fi
mdir -i "$EFI_IMG" ::/ > /dev/null
mcopy -i "$EFI_IMG" -s ::/ "$WORK/efi_img/" || {
    echo "error: failed to extract efi.img" >&2
    exit 1
}

# The LiveCD initrd itself (script files under /FENTOY) is plain text inside the cpio.
echo "== scanning every extracted artifact"
python3 "$SCAN" "$WORK/linux" "$WORK/windows" "$WORK/iso" "$WORK/initrd" "$WORK/efi_img" "$WORK/squashfs"
