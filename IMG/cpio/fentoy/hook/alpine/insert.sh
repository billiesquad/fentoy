for i in 1 2; do 
if [ $i -eq 2 ]; then
    /fentoy/busybox/sh /fentoy/hook/alpine/udev_disk_hook.sh
fi
