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

vtKerVer=$(uname -r)
if uname -m | grep -q 64; then
    vtBit=64
else
    vtBit=32
fi

if grep -q "device-mapper" /proc/devices; then
    vtlog "device-mapper enabled by system"
else
    if [ -f $FENTOY_PATH/vtloopex/dm-mod/$vtKerVer/$vtBit/dax.ko.xz ]; then
        xz -d $FENTOY_PATH/vtloopex/dm-mod/$vtKerVer/$vtBit/dax.ko.xz
        insmod $FENTOY_PATH/vtloopex/dm-mod/$vtKerVer/$vtBit/dax.ko
    fi

    if [ -f $FENTOY_PATH/vtloopex/dm-mod/$vtKerVer/$vtBit/dm-mod.ko.xz ]; then
        xz -d $FENTOY_PATH/vtloopex/dm-mod/$vtKerVer/$vtBit/dm-mod.ko.xz
        insmod $FENTOY_PATH/vtloopex/dm-mod/$vtKerVer/$vtBit/dm-mod.ko
    fi
fi

wait_for_usb_disk_ready

vtdiskname=$(get_fentoy_disk_name)
if [ "$vtdiskname" = "unknown" ]; then
    vtlog "fentoy disk not found"
    PATH=$VTPATH_OLD
    exit 0
fi

fentoy_udev_disk_common_hook "${vtdiskname#/dev/}2" "noreplace"

fentoy_create_dev_fentoy_part

mkdir /fentoy/mnt
mount /dev/fentoy2 /fentoy/mnt
rm -f /fentoy/mnt/.please_resize_me
sync
umount /fentoy/mnt

PATH=$VTPATH_OLD

set_fentoy_hook_finish
