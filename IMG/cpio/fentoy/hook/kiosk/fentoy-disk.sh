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

fentoy_os_install_dmsetup_by_unsquashfs() {
    vtlog "fentoy_os_install_dmsetup_by_unsquashfs $*"
    
    vtKerVer=$(uname -r)
    vtKoPo=$(fentoy_get_module_postfix)
    vtlog "vtKerVer=$vtKerVer vtKoPo=$vtKoPo"

    fentoydm -i -f $FENTOY_PATH/fentoy_image_map -d $1 > $FENTOY_PATH/iso_file_list

    vtline=$(grep '[-][-] .*kernel.xzm '  $FENTOY_PATH/iso_file_list)    
    sector=$(echo $vtline | awk '{print $(NF-1)}')
    length=$(echo $vtline | awk '{print $NF}')
    
    vtlog "vtline=$vtline  sector=$sector  length=$length"
    
    fentoydm -e -f $FENTOY_PATH/fentoy_image_map -d $1 -s $sector -l $length -o $FENTOY_PATH/kernel.xzm
    mkdir -p $FENTOY_PATH/sqfs  
    mount $FENTOY_PATH/kernel.xzm  $FENTOY_PATH/sqfs

    dmModPath="/lib/modules/$vtKerVer/kernel/drivers/md/dm-mod.$vtKoPo"    
    
    if [ -e $FENTOY_PATH/sqfs${dmModPath} ]; then
        vtlog "success $FENTOY_PATH/sqfs${dmModPath}"
        insmod $FENTOY_PATH/sqfs${dmModPath}
    else
        vterr "failed $FENTOY_PATH/sqfs${dmModPath}"
        false
    fi
    
    umount $FENTOY_PATH/sqfs
    rm -f $FENTOY_PATH/kernel.xzm
}

wait_for_usb_disk_ready

vtdiskname=$(get_fentoy_disk_name)
if [ "$vtdiskname" = "unknown" ]; then
    vtlog "fentoy disk not found"
    PATH=$VTPATH_OLD
    exit 0
fi

fentoy_os_install_dmsetup_by_unsquashfs $vtdiskname

fentoy_udev_disk_common_hook "${vtdiskname#/dev/}2" "noreplace"

PATH=$VTPATH_OLD

set_fentoy_hook_finish

