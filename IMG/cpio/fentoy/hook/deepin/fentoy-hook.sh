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

$CAT /proc/cmdline > /fentoy/cmdline
$SED 's#live-media=[^ ]*#live-media=/dev/mapper/fentoy#g' -i /fentoy/cmdline

if [ -e /init ] && $GREP -q '^mountroot$' /init; then
    echo "Here before mountroot ..." >> $VTLOG
    
    $SED  "/^mountroot$/i\\$BUSYBOX_PATH/sh $FENTOY_PATH/hook/deepin/disk_mount_hook.sh"  -i /init
    $SED  "/^mountroot$/i\\export LIVEMEDIA=/dev/mapper/fentoy"  -i /init
    $SED  "/^mountroot$/i\\export LIVE_MEDIA=/dev/mapper/fentoy"  -i /init

    $SED "/mount *[-]t *proc/a\\mount --bind /fentoy/cmdline /proc/cmdline" -i /init   

    if $GREP -q 'live-media=' /proc/cmdline; then
        if [ -f /scripts/casper ] && $GREP -q '^  *LIVEMEDIA=' /scripts/casper; then
            $SED "s#^  *LIVEMEDIA=.*#LIVEMEDIA=/dev/mapper/fentoy#" -i /scripts/casper
        fi        
    fi           
else
    echo "Here use udev hook ..." >> $VTLOG
    fentoy_systemd_udevd_work_around
    fentoy_add_udev_rule "$FENTOY_PATH/hook/deepin/udev_disk_hook.sh %k"
fi

if [ -f $FENTOY_PATH/autoinstall ]; then
    echo "Do auto install ..." >> $VTLOG
    $SED '/maybe_break[[:space:]]*init/i\/fentoy/busybox/sh /fentoy/hook/deepin/fentoy_autoinstall.sh >>/fentoy/autoinstall.log 2>&1' -i /init
fi
