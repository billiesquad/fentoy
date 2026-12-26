#!/fentoy/busybox/sh

. /fentoy/hook/fentoy-hook-lib.sh

PATH=$BUSYBOX_PATH:$FENTOY_PATH/tool:$PATH

vtlog "####### $0 $* ########"

fentoy_udev_auto_hook() {
    if grep -q 'break.*=.*postmount' /init; then
        vtlog "udev auto before postmount"
        sed "/break.*=.*postmount/i\\$BUSYBOX_PATH/sh $FENTOY_PATH/hook/hyperbola/fentoy-uauto-exec.sh"  -i /init
    elif [ -d $FENTOY_DRACUT_HOOKS/pre-pivot ]; then
        vtlog "dracut distro"
        fentoy_dracut_pivot_udev_rule
    fi
}

fentoy_udev_auto_hook
