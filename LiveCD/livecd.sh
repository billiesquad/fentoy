#!/bin/bash

if [ "$1" = "CI" ]; then
    OPT='-dR'
else
    OPT='-a'
fi

FENTOY_PATH=$PWD/../

if ! [ -f $FENTOY_PATH/INSTALL/grub/grub.cfg ]; then
    echo "no grub.cfg detected"
    exit 1
fi

version=$(grep 'set.*FENTOY_VERSION=' $FENTOY_PATH/INSTALL/grub/grub.cfg | awk -F'"' '{print $2}')

if ! [ -e $FENTOY_PATH/INSTALL/fentoy-${version}-linux.tar.gz ]; then
    echo "no fentoy-${version}-linux.tar.gz detected"
    exit 1
fi

rm -rf ISO_TMP
cp -a ISO ISO_TMP

cp -a FENTOY FENTOY_TMP 

ls -la
if ! [ -d ISO_TMP ]; then
    echo "Copy ISO_TMP failed"
    exit 1
fi

if ! [ -d FENTOY_TMP ]; then
    echo "Copy FENTOY_TMP failed"
    exit 1
fi

mkdir -p ISO_TMP/EFI/fentoy
cd FENTOY_TMP

gcc -O2 ./fentoy/disksize.c -o ./fentoy/disksize

rm -f ./fentoy/disksize.c

chmod +x ./fentoy/*.sh
find . | cpio  -o -H newc | gzip -c -9 > ../ISO_TMP/EFI/fentoy/fentoy.gz
cd .. && rm -rf FENTOY_TMP


cp -a $FENTOY_PATH/INSTALL/fentoy-${version}-linux.tar.gz ISO_TMP/EFI/fentoy/
cp -a GRUB/cdrom.img ISO_TMP/EFI/boot/
cp -a GRUB/bootx64.efi ISO_TMP/EFI/boot/


rm -rf efimnt
rm -f efi.img
mkdir -p efimnt

dd if=/dev/zero of=efi.img bs=1M count=2
mkfs.vfat efi.img
mount efi.img efimnt
mkdir -p efimnt/EFI/boot
cp $OPT GRUB/bootx64.efi efimnt/EFI/boot/
umount efimnt

sync
cp -a efi.img ISO_TMP/EFI/boot/

rm -rf efimnt
rm -f efi.img


cd ISO_TMP

sed "s/xxx/$version/g" -i EFI/boot/grub.cfg

rm -f ../fentoy-${version}-livecd.iso

xorriso -as mkisofs  -allow-lowercase  --sort-weight 0 / --sort-weight 1 /EFI  -v -R -J  -V  'FentoyLiveCD' -P 'FENTOY COMPATIBLE' -p 'fentoy' -sysid 'Fentoy' -A 'FentoyLiveCD' -b EFI/boot/cdrom.img --grub2-boot-info --grub2-mbr ../GRUB/boot_hybrid.img  -c EFI/boot/boot.cat -no-emul-boot -boot-load-size 4 -boot-info-table -eltorito-alt-boot -e EFI/boot/efi.img -no-emul-boot  -append_partition 2 0xEF  EFI/boot/efi.img   -o ../fentoy-${version}-livecd.iso  .

cd ../
rm -rf ISO_TMP

