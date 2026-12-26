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

. $FENTOY_PATH/hook/fentoy-os-lib.sh

# Step 1: dd initrd file to ramdisk
vtRamdiskFile=$($BUSYBOX_PATH/ls /initrd* | $HEAD -n1)
$BUSYBOX_PATH/mknod -m 0666 /ram0 b 1 0
$BUSYBOX_PATH/dd if=$vtRamdiskFile of=/ram0 status=none
$BUSYBOX_PATH/rm -f $vtRamdiskFile

# Step 2: mount ramdisk
$BUSYBOX_PATH/mkdir -p /fentoy_rdroot
fentoy_close_printk
$BUSYBOX_PATH/mount /ram0 /fentoy_rdroot
fentoy_restore_printk

# Step 3: Copy fentoy tool to new root directory.
# Here we make a tmpfs mount to avoid ramdisk out of space (additional space is for log).
vtSize=$($BUSYBOX_PATH/du -m -s $FENTOY_PATH | $BUSYBOX_PATH/awk '{print $1}')
let vtSize=vtSize+4

$BUSYBOX_PATH/mkdir -p /fentoy_rdroot/fentoy
$BUSYBOX_PATH/mount -t tmpfs -o size=${vtSize}m tmpfs /fentoy_rdroot/fentoy
$BUSYBOX_PATH/cp -a /fentoy/* /fentoy_rdroot/fentoy/


# Step 4: add hook in linuxrc&rc.sysinit script file
vtLine=$($GREP -n "^find_cdrom" /fentoy_rdroot/linuxrc | $GREP -v '(' | $AWK -F: '{print $1}')
$SED "$vtLine aif test -d /fentoy; then $BUSYBOX_PATH/sh $FENTOY_PATH/hook/pclos/disk_hook.sh; fi" -i /fentoy_rdroot/linuxrc
$SED "$vtLine aif test -d /initrd/fentoy; then ln -s /initrd/fentoy /fentoy; fi" -i /fentoy_rdroot/linuxrc


vtRcInit=$($BUSYBOX_PATH/tail /fentoy_rdroot/linuxrc | $GREP 'exec ' | $AWK '{print $2}')
if [ -e /fentoy_rdroot$vtRcInit ]; then
    vtRcInit=/fentoy_rdroot$vtRcInit
else
    vtRcInit=/fentoy_rdroot/etc/rc.d/rc.sysinit
fi

echo 'exec /sbin/init' >> $vtRcInit
