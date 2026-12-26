#!/fentoy/busybox/sh

. /fentoy/hook/fentoy-hook-lib.sh

vtlog "####### $0 $* ########"

VTPATH_OLD=$PATH; PATH=$BUSYBOX_PATH:$FENTOY_PATH/tool:$PATH

wait_for_usb_disk_ready

vtdiskname=$(get_fentoy_disk_name)
if [ "$vtdiskname" = "unknown" ]; then
    vtlog "fentoy disk not found"
    PATH=$VTPATH_OLD
    exit 0
fi

mkdir -p $FENTOY_PATH/mnt/fuse $FENTOY_PATH/mnt/iso $FENTOY_PATH/mnt/squashfs

fentoydm -p -f $FENTOY_PATH/fentoy_image_map -d $vtdiskname > $FENTOY_PATH/fentoy_dm_table
fentoy_fuse_iso -f $FENTOY_PATH/fentoy_dm_table -m $FENTOY_PATH/mnt/fuse -w

vfree=$(losetup -f)
losetup -P $vfree $FENTOY_PATH/mnt/fuse/fentoy.iso

if echo $vtdiskname | egrep -q "nvme|mmc|nbd"; then
    rm -f ${vtdiskname}p1
    cp -a ${vfree}p1 ${vtdiskname}p1
else
    rm -f ${vtdiskname}1
    cp -a ${vfree}p1 ${vtdiskname}1
fi


PATH=$VTPATH_OLD
