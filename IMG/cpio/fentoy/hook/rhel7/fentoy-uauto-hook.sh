#!/fentoy/busybox/sh

. /fentoy/hook/fentoy-hook-lib.sh

PATH=$BUSYBOX_PATH:$FENTOY_PATH/tool:$PATH

vtlog "####### $0 $* ########"

fentoy_udev_auto_hook() {
    if [ -e /etc/os-release ]; then
        if grep -q 'ID=fedora' /etc/os-release; then
            if grep -q 'VERSION_ID=[3-9][0-9]' /etc/os-release; then
                vtlog "fedora distro"
                fentoy_dracut_pivot_udev_rule
                fentoy_dracut_pivot_selinux_off
                return
            fi
        fi
    fi

    if [ -d $FENTOY_DRACUT_HOOKS/pre-pivot ]; then
        vtlog "dracut distro"
        fentoy_dracut_pivot_udev_rule
    fi
}

fentoy_udev_auto_hook
