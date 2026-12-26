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

FENTOY_RULE_DIR_PREFIX=""
FENTOY_PRINTK_LEVEL=0
FENTOY_UDEV_RULE_FILE_NAME="99-fentoy.rules"
FENTOY_UDEV_RULE_PREFIX="ACTION==\"add\", SUBSYSTEM==\"block\","


if [ -d /var/lib/dracut/hooks ]; then
    FENTOY_DRACUT_HOOKS=/var/lib/dracut/hooks
else
    FENTOY_DRACUT_HOOKS=/lib/dracut/hooks
fi

fentoy_close_printk() {
    FENTOY_PRINTK_LEVEL=$($CAT /proc/sys/kernel/printk | $AWK '{print $1}')
    if [ -e /proc/sys/kernel/printk ]; then
        echo 0 > /proc/sys/kernel/printk
    fi
}

fentoy_restore_printk() {
    if [ -e /proc/sys/kernel/printk ]; then
        echo $FENTOY_PRINTK_LEVEL > /proc/sys/kernel/printk
    fi
}

fentoy_set_rule_dir_prefix() {
    FENTOY_RULE_DIR_PREFIX=$1
}

fentoy_get_udev_conf_dir() {
    if [ -d $FENTOY_RULE_DIR_PREFIX/etc/udev/rules.d ]; then
        FENTOY_RULE_PATH=$FENTOY_RULE_DIR_PREFIX/etc/udev/rules.d
    elif [ -d $FENTOY_RULE_DIR_PREFIX/lib/udev/rules.d ]; then
        FENTOY_RULE_PATH=$FENTOY_RULE_DIR_PREFIX/lib/udev/rules.d
    else
        $BUSYBOX_PATH/mkdir -p $FENTOY_RULE_DIR_PREFIX/etc/udev/rules.d
        FENTOY_RULE_PATH=$FENTOY_RULE_DIR_PREFIX/etc/udev/rules.d
    fi
    echo -n "$FENTOY_RULE_PATH"
}

fentoy_get_udev_conf_path() {
    FENTOY_RULE_DIR=$(fentoy_get_udev_conf_dir)
    echo "$FENTOY_RULE_DIR/$FENTOY_UDEV_RULE_FILE_NAME"
}

fentoy_add_udev_auto_rule() {
    FENTOY_RULE_DIR=$(fentoy_get_udev_conf_dir)    
    cp -a $FENTOY_PATH/hook/default/90-fentoy-auto.rules $FENTOY_RULE_DIR/11-fentoy-auto.rules
    cp -a $FENTOY_PATH/hook/default/90-fentoy-auto.rules $FENTOY_RULE_DIR/90-fentoy-auto.rules
    chmod 0644 $FENTOY_RULE_DIR/*fentoy*
}


fentoy_add_kernel_udev_rule() {
    FENTOY_UDEV_RULE_PATH=$(fentoy_get_udev_conf_path)
    echo "KERNEL==\"$1\", $FENTOY_UDEV_RULE_PREFIX RUN+=\"$2\"" >> $FENTOY_UDEV_RULE_PATH
}

fentoy_add_udev_rule_with_name() {
    FENTOY_UDEV_RULE_DIR=$(fentoy_get_udev_conf_dir)
    echo "KERNEL==\"*2\", $FENTOY_UDEV_RULE_PREFIX RUN+=\"$1\"" >> $FENTOY_UDEV_RULE_DIR/$2
}

fentoy_add_udev_rule_with_path() {
    echo "KERNEL==\"*2\", $FENTOY_UDEV_RULE_PREFIX RUN+=\"$1\"" >> $2
}

fentoy_add_udev_rule() {
    FENTOY_UDEV_RULE_PATH=$(fentoy_get_udev_conf_path)
    echo "KERNEL==\"*2\", $FENTOY_UDEV_RULE_PREFIX RUN+=\"$1\"" >> $FENTOY_UDEV_RULE_PATH
}

#
# It seems there is a bug in somw version of systemd-udevd
# https://bugs.debian.org/cgi-bin/bugreport.cgi?bug=869719
#
fentoy_systemd_udevd_work_around() {
    for vtdir in 'lib' 'usr/lib'; do
    
        VTSYSTEMUDEV="$FENTOY_RULE_DIR_PREFIX/$vtdir/systemd/system/systemd-udevd.service"
        if [ -e $VTSYSTEMUDEV ]; then
            if $GREP -q 'SystemCallArchitectures.*native' $VTSYSTEMUDEV; then
                $SED "s/.*\(SystemCallArchitectures.*native\)/#\1/g"  -i $VTSYSTEMUDEV
                break
            fi
        fi
    done
}


fentoy_print_yum_repo() {
    echo "[$1]"
    echo "name=$1"
    echo "baseurl=$2"
    echo "enabled=1"
    echo "gpgcheck=0"
    echo "priority=0"
}

fentoy_set_inotify_script() {
    echo $FENTOY_PATH/hook/$1 > $FENTOY_PATH/inotifyd-hook-script.txt
}

fentoy_set_loop_inotify_script() {
    echo $FENTOY_PATH/loop/$1 > $FENTOY_PATH/inotifyd-loop-script.txt
}

fentoy_check_insmod() {
    if [ -e $1 ]; then
        $BUSYBOX_PATH/insmod $1
    fi
}

fentoy_check_mount() {
    if [ -e $1 ]; then
        $BUSYBOX_PATH/mount $1 $2
    fi
}

fentoy_has_exfat_ko() {
    vtExfat=''
    vtKerVer=$($BUSYBOX_PATH/uname -r)
    if [ -d /lib/modules/$vtKerVer/kernel/fs/exfat ]; then
        vtExfat=$(ls /lib/modules/$vtKerVer/kernel/fs/exfat/)
    fi
    [ -n "$vtExfat" ]
}

fentoy_is_exfat_part() {
    $FENTOY_PATH/tool/fentoydump -s /fentoy/fentoy_os_param | $GREP -q exfat
}

fentoy_iso_scan_path() {
    if [ -f /sbin/iso-scan ]; then
        echo -n '/sbin/iso-scan'
    elif [ -f /bin/iso-scan ]; then
        echo -n '/bin/iso-scan'
    else
        echo -n ''
    fi
}

fentoy_has_iso_scan() {
    vtScanPath=$(fentoy_iso_scan_path)
    [ -n "$vtScanPath" ]
}

fentoy_rw_iso_scan() {
    vtScanPath=$(fentoy_iso_scan_path)
    if [ -n "$vtScanPath" ]; then
        if $GREP -q 'mount.* ro .*isoscan' $vtScanPath; then
            $SED -i 's/\(mount.*-o.*\) ro /\1 rw /' $vtScanPath
        fi
    fi
}

fentoy_iso_scan_check() {
    vtCheckOk=0
    if fentoy_is_exfat_part; then
        if fentoy_has_exfat_ko; then
            if fentoy_has_iso_scan; then
                vtCheckOk=1
            fi
        fi
    fi
    
    [ $vtCheckOk -eq 1 ]
}

fentoy_wrapper_dracut_hook() {
    echo "#/bin/sh" > $2
    echo "$BUSYBOX_PATH/sh $1" >> $2    
}
