#!/bin/sh

FENTOY_PATH=$PWD/..

cilog() {
    datestr=$(date +"%Y/%m/%d %H:%M:%S")
    echo "$datestr $*"
}

LOG=$FENTOY_PATH/DOC/build.log
[ -f $LOG ] && rm -f $LOG

cd $FENTOY_PATH/DOC
cilog "prepare_env ..."
sh prepare_env.sh >> $LOG 2>&1

export PATH=$PATH:/opt/gcc-linaro-7.4.1-2019.02-x86_64_aarch64-linux-gnu/bin:/opt/aarch64--uclibc--stable-2020.08-1/bin:/opt/mips-loongson-gcc7.3-linux-gnu/2019.06-29/bin/:/opt/mips64el-linux-musl-gcc730/bin/

cilog "build grub2 ..."
cd $FENTOY_PATH/GRUB2
sh buildgrub.sh >> $LOG 2>&1 || exit 1

cilog "build ipxe ..."
cd $FENTOY_PATH/IPXE
sh buildipxe.sh >> $LOG 2>&1 || exit 1

cilog "build edk2 ..."
cd $FENTOY_PATH/EDK2
sh buildedk.sh >> $LOG 2>&1 || exit 1



#
# We almost rarely modifiy these code, so no need to build them everytime
# If you want to rebuild them, just uncomment them.
#

#cd $FENTOY_PATH/FentoyTool
#sh build.sh || exit 1

#cd $FENTOY_PATH/fentoycli/fat_io_lib
#sh buildlib.sh

#cd $FENTOY_PATH/fentoycli
#sh build.sh || exit 1

cd $FENTOY_PATH/FUSEISO
sh build.sh  >> $LOG 2>&1
sh build_aarch64.sh  >> $LOG 2>&1


# cd $FENTOY_PATH/ExFAT
# sh buidlibfuse.sh  >> $LOG 2>&1 || exit 1
# sh buidexfat.sh  >> $LOG 2>&1 || exit 1
# /bin/cp -a EXFAT/shared/mkexfatfs   $FENTOY_PATH/INSTALL/tool/mkexfatfs_64
# /bin/cp -a EXFAT/shared/mount.exfat-fuse   $FENTOY_PATH/INSTALL/tool/mount.exfat-fuse_64


# cd $FENTOY_PATH/SQUASHFS/SRC
# sh build_lz4.sh  >> $LOG 2>&1
# sh build_lzma.sh >> $LOG 2>&1
# sh build_lzo.sh  >> $LOG 2>&1
# sh build_zstd.sh >> $LOG 2>&1

# cd $FENTOY_PATH/SQUASHFS/squashfs-tools-4.4/squashfs-tools
# sh build.sh  >> $LOG 2>&1

# cd $FENTOY_PATH/VBLADE/vblade-master
# sh build.sh  >> $LOG 2>&1

cd $FENTOY_PATH/INSTALL

# Release CI keeps the version from grub/grub.cfg (FENTOY_KEEP_VERSION=1);
# ad-hoc CI builds without it get a date-based version as before.
if [ "$1" = "CI" ] && [ "$FENTOY_KEEP_VERSION" != "1" ]; then
    Ver=$(date +%m%d%H%M)
    sed "s/FENTOY_VERSION=.*/FENTOY_VERSION=\"$Ver\"/"  -i ./grub/grub.cfg
fi

if [ -z "$Ver" ]; then
    Ver=$(grep 'set.*FENTOY_VERSION=' ./grub/grub.cfg | awk -F'"' '{print $2}')
fi

cilog "packing fentoy-$Ver ..."
if ! sh fentoy_pack.sh $1 >> $LOG 2>&1; then
    cilog "packing failed, last 120 log lines:"
    tail -n 120 $LOG
    exit 1
fi

echo -e '\n============== SUCCESS ==================\n'
