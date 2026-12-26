#!/fentoy/busybox/sh

. /fentoy/hook/fentoy-hook-lib.sh

VTPATH_OLD=$PATH; PATH=$BUSYBOX_PATH:$FENTOY_PATH/tool:$PATH

for i in 0 1 2 3 4 5 6 7 8 9; do 
    vtdiskname=$(get_fentoy_disk_name)
    if [ "$vtdiskname" = "unknown" ]; then
        vtlog "wait for disk ..."
        $SLEEP 2
    else
        break
    fi
done

echo '############ Copy ISO file to memory ... ###############'

fentoydm -C -f $FENTOY_PATH/fentoy_image_map -d $vtdiskname -o $FENTOY_PATH/dump.iso

[ -d /fentoy/tmpmnt ] || mkdir /fentoy/tmpmnt

mount /fentoy/dump.iso /fentoy/tmpmnt
cp -a /fentoy/tmpmnt/*  $1/

umount /fentoy/tmpmnt
rm -f /fentoy/dump.iso

echo '############ Copy ISO file to memory finished OK ###############'
sleep 2

PATH=$VTPATH_OLD
