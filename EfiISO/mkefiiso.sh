#!/bin/sh

rm -f fentoy_efiboot.img.*

cd ISO
mkisofs -R -D -sysid FENTOY -V FENTOY -P "longpanda admin@ventoy.net" -p 'fentoy' -o ../fentoy_efiboot.img ./ 
cd ..

xz --check=crc32 fentoy_efiboot.img

rm -f ../INSTALL/fentoy/fentoy_efiboot.img.xz
cp -a fentoy_efiboot.img.xz ../INSTALL/fentoy/

