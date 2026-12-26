#!/fentoy/busybox/sh

. $FENTOY_PATH/hook/fentoy-os-lib.sh

if $GREP '^mediadetected=' /init; then
    $SED "/^mediadetected=/i $BUSYBOX_PATH/sh $FENTOY_PATH/hook/slackware/disk_hook.sh" -i /init
else
    fentoy_systemd_udevd_work_around
    fentoy_add_udev_rule "$FENTOY_PATH/hook/slackware/udev_disk_hook.sh %k noreplace"
fi


