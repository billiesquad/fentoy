#!/bin/bash

set -e
mkdir -p fentoytool/00

/opt/diet64/bin/diet -Os gcc -DFENTOY_X86_64 -D_FILE_OFFSET_BITS=64  *.c BabyISO/*.c -IBabyISO -Wall -DBUILD_FENTOY_TOOL -DUSE_DIET_C  -o  fentoytool_64
/opt/diet32/bin/diet -Os gcc -DFENTOY_I386 -D_FILE_OFFSET_BITS=64 -m32  *.c BabyISO/*.c -IBabyISO -Wall -DBUILD_FENTOY_TOOL -DUSE_DIET_C  -o  fentoytool_32

aarch64-buildroot-linux-uclibc-gcc -Os -static -DFENTOY_AA64 -D_FILE_OFFSET_BITS=64  *.c BabyISO/*.c -IBabyISO -Wall -DBUILD_FENTOY_TOOL  -o  fentoytool_aa64

mips64el-linux-musl-gcc -mips64r2 -mabi=64 -Os -static -DFENTOY_MIPS64 -D_FILE_OFFSET_BITS=64  *.c BabyISO/*.c -IBabyISO -Wall -DBUILD_FENTOY_TOOL  -o  fentoytool_m64e

#gcc -D_FILE_OFFSET_BITS=64 -static -Wall -DBUILD_FENTOY_TOOL  *.c BabyISO/*.c -IBabyISO  -o  fentoytool_64
#gcc -D_FILE_OFFSET_BITS=64  -Wall -DBUILD_FENTOY_TOOL -m32  *.c BabyISO/*.c -IBabyISO  -o  fentoytool_32

if [ -e fentoytool_64 ] && [ -e fentoytool_32 ] && [ -e fentoytool_aa64 ] && [ -e fentoytool_m64e ]; then
    echo -e '\n############### SUCCESS ###############\n'
    
    aarch64-buildroot-linux-uclibc-strip --strip-all fentoytool_aa64
    mips64el-linux-musl-strip --strip-all fentoytool_m64e
    mv fentoytool_m64e fentoytool/00/
    mv fentoytool_aa64 fentoytool/00/
    mv fentoytool_64 fentoytool/00/
    mv fentoytool_32 fentoytool/00/
else
    echo -e '\n############### FAILED ################\n'
    exit 1
fi

