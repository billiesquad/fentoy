#!/fentoy/busybox/sh

. /fentoy/hook/fentoy-hook-lib.sh

vtlog "######### $0 $* ############"

if is_fentoy_hook_finished; then
    exit 0
fi

wait_for_usb_disk_ready

vtdiskname=$(get_fentoy_disk_name)
if [ "$vtdiskname" = "unknown" ]; then
    vtlog "fentoy disk not found"
    exit 0
fi

vtlog "vtdiskname=$vtdiskname"

fentoy_udev_disk_common_hook "${vtdiskname#/dev/}2" "noreplace"

# OK finish
set_fentoy_hook_finish
