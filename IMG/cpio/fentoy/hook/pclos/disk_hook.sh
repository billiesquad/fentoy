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

VTPATH_OLD=$PATH; PATH=$BUSYBOX_PATH:$FENTOY_PATH/tool:$PATH

fentoy_os_install_device_mapper_by_unsquashfs() {
    vtlog "fentoy_os_install_device_mapper_by_unsquashfs $*"
    
    vtKoExt=$(fentoy_get_module_postfix)
    vtlog "vtKoExt=$vtKoExt"

    fentoydm -i -f $FENTOY_PATH/fentoy_image_map -d $1 > $FENTOY_PATH/iso_file_list

    vtline=$(grep '[-][-] livecd.sqfs '  $FENTOY_PATH/iso_file_list)    
    sector=$(echo $vtline | awk '{print $(NF-1)}')
    length=$(echo $vtline | awk '{print $NF}')
    
    fentoydm -E -f $FENTOY_PATH/fentoy_image_map -d $1 -s $sector -l $length -o $FENTOY_PATH/fsdisk
    
    dmModPath="/lib/modules/$2/kernel/drivers/md/dm-mod.$vtKoExt"
    echo $dmModPath > $FENTOY_PATH/fsextract
    fentoy_unsquashfs -d $FENTOY_PATH/sqfs -n -q -e $FENTOY_PATH/fsextract $FENTOY_PATH/fsdisk

    if [ -e $FENTOY_PATH/sqfs${dmModPath} ]; then
        vtlog "success $FENTOY_PATH/sqfs${dmModPath}"
        insmod $FENTOY_PATH/sqfs${dmModPath}
    else
        false
    fi
}


fentoy_os_install_device_mapper() {
    vtlog "fentoy_os_install_device_mapper"
    
    if grep -q 'device-mapper' /proc/devices; then
        vtlog "device-mapper module already loaded"
        return;
    fi
    
    vtKerVer=$(uname -r)
    if fentoy_os_install_device_mapper_by_unsquashfs $1 $vtKerVer; then
        vtlog "unsquashfs success"
    else
        vterr "unsquashfs failed"
    fi
}

wait_for_usb_disk_ready

vtdiskname=$(get_fentoy_disk_name)
fentoy_os_install_device_mapper $vtdiskname

fentoy_udev_disk_common_hook "${vtdiskname#/dev/}2"

PATH=$VTPATH_OLD

set_fentoy_hook_finish

