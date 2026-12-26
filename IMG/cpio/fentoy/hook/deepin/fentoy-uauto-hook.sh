#!/fentoy/busybox/sh

. /fentoy/hook/fentoy-hook-lib.sh

PATH=$BUSYBOX_PATH:$FENTOY_PATH/tool:$PATH

vtlog "####### $0 $* ########"

fentoy_udev_auto_hook() {
    if [ -e /init ]; then
        if $GREP -q '^mountroot$' /init; then
            vtlog "mountroot distro"
            sed "/^mountroot$/a\\$BUSYBOX_PATH/sh $FENTOY_PATH/hook/deepin/fentoy-uauto-exec.sh"  -i /init
            return            
        fi
        
        if $GREP -q '^ *exec.*switch_root' /init; then
            vtlog "switch_root distro"
            sed "/^ *exec.*switch_root/i\\$BUSYBOX_PATH/sh $FENTOY_PATH/hook/deepin/fentoy-uauto-exec.sh"  -i /init
            return
        fi        
    fi
}

fentoy_udev_auto_hook
