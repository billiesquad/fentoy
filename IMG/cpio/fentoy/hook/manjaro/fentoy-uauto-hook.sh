#!/fentoy/busybox/sh

. /fentoy/hook/fentoy-hook-lib.sh

PATH=$BUSYBOX_PATH:$FENTOY_PATH/tool:$PATH

vtlog "####### $0 $* ########"

fentoy_udev_auto_hook() {
    if grep -q 'break.*=.*postmount' /init; then
        vtlog "udev auto before postmount"
        sed "/break.*=.*postmount/i\\$BUSYBOX_PATH/sh $FENTOY_PATH/hook/manjaro/fentoy-uauto-exec.sh"  -i /init
    fi
}

fentoy_udev_auto_hook
