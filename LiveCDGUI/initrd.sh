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

# Slim the font module for the LiveCD: keep DejaVu, Liberation, Noto and WenQuanYi
# (Latin, Cyrillic/Greek, symbol/emoji and CJK coverage), drop the redundant
# Microsoft core fonts (Liberation is metric-compatible) and Libertine.
if [ -f ./06-fonts.xzm ] && command -v unsquashfs >/dev/null 2>&1 && command -v mksquashfs >/dev/null 2>&1; then
    rm -rf _fonts
    if unsquashfs -q -d _fonts ./06-fonts.xzm >/dev/null 2>&1; then
        rm -rf _fonts/squashfs-root/usr/share/fonts/corefonts _fonts/squashfs-root/usr/share/fonts/libertine
        mksquashfs _fonts/squashfs-root ./06-fonts.xzm -comp xz -b 262144 -noappend -quiet >/dev/null 2>&1 || echo "[warning]: failed to rebuild 06-fonts.xzm"
    fi
    rm -rf _fonts
fi

chown -R 0:0 ./FENTOY
chmod -R 777 ./FENTOY


mkdir fentoy
tar -xf $FENTOY_PATH/INSTALL/fentoy-${version}-linux.tar.gz -C .
mv ./fentoy-${version}  ./fentoy/fentoy
# The LiveCD is x86_64 only: drop the other architectures' tools and docs to save space.
rm -rf ./fentoy/fentoy/tool/i386 ./fentoy/fentoy/tool/aarch64 ./fentoy/fentoy/tool/mips64el
rm -rf ./fentoy/fentoy/plugin ./fentoy/fentoy/WebUI ./fentoy/fentoy/README ./fentoy/fentoy/altexe
rm -f  ./fentoy/fentoy/FentoyWeb.sh ./fentoy/fentoy/FentoyPlugson.sh ./fentoy/fentoy/FentoyVlnk.sh
# Inject the GTK3 installer UI built for the kiosk; autostart decompresses tool/x86_64/*.xz.
if [ -f $FENTOY_PATH/INSTALL/Fentoy2Disk.gtk3.xz ]; then
    cp -a $FENTOY_PATH/INSTALL/Fentoy2Disk.gtk3.xz ./fentoy/fentoy/tool/x86_64/
    chmod 644 ./fentoy/fentoy/tool/x86_64/Fentoy2Disk.gtk3.xz
else
    echo "[warning]: Fentoy2Disk.gtk3.xz not found, LiveCD GUI will not start"
fi
chmod -R 777 ./fentoy
mksquashfs fentoy fentoy.xzm  -comp xz 
rm -rf ./fentoy


rm -f ../initrd.img
find . -print0 | cpio --null --quiet -o -H newc  > ../initrd.img

cd ..
rm -rf _INITRD_
