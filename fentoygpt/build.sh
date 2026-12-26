#!/bin/bash

rm -f fentoygpt_64
rm -f fentoygpt_32
rm -f fentoygpt_aa64

/opt/diet64/bin/diet -Os gcc -D_FILE_OFFSET_BITS=64  fentoygpt.c crc32.c -o  fentoygpt_64
/opt/diet32/bin/diet -Os gcc -D_FILE_OFFSET_BITS=64 -m32 fentoygpt.c crc32.c -o  fentoygpt_32

aarch64-buildroot-linux-uclibc-gcc -Os -static -D_FILE_OFFSET_BITS=64  fentoygpt.c crc32.c -o  fentoygpt_aa64
mips64el-linux-musl-gcc -mips64r2 -mabi=64 -static -Os -D_FILE_OFFSET_BITS=64 fentoygpt.c crc32.c -o  fentoygpt_m64e


#gcc -D_FILE_OFFSET_BITS=64 -static -Wall fentoygpt.c  -o  fentoytool_64
#gcc -D_FILE_OFFSET_BITS=64  -Wall  -m32  fentoygpt.c  -o  fentoytool_32

if [ -e fentoygpt_64 ] && [ -e fentoygpt_32 ] && [ -e fentoygpt_aa64 ] && [ -e fentoygpt_m64e ]; then
    echo -e '\n############### SUCCESS ###############\n'
    mv fentoygpt_64 ../INSTALL/tool/x86_64/fentoygpt
    mv fentoygpt_32 ../INSTALL/tool/i386/fentoygpt
    
    aarch64-buildroot-linux-uclibc-strip --strip-all fentoygpt_aa64
    mv fentoygpt_aa64 ../INSTALL/tool/aarch64/fentoygpt
    
    mips64el-linux-musl-strip --strip-all fentoygpt_m64e
    mv fentoygpt_m64e ../INSTALL/tool/mips64el/fentoygpt
    
else
    echo -e '\n############### FAILED ################\n'
    exit 1
fi

