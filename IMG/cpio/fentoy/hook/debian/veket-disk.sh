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

fentoy_os_install_dmsetup_by_fuse() {
    local drvdir=""
    vtlog "fentoy_os_install_dmsetup_by_fuse $*"

    mkdir -p $FENTOY_PATH/mnt/fuse $FENTOY_PATH/mnt/iso $FENTOY_PATH/mnt/squashfs

    fentoydm -p -f $FENTOY_PATH/fentoy_image_map -d $1 > $FENTOY_PATH/fentoy_dm_table
    fentoy_fuse_iso -f $FENTOY_PATH/fentoy_dm_table -m $FENTOY_PATH/mnt/fuse

    mount -t iso9660  $FENTOY_PATH/mnt/fuse/fentoy.iso    $FENTOY_PATH/mnt/iso
    
    
    for sfsfile in $(ls $FENTOY_PATH/mnt/iso/*drv_veket*.sfs); do
        mount -t squashfs $sfsfile  $FENTOY_PATH/mnt/squashfs        
        if [ -d $FENTOY_PATH/mnt/squashfs/lib/modules ]; then
            KoName=$(ls $FENTOY_PATH/mnt/squashfs/lib/modules/$2/kernel/drivers/md/dm-mod.ko*)
            if [ -n "$KoName" -a -f $KoName ]; then
                drvdir=$FENTOY_PATH/mnt/squashfs/lib/modules/$2
                break
            fi
        fi
        
        umount $FENTOY_PATH/mnt/squashfs
    done


    if [ -z "$drvdir" ]; then
        vtlog "retry for usr/lib dir"
        for sfsfile in $(ls $FENTOY_PATH/mnt/iso/*drv_veket*.sfs); do
            mount -t squashfs $sfsfile  $FENTOY_PATH/mnt/squashfs        
            if [ -d $FENTOY_PATH/mnt/squashfs/usr/lib/modules ]; then
                KoName=$(ls $FENTOY_PATH/mnt/squashfs/usr/lib/modules/$2/kernel/drivers/md/dm-mod.ko*)
                if [ -n "$KoName" -a -f $KoName ]; then
                    drvdir=$FENTOY_PATH/mnt/squashfs/usr/lib/modules/$2
                    break
                fi
            fi
            
            umount $FENTOY_PATH/mnt/squashfs
        done
    fi
    

    KoName=$(ls $drvdir/kernel/drivers/dax/dax.ko*)
    vtlog "insmod $KoName"
    insmod $KoName 
    
    KoName=$(ls $drvdir/kernel/drivers/md/dm-mod.ko*)
    vtlog "insmod $KoName"
    insmod $KoName 

    umount $FENTOY_PATH/mnt/squashfs
    umount $FENTOY_PATH/mnt/iso
    umount $FENTOY_PATH/mnt/fuse
}

fentoy_os_install_dmsetup() {
    vtlog "fentoy_os_install_dmsetup"
    
    if grep -q 'device-mapper' /proc/devices; then
        vtlog "device-mapper module already loaded"
        return;
    fi
    
    vtKerVer=$(uname -r)
    
    fentoy_os_install_dmsetup_by_fuse $1 $vtKerVer
}

wait_for_usb_disk_ready

vtdiskname=$(get_fentoy_disk_name)
if [ "$vtdiskname" = "unknown" ]; then
    vtlog "fentoy disk not found"
    PATH=$VTPATH_OLD
    exit 0
fi

fentoy_os_install_dmsetup $vtdiskname

fentoy_udev_disk_common_hook "${vtdiskname#/dev/}2" "noreplace"

blkdev_num=$($FENTOY_PATH/tool/dmsetup ls | grep fentoy | sed 's/.*(\([0-9][0-9]*\),.*\([0-9][0-9]*\).*/\1 \2/')
mknod -m 0666 /dev/fentoy b $blkdev_num

PATH=$VTPATH_OLD

set_fentoy_hook_finish
