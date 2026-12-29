"""Fentoy Side. Only provision new space on an existing, healthy GPT disk."""
import argparse
import binascii
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import stat
import struct
import subprocess
import sys
import time
import uuid
import zipfile

WIN = os.name == 'nt'
MIB = 1048576
LINUX_DATA = '0fc63daf-8483-4772-8e79-3d69d8477de4'
DISK_NAME = r'(sd[a-z]+|vd[a-z]+|nvme[0-9]+n[0-9]+|mmcblk[0-9]+)'
BASIC = 'ebd0a0a2-b9e5-4433-87c0-68b6b72699c7'
LABEL = 'FENTOYSIDE'
MARKER = 'SIDE.ID'
RAYE_NAME = 'raye-3.0.1-amd64.iso'
RAYE_SHA256 = 'fad7530dbe41145db9b4c3f76744060de402dda37c64649ce00e607e59423116'
os.environ['LC_ALL'] = 'C'
if not WIN:
    # Legacy mtools assumes CHS geometry even on a GPT block device.
    os.environ['MTOOLS_SKIP_CHECK'] = '1'
    os.environ['PATH'] = '/usr/sbin:/usr/bin:/sbin:/bin'


def require(ok, message):
    if not ok:
        raise ValueError(message)


def resource(name):
    if getattr(sys, 'frozen', False):
        return (Path(sys._MEIPASS) / name).read_bytes()
    if zipfile.is_zipfile(sys.argv[0]):
        with zipfile.ZipFile(sys.argv[0]) as archive:
            return archive.read(name)
    return (Path(__file__).resolve().parent / name).read_bytes()


def run(*args, **kwargs):
    result = subprocess.run([str(x) for x in args], stdout=subprocess.PIPE,
                            stderr=subprocess.PIPE, **kwargs)
    if result.returncode:
        raise ValueError(result.stderr.decode('utf8', 'replace').strip()[:500] or
                         'Command failed: ' + str(args[0]))
    return result.stdout


def windows(action, **params):
    import base64
    env = os.environ.copy()
    env['SIDE_REQUEST'] = json.dumps(dict(action=action, **params))
    code = resource('storage.ps1').decode('utf8').encode('utf-16le')
    shell = Path(os.environ['SystemRoot']) / 'System32/WindowsPowerShell/v1.0/powershell.exe'
    output = run(shell, '-NoProfile', '-NonInteractive', '-EncodedCommand',
                 base64.b64encode(code).decode(), env=env, creationflags=0x08000000)
    return json.loads(output.decode('utf-8-sig'))


def guid(data):
    return str(uuid.UUID(bytes_le=data))


def gpt(stream, sector, length):
    """Check primary and backup GPT headers, CRCs, entries and usable bounds."""
    def read_at(offset, size):
        stream.seek(offset)
        b = stream.read(size)
        require(len(b) == size, 'Short read on device.')
        return b

    require(sector in (512, 4096) and length % sector == 0, 'Unsupported sector size.')
    last = length // sector - 1
    mbr = read_at(0, 512)
    require(mbr[510:] == b'\x55\xaa' and sorted(mbr[450:512:16]) == [0, 0, 0, 238],
            'Protective MBR missing or hybrid disk detected.')
    copies = []
    for pos, other in [(1, last), (last, 1)]:
        header = bytearray(read_at(pos * sector, 92))
        sig, rev, hlen, crc, _, cur, alt, first, end, did, loc, count, size, table_crc = \
            struct.unpack('<8sIIIIQQQQ16sQIII', header)
        header[16:20] = bytes(4)
        require(sig == b'EFI PART' and rev == 65536 and hlen == 92 and
                crc == binascii.crc32(header) and cur == pos and other == alt and
                0 < count <= 4096 and size == 128 and 1 < first < end < last and
                any(did), 'Not a supported, intact GPT disk.')
        stop = loc * sector + count * size
        require((pos == 1 and loc == 2 and stop <= first * sector) or
                (pos == last and loc > end and stop <= last * sector), 'Invalid GPT layout.')
        table = read_at(loc * sector, count * size)
        require(table_crc == binascii.crc32(table), 'Damaged GPT table.')
        copies.append((did, first, end, count, table))
    require(copies[0] == copies[1], 'GPT copies differ. Stop and check the disk.')
    parts = []
    for i in range(count):
        raw = table[i*128:(i+1)*128]
        if not any(raw[:16]):
            continue
        a, b, attrs = struct.unpack_from('<QQQ', raw, 32)
        require(first <= a <= b <= end and any(raw[16:32]), 'Invalid partition boundaries.')
        parts.append(dict(number=i+1, guid=guid(raw[16:32]), kind=guid(raw[:16]),
                          offset=a*sector, size=(b-a+1)*sector, attrs=attrs,
                          name=raw[56:].decode('utf-16le', 'replace').rstrip('\0')))
    require(parts and len({p['guid'] for p in parts}) == len(parts),
            'Choose an existing GPT disk with unique partition IDs.')
    gaps = []
    cursor = first * sector
    for p in sorted(parts, key=lambda x: x['offset']) + [dict(offset=(end+1)*sector, size=0)]:
        require(p['offset'] >= cursor, 'Overlapping partitions.')
        start = (cursor+MIB-1)//MIB*MIB
        gaps.append(((p['offset']-start)//MIB*MIB, start))
        cursor = p['offset'] + p['size']
    free, start = max(gaps)
    return dict(id=guid(did), parts=parts, start=start, free=max(0, free), slots=count-len(parts))


def inspect(device):
    if WIN:
        require(re.fullmatch('[0-9]{1,5}', device), 'Enter a disk number, for example 0.')
        return windows('inspect', device=device)
    require(re.fullmatch('/dev/(?:' + DISK_NAME + '|loop[0-9]+)', device)
            and stat.S_ISBLK(os.lstat(device).st_mode), 'Enter a whole disk such as /dev/nvme0n1.')
    node = Path('/sys/class/block') / Path(device).name
    require(not (node/'partition').exists() and (node/'ro').read_text().strip() == '0',
            'Use a writable whole disk.')
    size = int((node/'size').read_text()) * 512
    sector = int((node/'queue/logical_block_size').read_text())
    with open(device, 'rb', buffering=0) as stream:
        d = gpt(stream, sector, size)
    model = node/'device/model'
    d.update(model=model.read_text().strip() if model.exists() else node.name, size=size)
    return d


def partition(d, entry):
    require(d['id'] == entry['disk'], 'The GPT disk ID has changed.')
    matches = [p for p in d['parts'] if p['guid'] == entry['guid']]
    require(len(matches) == 1, 'The saved partition was not found.')
    p = matches[0]
    require(p['kind'] == BASIC and p['size'] == entry['size'] and p['offset'] == entry['offset']
            and not p['attrs'], 'Partition type, flags or boundaries have changed.')
    return p


def check_node(device, p):
    dev = device + ('p' if device[-1].isdigit() else '') + str(p['number'])
    node = Path('/sys/class/block') / Path(dev).name
    for _ in range(30):
        if node.exists() and Path(dev).exists():
            break
        time.sleep(.1)
    info = os.lstat(dev)
    require(stat.S_ISBLK(info.st_mode) and node.resolve().parent.name == Path(device).name and
            int((node/'start').read_text())*512 == p['offset'] and
            int((node/'size').read_text())*512 == p['size'], 'Kernel partition map has changed.')
    key = '{}:{}'.format(os.major(info.st_rdev), os.minor(info.st_rdev))
    require(not any(line.split()[2] == key for line in Path('/proc/self/mountinfo').read_text().splitlines())
            and not any((node/'holders').iterdir()) and
            dev not in Path('/proc/swaps').read_text().split(), 'Partition is mounted or in use. Unmount it first.')
    fd = os.open(dev, os.O_RDONLY | os.O_EXCL)
    os.close(fd)
    return dev


def available_disks(removal):
    if WIN:
        disks = windows('list')['disks']
    else:
        disks = []
        for node in sorted(Path('/sys/class/block').iterdir()):
            if not re.fullmatch(DISK_NAME, node.name) or '/usb' in str(node.resolve()):
                continue
            device = '/dev/' + node.name
            try:
                disks.append(dict(inspect(device), device=device))
            except (OSError, ValueError):
                continue
    ids = [d['id'] for d in disks]
    # A cloned disk can share a receipt with its original. Never pick one by order.
    require(len(ids) == len(set(ids)), 'Duplicate GPT disk IDs. Disconnect the clone and refresh.')
    return [d for d in disks if (receipt_path(d).is_file() if removal
            else d['slots'] > 0 and not receipt_path(d).exists())]


def ext4_stats(dev):
    require(run('blkid', '-p', '-s', 'TYPE', '-o', 'value', dev).strip() == b'ext4',
            'Only an unmounted ext4 filesystem can be shrunk on Linux.')
    info = dict(re.findall(rb'^([^:\n]+):\s*([^\n]+)', run('dumpe2fs', '-h', dev), re.M))
    require(info.get(b'Block size') == b'4096' and info.get(b'Filesystem state') == b'clean',
            'The ext4 filesystem must be clean and use 4 KiB blocks.')
    return int(info[b'Block count']), int(info[b'Free blocks'])


def linux_resize_plan(device, disk, size):
    if not all(shutil.which(x) for x in ('dumpe2fs', 'e2fsck', 'resize2fs', 'blkid', 'parted')):
        return None
    choices = []
    for p in disk['parts']:
        target = (p['offset'] + p['size'] - size) // MIB * MIB - p['offset']
        if (p['kind'] not in (LINUX_DATA, BASIC) or p['attrs'] or
                p['offset'] % MIB or target < 1024*MIB):
            continue
        try:
            dev = check_node(device, p)
            blocks, free = ext4_stats(dev)
            # Allow for metadata relocation and leave 1 GiB free in the filesystem.
            if (blocks - free)*4096 + 1024*MIB > target - 16*MIB:
                continue
        except (OSError, ValueError, KeyError):
            continue
        choices.append(dict(guid=p['guid'], number=p['number'], target=target,
                            label=dev, spare=target-(blocks-free)*4096))
    return max(choices, key=lambda x: (x['spare'], -x['number']), default=None)


def linux_resize(device, disk, size, choice):
    require(linux_resize_plan(device, disk, size) == choice, 'Resize plan changed. Review it again.')
    p = next(p for p in disk['parts'] if p['guid'] == choice['guid'])
    dev = check_node(device, p)
    target = choice['target']
    end = p['offset'] + target
    run('e2fsck', '-fn', dev)
    require(inspect(device) == disk and check_node(device, p) == dev, 'Disk changed before resizing.')
    blocks, _ = ext4_stats(dev)
    # First ensure the filesystem fits inside the new partition, with room for rounding.
    if blocks*4096 > target - 16*MIB:
        run('resize2fs', dev, str((target-16*MIB)//4096))
    run('e2fsck', '-fn', dev)
    blocks, _ = ext4_stats(dev)
    require(blocks*4096 <= target and inspect(device) == disk and check_node(device, p) == dev,
            'Filesystem or disk changed. The partition boundary was left in place.')
    run('parted', '---pretend-input-tty', device, 'unit', 'B', 'resizepart', p['number'],
        str(end-1)+'B', input=b'Yes\n')
    current = inspect(device)
    resized = dict(p, size=target)
    require(current['id'] == disk['id'] and
            current['parts'] == [resized if x == p else x for x in disk['parts']],
            'Unexpected layout after shrinking. Stopped before creating Side.')
    dev = check_node(device, resized)
    run('e2fsck', '-fn', dev)
    return dict(current, start=end)

def validate_iso(iso):
    require(iso and iso.is_file() and iso.suffix.lower() == '.iso', 'Choose a local .iso file.')
    size = iso.stat().st_size
    require(0 < size < 2**32, 'FAT32 requires an ISO smaller than 4 GiB.')
    with iso.open('rb') as f:
        f.seek(32769)
        descriptor = f.read(2047)
        require(descriptor[:5] == b'CD001', 'Choose an ISO 9660 Linux live image.')
        require(b'templeos' not in descriptor.lower(),
                'TempleOS needs a legacy BIOS and an IDE CD drive. In a virtual machine, '
                'select BIOS and attach this ISO as an IDE CD. Side boots UEFI Linux images. '
                'No partition changes were made.')
    return size


def source_stamp(path):
    info = path.stat()
    return info.st_dev, info.st_ino, info.st_size, info.st_mtime_ns


def hash_file(path, report=None, phase='Checking image'):
    h = hashlib.sha256()
    with path.open('rb') as f:
        size = os.fstat(f.fileno()).st_size
        for chunk in iter(lambda: f.read(4*MIB), b''):
            h.update(chunk)
            if report:
                report(phase, 100 * f.tell() // max(1, size))
    return h.hexdigest()


def receipt_path(d):
    base = Path(os.environ['LOCALAPPDATA']) if WIN else Path('/var/lib')
    return base / 'FentoySide' / (str(uuid.UUID(d['id']))+'.json')


def identity(d):
    return '{} · {} · {:.1f} GiB · GPT {}'.format(
        d['model'], d['device'], d['size'] / MIB / 1024, d['id'])


def required_size(iso_size):
    return max(512, (iso_size+MIB-1)//MIB + 96) * MIB


def plan(device, iso, remove, candidates=None):
    if not remove:
        stamp = source_stamp(iso) if iso.is_file() else None
        iso_size = validate_iso(iso)
        require(stamp == source_stamp(iso), 'The ISO changed. Review it again.')
    d = inspect(device)
    d['device'] = device
    receipt = receipt_path(d)
    resize = None
    if remove:
        require(receipt.is_file() and not receipt.is_symlink(),
                'No local Side receipt. Restore your saved receipt before removal.')
        entry = json.loads(receipt.read_text())
        require(re.fullmatch('[a-f0-9]{32}', entry.get('nonce', '')), 'Invalid Side receipt.')
        p = partition(d, entry)
        require(512*MIB <= p['size'] <= 32*1024*MIB, 'Unexpected partition size.')
        title = 'DELETE FENTOYSIDE, partition {} ({} MiB), including ALL its files.'.format(
            p['number'], p['size']//MIB)
    else:
        require(not receipt.exists() and not any(p['name'] == LABEL for p in d['parts']),
                'Side already exists or a receipt is present. Inspect before continuing.')
        size = required_size(iso_size)
        require(d['slots'] > 0, 'No free GPT partition slots.')
        entry = dict(size=size, disk=d['id'], nonce=uuid.uuid4().hex)
        title = 'Create a {} MiB boot partition for {}.'.format(size//MIB, iso.name)
        if d['free'] >= size:
            title += '\nUse existing unallocated space.'
        else:
            if WIN:
                report = windows('plan_resize', device=device, before=d, size=size)
                resize = report['resize']
                if not resize:
                    reason = '\n'.join(report['reasons']) or 'No basic NTFS volume found.'
                    other = [x['device'] for x in (candidates if candidates is not None else available_disks(False))
                             if x['id'] != d['id'] and x['free'] >= size]
                    suggestion = ('Disk ' + other[0] + ' has enough unallocated space. '
                                  'Select it and review the plan.' if other else
                                  'Choose a disk with enough unallocated space or another eligible volume.')
                    raise ValueError('Side needs {} MiB on Disk {}.\\n\\n{}\\n\\n{}'.format(
                        size//MIB, device, reason, suggestion))
            else:
                resize = linux_resize_plan(device, d, size)
            require(resize, 'No volume can safely free {} MiB. Choose another disk or create unallocated space.'.format(size//MIB))
            d['resize'] = resize
            old = next(p for p in d['parts'] if p['guid'] == resize['guid'])
            title += '\nShrink {} from {:.2f} GiB to {:.2f} GiB.'.format(
                resize['label'], old['size']/(1024*MIB), resize['target']/(1024*MIB))
    if not remove:
        d['iso_stamp'] = stamp
    verb = 'DELETE' if remove else ('RESIZE' if resize else 'CREATE')
    phrase = verb + ' ' + d['id'][-8:]
    if resize:
        # Bind a CLI approval to the previewed disk, source partition and exact size.
        approved = [resize['guid'], resize['target'], entry['size']]
        phrase += '-' + hashlib.sha256(json.dumps(approved).encode()).hexdigest()[:8]
    return d, entry, phrase, identity(d) + '\n' + title + '\nReceipt: ' + str(receipt)


def linux_create(device, d, entry):
    start = d['start']
    run('parted', '-s', device, 'unit', 'B', 'mkpart', LABEL, 'fat32',
        str(start)+'B', str(start+entry['size']-1)+'B')
    current = inspect(device)
    added = [p for p in current['parts'] if p not in d['parts']]
    require(len(added) == 1 and len(current['parts']) == len(d['parts'])+1 and
            added[0]['name'] == LABEL, 'Unexpected GPT change. No formatting attempted.')
    entry.update(offset=start, guid=added[0]['guid'])
    p = partition(current, entry)
    dev = check_node(device, p)
    run('mkfs.fat', '-F', '32', '-n', LABEL, dev)
    return dev


def execute(d, entry, iso, remove, typed, phrase, report=None):
    if report:
        report('Checking disk identity…', None)
    device = d['device']
    if WIN:
        import ctypes
        require(ctypes.windll.shell32.IsUserAnAdmin(), 'Run Fentoy Side as administrator.')
    require(typed == phrase, 'Confirmation did not match. No change made.')
    if not WIN:
        require(os.geteuid() == 0, 'Run as root from a live system.')
        for tool in ('parted', 'mkfs.fat', 'mcopy', 'mmd', 'mtype', 'blkid'):
            require(shutil.which(tool), 'Missing program: ' + tool)
    current = inspect(device)
    require(all(current[k] == d[k] for k in current), 'Disk layout changed. Start over.')
    receipt = receipt_path(d)
    if remove:
        p = partition(current, entry)
        if WIN:
            windows('remove', device=device, entry=entry)
        else:
            dev = check_node(device, p)
            require(run('blkid', '-p', '-s', 'LABEL', '-o', 'value', dev).strip()
                    == LABEL.encode(), 'Side filesystem label missing.')
            saved = run('mtype', '-i', dev, '::/'+MARKER)
            require(json.loads(saved.decode()) == entry, 'Partition marker differs from saved receipt.')
            require(inspect(device) == current and check_node(device, p) == dev,
                    'Device changed. Removal stopped.')
            run('parted', '-s', device, 'rm', p['number'])
        remaining = inspect(device)
        require(remaining['id'] == d['id'] and remaining['parts'] == [x for x in d['parts'] if x != p],
                'Unexpected layout after removal. Keep your receipt and inspect the disk.')
        receipt.unlink()
        return 'Removed Fentoy Side. Its space is now unallocated.'
    # Hash the source before touching the partition table, then verify the destination.
    require(validate_iso(iso) <= entry['size'] - 96*MIB, 'The source image changed.')
    require(source_stamp(iso) == d['iso_stamp'], 'The ISO changed after review. Select it again.')
    expected = hash_file(iso, report, 'Checking source ISO')
    require(source_stamp(iso) == d['iso_stamp'], 'The ISO changed during verification.')
    if iso.name.lower() == RAYE_NAME:
        require(expected == RAYE_SHA256, 'Raye 3.0.1 failed SHA-256 verification. Check your download.')
    require(inspect(device) == current, 'Disk layout changed during verification.')
    efi, menu = resource('side.efi'), resource('menu.cfg')
    require(efi[:2] == b'MZ' and len(efi) > 102400, 'Invalid EFI resource.')
    receipt.parent.mkdir(parents=True, mode=0o700, exist_ok=True)
    require(not receipt.parent.is_symlink() and not receipt.exists(), 'Check receipt storage.')
    resize = d.get('resize')
    if report:
        report('Resizing and creating the partition…' if resize else 'Creating the boot partition…', None)
    if WIN:
        result = windows('create', device=device, before=current, size=entry['size'], resize=resize)
        entry.update(guid=result['guid'], offset=result['offset'])
        root = Path(result['drive'] + ':\\')
        partition(inspect(device), entry)
    else:
        if resize:
            current = linux_resize(device, current, entry['size'], resize)
        dev = linux_create(device, current, entry)
    if report:
        report('Saving the receipt and boot files…', None)
    saved = json.dumps(entry, sort_keys=True).encode()
    with receipt.open('xb') as f:
        f.write(saved)
        f.flush()
        os.fsync(f.fileno())
    files = [(MARKER, saved), ('EFI/BOOT/BOOTX64.EFI', efi), ('EFI/FentoySide/grub.cfg', menu)]
    if WIN:
        windows('verify', device=device, entry=entry, drive=result['drive'])
        for name, data in files:
            path = root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            with path.open('xb') as f:
                f.write(data)
                f.flush()
                os.fsync(f.fileno())
            require(path.read_bytes() == data, 'Boot file verification failed.')
        (root/'ISO').mkdir()
        out = root/'ISO/boot.iso'
        with iso.open('rb') as src, out.open('xb') as dest:
            for block in iter(lambda: src.read(4*MIB), b''):
                dest.write(block)
                if report:
                    report('Copying ISO', 100 * dest.tell() // d['iso_stamp'][2])
            dest.flush()
            os.fsync(dest.fileno())
        require(expected == hash_file(out, report, 'Verifying boot image'), 'Copied ISO failed verification.')
    else:
        run('mcopy', '-i', dev, '-', '::/'+MARKER, input=saved)
        for folder in ('EFI', 'EFI/BOOT', 'EFI/FentoySide', 'ISO'):
            run('mmd', '-i', dev, '::/'+folder)
        for name, data in files[1:]:
            run('mcopy', '-i', dev, '-', '::/'+name, input=data)
            require(run('mtype', '-i', dev, '::/'+name) == data, 'File verification failed.')
        if report:
            report('Copying ISO…', None)
        run('mcopy', '-i', dev, iso.resolve(), '::/ISO/boot.iso')
        h = hashlib.sha256()
        checked = 0
        with subprocess.Popen(['mtype', '-i', dev, '::/ISO/boot.iso'], stdout=subprocess.PIPE) as proc:
            for chunk in iter(lambda: proc.stdout.read(4*MIB), b''):
                h.update(chunk)
                checked += len(chunk)
                if report:
                    report('Verifying boot image', 100 * checked // d['iso_stamp'][2])
        require(not proc.returncode and h.hexdigest() == expected, 'Copied ISO failed verification.')
    return ('ISO copy verified. Save a copy of {} outside this disk before reinstalling.\n'
            'In x64 UEFI, choose Boot from file on FENTOYSIDE, then EFI/BOOT/BOOTX64.EFI. '
            'Keep this partition intact while using the ISO.').format(receipt)


def main():
    parser = argparse.ArgumentParser(description='Fentoy Side for x64 UEFI and GPT')
    parser.add_argument('action', nargs='?', choices=['create', 'remove', 'inspect', 'check'])
    parser.add_argument('disk', nargs='?')
    parser.add_argument('iso', nargs='?', type=Path)
    parser.add_argument('--confirm')
    parser.add_argument('--remove', action='store_true', help='Open the removal dialog')
    args = parser.parse_args()
    if args.action == 'check':
        require(resource('side.efi')[:2] == b'MZ' and b'boot.iso' in resource('menu.cfg'), 'Resource check failed.')
        if sys.stdout:
            print('Side resources OK')
        return
    if not args.action:
        mode = args.remove
        while mode is not None:
            mode = gui(mode)
        return
    require(args.disk, 'Enter a whole disk.')
    if args.action == 'inspect':
        print(json.dumps(inspect(args.disk), indent=2))
        return
    remove = args.action == 'remove'
    d, entry, phrase, title = plan(args.disk, args.iso, remove)
    print(title)
    if not args.confirm:
        print('Preview only. Back up your files. To proceed, repeat with --confirm "' + phrase + '"')
        return
    print(execute(d, entry, args.iso, remove, args.confirm, phrase))



def gui(removal=False):
    import tkinter as tk
    from tkinter import filedialog, messagebox, simpledialog, ttk
    import threading
    import queue
    if WIN:
        import ctypes
        ctypes.windll.user32.SetProcessDPIAware()
    app = tk.Tk()
    app.title('Fentoy Side 0.3.0')
    app.resizable(False, False)
    face = 'Segoe UI' if WIN else 'DejaVu Sans'
    dark, accent, ink, muted = '#07392e', '#086644', '#14382f', '#456457'
    paper, mint = '#ffffff', '#edf6f1'
    app.configure(bg=paper)
    width = int(app.winfo_fpixels('1i') * 5.35)

    def panel(parent, color, x=0, y=0):
        widget = tk.Frame(parent, bg=color, padx=x, pady=y)
        widget.pack(fill='x')
        return widget

    def label(parent, text, size=10, color=ink, bold=False, **pack):
        w = tk.Label(parent, text=text, bg=parent['bg'], fg=color, justify='left',
                     font=(face, size, 'bold' if bold else 'normal'), wraplength=width, padx=0, pady=0)
        w.pack(anchor='w', **pack)
        return w

    def button(parent, text, command, bg=mint, fg=accent):
        return tk.Button(parent, text=text, command=command, font=(face, 10, 'bold'),
                         cursor='hand2', relief='flat', bd=0, padx=14, pady=7, bg=bg, fg=fg,
                         activebackground='#cee9db', activeforeground=dark, disabledforeground='#83a89b')

    header = panel(app, dark, 22, 14)
    try:
        logo = tk.PhotoImage(data=resource('fern.png')).subsample(12)
        app.iconphoto(True, logo)
        tk.Label(header, image=logo, bg=dark).pack(side='left', padx=(0, 10))
    except (OSError, KeyError, tk.TclError):
        pass
    label(header, 'Fentoy Side', 16, paper, True, side='left')
    label(header, 'UEFI x64   /   GPT   /   Secure Boot off', 9, '#c2ead6', side='right')
    body = panel(app, paper, 24, 17)
    label(body, 'Remove a Side partition' if removal else 'Boot Linux without a USB', 15, bold=True)
    label(body, 'Only disks with a saved Side receipt are listed.' if removal else
          'Choose a Linux live ISO under 4 GiB. You’ll review all changes first.', color=muted, pady=(3, 10))
    devices, controls = [], []
    iso = tk.StringVar()
    busy = False
    image_hint = None
    next_mode = None
    style = ttk.Style(app)
    style.configure('Side.TCombobox', padding=6)
    style.configure('Side.TEntry', padding=6)
    if not removal:
        label(body, '1   Linux image', bold=True, pady=(4, 4))
        row = panel(body, paper)
        def browse():
            nonlocal image_hint
            path = filedialog.askopenfilename(parent=app, title='Select a Linux live ISO',
                                              filetypes=[('ISO images', '*.iso *.ISO')])
            if path:
                try:
                    size = Path(path).stat().st_size
                    image_hint = (path, required_size(size)) if 0 < size < 2**32 else None
                except OSError:
                    image_hint = None
                iso.set(path)
                entry.xview_moveto(1)
        choose = button(row, 'Browse', browse)
        choose.pack(side='right', padx=(8, 0))
        entry = ttk.Entry(row, textvariable=iso, font=(face, 10), style='Side.TEntry', width=40)
        entry.pack(side='left', fill='x', expand=True)
        controls.extend([entry, choose])

    label(body, 'Disk with Side' if removal else '2   Destination disk', bold=True, pady=(12, 4))
    row = panel(body, paper)
    refresh_button = button(row, 'Refresh', lambda: refresh())
    refresh_button.pack(side='right', padx=(8, 0))
    disk = ttk.Combobox(row, state='readonly', width=49, font=(face, 10), style='Side.TCombobox')
    disk.pack(side='left', fill='x', expand=True)
    details = label(body, '', 9, muted, pady=(4, 10))
    notice = panel(body, '#fff5e3', 10, 8)
    label(notice, 'Removal permanently deletes all files on the Side partition.' if removal else
          'Back up your files and recovery keys first. Partition changes can cause data loss. '
          'Never erase this disk in the Linux installer.', 9, '#76421a')
    status = label(body, '', 10, accent, pady=(12, 8))
    track = panel(body, paper)
    track.configure(height=6, width=width)
    track.pack_propagate(False)
    progress = ttk.Progressbar(track, mode='indeterminate', length=width)

    def update(*_):
        if busy:
            return
        i = disk.current()
        ready = i >= 0 and (removal or bool(iso.get().strip()))
        primary.config(state='normal' if ready else 'disabled')
        if i < 0:
            details.config(text='Select a disk to see available space.' if devices else
                           'No Side receipts found.' if removal else 'No eligible internal GPT disks found.')
            status.config(text='Choose a disk.' if devices else 'Check disk access and refresh.')
            return
        free = devices[i]['free']
        space = f'{free / (1024*MIB):.2f} GiB' if free >= 1024*MIB else f'{free // MIB} MiB'
        details.config(text=f'Largest unallocated space   {space}')
        if not removal and image_hint and iso.get() == image_hint[0]:
            needed = image_hint[1]
            method = 'Fits without resizing.' if free >= needed else 'Review will check resizing options.'
            status.config(text=f'{needed // MIB:,} MiB required.  {method}')
            return
        status.config(text='Check the partition identity before removal.' if removal else
                      'Review checks space and any required resize before you confirm.' if ready else
                      'Choose a Linux image to continue.')

    updates = queue.SimpleQueue()

    def report(phase, percent):
        updates.put((phase, percent))

    def task(text, work, done, writing=False, scanning=False):
        nonlocal busy
        busy = True
        for w in ([alternate, refresh_button] if scanning else controls) + [primary, disk]:
            w.config(state='disabled')
        status.config(text=text)
        progress.pack(fill='both', expand=True)
        progress.config(mode='indeterminate', value=0)
        progress.start(15)
        if writing:
            app.protocol('WM_DELETE_WINDOW', lambda: None)
        results = queue.Queue()
        def worker():
            try:
                results.put((True, work()))
            except Exception as exc:
                results.put((False, str(exc)))
        def finish():
            nonlocal busy
            latest = None
            while not updates.empty():
                latest = updates.get()
            if latest:
                phase, percent = latest
                progress.stop()
                if percent is None:
                    progress.config(mode='indeterminate')
                    progress.start(15)
                    status.config(text=phase)
                else:
                    progress.config(mode='determinate', value=percent)
                    status.config(text=f'{phase}   {percent}%')
            try:
                ok, value = results.get_nowait()
            except queue.Empty:
                app.after(50, finish)
                return
            progress.stop()
            progress.pack_forget()
            busy = False
            app.protocol('WM_DELETE_WINDOW', app.destroy)
            for w in controls:
                w.config(state='normal')
            disk.config(state='readonly')
            update()
            if ok:
                done(value)
            else:
                status.config(text='Check the disk before retrying.' if writing else 'No changes made.')
                messagebox.showerror('Cannot continue', value, parent=app)
                if writing:
                    refresh()
        threading.Thread(target=worker, daemon=not writing).start()
        app.after(50, finish)

    def discover():
        return available_disks(removal)

    def refresh():
        previous = devices[disk.current()]['id'] if disk.current() >= 0 else None
        devices.clear()
        disk.set('')
        disk.config(values=())
        details.config(text='Checking internal GPT disks…')
        def loaded(rows):
            devices.extend(rows)
            names = [('Disk ' if WIN else '') + d['device'] + '   ·   ' + str(d['model']) +
                     f"   ·   {d['size']/(1024*MIB):.1f} GiB" for d in devices]
            disk.config(values=names)
            matches = [i for i, d in enumerate(devices) if d['id'] == previous]
            if len(matches) == 1:
                disk.current(matches[0])
            elif previous is None and len(devices) == 1:
                disk.current(0)
            update()
        task('Finding disks…', discover, loaded, scanning=True)

    def review():
        if busy or disk.current() < 0:
            return
        selected = devices[disk.current()]
        path = None if removal else Path(iso.get().strip())
        def check():
            result = plan(selected['device'], path, removal, tuple(devices))
            require(result[0]['id'] == selected['id'], 'Disk changed. Refresh the disk list.')
            return result
        def confirm(result):
            d, entry_data, phrase, title = result
            if removal:
                typed = simpledialog.askstring('Confirm partition removal',
                    title + '\n\nBack up your data first. Type ' + phrase + ' to continue.', parent=app)
            else:
                action = 'Shrink volume and create partition' if d.get('resize') else 'Create boot partition'
                typed = phrase if messagebox.askokcancel(action, title, parent=app,
                                                          default='cancel', icon='warning') else None
            if typed != phrase:
                status.config(text='Cancelled. No changes made.')
                return
            def completed(message):
                messagebox.showinfo('Fentoy Side', message, parent=app)
                refresh()
            task('Working… Keep this PC on until verification finishes.',
                 lambda: execute(d, entry_data, path, removal, typed, phrase, report), completed, True)
        task('Checking disk identity and space…', check, confirm)

    def switch():
        nonlocal next_mode
        next_mode = not removal
        app.destroy()

    primary = button(body, 'Review removal' if removal else 'Review partition', review,
                     '#913d28' if removal else accent, paper)
    primary.pack(fill='x')
    alternate = button(body, 'Create a boot partition' if removal else 'Remove an existing Side partition',
                       switch, paper, muted)
    alternate.pack(pady=(5, 0))
    controls.extend([alternate, refresh_button])
    iso.trace_add('write', update)
    disk.bind('<<ComboboxSelected>>', update)
    refresh()
    app.mainloop()
    return next_mode



if __name__ == '__main__':
    try:
        main()
    except Exception as exc:
        if sys.stderr:
            print('Side: ' + str(exc), file=sys.stderr)
        sys.exit(1)
