#!/bin/sh
# The package contains a fixed-size FAT32 image with the read-only live desktop.
set -eu
image=./FentoyDesktop.img
sectors=983040
digest=28e72f9dcfcfd9129f28beeb3b957b650fa6f34fc1541665eb59d3d30d8399a4
verify() {
    [ -f "$image" ] && [ ! -L "$image" ] &&
    [ "$(stat -c '%s' "$image")" -eq "$((sectors * 512))" ] &&
    printf '%s  %s\n' "$digest" "$image" | sha256sum -c - >/dev/null
}
case "${1:-}" in
    verify)
        if ! verify; then
            echo "Desktop image missing or invalid. Extract the complete installer archive." >&2
            exit 1
        fi
        ;;
    write)
        disk=$2
        sector=$3
        [ -b "$disk" ]
        [ ! -e "/sys/class/block/${disk##*/}/partition" ]
        case "$sector" in ''|*[!0-9]*) exit 1;; esac
        [ "$sector" -ge 67584 ]
        [ "$((sector + sectors))" -le "$(cat "/sys/class/block/${disk##*/}/size")" ]
        if [ "$((sector % 8))" -eq 0 ]; then
            dd if="$image" of="$disk" bs=4096 count="$((sectors / 8))" seek="$((sector / 8))" conv=fsync status=none
        else
            dd if="$image" of="$disk" bs=512 count="$sectors" seek="$sector" conv=fsync status=none
        fi
        echo 'Fentoy Desktop partition ready.'
        ;;
    locate)
        disk=$2
        # The writable data partition must not be used for desktop updates.
        case "$disk" in *[0-9]) stem=${disk}p;; *) stem=$disk;; esac
        efi="/sys/class/block/${stem##*/}2"
        desktop="/sys/class/block/${stem##*/}3"
        [ "$(cat "$desktop/size" 2>/dev/null)" = "$sectors" ]
        start=$(cat "$desktop/start")
        [ "$start" = "$(( $(cat "$efi/start") + $(cat "$efi/size") ))" ]
        [ "$(blkid -p -s LABEL -o value "${stem}3")" = FENTOYDESK ]
        printf '%s\n' "$start"
        ;;
    *) exit 1;;
esac
