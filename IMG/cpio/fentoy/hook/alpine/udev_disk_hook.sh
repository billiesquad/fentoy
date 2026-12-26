#!/fentoy/busybox/sh
#************************************************************************************
# Copyright (c) 2020, longpanda <admin@ventoy.net>
# 
# This program is free software; you can redistribute it and/or
# modify it under the terms of the GNU General Public License as
# published by the Free Software Foundation; either version 3 of the
# License, or (at your option) any later version.
# 
# This program is distributed in the hope that it will be useful, but
# WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the GNU
# General Public License for more details.
# 
# You should have received a copy of the GNU General Public License
# along with this program; if not, see <http://www.gnu.org/licenses/>.
# 
#************************************************************************************

. /fentoy/hook/fentoy-hook-lib.sh

PATH=$BUSYBOX_PATH:$FENTOY_PATH/tool:$PATH

wait_for_usb_disk_ready

vtdiskname=$(get_fentoy_disk_name)
if [ "$vtdiskname" = "unknown" ]; then
    vtlog "fentoy disk not found"
    PATH=$VTPATH_OLD
    exit 0
fi

#
# longpanda:
# Alpine initramfs doesn't contain dm-mod or fuse module, 
# and even the worse, the libpthread.so is not included too.
# So here we directly dump the modloop squashfs file from disk to rootfs.
# Fortunately, this file is not too big (< 100MB in alpine 3.11.3).
# After that:
#   1. mount the squashfs file
#   2. find the dm-mod module from the mountpoint and insmod
#   3. unmount and delete the squashfs file
#

MDEV="${vtdiskname#/dev/}2"

fentoydm -i -f $FENTOY_PATH/fentoy_image_map -d /dev/${MDEV:0:-1} > $FENTOY_PATH/iso_file_list

vtLine=$(grep '[-][-] modloop-lts ' $FENTOY_PATH/iso_file_list)
sector=$(echo $vtLine | awk '{print $(NF-1)}')
length=$(echo $vtLine | awk '{print $NF}')

echo -n "Mounting boot media, please wait ......"
fentoydm -e -f $FENTOY_PATH/fentoy_image_map -d /dev/${MDEV:0:-1} -s $sector -l $length -o /fentoy_modloop
echo "done"

mkdir -p $FENTOY_PATH/mnt
mount /fentoy_modloop $FENTOY_PATH/mnt

KoModPath=$(find $FENTOY_PATH/mnt/ -name 'dm-mod.ko*')
vtlog "KoModPath=$KoModPath"

if modinfo $KoModPath | grep -q 'depend.*dax'; then
    vtlog "First install dax mod ..."
    DaxModPath=$(echo $KoModPath | sed 's#md/dm-mod#dax/dax#')
    vtlog "insmod $DaxModPath"
    insmod $DaxModPath
fi

insmod $KoModPath

umount $FENTOY_PATH/mnt
rm -f /fentoy_modloop

fentoy_udev_disk_common_hook "$MDEV" "noreplace"

# OK finish
set_fentoy_hook_finish
