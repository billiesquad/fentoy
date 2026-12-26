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

if is_fentoy_hook_finished; then
    exit 0
fi

vtlog "####### $0 $* ########"

VTPATH_OLD=$PATH; PATH=$BUSYBOX_PATH:$FENTOY_PATH/tool:$PATH

wait_for_usb_disk_ready

vtdiskname=$(get_fentoy_disk_name)
if [ "$vtdiskname" = "unknown" ]; then
    vtlog "fentoy disk not found"
    PATH=$VTPATH_OLD
    exit 0
fi

if grep -q 'device-mapper' /proc/devices; then
    vtlog "dm-mod already loaded"
else
    vtlog "dm-mod not loaded, get from squashfs"

    fentoydm -i -f $FENTOY_PATH/fentoy_image_map -d $vtdiskname > $FENTOY_PATH/iso_file_list

    vtline=$(grep '[-][-] drivers-.*\.squashfs'  $FENTOY_PATH/iso_file_list)
    sector=$(echo $vtline | awk '{print $(NF-1)}')
    length=$(echo $vtline | awk '{print $NF}')

    fentoydm -e -f $FENTOY_PATH/fentoy_image_map -d $vtdiskname -s $sector -l $length -o $FENTOY_PATH/driver.squashfs
    mount -t squashfs $FENTOY_PATH/driver.squashfs /lib/modules
    modprobe dm-mod

    umount /lib/modules
    rm -f $FENTOY_PATH/driver.squashfs
fi

fentoy_udev_disk_common_hook "${vtdiskname#/dev/}2" "noreplace"

blkdev_num=$($FENTOY_PATH/tool/dmsetup ls | grep fentoy | sed 's/.*(\([0-9][0-9]*\),.*\([0-9][0-9]*\).*/\1:\2/')
blkdev_dev=$($FENTOY_PATH/tool/dmsetup ls | grep fentoy | sed 's/.*(\([0-9][0-9]*\),.*\([0-9][0-9]*\).*/\1 \2/')
vtDM=$(fentoy_find_dm_id ${blkdev_num})

if ! [ -b /dev/$vtDM ]; then
    mknod -m 0660 /dev/$vtDM b $blkdev_dev
fi

if mount /dev/$vtDM /media/ydfs; then
    vtlog "mount success"
else
    vtlog "mount failed"
fi

PATH=$VTPATH_OLD

set_fentoy_hook_finish
