#!/bin/bash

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

echo "Fentoy LiveCD GUI $version"

[ -d _INITRD_ ] && rm -rf _INITRD_
mkdir _INITRD_
cd _INITRD_

xzcat ../EXT/initrd.xz | cpio -idmu --quiet >/dev/null 2>&1
cp -a ../EXT/*.xzm ./
cp -a ../FENTOY ./
cp -a ../EXT/ntfs-3g.tar.gz ./FENTOY/
cp -a ../EXT/busybox-x86_64 ./FENTOY/busybox

chown -R 0:0 ./FENTOY
chmod -R 777 ./FENTOY


mkdir fentoy
tar -xf $FENTOY_PATH/INSTALL/fentoy-${version}-linux.tar.gz -C .
mv ./fentoy-${version}  ./fentoy/fentoy
chmod -R 777 ./fentoy
mksquashfs fentoy fentoy.xzm  -comp xz 
rm -rf ./fentoy


rm -f ../initrd.img
find . | cpio --quiet -o -H newc  > ../initrd.img

cd ..
rm -rf _INITRD_

