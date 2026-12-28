#!/bin/sh
set -eu
cd "$(dirname "$0")"
: "${GRUB_MODULES:?Set GRUB_MODULES to the x86_64-efi module directory}"
"${GRUB_CHECK:-grub-script-check}" menu.cfg
"${GRUB_MKIMAGE:-grub-mkimage}" -d "$GRUB_MODULES" -p /EFI/FentoySide \
  -O x86_64-efi -o side.efi normal linux part_gpt fat iso9660 loopback test configfile \
  regexp echo read boot reboot sleep search search_fs_file search_fs_uuid gzio all_video gfxterm font
