#!/fentoy/busybox/sh

. /fentoy/hook/fentoy-hook-lib.sh

PATH=$BUSYBOX_PATH:$FENTOY_PATH/tool:$PATH

vtlog "####### $0 $* ########"

fentoy_udev_auto_hook() {
    if [ -e /etc/os-release ]; then
        if grep -q 'ID=ubuntu' /etc/os-release; then
            if egrep -q 'VERSION_ID=\"2[2-9]\.|VERSION_ID=\"3[0-9]\.' /etc/os-release; then
                vtlog "ubuntu distro"
                sed "/^mountroot$/a\\$BUSYBOX_PATH/sh $FENTOY_PATH/hook/debian/fentoy-uauto-exec.sh"  -i /init
                return
            fi
        fi
    fi
    
    
    if [ -e /init ]; then
        if $GREP -q '^mountroot$' /init; then
            vtlog "mountroot distro"
            sed "/^mountroot$/a\\$BUSYBOX_PATH/sh $FENTOY_PATH/hook/debian/fentoy-uauto-exec.sh"  -i /init
            return            
        fi
        
        if $GREP -q '^ *exec.*switch_root' /init; then
            vtlog "switch_root distro"
            sed "/^ *exec.*switch_root/i\\$BUSYBOX_PATH/sh $FENTOY_PATH/hook/debian/fentoy-uauto-exec.sh"  -i /init
            return
        fi        
    fi
}

fentoy_udev_auto_hook
