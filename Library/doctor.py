"""Read the selected Fentoy USB layout and verify its boot files and images."""
import json

import live
from transfer import tools


def inspect(label, expected, check_images=True):
    if not expected or live.media().get(label) != expected:
        raise ValueError('Select the Fentoy USB again after refreshing.')
    inventory = json.loads(live.call(
        'lsblk', '-Jp', '-o', 'NAME,TYPE,PARTN,PTTYPE,TRAN,LABEL,FSTYPE,SIZE'))
    report = tools.Report('usb-doctor')
    for disk in inventory['blockdevices']:
        parts = {str(p['partn']): p for p in disk.get('children', []) if p['type'] == 'part'}
        first = parts.get('1')
        if disk['tran'] == 'usb' and first and first['name'] == expected:
            break
    else:
        raise ValueError('The USB layout changed. Reconnect and refresh.')
    efi = parts.get('2', {})
    valid = disk['pttype'] in ('gpt', 'dos') and efi.get('label') == 'FENTOYEFI' and efi.get('fstype') == 'vfat'
    report.add('ok' if valid else 'error', 'USB layout',
               '{} partition table, {} data partition, {} EFI partition'.format(
                   disk['pttype'], first['fstype'], 'FENTOYEFI' if valid else 'missing or unreadable'))
    # A running Library may already have mounted the data partition for a download.
    # This scan never opens files for writing.
    try:
        with live.data_root(label, expected) as root:
            tools.space(report, root, 'Data filesystem')
            if check_images:
                tools.check_images(report, root)
    except (OSError, ValueError) as exc:
        report.add('error', 'Data filesystem', str(exc))
    if valid:
        try:
            with live.read_only(efi['name'], 'vfat') as root:
                tools.boot_files(report, root)
        except (OSError, ValueError) as exc:
            report.add('error', 'Boot partition', str(exc))
    return report.result()

