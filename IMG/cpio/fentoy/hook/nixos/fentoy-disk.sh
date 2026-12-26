#!/fentoy/busybox/sh

. /fentoy/hook/fentoy-hook-lib.sh

if is_fentoy_hook_finished; then
    exit 0
fi

vtlog "####### $0 $* ########"

PATH=$BUSYBOX_PATH:$FENTOY_PATH/tool:$PATH

wait_for_usb_disk_ready

vtdiskname=$(get_fentoy_disk_name)
if [ "$vtdiskname" = "unknown" ]; then
    vtlog "fentoy disk not found"
    exit 0
fi

fentoy_udev_disk_common_hook "${vtdiskname#/dev/}2" 'noreplace'
set_fentoy_hook_finish

rm -f /dev/mapper/fentoy
rm -f /dev/mapper/FentoyPart

mkdir -p /run/udev/rules.d/
fentoy_copy_file /fentoy/hook/default/10-dm.rules 			/run/udev/rules.d/10-dm.rules  			0644
fentoy_copy_file /fentoy/hook/default/11-dm-enable.rules 	/run/udev/rules.d/11-dm-enable.rules  	0644
fentoy_copy_file /fentoy/hook/default/13-dm-disk.rules 		/run/udev/rules.d/13-dm-disk.rules  	0644


udevadm control --reload-rules
udevadm trigger --action=change --sysname-match='dm-*'
udevadm settle

rm -f /etc/systemd/system/initrd-root-device.target.wants/fentoy-disk.service
rm -f /etc/systemd/system/fentoy-disk.service

