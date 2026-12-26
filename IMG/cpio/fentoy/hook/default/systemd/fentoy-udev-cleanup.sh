#!/bin/sh

rm -f /etc/systemd/system-preset/80-fentoy-udev.preset
rm -f /etc/systemd/system/sysinit.target.wants/fentoy-udev*.service
rm -f /etc/systemd/system/fentoy-udev*.service


mkdir -p /run/udev/rules.d
mv /etc/udev/rules.d/*fentoy* /run/udev/rules.d/

rm -f $0
