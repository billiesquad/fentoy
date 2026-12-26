#!/fentoy/busybox/sh

. /fentoy/hook/fentoy-hook-lib.sh

vtlog "####### $0 $* ########"

fentoy_copy_udev_auto_rules

$BUSYBOX_PATH/true
