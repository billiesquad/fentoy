#!/bin/bash
set -euo pipefail
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
: "${GRUB_MODULES:?x86_64-efi module directory required}"
: "${BIOS_MODULES:?i386-pc module directory required}"
mkimage=${GRUB_MKIMAGE:-grub-mkimage}
printf 'search --file --set=root /EFI/FentoyLiveCD\nset prefix=($root)/EFI/boot\n' > library-embed.cfg
modules='normal linux fat iso9660 search search_fs_file part_gpt part_msdos configfile test boot echo gzio all_video serial'
"$mkimage" -O x86_64-efi -d "$GRUB_MODULES" -p /EFI/boot -c library-embed.cfg -o bootx64.efi $modules
"$mkimage" -O i386-pc-eltorito -d "$BIOS_MODULES" -p /EFI/boot -c library-embed.cfg -o cdrom.img biosdisk $modules
dd if=/dev/zero of=efi.img bs=1M count=3
mkfs.vfat efi.img
mmd -i efi.img ::EFI ::EFI/BOOT
mcopy -i efi.img bootx64.efi ::EFI/BOOT/BOOTX64.EFI
