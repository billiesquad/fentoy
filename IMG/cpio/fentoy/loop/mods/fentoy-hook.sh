#!/fentoy/busybox/sh

. $FENTOY_PATH/hook/fentoy-os-lib.sh

$SED "/FOUNDDEV=\"\"/a\ $BUSYBOX_PATH/sh $FENTOY_PATH/loop/mods/fentoy-disk.sh" -i /init
