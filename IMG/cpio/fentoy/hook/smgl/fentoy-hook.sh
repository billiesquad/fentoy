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

PATH=$PATH:$FENTOY_PATH/busybox

mkdir /fentoy_rdroot

mknod -m 660 /ram0 b 1 0

dd if=/initrd001 of=/ram0
rm -f /initrd001

mount /ram0 /fentoy_rdroot

vtSize=$(du -m -s $FENTOY_PATH | awk '{print $1}')
let vtSize=vtSize+4

mkdir -p /fentoy_rdroot/fentoy
mount -t tmpfs -o size=${vtSize}m tmpfs /fentoy_rdroot/fentoy
cp -a /fentoy/* /fentoy_rdroot/fentoy/


cd /fentoy_rdroot

sed "/scan_cdroms *$/i $BUSYBOX_PATH/sh $FENTOY_PATH/hook/smgl/disk_hook.sh" -i sbin/smgl.init


