"""Live session networking and Fentoy data partition discovery."""
from contextlib import contextmanager
import json
from pathlib import Path
import subprocess
import tempfile
import uuid


def call(*args, data=None, timeout=30):
    result = subprocess.run(args, input=data, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                            timeout=timeout, encoding='utf8', errors='replace')
    if result.returncode:
        raise ValueError(result.stderr.strip()[:240] or 'Device unavailable. Refresh and retry.')
    return result.stdout.strip()


def boot_mode():
    return next((arg.split('=', 1)[1] for arg in Path('/proc/cmdline').read_text().split()
                 if arg.startswith('library.mode=')), '')


def edition():
    return 'raye' if 'fentoy.edition=raye' in Path('/proc/cmdline').read_text().split() else 'green'


def connection():
    rows = call('nmcli', '-t', '-f', 'TYPE,STATE', 'device', 'status')
    if 'wifi:connected' in rows.splitlines():
        return 'Wi-Fi connected'
    if 'ethernet:connected' in rows.splitlines():
        return 'Ethernet connected'
    return 'Offline'


def wireless():
    call('nmcli', 'radio', 'wifi', 'on')
    return sorted(set(call('nmcli', '-t', '--escape', 'no', '-f', 'SSID', 'device',
                           'wifi', 'list', '--rescan', 'yes').splitlines()) - {''})


def join(ssid, password):
    if not ssid or any(c in ssid + password for c in '\r\n\0'):
        raise ValueError('Select a Wi-Fi network and enter its password.')
    name = 'library-' + uuid.uuid4().hex
    profile = ['nmcli', 'connection', 'add', 'save', 'no', 'type', 'wifi',
               'ifname', '*', 'con-name', name, 'ssid', ssid, 'autoconnect', 'no']
    if password:
        profile += ['wifi-sec.key-mgmt', 'wpa-psk']
    call(*profile)
    try:
        # Keep credentials off the command line and out of persistent storage.
        secret = '802-11-wireless-security.psk:' + password + '\n' if password else ''
        call('nmcli', '-w', '35', 'connection', 'up', 'id', name,
             'passwd-file', '/dev/stdin', data=secret, timeout=40)
    except Exception:
        call('nmcli', 'connection', 'delete', 'id', name)
        raise
    return ssid


def media():
    disks = json.loads(call('lsblk', '-Jp', '-o', 'NAME,TYPE,PARTN,TRAN,LABEL,FSTYPE,RO,MODEL,SIZE'))
    choices = {}
    for disk in disks['blockdevices']:
        if disk['type'] != 'disk' or disk['tran'] != 'usb' or disk['ro']:
            continue
        parts = {str(p['partn']): p for p in disk.get('children', []) if p['type'] == 'part'}
        first = parts.get('1')
        if not first or first['ro'] or parts.get('2', {}).get('label') != 'FENTOYEFI':
            continue
        if first['fstype'] in ('exfat', 'vfat', 'ntfs', 'ext4'):
            label = '{}   {}   {}   {}'.format(disk['model'] or 'USB', first['size'],
                                               first['fstype'], first['name'])
            choices[label] = first['name']
    return choices


def destination(label, expected):
    if not expected or media().get(label) != expected:
        raise ValueError('Select the Fentoy USB again after refreshing.')
    root = Path('/mnt') / Path(expected).name
    root.mkdir(exist_ok=True)
    if not root.is_mount():
        call('mount', '-o', 'rw,nodev,nosuid,noexec', expected, str(root))
    if call('findmnt', '-n', '-o', 'SOURCE', '--target', str(root)) != expected:
        raise ValueError('USB mount changed. Reconnect and refresh.')
    mount_options = call('findmnt', '-n', '-o', 'OPTIONS', '--target', str(root)).split(',')
    if 'ro' in mount_options:
        call('mount', '-o', 'remount,rw,nodev,nosuid,noexec', str(root))
    folder = root / 'ISO'
    if folder.is_symlink():
        raise ValueError('The ISO folder must be a regular directory.')
    folder.mkdir(exist_ok=True)
    return folder


@contextmanager
def read_only(device, filesystem):
    with tempfile.TemporaryDirectory(prefix='fentoy-check-') as name:
        options = 'ro,nodev,nosuid,noexec'
        if filesystem == 'ext4':
            options += ',noload'
        if filesystem == 'ntfs':
            filesystem = 'ntfs3'
            options += ',norecover'
        call('mount', '-t', filesystem, '-o', options, device, name)
        try:
            yield Path(name)
        finally:
            call('umount', name)


@contextmanager
def data_root(label, expected):
    if not expected or media().get(label) != expected:
        raise ValueError('Select the Fentoy USB again after refreshing.')
    root = Path('/mnt') / Path(expected).name
    if root.is_mount():
        if call('findmnt', '-n', '-o', 'SOURCE', '--target', str(root)) != expected:
            raise ValueError('USB mount changed. Reconnect and refresh.')
        yield root
    else:
        filesystem = call('lsblk', '-dn', '-o', 'FSTYPE', expected)
        if filesystem not in ('exfat', 'vfat', 'ntfs', 'ext4'):
            raise ValueError('Unsupported USB filesystem.')
        with read_only(expected, filesystem) as mounted:
            yield mounted
