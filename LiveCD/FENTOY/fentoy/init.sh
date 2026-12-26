#!/bin/sh

cat /fentoy/modlist | while read line; do
    if [ -e /fentoy/drivers/${line}.ko ]; then
        insmod /fentoy/drivers/${line}.ko
    fi
done

sleep 5

echo "sh /fentoy/profile.sh" >> /root/.profile

ln -s /lib /lib64
exec /init
