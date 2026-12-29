#!/bin/sh
# Called only after a successful install or update. Leave existing files intact.
set -eu
name=FentoyDesktop.tar
digest=671e2d3deaaed4300d9a8c035099e7991b50d657e0d362218497cf3b89289ab1
test -e "./$name" || test -L "./$name" || exit 0
test -e "./$name" || test -L "./$name" || exit 0
test -e "./$name" || test -L "./$name" || exit 0
test -e "./$name" || test -L "./$name" || exit 0
test -e "./$name" || test -L "./$name" || exit 0
test -f "./$name" && test ! -L "./$name" || exit 1
disk=$1
case "$disk" in /dev/*) ;; *) exit 1 ;; esac
test -b "$disk" || exit 1
. ./tool/fentoy_lib.sh
part=$(get_disk_part_name "$disk" 1)
node=/sys/class/block/${part##*/}
i=0
while [ ! -b "$part" ] && [ "$i" -lt 6 ]; do
    sleep 1
    i=$((i + 1))
done
test -b "$part"
test "$(readlink -f "$node/..")" = "$(readlink -f "/sys/class/block/${disk##*/}")"
test "$(cat "$node/partition")" = 1
test "$(cat "$node/start")" = 2048
# Never write through an existing user mount or cross a link on the device.
if findmnt -rn -S "$part" >/dev/null; then exit 1; fi
fs=$(blkid -p -s TYPE -o value "$part")
case "$fs" in exfat|vfat|ntfs|ext[234]|xfs) ;; *) exit 1 ;; esac
dir=$(mktemp -d /tmp/fentoy-library.XXXXXXXX)
tmp=
mounted=no
cleanup() {
    if [ "$mounted" = yes ]; then
        if [ -n "$tmp" ]; then rm -f -- "$tmp"; fi
        umount "$dir" || exit 1
    fi
    rmdir "$dir"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM
if ! mount -t "$fs" -o rw,nosuid,nodev,noexec "$part" "$dir"; then
    [ "$fs" = exfat ] || exit 1
    mount.exfat-fuse -o rw,nosuid,nodev,noexec "$part" "$dir"
fi
mounted=yes
dest=$dir/$name
test ! -L "$dest"
if [ ! -e "$dest" ]; then
    tmp=$(mktemp "$dir/.fentoy-library.XXXXXXXX")
    cat "./$name" > "$tmp"
    printf '%s  %s\n' "$digest" "$tmp" | sha256sum -c - >/dev/null
    mv -nT -- "$tmp" "$dest"
    test ! -e "$tmp"
    tmp=
else
    test -f "$dest"
    printf '%s  %s\n' "$digest" "$dest" | sha256sum -c - >/dev/null
fi
echo 'Fentoy Desktop ready.'
