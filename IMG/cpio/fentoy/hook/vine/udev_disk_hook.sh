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

fentoy_os_install_dmsetup_by_ko() {
    vtlog "fentoy_os_install_dmsetup_by_ko $1"
    
    vtVer=$($BUSYBOX_PATH/uname -r)
    if $BUSYBOX_PATH/uname -m | $GREP -q 64; then
        vtBit=64
    else
        vtBit=32
    fi
    
    fentoy_extract_vtloopex $1  vine
    vtLoopExDir=$FENTOY_PATH/vtloopex/vine/vtloopex
    
    if [ -e $vtLoopExDir/dm-mod/$vtVer/$vtBit/dm-mod.ko.xz ]; then
        $BUSYBOX_PATH/xz -d $vtLoopExDir/dm-mod/$vtVer/$vtBit/dm-mod.ko.xz
        insmod $vtLoopExDir/dm-mod/$vtVer/$vtBit/dm-mod.ko
    fi
}

fentoy_os_install_dmsetup_by_rpm() {
    vtlog "fentoy_os_install_dmsetup_by_rpm $1"
    
    fentoy_usb_disk=$1

    # dump iso file location
    $FENTOY_PATH/tool/fentoydm -i -f $FENTOY_PATH/fentoy_image_map -d ${fentoy_usb_disk} > $FENTOY_PATH/iso_file_list

    # install dmsetup 
    LINE=$($GREP 'kernel-[0-9].*\.rpm'  $FENTOY_PATH/iso_file_list)
    if [ $? -eq 0 ]; then
        extract_rpm_from_line "$LINE" ${fentoy_usb_disk}
    fi

    vtKoName=$($BUSYBOX_PATH/find $FENTOY_PATH/rpm/ -name dm-mod.ko*)
    vtlog "vtKoName=$vtKoName"

    insmod $vtKoName
    
    $BUSYBOX_PATH/rm -rf $FENTOY_PATH/rpm/
}

if is_fentoy_hook_finished || not_fentoy_disk "${1:0:-1}"; then    
    exit 0
fi

fentoy_os_install_dmsetup_by_ko "/dev/$1"
if $GREP -q 'device.mapper' /proc/devices; then
    vtlog "device-mapper module install OK"
else
    fentoy_os_install_dmsetup_by_rpm "/dev/${1:0:-1}"
fi

fentoy_udev_disk_common_hook $*

blkdev_num=$($FENTOY_PATH/tool/dmsetup ls | $GREP fentoy | $SED 's/.*(\([0-9][0-9]*\),.*\([0-9][0-9]*\).*/\1:\2/')
blkdev_num_dev=$($FENTOY_PATH/tool/dmsetup ls | $GREP fentoy | $SED 's/.*(\([0-9][0-9]*\),.*\([0-9][0-9]*\).*/\1 \2/')
vtDM=$(fentoy_find_dm_id ${blkdev_num})

[ -b /dev/$vtDM ] || $BUSYBOX_PATH/mknod -m 0660 /dev/$vtDM b $blkdev_num_dev
$BUSYBOX_PATH/rm -rf /dev/mapper

#Create a fake IDE-CDROM driver can't be ide-scsi   /proc has been patched to /fentoy
$BUSYBOX_PATH/mkdir -p /fentoy
$BUSYBOX_PATH/cp -a /proc/ide /fentoy/
$BUSYBOX_PATH/mkdir -p /fentoy/ide/aztcd

echo 'ide' > /fentoy/ide/aztcd/driver
echo 'cdrom' > /fentoy/ide/aztcd/media


# OK finish
set_fentoy_hook_finish

exit 0
