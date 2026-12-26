#!/bin/sh

rm -f fentoyfat_64
rm -f fentoyfat_32
rm -f fentoyfat_aa64
rm -f fentoyfat_m64e


gcc -O2 -D_FILE_OFFSET_BITS=64 fentoyfat_linux.c -Ifat_io_lib/include fat_io_lib/lib/libfat_io_64.a -o fentoyfat_64
gcc -m32 -O2 -D_FILE_OFFSET_BITS=64 fentoyfat_linux.c -Ifat_io_lib/include fat_io_lib/lib/libfat_io_32.a -o fentoyfat_32
aarch64-buildroot-linux-uclibc-gcc -static -O2 -D_FILE_OFFSET_BITS=64 fentoyfat_linux.c -Ifat_io_lib/include fat_io_lib/lib/libfat_io_aa64.a -o fentoyfat_aa64
mips64el-linux-musl-gcc -mips64r2 -mabi=64 -static -O2 -D_FILE_OFFSET_BITS=64 fentoyfat_linux.c -Ifat_io_lib/include fat_io_lib/lib/libfat_io_m64e.a -o fentoyfat_m64e


if [ -e fentoyfat_64 ] && [ -e fentoyfat_32 ] && [ -e fentoyfat_aa64 ] && [ -e fentoyfat_m64e ]; then
    echo -e "\n===== success $name =======\n"
    
    strip --strip-all fentoyfat_32
    strip --strip-all fentoyfat_64
    aarch64-buildroot-linux-uclibc-strip --strip-all fentoyfat_aa64
    mips64el-linux-musl-strip --strip-all fentoyfat_m64e
    
    [ -d ../INSTALL/tool/i386/ ] && mv fentoyfat_32 ../INSTALL/tool/i386/fentoyfat
    [ -d ../INSTALL/tool/x86_64/ ] && mv fentoyfat_64 ../INSTALL/tool/x86_64/fentoyfat
    [ -d ../INSTALL/tool/aarch64/ ] && mv fentoyfat_aa64 ../INSTALL/tool/aarch64/fentoyfat
    [ -d ../INSTALL/tool/mips64el/ ] && mv fentoyfat_m64e ../INSTALL/tool/mips64el/fentoyfat
else
    echo -e "\n===== failed =======\n"
    exit 1
fi
