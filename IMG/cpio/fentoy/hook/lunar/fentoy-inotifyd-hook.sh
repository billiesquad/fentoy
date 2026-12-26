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

VTPATH_OLD=$PATH; PATH=$BUSYBOX_PATH:$FENTOY_PATH/tool:$PATH

if is_inotify_fentoy_part $3; then

    vtlog "##### INOTIFYD: $2/$3 is created (YES) ..."

    vtlog "find fentoy partition ..."
    $BUSYBOX_PATH/sh $FENTOY_PATH/hook/default/udev_disk_hook.sh $3 noreplace
    
    blkdev_num=$($FENTOY_PATH/tool/dmsetup ls | grep fentoy | sed 's/.*(\([0-9][0-9]*\),.*\([0-9][0-9]*\).*/\1:\2/')
    vtDM=$(fentoy_find_dm_id ${blkdev_num})

    cp -a /dev/$vtDM /dev/fentoy
    mount -t iso9660 /dev/fentoy /sysroot
    
    set_fentoy_hook_finish
else
    vtlog "##### INOTIFYD: $2/$3 is created (NO) ..."
fi

PATH=$VTPATH_OLD
