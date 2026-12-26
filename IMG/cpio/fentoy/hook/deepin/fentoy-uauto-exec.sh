#!/fentoy/busybox/sh

. /fentoy/hook/fentoy-hook-lib.sh

PATH=$BUSYBOX_PATH:$FENTOY_PATH/tool:$PATH

vtlog "####### $0 $* ########"

fentoy_copy_udev_auto_rules

