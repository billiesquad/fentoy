#!/bin/bash

build_func() {    
    libsuffix=$2
    toolDir=$3
    gtkver=$4   

    if [ "$libsuffix" = "aa64" ]; then
        EXD=./EXLIB/aarch64
        GTKFLAG="-pthread -I$EXD/usr/include/gtk-3.0 -I$EXD/usr/include/atk-1.0 -I$EXD/usr/include/at-spi2-atk/2.0 -I$EXD/usr/include/pango-1.0 -I$EXD/usr/include/gio-unix-2.0/ -I$EXD/usr/include/cairo -I$EXD/usr/include/gdk-pixbuf-2.0 -I$EXD/usr/include/glib-2.0 -I$EXD/usr/lib64/glib-2.0/include -I$EXD/usr/include/at-spi-2.0 -I$EXD/usr/include/dbus-1.0 -I$EXD/usr/lib64/dbus-1.0/include -I$EXD/usr/include/harfbuzz -I$EXD/usr/include/freetype2 -I$EXD/usr/include/pixman-1 -I$EXD/usr/include/libpng15 -I$EXD/usr/include/libdrm"
        XXLIB="-Wl,-rpath-link $EXD/usr/lib64 -Wl,-rpath-link $EXD/lib64 -Wno-deprecated-declarations -L$EXD/usr/lib64 -lgtk-3 -lgdk-3 -latk-1.0 -lgio-2.0 -lpangocairo-1.0 -lgdk_pixbuf-2.0 -lcairo-gobject -lpango-1.0 -lcairo -lgobject-2.0 -lglib-2.0 "
    elif [ "$libsuffix" = "m64e" ]; then
        EXDI=./EXLIB/mips64el
        EXDL=./EXLIB/mips64el/usr/lib/mips64el-linux-gnuabi64
        EXDL2=./EXLIB/mips64el/lib/mips64el-linux-gnuabi64
        GTKFLAG="-pthread -I$EXDI/usr/include/gtk-3.0 -I$EXDI/usr/include/at-spi2-atk/2.0 -I$EXDI/usr/include/at-spi-2.0 -I$EXDI/usr/include/dbus-1.0 -I./EXLIB/mips64el/usr/lib/x86_64-linux-gnu/dbus-1.0/include -I$EXDI/usr/include/gtk-3.0 -I$EXDI/usr/include/gio-unix-2.0 -I$EXDI/usr/include/cairo -I$EXDI/usr/include/pango-1.0 -I$EXDI/usr/include/harfbuzz -I$EXDI/usr/include/pango-1.0 -I$EXDI/usr/include/fribidi -I$EXDI/usr/include/harfbuzz -I$EXDI/usr/include/atk-1.0 -I$EXDI/usr/include/cairo -I$EXDI/usr/include/pixman-1 -I$EXDI/usr/include/uuid -I$EXDI/usr/include/freetype2 -I$EXDI/usr/include/libpng16 -I$EXDI/usr/include/gdk-pixbuf-2.0 -I$EXDI/usr/include/libmount -I$EXDI/usr/include/blkid -I$EXDI/usr/include/glib-2.0 -I$EXDL/glib-2.0/include"
        XXLIB="-Wl,-rpath-link $EXDL -Wl,-rpath-link $EXDL2 -Wno-deprecated-declarations -L$EXDL -L$EXDL2 -lm -lgtk-3 -lgdk-3 -lpangocairo-1.0 -lpango-1.0 -lharfbuzz -latk-1.0 -lcairo-gobject -lcairo -lgdk_pixbuf-2.0 -lgio-2.0 -lgobject-2.0 -lglib-2.0 -lpcre "
    else
        if [ "$gtkver" = "gtk3" ]; then
            GTKFLAG=$(pkg-config --cflags --libs gtk+-3.0)
            GLADE=""
        else
            GTKFLAG=$(pkg-config --cflags --libs gtk+-2.0)
            GLADE=$(pkg-config --cflags --libs libglade-2.0)
        fi
        XXLIB=""
    fi
    
    XXFLAG="-std=gnu99 -D_FILE_OFFSET_BITS=64 $GTKFLAG $GLADE -Wall"
    
    
    echo "CC=$1 libsuffix=$libsuffix toolDir=$toolDir $gtkver"    
    
    $1 $XXFLAG -c -Wall -Wextra -Wshadow -Wformat-security -Winit-self \
        -Wmissing-prototypes -O2 -DLINUX \
        -I./Fentoy2Disk/Lib/libhttp/include \
        -DNDEBUG -DNO_CGI -DNO_CACHING -DNO_SSL -DSQLITE_DISABLE_LFS -DSSL_ALREADY_INITIALIZED \
        -DUSE_STACK_SIZE=102400 -DNDEBUG -fPIC \
        ./Fentoy2Disk/Lib/libhttp/include/civetweb.c \
        -o ./civetweb.o
    
    $1 -O2 -Wall -Wno-unused-function -DSTATIC=static -DINIT= \
        -I./Fentoy2Disk \
        -I./Fentoy2Disk/Core \
        -I./Fentoy2Disk/Web \
        -I./Fentoy2Disk/GTK \
        -I./Fentoy2Disk/Include \
        -I./Fentoy2Disk/Lib/libhttp/include \
        -I./Fentoy2Disk/Lib/fat_io_lib/include \
        -I./Fentoy2Disk/Lib/xz-embedded/linux/include \
        -I./Fentoy2Disk/Lib/xz-embedded/linux/include/linux \
        -I./Fentoy2Disk/Lib/xz-embedded/userspace \
        -I ./Fentoy2Disk/Lib/exfat/src/libexfat \
        -I ./Fentoy2Disk/Lib/exfat/src/mkfs \
        -I ./Fentoy2Disk/Lib/fat_io_lib \
        \
        -L ./Fentoy2Disk/Lib/fat_io_lib/lib \
        Fentoy2Disk/main_gtk.c \
        Fentoy2Disk/Core/*.c \
        Fentoy2Disk/Web/*.c \
        Fentoy2Disk/GTK/*.c \
        Fentoy2Disk/Lib/xz-embedded/linux/lib/decompress_unxz.c \
        Fentoy2Disk/Lib/exfat/src/libexfat/*.c \
        Fentoy2Disk/Lib/exfat/src/mkfs/*.c \
        Fentoy2Disk/Lib/fat_io_lib/*.c \
        $XXLIB \
        -l pthread \
        ./civetweb.o \
        -o Fentoy2Disk.${gtkver}_$libsuffix $XXFLAG 

    rm -f *.o
    
    if [ "$libsuffix" = "aa64" ]; then
        aarch64-linux-gnu-strip Fentoy2Disk.${gtkver}_$libsuffix
    elif [ "$libsuffix" = "m64e" ]; then
        mips-linux-gnu-strip Fentoy2Disk.${gtkver}_$libsuffix
    else
        strip Fentoy2Disk.${gtkver}_$libsuffix
    fi
    
    rm -f ../INSTALL/tool/$toolDir/Fentoy2Disk.${gtkver}_$libsuffix
    cp -a Fentoy2Disk.${gtkver}_$libsuffix ../INSTALL/tool/$toolDir/Fentoy2Disk.${gtkver}
    
    $1 -O2 -D_FILE_OFFSET_BITS=64 Fentoy2Disk/fentoy_gui.c Fentoy2Disk/Core/fentoy_json.c -I Fentoy2Disk/Core  -DFENTOY_GUI_ARCH="\"$toolDir\"" -o FentoyGUI.$toolDir
    cp -a FentoyGUI.$toolDir ../INSTALL/
}


build_func "gcc" '64' 'x86_64' 'gtk3'

# "x64" builds only the native x86_64 GTK3 UI (used for the LiveCD kiosk).
if [ "$1" = "x64" ]; then
    exit $?
fi

build_func "gcc" '64' 'x86_64' 'gtk2'

build_func "gcc -m32" '32' 'i386' 'gtk2'
build_func "gcc -m32" '32' 'i386' 'gtk3'

build_func "aarch64-linux-gnu-gcc" 'aa64' 'aarch64' 'gtk3'

export PATH=/opt/mips-loongson-gcc8-linux-gnu-2021-02-08/bin/:$PATH
build_func "mips-linux-gnu-gcc -mips64r2 -mabi=64" 'm64e' 'mips64el' 'gtk3'

