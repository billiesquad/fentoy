#!/bin/bash
# Run as root inside a disposable Linux builder. Argument is a fresh Alpine root.
set -euo pipefail
cd "$1"
test -f boot/vmlinuz-lts
test -x usr/bin/aria2c
test -x usr/bin/Xorg
test -x usr/bin/python3
if ! grep -q '^messagebus:' etc/passwd; then
    chroot . addgroup -S messagebus
    chroot . adduser -S -D -H -G messagebus messagebus
fi
chroot . /bin/busybox --install -s
mkdir -p dev proc sys run root tmp mnt var/lib/dbus opt/library etc/NetworkManager/conf.d
chmod 1777 tmp
printf '[main]\ndhcp=internal\nrc-manager=file\n' > etc/NetworkManager/conf.d/library.conf
ln -sf /usr/bin/aria2c opt/library/aria2c
cp boot/vmlinuz-lts ../vmlinuz
chroot . apk info -v > ../packages-installed.txt
# Keep the firmware for Wi-Fi and Ethernet. The display uses the firmware framebuffer.
find bin dev etc home lib media mnt opt proc root run sbin srv sys tmp usr var \
    \( -path 'var/cache/*' -o -path 'lib/apk/db' -o -path 'usr/share/man' -o -path 'usr/share/doc' \
    -o -path 'usr/lib/libLLVM*' -o -path 'usr/lib/dri' -o -path 'usr/lib/libgallium*' \
    -o -path 'lib/modules/*/kernel/sound' -o -path 'lib/modules/*/kernel/drivers/media' \
    -o -path 'lib/modules/*/kernel/drivers/infiniband' -o -name __pycache__ \
    -o \( -path 'lib/firmware/intel/*' ! -path 'lib/firmware/intel/iwlwifi*' \) \) -prune \
    -o -print0 | cpio --null -o -H newc | chroot . /usr/bin/zstd -1 --stdout > ../root.zst
ls -lh ../root.zst
