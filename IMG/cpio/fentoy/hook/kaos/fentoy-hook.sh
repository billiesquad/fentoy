#!/fentoy/busybox/sh

. $FENTOY_PATH/hook/fentoy-os-lib.sh

if $GREP -q '^"$mount_handler"' /init; then
    echo 'use mount_handler1 ...' >> $VTLOG
    $SED "/^\"\$mount_handler\"/i\ $BUSYBOX_PATH/sh $FENTOY_PATH/hook/kaos/fentoy-disk.sh" -i /init    
elif $GREP -q '^$mount_handler' /init; then
    echo 'use mount_handler2 ...' >> $VTLOG
    $SED "/^\$mount_handler/i\ $BUSYBOX_PATH/sh $FENTOY_PATH/hook/kaos/fentoy-disk.sh" -i /init    
fi

if [ -f $FENTOY_PATH/fentoy_persistent_map ]; then
    $SED "1 aexport cow_label=fentoycow" -i /init 
fi
