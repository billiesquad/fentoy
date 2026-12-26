#!/fentoy/busybox/sh

. /fentoy/hook/fentoy-hook-lib.sh

PATH=$BUSYBOX_PATH:$FENTOY_PATH/tool:$PATH

vtlog "####### $0 $* ########"

subiquity_curtin_workaround() {
    local newroot=$1
    local vtDepName=''
    local vtDepDir=''
    
    mkdir -p $newroot/etc/fentoy_curtin
    fentoy_copy_file /fentoy/hook/debian/fentoy-curtin-wa.sh         $newroot/etc/fentoy_curtin/fentoy-curtin-wa.sh       0755
    fentoy_copy_file /fentoy/hook/debian/fentoy-curtin-wa.conf       $newroot/etc/fentoy_curtin/fentoy-curtin-wa.conf     0644
    fentoy_copy_file /fentoy/hook/debian/fentoy-curtin-wa.service    $newroot/etc/fentoy_curtin/fentoy-curtin-wa.service  0644

    ln -sf /etc/fentoy_curtin/fentoy-curtin-wa.service  $newroot/etc/systemd/system/fentoy-curtin-wa.service

    vtDepName=$(ls -1 $newroot/etc/systemd/system/ | grep 'snap.*subiquity-server.service' | head -n 1)
    vtDepDir=$newroot/etc/systemd/system/${vtDepName}.d
    vtlog "Depend dir is $vtDepDir"
    
    mkdir -p $vtDepDir
    ln -sf /etc/fentoy_curtin/fentoy-curtin-wa.conf $vtDepDir/10-fentoy-curtin-wa.conf
    
    sed "s#XXXX#/etc/systemd/system/${vtDepName}.d#g" -i $newroot/etc/fentoy_curtin/fentoy-curtin-wa.service
}


vroot=$(fentoy_new_root_dir)
if [ -z "$vroot" ]; then
    vtlog "new sysroot not found"
else
    fentoy_copy_udev_auto_rules
    
    if ls -l $vroot/etc/systemd/system | grep -q 'snap.*subiquity-server.service'; then
        vtlog "do snap subiquity workaround"
        subiquity_curtin_workaround $vroot
    else
        vtlog "no snap subiquity detected"
    fi
fi

if [ -d $vroot/usr/share/clonezilla ]; then
    vtlog "add cheat service for clonezilla"
    
    vtDM=$($FENTOY_PATH/tool/dmsetup info FentoyPart | grep Major | sed "s/.*[^0-9]\([0-9][0-9]*\)$/\1/")
    vtRAWDISKNAME=$(head -n1 $FENTOY_PATH/fentoy_raw_table | awk '{print $4}')
    
    cp -a /fentoy/hook/debian/fentoy-clonezilla-cheat.service /fentoy/udevtmp.service
    sed "s/DMXXX/dm-${vtDM}/g" -i /fentoy/udevtmp.service
    sed "s/VTISOPART/${vtRAWDISKNAME#/dev/}/g" -i /fentoy/udevtmp.service

    fentoy_copy_file /fentoy/udevtmp.service  $vroot/etc/systemd/system/fentoy-clonezilla-cheat.service  0644
    echo 'enable fentoy-clonezilla-cheat.service' > $vroot/etc/systemd/system-preset/90-fentoy-clonezilla.preset
    ln -sf /etc/systemd/system/fentoy-clonezilla-cheat.service $vroot/etc/systemd/system/sysinit.target.wants/fentoy-clonezilla-cheat.service
fi
