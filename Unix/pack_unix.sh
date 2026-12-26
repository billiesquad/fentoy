#!/bin/bash

FENTOY_PATH=$PWD/../

rm -f fentoy_unix.cpio

mv ./fentoy_unix/DragonFly ./ 
find ./fentoy_unix | cpio  -o -H newc>fentoy_unix.cpio
mv ./DragonFly ./fentoy_unix/

echo '======== SUCCESS ============='

rm -f $FENTOY_PATH/INSTALL/fentoy/fentoy_unix.cpio
cp -a fentoy_unix.cpio $FENTOY_PATH/INSTALL/fentoy/

