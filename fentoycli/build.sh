#!/bin/sh

rm -f fentoycli_64
rm -f fentoycli_32
rm -f fentoycli_aa64
rm -f fentoycli_m64e

SRCS="fentoycli.c fentoyfat.c fentoygpt.c crc32.c partresize.c"

gcc -specs "/usr/local/musl/lib/musl-gcc.specs" -Os -static -D_FILE_OFFSET_BITS=64 $SRCS -Ifat_io_lib/include fat_io_lib/lib/libfat_io_64.a -o fentoycli_64

/opt/diet32/bin/diet -Os gcc -D_FILE_OFFSET_BITS=64 -m32 $SRCS -Ifat_io_lib/include fat_io_lib/lib/libfat_io_32.a -o fentoycli_32


#gcc -O2 -D_FILE_OFFSET_BITS=64 $SRCS -Ifat_io_lib/include fat_io_lib/lib/libfat_io_64.a -o fentoycli_64
#gcc -m32 -O2 -D_FILE_OFFSET_BITS=64 $SRCS -Ifat_io_lib/include fat_io_lib/lib/libfat_io_32.a -o fentoycli_32

aarch64-buildroot-linux-uclibc-gcc -static -O2 -D_FILE_OFFSET_BITS=64 $SRCS -Ifat_io_lib/include fat_io_lib/lib/libfat_io_aa64.a -o fentoycli_aa64
mips64el-linux-musl-gcc -mips64r2 -mabi=64 -static -O2 -D_FILE_OFFSET_BITS=64 $SRCS -Ifat_io_lib/include fat_io_lib/lib/libfat_io_m64e.a -o fentoycli_m64e


if [ -e fentoycli_64 ] && [ -e fentoycli_32 ] && [ -e fentoycli_aa64 ] && [ -e fentoycli_m64e ]; then
    echo -e "\n===== success $name =======\n"
    
    strip --strip-all fentoycli_32
    strip --strip-all fentoycli_64
    aarch64-buildroot-linux-uclibc-strip --strip-all fentoycli_aa64
    mips64el-linux-musl-strip --strip-all fentoycli_m64e
    
    [ -d ../INSTALL/tool/i386/ ] && mv fentoycli_32 ../INSTALL/tool/i386/fentoycli
    [ -d ../INSTALL/tool/x86_64/ ] && mv fentoycli_64 ../INSTALL/tool/x86_64/fentoycli
    [ -d ../INSTALL/tool/aarch64/ ] && mv fentoycli_aa64 ../INSTALL/tool/aarch64/fentoycli
    [ -d ../INSTALL/tool/mips64el/ ] && mv fentoycli_m64e ../INSTALL/tool/mips64el/fentoycli
else
    echo -e "\n===== failed =======\n"
    exit 1
fi
