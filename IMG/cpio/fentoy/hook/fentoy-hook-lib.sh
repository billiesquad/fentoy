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

FENTOY_PATH=/fentoy
BUSYBOX_PATH=$FENTOY_PATH/busybox
VTLOG=$FENTOY_PATH/log
FIND=$BUSYBOX_PATH/find
GREP=$BUSYBOX_PATH/grep
EGREP=$BUSYBOX_PATH/egrep
CAT=$BUSYBOX_PATH/cat
AWK=$BUSYBOX_PATH/awk
SED=$BUSYBOX_PATH/sed
SLEEP=$BUSYBOX_PATH/sleep
HEAD=$BUSYBOX_PATH/head
FENTOY_DM_PATH=/dev/mapper/fentoy
FENTOY_DEBUG_LEVEL=$($BUSYBOX_PATH/hexdump -n 1 -s 450 -e '1/1 "%02x"' $FENTOY_PATH/fentoy_os_param)
FENTOY_LINUX_REMOUNT=$($BUSYBOX_PATH/hexdump -n 1 -s 454 -e '1/1 "%02x"' $FENTOY_PATH/fentoy_os_param)
FENTOY_VLNK_BOOT=$($BUSYBOX_PATH/hexdump -n 1 -s 455 -e '1/1 "%02x"' $FENTOY_PATH/fentoy_os_param)
if [ -d /var/lib/dracut/hooks ]; then
    FENTOY_DRACUT_HOOKS=/var/lib/dracut/hooks
else
    FENTOY_DRACUT_HOOKS=/lib/dracut/hooks
fi

if [ "$FENTOY_DEBUG_LEVEL" = "01" ]; then
    if [ -e /dev/console ]; then
        VTLOG=/dev/console
    fi
fi


vtlog() {
    if [ "$VTLOG" = "$FENTOY_PATH/log" ]; then
        echo "$*" >>$VTLOG
    else
        echo -e "\033[32m $* \033[0m" > $VTLOG
        $SLEEP 2
    fi
}

vterr() {
    if [ "$VTLOG" = "$FENTOY_PATH/log" ]; then
        echo "$*" >>$VTLOG
    else
        echo -e "\n\033[31m $* \033[0m" > $VTLOG
        $SLEEP 30
    fi
}


fentoy_copy_file() {
    cp -a "$1" "$2"
    if [ -n "$3" ]; then
        chmod $3 "$2"
    fi
}


is_fentoy_hook_finished() {
    [ -e $FENTOY_PATH/hook_finish ]
}

set_fentoy_hook_finish() {
    echo 'Y' > $FENTOY_PATH/hook_finish

    if [ -f /fentoy/fentoy_iso_part_dm_cmd ]; then
        echo "### create iso part raw dm" >> $VTLOG
        $CAT $FENTOY_PATH/fentoy_raw_table >> $VTLOG
        echo "### iso part dm cmd" >> $VTLOG
        $CAT /fentoy/fentoy_iso_part_dm_cmd >> $VTLOG        
        $BUSYBOX_PATH/sh /fentoy/fentoy_iso_part_dm_cmd >>$VTLOG 2>&1        
        $BUSYBOX_PATH/mv /fentoy/fentoy_iso_part_dm_cmd  /fentoy/fentoy_iso_part_dm_cmd_bk
    fi
}

get_fentoy_disk_name() {
    if [ "$FENTOY_VLNK_BOOT" = "01" ]; then
        $FENTOY_PATH/tool/fentoydump -t /fentoy/fentoy_os_param
    else
        line=$($FENTOY_PATH/tool/fentoydump -f /fentoy/fentoy_os_param)
        if [ $? -eq 0 ]; then
            echo ${line%%#*}
        else    
            echo "unknown"
        fi
    fi
}

get_fentoy_iso_name() {
    line=$($FENTOY_PATH/tool/fentoydump -f /fentoy/fentoy_os_param)
    if [ $? -eq 0 ]; then
        echo ${line##*#}
    else    
        echo "unknown"
    fi
}

wait_for_usb_disk_ready() {
    vtloop=0
    while [ -n "Y" ]; do
        usb_disk=$(get_fentoy_disk_name)
        vtlog "wait_for_usb_disk_ready $usb_disk ..."
        
        if echo $usb_disk | $EGREP -q "nvme|mmc|nbd"; then
            vtpart2=${usb_disk}p2
        else
            vtpart2=${usb_disk}2
        fi
        
        if [ -e "${vtpart2}" ]; then
            vtlog "wait_for_usb_disk_ready $usb_disk finish"
            break
        else
            let vtloop=vtloop+1
            if [ $vtloop -gt 2 ]; then
                if [ "$VTLOG" != "$FENTOY_PATH/log" ]; then
                    $FENTOY_PATH/tool/fentoydump -f /fentoy/fentoy_os_param -v > $VTLOG
                fi
            fi
            $SLEEP 0.3
        fi
    done
}


check_usb_disk_ready() {
    if echo $1 | $EGREP -q "nvme|mmc|nbd"; then
        vtpart2=${1}p2
    else
        vtpart2=${1}2
    fi
    
    [ -e "${vtpart2}" ]
}

not_fentoy_disk() {
    if echo $1 | $EGREP -q "nvme.*p$|mmc.*p$|nbd.*p$"; then
        vtDiskName=${1:0:-1}
    else
        vtDiskName=$1
    fi

    if [ "$FENTOY_VLNK_BOOT" = "01" ]; then
        vtFentoyDisk=$($FENTOY_PATH/tool/fentoydump -t $FENTOY_PATH/fentoy_os_param)
        [ "$vtFentoyDisk" != "/dev/$vtDiskName" ]
    else
        if $FENTOY_PATH/tool/fentoydump -f $FENTOY_PATH/fentoy_os_param -c "$vtDiskName"; then
            $BUSYBOX_PATH/false
        else
            $BUSYBOX_PATH/true
        fi
    fi
}

fentoy_get_vblade_bin() {
    if $FENTOY_PATH/tool/vblade_64 -t >>$VTLOG 2>&1; then
        echo $FENTOY_PATH/tool/vblade_64
    else
        echo $FENTOY_PATH/tool/vblade_32
    fi
}

fentoy_find_bin_path() {        
    #must use built-in dmsetup, so first try fentoy path. Otherwise ubuntu installer unhappy. #3567
    if $BUSYBOX_PATH/which "$1" > /dev/null; then
        $BUSYBOX_PATH/which "$1"; return
    fi
    for fentoy_path in '/bin' '/sbin' '/usr/bin' '/usr/sbin' '/usr/local/bin' '/usr/local/sbin' '/root/bin'; do
        if [ -e "$fentoy_path/$1" ]; then
            echo "$fentoy_path/$1"; return
        fi
    done

    echo ""
}


fentoy_find_bin_run() {    
    vtsudo=0
    if [ "$1" = "sudo" ]; then
        shift
        vtsudo=1
    fi
    
    vtbinpath=$(fentoy_find_bin_path "$1")
    if [ -n "$vtbinpath" ]; then
        shift
        
        if [ $vtsudo -eq 0 ]; then
            vtlog "$vtbinpath $*"
            $vtbinpath $*
        else
            vtlog "sudo $vtbinpath $*"
            sudo $vtbinpath $*
        fi
    fi
}

fentoy_get_module_postfix() {
    vtKerVer=$($BUSYBOX_PATH/uname -r)
    vtLine=$($FIND /lib/modules/$vtKerVer/ -name *.ko* | $HEAD -n1)
    vtComp=${vtLine##*/*.ko}
    echo "ko$vtComp"
}

fentoy_check_dm_module() {
    if $GREP -q 'device-mapper' /proc/devices; then
        $BUSYBOX_PATH/true; return
    fi
    
    vtlog "device-mapper NOT found in /proc/devices, try to load kernel module"
    $BUSYBOX_PATH/modprobe dm_mod >>$VTLOG 2>&1
    $BUSYBOX_PATH/modprobe dm-mod >>$VTLOG 2>&1
    
    if ! $GREP -q 'device-mapper' /proc/devices; then
        vtlog "modprobe failed, now try to insmod ko..."
    
        $FIND /lib/modules/ -name "dm-mod.ko*" | while read vtline; do
            vtlog "insmod $vtline "
            $BUSYBOX_PATH/insmod $vtline >>$VTLOG 2>&1
            if [ $? -eq 0 ]; then
                vtlog "insmod success"
            else
                vtlog "insmod failed, try decompress"
                if echo $vtline | $GREP -q "\.zst"; then
                    $FENTOY_PATH/tool/zstdcat $vtline > $FENTOY_PATH/extract_dm_mod.ko
                    $BUSYBOX_PATH/insmod $FENTOY_PATH/extract_dm_mod.ko >>$VTLOG 2>&1
                fi
            fi
        done
    fi

    if $GREP -q 'device-mapper' /proc/devices; then
        vtlog "device-mapper found in /proc/devices after retry"
        $BUSYBOX_PATH/true; return
    else
        vtlog "device-mapper still NOT found in /proc/devices after retry"
        $BUSYBOX_PATH/false; return
    fi
}


create_fentoy_device_mapper() {
    vtlog "create_fentoy_device_mapper $*"
    
    FENTOY_DM_BIN=$(fentoy_find_bin_path dmsetup)
    if [ -z "$FENTOY_DM_BIN" ]; then
        vtlog "no dmsetup avaliable, lastly try inbox dmsetup"
        FENTOY_DM_BIN=$FENTOY_PATH/tool/dmsetup
    fi
    
    vtlog "dmsetup avaliable in system $FENTOY_DM_BIN"

    if fentoy_check_dm_module "$1"; then
        vtlog "device-mapper module check success"
    else
        vterr "Error: no dm module avaliable"
    fi
    
    $FENTOY_PATH/tool/fentoydm -p -f $FENTOY_PATH/fentoy_image_map -d $1 > $FENTOY_PATH/fentoy_dm_table
    $FENTOY_PATH/tool/fentoydm -r -f $FENTOY_PATH/fentoy_image_map -d $1 > $FENTOY_PATH/fentoy_raw_table    

    if [ -z "$2" ]; then
        $FENTOY_DM_BIN create fentoy $FENTOY_PATH/fentoy_dm_table >>$VTLOG 2>&1
    else
        $FENTOY_DM_BIN "$2" create fentoy $FENTOY_PATH/fentoy_dm_table >>$VTLOG 2>&1
    fi

    RAWDISKNAME=$($HEAD -n1 $FENTOY_PATH/fentoy_raw_table | $AWK '{print $4}')    
    echo "$FENTOY_DM_BIN create  FentoyPart  $FENTOY_PATH/fentoy_raw_table"  >  /fentoy/fentoy_iso_part_dm_cmd
    echo "echo 1 > $FENTOY_PATH/fentoy_raw_dm_done"                      >> /fentoy/fentoy_iso_part_dm_cmd
}

create_fentoy_loop_device_mapper() {
    vtLoop1=${1#/dev/}
    vtLoop2=${2#/dev/}
    
    vtlog "create_fentoy_loop_device_mapper $*"
    
    FENTOY_DM_BIN=$(fentoy_find_bin_path dmsetup)
    if [ -z "$FENTOY_DM_BIN" ]; then
        vtlog "no dmsetup avaliable, lastly try inbox dmsetup"
        FENTOY_DM_BIN=$FENTOY_PATH/tool/dmsetup
    fi
    
    vtlog "dmsetup avaliable in system $FENTOY_DM_BIN"

    if fentoy_check_dm_module; then
        vtlog "device-mapper module check success"
    else
        vterr "Error: no dm module avaliable"
    fi

    vtLoop2Size=$(cat /sys/block/$vtLoop2/size)
    echo "0 65 linear $1 0" > $FENTOY_PATH/fentoy_dm_table
    echo "65 $vtLoop2Size linear $2 0" >> $FENTOY_PATH/fentoy_dm_table

    $FENTOY_DM_BIN "--readonly" create fentoy $FENTOY_PATH/fentoy_dm_table >>$VTLOG 2>&1
}

create_fentoy_wrapper_device_mapper() {
    vtlog "create_fentoy_wrapper_device_mapper $*"
    
    FENTOY_DM_BIN=$(fentoy_find_bin_path dmsetup)
    if [ -z "$FENTOY_DM_BIN" ]; then
        vtlog "no dmsetup avaliable, lastly try inbox dmsetup"
        FENTOY_DM_BIN=$FENTOY_PATH/tool/dmsetup
    fi
    
    vtlog "dmsetup avaliable in system $FENTOY_DM_BIN"

    if fentoy_check_dm_module "$1"; then
        vtlog "device-mapper module check success"
    else
        vterr "Error: no dm module avaliable"
    fi
    
    $FENTOY_PATH/tool/fentoydm -w -f $FENTOY_PATH/fentoy_image_map -d $1 > $FENTOY_PATH/fentoy_dm_table
    
    FENTOY_LOOP_DEV=$(losetup -f)
    losetup $FENTOY_LOOP_DEV /fentoy/dmwrapper.bin
    $SED "s#/dev/loop0#$FENTOY_LOOP_DEV#" -i $FENTOY_PATH/fentoy_dm_table


    if [ -z "$2" ]; then
        $FENTOY_DM_BIN create fentoy $FENTOY_PATH/fentoy_dm_table >>$VTLOG 2>&1
    else
        $FENTOY_DM_BIN "$2" create fentoy $FENTOY_PATH/fentoy_dm_table >>$VTLOG 2>&1
    fi    
}

create_persistent_device_mapper() {
    vtlog "create_persistent_device_mapper $*"
    
    FENTOY_DM_BIN=$(fentoy_find_bin_path dmsetup)
    if [ -z "$FENTOY_DM_BIN" ]; then
        vtlog "no dmsetup avaliable, lastly try inbox dmsetup"
        FENTOY_DM_BIN=$FENTOY_PATH/tool/dmsetup
    fi
    
    vtlog "dmsetup avaliable in system $FENTOY_DM_BIN"
        
    if fentoy_check_dm_module "$1"; then
        vtlog "device-mapper module check success"
    else
        vterr "Error: no dm module avaliable"
    fi
    
    $FENTOY_PATH/tool/fentoydm -p -f $FENTOY_PATH/fentoy_persistent_map -d $1 > $FENTOY_PATH/persistent_dm_table        
    $FENTOY_DM_BIN create fentoy_persistent $FENTOY_PATH/persistent_dm_table >>$VTLOG 2>&1    
}



wait_for_fentoy_dm_disk_label() {
    DM=$($BUSYBOX_PATH/readlink $FENTOY_DM_PATH)    
    vtlog "wait_for_fentoy_dm_disk_label $DM ..."
    
    for i in 0 1 2 3 4 5 6 7 8 9; do
        vtlog "i=$i ####### ls /dev/disk/by-label/"
        ls -l /dev/disk/by-label/ >> $VTLOG
        
        if ls -l /dev/disk/by-label/ | $GREP -q "$DM"; then
            break
        else
            $SLEEP 1
        fi
    done
}

install_udeb_pkg() {
    if ! [ -e "$1" ]; then
        $BUSYBOX_PATH/false
        return
    fi
    
    if [ -d /tmp/fentoy_udeb ]; then
        $BUSYBOX_PATH/rm -rf /tmp/fentoy_udeb
    fi
    
    $BUSYBOX_PATH/mkdir -p /tmp/fentoy_udeb
    $BUSYBOX_PATH/cp -a "$1" /tmp/fentoy_udeb/
    
    CURDIR=$($BUSYBOX_PATH/pwd)
    cd /tmp/fentoy_udeb
    
    $BUSYBOX_PATH/ar x "$1"
    
    if [ -e 'data.tar.gz' ]; then
        $BUSYBOX_PATH/tar -xzf data.tar.gz -C /
    elif [ -e 'data.tar.xz' ]; then
        $BUSYBOX_PATH/tar -xJf data.tar.xz -C /
    elif [ -e 'data.tar.bz2' ]; then
        $BUSYBOX_PATH/tar -xjf data.tar.bz2 -C /
    elif [ -e 'data.tar.lzma' ]; then
        $BUSYBOX_PATH/tar -xaf data.tar.lzma -C /
    fi
    
    if [ -e 'control.tar.gz' ]; then
        $BUSYBOX_PATH/tar -xzf control.tar.gz -C /
    elif [ -e 'control.tar.xz' ]; then
        $BUSYBOX_PATH/tar -xJf control.tar.xz -C /
    elif [ -e 'control.tar.bz2' ]; then
        $BUSYBOX_PATH/tar -xjf control.tar.bz2 -C /
    elif [ -e 'control.tar.lzma' ]; then
        $BUSYBOX_PATH/tar -xaf control.tar.lzma -C /
    fi
    
    cd $CURDIR
    $BUSYBOX_PATH/rm -rf /tmp/fentoy_udeb
    $BUSYBOX_PATH/true
}


install_udeb_from_line() {
    vtlog "install_udeb_from_line $1"

    if ! [ -b "$2" ]; then
        vterr "disk #$2# not exist"
        return 
    fi

    sector=$(echo $1 | $AWK '{print $(NF-1)}')
    length=$(echo $1 | $AWK '{print $NF}')
    vtlog "sector=$sector  length=$length"
    
    $FENTOY_PATH/tool/fentoydm -e -f $FENTOY_PATH/fentoy_image_map -d ${2} -s $sector -l $length -o /tmp/xxx.udeb
    if [ -e /tmp/xxx.udeb ]; then
        vtlog "extract udeb file from iso success"
    else
        vterr "extract udeb file from iso fail"
        return
    fi
    
    install_udeb_pkg /tmp/xxx.udeb
    $BUSYBOX_PATH/rm -f /tmp/xxx.udeb
}

extract_file_from_line() {
    vtlog "extract_file_from_line $1 disk=#$2#"
    if ! [ -b "$2" ]; then
        vterr "disk #$2# not exist"
        return 
    fi

    sector=$(echo $1 | $AWK '{print $(NF-1)}')
    length=$(echo $1 | $AWK '{print $NF}')
    vtlog "sector=$sector  length=$length"
    
    $FENTOY_PATH/tool/fentoydm -e -f $FENTOY_PATH/fentoy_image_map -d ${2} -s $sector -l $length -o $3
    if [ -e $3 ]; then
        vtlog "extract file from iso success"
        $BUSYBOX_PATH/true
    else
        vterr "extract file from iso fail"
        $BUSYBOX_PATH/false
    fi
}

extract_rpm_from_line() {
    vtlog "extract_rpm_from_line $1 disk=#$2#"

    if ! [ -b "$2" ]; then
        vterr "disk #$2# not exist"
        return 
    fi

    sector=$(echo $1 | $AWK '{print $(NF-1)}')
    length=$(echo $1 | $AWK '{print $NF}')
    vtlog "sector=$sector  length=$length"
    
    $FENTOY_PATH/tool/fentoydm -e -f $FENTOY_PATH/fentoy_image_map -d ${2} -s $sector -l $length -o /tmp/xxx.rpm
    if [ -e /tmp/xxx.rpm ]; then
        vtlog "extract rpm file from iso success"
    else
        vterr "extract rpm file from iso fail"
        return
    fi
    
    CURPWD=$($BUSYBOX_PATH/pwd)
    
    $BUSYBOX_PATH/mkdir -p $FENTOY_PATH/rpm
    cd $FENTOY_PATH/rpm
    vtlog "extract rpm..."
    $BUSYBOX_PATH/rpm2cpio /tmp/xxx.rpm | $BUSYBOX_PATH/cpio -idm 2>>$VTLOG
    cd $CURPWD
    
    $BUSYBOX_PATH/rm -f /tmp/xxx.rpm 
}

install_rpm_from_line() {
    vtlog "install_rpm_from_line $1 disk=#$2#"

    if ! [ -b "$2" ]; then
        vterr "disk #$2# not exist"
        return 
    fi

    sector=$(echo $1 | $AWK '{print $(NF-1)}')
    length=$(echo $1 | $AWK '{print $NF}')
    vtlog "sector=$sector  length=$length"
    
    $FENTOY_PATH/tool/fentoydm -e -f $FENTOY_PATH/fentoy_image_map -d ${2} -s $sector -l $length -o /tmp/xxx.rpm
    if [ -e /tmp/xxx.rpm ]; then
        vtlog "extract rpm file from iso success"
    else
        vterr "extract rpm file from iso fail"
        return
    fi
    
    CURPWD=$($BUSYBOX_PATH/pwd)
    
    cd /
    vtlog "install rpm..."
    $BUSYBOX_PATH/rpm2cpio /tmp/xxx.rpm | $BUSYBOX_PATH/cpio -idm 2>>$VTLOG
    cd $CURPWD
    
    $BUSYBOX_PATH/rm -f /tmp/xxx.rpm
}

dump_whole_iso_file() {
   $FENTOY_PATH/tool/fentoydm -p -f $FENTOY_PATH/fentoy_image_map -d $usb_disk | while read vtline; do
        vtlog "dmtable line: $vtline"
        vtcount=$(echo $vtline | $AWK '{print $2}')
        vtoffset=$(echo $vtline | $AWK '{print $NF}')
        $BUSYBOX_PATH/dd if=$usb_disk of="$1" bs=512 count=$vtcount skip=$vtoffset oflag=append conv=notrunc 
    done 
}

fentoy_copy_device_mapper() {
    if [ -L $FENTOY_DM_PATH ]; then
        vtlog "replace block device link $1..."
        $BUSYBOX_PATH/mv "$1" $FENTOY_PATH/dev_backup_${1#/dev/}
        FENTOY_MAPPER_LINK=$($BUSYBOX_PATH/readlink $FENTOY_DM_PATH)
        $BUSYBOX_PATH/cp -a "/dev/mapper/$FENTOY_MAPPER_LINK" "$1"
    elif [ -b $FENTOY_DM_PATH ]; then
        vtlog "replace block device $1..."
        $BUSYBOX_PATH/mv "$1" $FENTOY_PATH/dev_backup_${1#/dev/}            
        $BUSYBOX_PATH/cp -a "$FENTOY_DM_PATH" "$1"
    else
    
        vtlog "$FENTOY_DM_PATH not exist, now check /dev/dm-X ..."
        FENTOY_DM_BIN=$(fentoy_find_bin_path dmsetup)
        if [ -z "$FENTOY_DM_BIN" ]; then
            vtlog "no dmsetup avaliable, lastly try inbox dmsetup"
            FENTOY_DM_BIN=$FENTOY_PATH/tool/dmsetup
        fi
    
        DM_VT_ID=$($FENTOY_DM_BIN ls | $GREP fentoy | $SED 's/.*(\([0-9][0-9]*\),.*\([0-9][0-9]*\).*/\1 \2/')
        vtlog "DM_VT_ID=$DM_VT_ID ..."
        $BUSYBOX_PATH/mv "$1" $FENTOY_PATH/dev_backup_${1#/dev/}            
        $BUSYBOX_PATH/mknod -m 0666 "$1" b $DM_VT_ID
    fi 
}

# create link for device-mapper
fentoy_create_persistent_link() {
    blkdev_num=$($FENTOY_PATH/tool/dmsetup ls | grep fentoy_persistent | sed 's/.*(\([0-9][0-9]*\),.*\([0-9][0-9]*\).*/\1:\2/')  
    vtDM=$(fentoy_find_dm_id ${blkdev_num})

    if ! [ -d /dev/disk/by-label ]; then
        mkdir -p /dev/disk/by-label
    fi

    VTLABEL=$($BUSYBOX_PATH/blkid /dev/$vtDM | $SED 's/.*LABEL="\([^"]*\)".*/\1/')
    if [ -z "$VTLABEL" ]; then
        VTLABEL=casper-rw
    fi

    echo "$VTLABEL" > $FENTOY_PATH/fentoy_persistent_label
    echo "/dev/$vtDM" > $FENTOY_PATH/fentoy_persistent_dev

    vtlog "Persistent Label: ##${VTLABEL}##"

    if ! [ -e /dev/disk/by-label/$VTLABEL ]; then
        vtOldDir=$PWD
        cd /dev/disk/by-label
        ln -s ../../$vtDM $VTLABEL
        cd $vtOldDir
    fi    
}

fentoy_partname_to_diskname() {
    if echo $1 | $EGREP -q "nvme.*p[0-9]$|mmc.*p[0-9]$|nbd.*p[0-9]$"; then
        echo -n "${1:0:-2}"    
    else
        echo -n "${1:0:-1}"
    fi
}

fentoy_diskname_to_partname() {
    if echo $1 | $EGREP -q "nvme.*p[0-9]$|mmc.*p[0-9]$|nbd.*p[0-9]$"; then
        echo -n "${1}p$2"
    else
        echo -n "${1}$2"
    fi
}

fentoy_udev_disk_common_hook() {    
    if echo $1 | $EGREP -q "nvme.*p[0-9]$|mmc.*p[0-9]$|nbd.*p[0-9]$"; then
        VTDISK="${1:0:-2}"    
    else
        VTDISK="${1:0:-1}"
    fi
    
    if [ -e /fentoy/fentoy ]; then
        VTRWMOD=""
    else
        VTRWMOD="--readonly"
    fi
    
    # create device mapper for iso image file
    if create_fentoy_device_mapper "/dev/$VTDISK" $VTRWMOD; then
        vtlog "==== create fentoy device mapper success ===="
    else
        vtlog "==== create fentoy device mapper failed ===="
        
        $SLEEP 3
        
        if $GREP -q "/dev/$VTDISK" /proc/mounts; then
            $GREP "/dev/$VTDISK" /proc/mounts | while read vtLine; do
                vtPart=$(echo $vtLine | $AWK '{print $1}')
                vtMnt=$(echo $vtLine | $AWK '{print $2}')
                vtlog "$vtPart is mounted on $vtMnt  now umount it ..."
                $BUSYBOX_PATH/umount $vtMnt
            done
        fi
        
        if create_fentoy_device_mapper "/dev/$VTDISK" $VTRWMOD; then
            vtlog "==== create fentoy device mapper success after retry ===="
        else
            vtlog "==== create fentoy device mapper failed after retry ===="
            return
        fi
    fi
    
    if [ "$2" = "noreplace" ]; then
        vtlog "no need to replace block device"
    else
        fentoy_copy_device_mapper "/dev/$1"
    fi

    if [ -f $FENTOY_PATH/fentoy_persistent_map ]; then
        create_persistent_device_mapper "/dev/$VTDISK"
        fentoy_create_persistent_link
    fi    
}

fentoy_create_wrapper_dm() {
    if echo $1 | $EGREP -q "nvme.*p[0-9]$|mmc.*p[0-9]$|nbd.*p[0-9]$"; then
        VTDISK="${1:0:-2}"    
    else
        VTDISK="${1:0:-1}"
    fi

    if [ -e /fentoy/fentoy ]; then
        VTRWMOD=""
    else
        VTRWMOD="--readonly"
    fi
    
    # create device mapper for iso image file
    if create_fentoy_wrapper_device_mapper "/dev/$VTDISK" $VTRWMOD; then
        vtlog "==== create wrapper fentoy device mapper success ===="
    else
        vtlog "==== create wrapper fentoy device mapper failed ===="
        
        $SLEEP 3
        
        if $GREP -q "/dev/$VTDISK" /proc/mounts; then
            $GREP "/dev/$VTDISK" /proc/mounts | while read vtLine; do
                vtPart=$(echo $vtLine | $AWK '{print $1}')
                vtMnt=$(echo $vtLine | $AWK '{print $2}')
                vtlog "$vtPart is mounted on $vtMnt  now umount it ..."
                $BUSYBOX_PATH/umount $vtMnt
            done
        fi
        
        if create_fentoy_wrapper_device_mapper "/dev/$VTDISK" $VTRWMOD; then
            vtlog "==== create wrapper fentoy device mapper success after retry ===="
        else
            vtlog "==== create wrapper fentoy device mapper failed after retry ===="
            return
        fi
    fi
    
    if [ "$2" = "noreplace" ]; then
        vtlog "no need to replace block device"
    else
        fentoy_copy_device_mapper "/dev/$1"
    fi
    
    if [ -f $FENTOY_PATH/fentoy_persistent_map ]; then
        create_persistent_device_mapper "/dev/$VTDISK"
        fentoy_create_persistent_link
    fi
}


fentoy_create_dev_fentoy_part() {   
    blkdev_num=$($FENTOY_PATH/tool/dmsetup ls | $GREP fentoy | $SED 's/.*(\([0-9][0-9]*\),.*\([0-9][0-9]*\).*/\1 \2/')
    $BUSYBOX_PATH/mknod -m 0666 /dev/fentoy b $blkdev_num
    
    if [ -e /fentoy_dm_table ]; then
        vtPartid=1                        
        $CAT /fentoy_dm_table | while read vtline; do
            echo $vtline > /fentoy/dm_table_part${vtPartid}
            $FENTOY_PATH/tool/dmsetup create fentoy${vtPartid} /fentoy/dm_table_part${vtPartid}
            
            blkdev_num=$($FENTOY_PATH/tool/dmsetup ls | $GREP fentoy${vtPartid} | $SED 's/.*(\([0-9][0-9]*\),.*\([0-9][0-9]*\).*/\1 \2/')
            $BUSYBOX_PATH/mknod -m 0666 /dev/fentoy${vtPartid} b $blkdev_num
            
            vtPartid=$(expr $vtPartid + 1)
        done   
    fi
}


fentoy_remove_all_dm() {
    if [ -e /fentoy_dm_table ]; then
        vtPartid=1                        
        $CAT /fentoy_dm_table | while read vtline; do            
            vtlog "dmsetup remove fentoy${vtPartid}"
            $FENTOY_PATH/tool/dmsetup remove fentoy${vtPartid}
            vtPartid=$(expr $vtPartid + 1)
        done   
    fi

    vtlog "dmsetup remove fentoy"
    $FENTOY_PATH/tool/dmsetup remove fentoy >> $VTLOG 2>&1
    rm -f /dev/fentoy*

    if [ -e $FENTOY_PATH/fentoy_raw_dm_done ]; then
        vtlog "dmsetup remove FentoyPart"
        $FENTOY_PATH/tool/dmsetup remove FentoyPart
        rm -f $FENTOY_PATH/fentoy_iso_part_dm_cmd
    fi

    if [ -e $FENTOY_PATH/persistent_dm_table ]; then
        if $FENTOY_PATH/tool/dmsetup ls | $GREP -qw fentoy_persistent; then
            vtlog "dmsetup remove fentoy_persistent"
            $FENTOY_PATH/tool/dmsetup remove fentoy_persistent
        else
            vtlog "no need to remove DM fentoy_persistent"
        fi
    fi
}


fentoy_create_chromeos_fentoy_part() {   
    blkdev_num=$($FENTOY_PATH/tool/dmsetup ls | $GREP fentoy | $SED 's/.*(\([0-9][0-9]*\),.*\([0-9][0-9]*\).*/\1 \2/')
    $BUSYBOX_PATH/mknod -m 0666 /dev/fentoy b $blkdev_num
    
    if [ -e /fentoy_dm_table ]; then
        vtPartid=1
        
        $CAT /fentoy_dm_table | while read vtline; do
            echo $vtline > /fentoy/dm_table_part${vtPartid}

            if [ $vtPartid -eq $1 ]; then
                $FENTOY_PATH/tool/dmsetup create fentoy${vtPartid} /fentoy/dm_table_part${vtPartid} --readonly
            else
                $FENTOY_PATH/tool/dmsetup create fentoy${vtPartid} /fentoy/dm_table_part${vtPartid}
            fi

            blkdev_num=$($FENTOY_PATH/tool/dmsetup ls | $GREP fentoy${vtPartid} | $SED 's/.*(\([0-9][0-9]*\),.*\([0-9][0-9]*\).*/\1 \2/')
            $BUSYBOX_PATH/mknod -m 0666 /dev/fentoy${vtPartid} b $blkdev_num
            
            vtPartid=$(expr $vtPartid + 1)
        done        
    fi
}

is_inotify_fentoy_part() {
    if echo $1 | $GREP -q "2$"; then
        if ! [ -e /sys/block/$1 ]; then
            if [ -e /sys/class/block/$1 ]; then
                if echo $1 | $EGREP -q "nvme|mmc|nbd"; then
                    vtShortName=${1:0:-2}
                else
                    vtShortName=${1:0:-1}
                fi
                
                if [ -e /dev/$vtShortName ]; then
                    if [ "$FENTOY_VLNK_BOOT" = "01" ]; then
                        vtOrgDiskName=$($FENTOY_PATH/tool/fentoydump -t $FENTOY_PATH/fentoy_os_param)
                        [ "$vtOrgDiskName" = "/dev/$vtShortName" ]
                    else
                        $FENTOY_PATH/tool/fentoydump -f $FENTOY_PATH/fentoy_os_param -c $vtShortName
                    fi
                    return
                fi
            fi
        fi
    fi
    
    [ "1" = "0" ]
}

fentoy_find_dm_id() {
    for vt in $($BUSYBOX_PATH/ls /sys/block/); do
        if [ "${vt:0:3}" = "dm-" ]; then
            vtMajorMinor=$($CAT /sys/block/$vt/dev)
            if [ "$vtMajorMinor" = "$1" ]; then
                echo ${vt}
                return
            fi
        fi
    done
    echo 'xx'
}

fentoy_swap_device() {
    mv $1 $FENTOY_PATH/swap_tmp_dev
    mv $2 $1
    mv $FENTOY_PATH/swap_tmp_dev $2
}

fentoy_extract_vtloopex() {
    vtCurPwd=$PWD
    $BUSYBOX_PATH/mkdir -p $FENTOY_PATH/partmnt $FENTOY_PATH/vtloopex
    $BUSYBOX_PATH/mount -o ro -t vfat $1  $FENTOY_PATH/partmnt
    cd $FENTOY_PATH/vtloopex
    $CAT $FENTOY_PATH/partmnt/fentoy/vtloopex.cpio | $BUSYBOX_PATH/cpio -idm >> $VTLOG 2>&1
    $BUSYBOX_PATH/umount $FENTOY_PATH/partmnt
    $BUSYBOX_PATH/rm -rf $FENTOY_PATH/partmnt    

    if [ -n "$2" ]; then
        cd $FENTOY_PATH/vtloopex/$2/
        $BUSYBOX_PATH/tar -xJf vtloopex.tar.xz
    fi
    
    cd $vtCurPwd
}

fentoy_check_install_module_xz() {
    if [ -f "${1}.xz" ]; then
        $BUSYBOX_PATH/xz -d  "${1}.xz"
        $BUSYBOX_PATH/insmod "$1"
    fi
}

fentoy_check_umount() {
    for vtLoop in 0 1 2 3 4 5 6 7 8 9; do
        $BUSYBOX_PATH/umount "$1" > /dev/null 2>&1
        if $BUSYBOX_PATH/mountpoint -q "$1"; then
            $SLEEP 1
        else
            break
        fi
    done
}

fentoy_wait_dir() {
    vtdir=$1
    vtsec=0
    
    while [ $vtsec -lt $2 ]; do
        if [ -d "$vtdir" ]; then
            break
        else
            $SLEEP 1
            vtsec=$(expr $vtsec + 1)
        fi
    done
}

fentoy_load_iso_part_fs_ko() {
    vtFS=$($FENTOY_PATH/tool/fentoydump -s /fentoy/fentoy_os_param)
    vtlog "ISO part FS is $vtFS"
    
    for vtModProbe in /usr/sbin/modprobe /sbin/modprobe /bin/modprobe $BUSYBOX_PATH/modprobe; do
        if [ -e $vtModProbe ]; then
            break
        fi
    done
    
    vtlog "modprobe is $vtModProbe"
    
    if [ "$vtFS" = "ext" ]; then    
        vtlog "modprobe ext2/3/4"
        $vtModProbe ext2 >> $VTLOG 2>&1
        $vtModProbe ext3 >> $VTLOG 2>&1
        $vtModProbe ext4 >> $VTLOG 2>&1
    elif [ "$vtFS" = "ntfs" ]; then
        vtlog "modprobe ntfs3"
        $vtModProbe ntfs3 >> $VTLOG 2>&1
    elif [ "$vtFS" = "fat" ]; then
        vtlog "modprobe vfat"
        $vtModProbe vfat   >> $VTLOG 2>&1      
    else
        vtlog "modprobe $vtFS"
        $vtModProbe $vtFS  >> $VTLOG 2>&1
    fi
}


fentoy_iso_part_fs_supported() {
    vtFS=$($FENTOY_PATH/tool/fentoydump -s /fentoy/fentoy_os_param)    
    if [ "$vtFS" = "ext" ]; then
        vtPattern='ext[2-4]'
    elif [ "$vtFS" = "fat" ]; then
        vtPattern='vfat'
    elif [ "$vtFS" = "ntfs" ]; then
        vtPattern='ntfs3'
    else
        vtPattern="$vtFS"
    fi
    
    vtlog "vtFS=$vtFS Pattern=$vtPattern"
    if $EGREP -q "$vtPattern" /proc/filesystems; then
        vtlog "ISO part FS supported OK"
        $BUSYBOX_PATH/true
    else
        vtlog "ISO part FS is NOT supported"
        $BUSYBOX_PATH/false
    fi
}

fentoy_mount_iso_part() {
    vtDisk=$1
    vtMnt=$2

    vtlog "mount iso partition $vtDisk"

    if [ -z "$vtMnt" ]; then
        vtMnt=$FENTOY_PATH/tmpmnt
    fi
    
    mkdir -p $vtMnt

    if echo $vtDisk | $EGREP -q "nvme|mmc|nbd"; then
        vtpart1=${vtDisk}p1
    else
        vtpart1=${vtDisk}1
    fi

    vtFS=$($FENTOY_PATH/tool/fentoydump -s /fentoy/fentoy_os_param)    
    if [ "$vtFS" = "ntfs" ]; then
        vtlog "mount -t ntfs3 $vtpart1 $vtMnt"
        mount -t ntfs3 $vtpart1 $vtMnt >> $VTLOG 2>&1
    elif [ "$vtFS" = "fat" ]; then
        vtlog "mount -t vfat $vtpart1 $vtMnt"
        mount -t vfat $vtpart1 $vtMnt >> $VTLOG 2>&1
    else
        vtlog "mount $vtpart1 $vtMnt"
        mount $vtpart1 $vtMnt >> $VTLOG 2>&1
    fi
}


fentoy_losetup_iso() {
    vtMnt=$1
    if [ -z "$vtMnt" ]; then
        vtMnt=$FENTOY_PATH/tmpmnt
    fi 

    for vtLosetup in /usr/sbin/losetup /sbin/losetup /bin/losetup $BUSYBOX_PATH/losetup; do
        if [ -e $vtLosetup ]; then
            break
        fi
    done

    vtisoname=$(get_fentoy_iso_name)    

    dd if=/dev/zero of=/fentoy/isoheader.bin bs=512 count=1 >/dev/null 2>&1
    dd if="${vtMnt}${vtisoname}" bs=512 skip=1 count=64 >>/fentoy/isoheader.bin  2>>/dev/null

    vtfreeloop1=$($vtLosetup -f)
    if $vtLosetup -r $vtfreeloop1 /fentoy/isoheader.bin >> $VTLOG 2>&1; then    
        vtfreeloop2=$($vtLosetup -f)
        if $vtLosetup -r --offset=33280 $vtfreeloop2 "${vtMnt}${vtisoname}" >> $VTLOG 2>&1; then
            echo -n "$vtfreeloop1 $vtfreeloop2" > /fentoy/fentoy_dm_loop_dev
        fi
    fi
}


fentoy_mount_iso() {
    if [ "$1" = "ko" ]; then
        shift
        fentoy_load_iso_part_fs_ko
    fi
    if fentoy_iso_part_fs_supported; then
        if fentoy_mount_iso_part $1; then
            if fentoy_losetup_iso; then
                create_fentoy_loop_device_mapper $($CAT /fentoy/fentoy_dm_loop_dev)
                return
            else
                vtlog "losetup ISO file FAILED"
            fi
        else
            vtlog "mount iso partition FAILED"
        fi
    fi

    $BUSYBOX_PATH/false
}

fentoy_init_udev_auto_rules() {
    fentoy_copy_file /fentoy/hook/default/11-fentoy-dm.rules  /etc/udev/rules.d/11-fentoy-dm.rules  0644
}

fentoy_new_root_dir() {
    for vroot in /sysroot /newroot /new_root /root /live/aufs /pup_new; do
        if [ -d $vroot/etc/udev/rules.d ]; then
            echo "$vroot"
            return
        fi
    done
    echo ''
}
    
fentoy_copy_udev_auto_rules() {
    if ! [ -e $FENTOY_PATH/fentoy_raw_dm_done ]; then
        vtlog "fentoy_raw_dm_done not exist, no need for udev auto rule"
        return
    fi

    vtlog "==== Copy udev auto rules ===="
    vroot=$(fentoy_new_root_dir)
    if [ -z "$vroot" ]; then
        vtlog "no new root found"
        return
    else
        vtlog "new root is $vroot"
    fi

    # Resolve device mapping info
    vtDM=$($FENTOY_PATH/tool/dmsetup info FentoyPart | $GREP Major | $SED "s/.*[^0-9]\([0-9][0-9]*\)$/\1/")
    vtRAWDISKNAME=$($HEAD -n1 $FENTOY_PATH/fentoy_raw_table | $AWK '{print $4}')
    vtRAWDISK_SYSNAME="${vtRAWDISKNAME#/dev/}"
    vtlog "FentoyPart is /dev/dm-${vtDM} map to $vtRAWDISKNAME  NewRoot is $vroot"
    
    mkdir -p $vroot/etc/udev/rules.d

    cp -a /fentoy/hook/default/90-fentoy-auto.rules /fentoy/udevtmp.rules
    $SED "s/DMXXX/dm-${vtDM}/g" -i /fentoy/udevtmp.rules
    $SED "s/yyy/${vtRAWDISK_SYSNAME}/g" -i /fentoy/udevtmp.rules
    fentoy_copy_file /fentoy/udevtmp.rules  $vroot/etc/udev/rules.d/9999-fentoy-auto.rules  0644
    fentoy_copy_file /fentoy/udevtmp.rules  $vroot/etc/udev/rules.d/11-fentoy-auto.rules  0644
    
    if $GREP -q 'init=/lib/sysvinit' /proc/cmdline; then
        SYSVINIT=1
    else
        SYSVINIT=0
    fi

    if [ -d $vroot/etc/systemd/system -a "$SYSVINIT" = "0" ]; then
        vtlog "systemd inject hook"
        fentoy_copy_file /fentoy/hook/default/systemd/fentoy-udev-cleanup.sh $vroot/etc/fentoy-udev-cleanup.sh 0755
    else
        vtlog "sysvinit inject hook"
        fentoy_copy_file /fentoy/hook/default/sysvinit/fentoy-udev-cleanup.sh $vroot/etc/fentoy-udev-cleanup.sh 0755
    fi
    
    $SED "s/DMXXX/dm-${vtDM}/g" -i $vroot/etc/fentoy-udev-cleanup.sh
    $SED "s/yyy/${vtRAWDISK_SYSNAME}/g" -i $vroot/etc/fentoy-udev-cleanup.sh

    if [ "$SYSVINIT" = "1" ]; then
        vtlog "copy sysvinit udev trigger script"
        echo "/etc/fentoy-udev-cleanup.sh" >> $vroot/etc/rc.local
    elif [ -d $vroot/etc/systemd/system ]; then
        vtlog "copy systemd udev trigger service"
        
        if [ -d $vroot/etc/systemd/system/sysinit.target.wants ]; then
            vtlog "$vroot/etc/systemd/system/sysinit.target.wants exist ok"
        else
            mkdir -p $vroot/etc/systemd/system/sysinit.target.wants
        fi
        
        cp -a /fentoy/hook/default/systemd/fentoy-udev-trigger.service /fentoy/udevtmp.service
        $SED "s/DMXXX/dm-${vtDM}/g" -i /fentoy/udevtmp.service
        $SED "s/yyy/${vtRAWDISK_SYSNAME}/g" -i /fentoy/udevtmp.service
        
        fentoy_copy_file /fentoy/udevtmp.service  $vroot/etc/systemd/system/fentoy-udev-trigger.service  0644

        if [ -d $vroot/etc/systemd/system-preset ]; then
            vtlog "$vroot/etc/systemd/system-preset exist ok"
        else
            mkdir -p $vroot/etc/systemd/system-preset
        fi
        echo 'enable fentoy-udev-trigger.service' > $vroot/etc/systemd/system-preset/80-fentoy-udev.preset

        $BUSYBOX_PATH/ln -sf /etc/systemd/system/fentoy-udev-trigger.service $vroot/etc/systemd/system/sysinit.target.wants/fentoy-udev-trigger.service
    elif [ -d $vroot/etc/init.d ] && [ -d $vroot/etc/runlevels/default ]; then
        vtlog "copy sysvinit openrc udev trigger script"
        fentoy_copy_file /fentoy/hook/default/sysvinit/fentoy-udev-trigger-cleanup.openrc  $vroot/etc/init.d/fentoy-udev-trigger-cleanup  0755
        $BUSYBOX_PATH/ln -sf /etc/init.d/fentoy-udev-trigger-cleanup $vroot/etc/runlevels/default/fentoy-udev-trigger-cleanup
    elif [ -d $vroot/etc/dinit.d/boot.d ]; then
        vtlog "copy sysvinit dinit udev trigger script"
        fentoy_copy_file /fentoy/hook/default/sysvinit/fentoy-udev-trigger-cleanup.dinit $vroot/etc/dinit.d/fentoy-udev-trigger-cleanup  0644
        $BUSYBOX_PATH/ln -sf /etc/dinit.d/fentoy-udev-trigger-cleanup $vroot/etc/dinit.d/boot.d/fentoy-udev-trigger-cleanup
    elif [ -d $vroot/etc/runit/sv ] && [ -d $vroot/etc/runit/runsvdir/default ]; then
        vtlog "copy sysvinit runit udev trigger script"         
        mkdir -p $vroot/etc/runit/sv/fentoy-udev-trigger-cleanup
        fentoy_copy_file /fentoy/hook/default/sysvinit/fentoy-udev-trigger-cleanup.runit  $vroot/etc/runit/sv/fentoy-udev-trigger-cleanup/run  0755        
        $BUSYBOX_PATH/ln -sf /etc/runit/sv/fentoy-udev-trigger-cleanup $vroot/etc/runit/runsvdir/default/fentoy-udev-trigger-cleanup
    elif [ -d $vroot/etc/s6/sv ]; then
        vtlog "copy sysvinit s6 udev trigger script"
        echo "/etc/fentoy-udev-cleanup.sh" >> $vroot/etc/s6/rc.local
    elif [ -f $vroot/etc/rc.local ]; then
        vtlog "copy sysvinit udev trigger script"
        echo "/etc/fentoy-udev-cleanup.sh" >> $vroot/etc/rc.local
    else
        vtlog "unsupported init system"
    fi
}

fentoy_dracut_pivot_udev_rule() {
    echo "#!/bin/sh" > $FENTOY_DRACUT_HOOKS/pre-pivot/99-fentoy-udev-rules.sh
    echo "/fentoy/busybox/sh $FENTOY_PATH/hook/default/fentoy-pivot-udev-rule.sh" >> $FENTOY_DRACUT_HOOKS/pre-pivot/99-fentoy-udev-rules.sh
}

fentoy_dracut_pivot_selinux_off() {
    echo "#!/bin/sh" > $FENTOY_DRACUT_HOOKS/pre-pivot/99-fentoy-selinux-off.sh
    echo "/fentoy/busybox/sh $FENTOY_PATH/hook/default/fentoy-pivot-selinux-off.sh" >> $FENTOY_DRACUT_HOOKS/pre-pivot/99-fentoy-selinux-off.sh
}

