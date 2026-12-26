#!/bin/sh

FENTOY_PATH=$PWD/../

cd wimboot-2.7.3/src

make clean
make -j 16

rm -f *.xz
xz wimboot.x86_64
xz wimboot.i386.efi

rm -f $FENTOY_PATH/INSTALL/fentoy/wimboot.x86_64.xz
rm -f $FENTOY_PATH/INSTALL/fentoy/wimboot.i386.efi.xz
cp -a wimboot.x86_64.xz $FENTOY_PATH/INSTALL/fentoy/
cp -a wimboot.i386.efi.xz $FENTOY_PATH/INSTALL/fentoy/

make clean
cd ../../
