#!/bin/bash

FENTOY_PATH=$PWD/../
# Only ship helpers built from this fork. A stale multicall binary can
# unpack successfully yet never create the commands required by the hooks.
copy_helpers() {
    mkdir -p tool/fentoytool/00 || exit 1
    for arch in "$@"; do
        binary="$FENTOY_PATH/FentoyTool/fentoytool/00/fentoytool_$arch"
        if ! grep -aFq '/fentoy/tool/%s' "$binary" || ! grep -aFq 'fentoydump' "$binary"; then
            echo "Invalid boot helper for $arch. Rebuild FentoyTool first." >&2
            exit 1
        fi
        cp -a "$binary" tool/fentoytool/00/ || exit 1
    done
}


if [ -d cpio_tmp ]; then
    rm -rf cpio_tmp
fi


############### cpio ############
chmod -R 777 cpio
rm -f fentoy.cpio fentoy_x86.cpio fentoy_arm64.cpio fentoy_mips64.cpio 

cp -a cpio	cpio_tmp

cd cpio_tmp
rm -f init
ln -s sbin/init init
ln -s sbin/init linuxrc

cd fentoy

find ./loop | cpio  -o -H newc --owner=root:root >loop.cpio
xz loop.cpio
rm -rf loop

xz fentoy_chain.sh
xz fentoy_loop.sh

find ./hook | cpio  -o -H newc --owner=root:root >hook.cpio
xz hook.cpio
rm -rf hook
cd ..

find .| cpio  -o -H newc --owner=root:root >../fentoy.cpio

cd ..
rm -rf cpio_tmp




########## cpio_x86 ##############
chmod -R 777 cpio_x86
cp -a cpio_x86	cpio_tmp

cd cpio_tmp/fentoy

cp -a $FENTOY_PATH/DMSETUP/dmsetup32 tool/
cp -a $FENTOY_PATH/DMSETUP/dmsetup64 tool/
cp -a $FENTOY_PATH/SQUASHFS/unsquashfs_32 tool/
cp -a $FENTOY_PATH/SQUASHFS/unsquashfs_64 tool/
cp -a $FENTOY_PATH/FUSEISO/fentoy_fuse_iso_32 tool/
cp -a $FENTOY_PATH/FUSEISO/fentoy_fuse_iso_64 tool/
copy_helpers 32 64
cp -a $FENTOY_PATH/VBLADE/vblade-master/vblade_32 tool/
cp -a $FENTOY_PATH/VBLADE/vblade-master/vblade_64 tool/

cp -a $FENTOY_PATH/LZIP/lunzip32 tool/
cp -a $FENTOY_PATH/LZIP/lunzip64 tool/

cp -a $FENTOY_PATH/ZSTD/zstdcat    tool/
cp -a $FENTOY_PATH/ZSTD/zstdcat64  tool/

cp -a $FENTOY_PATH/cryptsetup/veritysetup32 tool/
cp -a $FENTOY_PATH/cryptsetup/veritysetup64 tool/

chmod -R 777 ./tool

find ./tool | cpio  -o -H newc --owner=root:root >tool.cpio
xz tool.cpio
rm -rf tool

cd ..
find .| cpio  -o -H newc --owner=root:root >../fentoy_x86.cpio

cd ..
rm -rf cpio_tmp


########## cpio_arm64 ##############
chmod -R 777 cpio_arm64
cp -a cpio_arm64	cpio_tmp
cp -a cpio_x86/fentoy/tool/*.sh cpio_tmp/fentoy/tool/

cd cpio_tmp/fentoy

cp -a $FENTOY_PATH/DMSETUP/dmsetupaa64 tool/
cp -a $FENTOY_PATH/SQUASHFS/unsquashfs_aa64 tool/
cp -a $FENTOY_PATH/FUSEISO/fentoy_fuse_iso_aa64 tool/
copy_helpers aa64
cp -a $FENTOY_PATH/VBLADE/vblade-master/vblade_aa64 tool/

cp -a $FENTOY_PATH/LZIP/lunzipaa64 tool/

cp -a $FENTOY_PATH/ZSTD/zstdcataa64  tool/

chmod -R 777 ./tool

find ./tool | cpio  -o -H newc --owner=root:root >tool.cpio
xz tool.cpio
rm -rf tool

cd ..
find .| cpio  -o -H newc --owner=root:root >../fentoy_arm64.cpio

cd ..
rm -rf cpio_tmp



########## cpio_mips64 ##############
chmod -R 777 cpio_mips64
cp -a cpio_mips64	cpio_tmp
cp -a cpio_x86/fentoy/tool/*.sh cpio_tmp/fentoy/tool/

cd cpio_tmp/fentoy

cp -a $FENTOY_PATH/DMSETUP/dmsetupm64e tool/
# cp -a $FENTOY_PATH/SQUASHFS/unsquashfs_m64e tool/
# cp -a $FENTOY_PATH/FUSEISO/fentoy_fuse_iso_m64e tool/
copy_helpers m64e
# cp -a $FENTOY_PATH/VBLADE/vblade-master/vblade_m64e tool/

# cp -a $FENTOY_PATH/LZIP/lunzipaa64 tool/

chmod -R 777 ./tool

find ./tool | cpio  -o -H newc --owner=root:root >tool.cpio
xz tool.cpio
rm -rf tool

cd ..
find .| cpio  -o -H newc --owner=root:root >../fentoy_mips64.cpio

cd ..
rm -rf cpio_tmp




echo '======== SUCCESS ============='

rm -f $FENTOY_PATH/INSTALL/fentoy/fentoy.cpio
rm -f $FENTOY_PATH/INSTALL/fentoy/fentoy_x86.cpio
rm -f $FENTOY_PATH/INSTALL/fentoy/fentoy_arm64.cpio
rm -f $FENTOY_PATH/INSTALL/fentoy/fentoy_mips64.cpio
cp -a fentoy.cpio $FENTOY_PATH/INSTALL/fentoy/
cp -a fentoy_x86.cpio $FENTOY_PATH/INSTALL/fentoy/
cp -a fentoy_arm64.cpio $FENTOY_PATH/INSTALL/fentoy/
cp -a fentoy_mips64.cpio $FENTOY_PATH/INSTALL/fentoy/

