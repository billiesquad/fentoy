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
    exit 0
fi

/usr/bin/insmod  $FENTOY_PATH/modules/dm-mod.ko*

fentoy_udev_disk_common_hook "${vtdiskname#/dev/}2" "noreplace"
fentoy_create_dev_fentoy_part


mkdir -p /fentoy/tmpmnt
mount /dev/fentoy3 /fentoy/tmpmnt
mount --bind /fentoy/tmpmnt/lib/modules   /lib/modules

for mod in loop iso9660 ntfs ntfs3 exfat ext2 ext3 ext4 xfs btrfs; do
    vtlog "modprobe $mod"
    /usr/bin/modprobe $mod >> $VTLOG 2>&1
done

umount /lib/modules
umount /fentoy/tmpmnt

fentoy_remove_all_dm


vtimgname=$(get_fentoy_iso_name)
if [ "$vtimgname" = "unknown" -o -z "$vtimgname" ]; then
    vterr "image file path not found"
    exit 0
fi

if echo "$vtdiskname" | $EGREP -q "nvme|mmc|nbd"; then
    vtdatapart=${vtdiskname}p1
else
    vtdatapart=${vtdiskname}1
fi

# rw: the holo hook mounts the image rootfs rw
mkdir -p /run/fentoy-media

if mount "$vtdatapart" /run/fentoy-media >>$VTLOG 2>&1; then    
    vtlog "mounted $vtdatapart at /run/fentoy-media OK"
    mount | grep fentoy >>$VTLOG 2>&1    
else
    vtlog "mounted $vtdatapart at /run/fentoy-media failed"
    exit 0
fi


vtimgfile="/run/fentoy-media${vtimgname}"
if ! [ -f "$vtimgfile" ]; then
    vterr "$vtimgfile not found on data partition"
    umount /run/fentoy-media >>$VTLOG 2>&1
    exit 0
fi


vtloopdev=$(losetup -f)
if [ -z "$vtloopdev" ]; then
    vterr "no free loop device"
    exit 0
fi

if ! losetup -P "$vtloopdev" "$vtimgfile" >>$VTLOG 2>&1; then
    vterr "losetup $vtloopdev $vtimgfile failed"
    exit 0
fi
vtlog "attached $vtimgfile to $vtloopdev"

vtloop=0
while ! [ -e "${vtloopdev}p2" ]; do
    let vtloop=vtloop+1
    if [ $vtloop -gt 10 ]; then
        break
    fi
    $SLEEP 0.3
done

# exact /dev path avoids PARTLABEL/LABEL/UUID collisions with an installed SteamOS
if [ -e "${vtloopdev}p2" ]; then
    ln -s "${vtloopdev}p2" /dev/steamos-media-efi
    vtlog "/dev/steamos-media-efi -> ${vtloopdev}p2"
else
    vterr "${vtloopdev}p2 not created, partition scan failed"
fi

