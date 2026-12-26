#!/bin/sh

set +e

rm -f /etc/boot.d/S01-fentoy-udev-trigger*
rm -f /etc/runlevels/sysinit/fentoy-udev-trigger*
rm -f /etc/runlevels/default/fentoy-udev-trigger*
rm -f /etc/dinit.d/boot.d/fentoy-udev-trigger*
rm -f /etc/dinit.d/default/fentoy-udev-trigger*
rm -f /etc/runit/runsvdir/sysinit/fentoy-udev-trigger*
rm -f /etc/runit/runsvdir/default/fentoy-udev-trigger*
rm -f /etc/s6/adminsv/sysinit/contents.d/fentoy-udev-trigger*

rm -f /etc/init.d/fentoy-udev-trigger*
rm -f /etc/dinit.d/fentoy-udev-trigger*
rm -rf /etc/runit/sv/fentoy-udev-trigger*
rm -rf /etc/s6/sv/fentoy-udev-trigger*


if ls -l /etc/udev/rules.d/ | grep -q fentoy; then
    mkdir -p /run/udev/rules.d
    mv /etc/udev/rules.d/*fentoy* /run/udev/rules.d/
fi


if [ -f /etc/rc.local ]; then
    if grep -q fentoy /etc/rc.local; then
        sed -i '/fentoy/d' /etc/rc.local
    fi
fi


if [ -f /etc/s6/rc.local ]; then
    if grep -q fentoy /etc/s6/rc.local; then
        sed -i '/fentoy/d' /etc/s6/rc.local
    fi
fi


setsid sh -c '
    count=0
    while [ $count -lt 60 ]; do
        if pidof udisksd >/dev/null 2>&1; then
            udevadm trigger --action=change --subsystem-match=block --sysname-match=yyy
            udevadm trigger --action=change --subsystem-match=block --sysname-match=DMXXX
            sleep 1
            break
        fi
        count=$((count + 1))
        sleep 2
    done
' &


rm -f $0


