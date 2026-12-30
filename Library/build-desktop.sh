#!/bin/bash
# Build in a disposable Linux VM. Argument is an Alpine 3.23 x86_64 root with packages-desktop.txt installed.
set -euo pipefail
src=$(cd -- "$(dirname -- "$0")" && pwd)
root=$(realpath "$1")
out=$(realpath -m "$2")
mkdir -p "$out"
test -x "$root/bin/busybox.static"
test -x "$root/usr/bin/firefox-esr"
test -x "$root/usr/bin/mksquashfs"
chroot "$root" sh -c 'command -v runuser'
set -- "$root"/lib/modules/*-lts
test "$#" -eq 1
kver=${1##*/}
bootstrap=$(mktemp -d "$out/boot.XXXXXXXX")
trap 'find "$bootstrap" -depth -delete' EXIT
install -d "$bootstrap"/{bin,sbin,dev,etc,lib,proc,sys,stage,newroot}
install -m 755 "$root/bin/busybox.static" "$bootstrap/bin/busybox"
install -m 755 "$src/bootstrap" "$bootstrap/init"
install -m 755 "$src/session" "$bootstrap/fentoy-session"
install -m 644 "$src/desktop.py" "$bootstrap/fentoy-desktop.py"
install -m 644 "$src/desktop_apps.py" "$bootstrap/fentoy-desktop-apps.py"
install -m 644 "$src/../INSTALL/library/catalog.js" "$bootstrap/fentoy-catalog.js"
install -m 644 "$src/library.py" "$bootstrap/fentoy-library.py"
install -m 644 "$src/transfer.py" "$bootstrap/fentoy-transfer.py"
install -m 644 "$src/links.py" "$bootstrap/fentoy-links.py"
install -m 644 "$src/maintenance.py" "$bootstrap/fentoy-maintenance.py"
install -m 644 "$src/recovery.py" "$bootstrap/fentoy-recovery.py"
install -m 644 "$src/../INSTALL/fentoy-tools.py" "$bootstrap/fentoy-tools.py"
for name in kmod blkid losetup; do
    command=$(chroot "$root" sh -c "command -v $name")
    real=$(chroot "$root" readlink -f "$command")
    install -D -m 755 "$root$real" "$bootstrap/sbin/$name"
    while read -r lib; do
        install -D -m 755 "$root$lib" "$bootstrap$lib"
    done < <(chroot "$root" ldd "$command" | awk '/=> \// {print $3}; /^\s*\// {print $1}')
done
install -m 755 "$root/lib/ld-musl-x86_64.so.1" "$bootstrap/lib/ld-musl-x86_64.so.1"
ln -sf kmod "$bootstrap/sbin/modprobe"
mkdir -p "$bootstrap/lib/modules/$kver"
for module in loop overlay squashfs ahci nvme virtio_pci virtio_blk virtio_scsi sd_mod xhci_pci \
    ehci_pci ohci_pci uhci_hcd usb_storage uas vfat exfat ntfs3 ext4 nls_cp437 nls_ascii nls_utf8; do
    while read -r path; do
        install -D -m 644 "$root$path" "$bootstrap$path"
    done < <(chroot "$root" modprobe --set-version "$kver" --show-depends "$module" | awk '/^insmod / {print $2}')
done
cp "$root/lib/modules/$kver"/modules.* "$bootstrap/lib/modules/$kver/"
(cd "$bootstrap" && find . -print0 | cpio --null -o -H newc | gzip -1 > "$out/desktop.initrd")
cp "$root/boot/vmlinuz-lts" "$out/vmlinuz"
cp "$root/boot/config-$kver" "$out/kernel.config"
chroot "$root" apk info -v >"$out/packages-installed.txt"

chroot "$root" /bin/busybox --install -s
if ! grep -q '^fentoy:' "$root/etc/passwd"; then
    chroot "$root" addgroup -g 1000 fentoy
    chroot "$root" adduser -D -u 1000 -G fentoy -s /bin/ash fentoy
fi
install -d "$root/opt/library/library" "$root/etc/NetworkManager/conf.d"
install -d -o 1000 -g 1000 "$root/home/fentoy/Downloads"
printf '[main]\ndhcp=internal\nrc-manager=file\n' >"$root/etc/NetworkManager/conf.d/library.conf"
chmod 1777 "$root/tmp"
ln -sf /usr/bin/aria2c "$root/opt/library/aria2c"
for name in desktop.py desktop_apps.py library.py links.py live.py transfer.py panels.py openbox.xml maintenance.py recovery.py doctor.py; do
    install -m 644 "$src/$name" "$root/opt/library/$name"
done
install -m 644 "$src/../INSTALL/fentoy-tools.py" "$root/opt/library/fentoy-tools.py"
install -m 644 "$src/../INSTALL/library/catalog.js" "$root/opt/library/library/catalog.js"
install -m 644 "$src/../COPYING" "$root/opt/library/COPYING"
install -m 644 "$out/packages-installed.txt" "$root/opt/library/packages-installed.txt"

# Keep runtime libraries, package notices and Wi-Fi firmware. Exclude unused hardware classes and build files.
cat >"$root/tmp/desktop-excludes" <<'EOF'
*.apk
boot/*
dev/*
proc/*
run/*
sys/*
tmp/*
var/cache/*
var/log/*
usr/include/*
usr/share/man/*
usr/share/doc/*
usr/share/locale/*
usr/lib/dri/*
usr/lib/libLLVM*
usr/lib/libgallium*
lib/firmware/intel/ipu*
lib/firmware/intel/vpu*
lib/modules/*/kernel/drivers/media/*
lib/modules/*/kernel/drivers/infiniband/*
lib/modules/*/kernel/drivers/staging/*
EOF
case "$out/" in "$root/"*) echo 'Output directory must be outside the Alpine root.' >&2; exit 1;; esac
"$root/lib/ld-musl-x86_64.so.1" --library-path "$root/lib:$root/usr/lib" \
    "$root/usr/bin/mksquashfs" "$root" "$out/desktop.squashfs" -noappend -no-progress -comp zstd \
    -b 262144 -Xcompression-level 8 -processors 5 -wildcards -ef "$root/tmp/desktop-excludes"
python3 "$src/pack-desktop.py" "$out/desktop.squashfs" "$out/vmlinuz" "$out/desktop.initrd" "$out/FentoyDesktop.tar"
# Prepare the dedicated partition image consumed by both installers.
image=$(mktemp "$out/desktop-fat.XXXXXXXX")
trap 'find "$bootstrap" -depth -delete; rm -f -- "$image"' EXIT
truncate -s 480M "$image"
mkfs.vfat -F 32 -s 8 -n FENTOYDESK -i f3260001 "$image"
mcopy -i "$image" "$out/FentoyDesktop.tar" ::FentoyDesktop.tar
mv -- "$image" "$out/FentoyDesktop.img"
sha256sum "$out/FentoyDesktop.img"
