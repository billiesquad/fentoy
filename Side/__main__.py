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
    require(re.fullmatch('/dev/(sd[a-z]+|vd[a-z]+|nvme[0-9]+n[0-9]+|mmcblk[0-9]+|loop[0-9]+)', device)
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


def validate_iso(iso):
    require(iso and iso.is_file() and iso.suffix.lower() == '.iso', 'Choose a local .iso file.')
    size = iso.stat().st_size
    require(0 < size < 2**32, 'FAT32 requires an ISO smaller than 4 GiB.')
    with iso.open('rb') as f:
        f.seek(32769)
        require(f.read(5) == b'CD001', 'This file has no ISO 9660 volume descriptor.')
    return size


def hash_file(path):
    h = hashlib.sha256()
    with path.open('rb') as f:
        for chunk in iter(lambda: f.read(4*MIB), b''):
            h.update(chunk)
    return h.hexdigest()


def receipt_path(d):
    base = Path(os.environ['LOCALAPPDATA']) if WIN else Path('/var/lib')
    return base / 'FentoySide' / (str(uuid.UUID(d['id']))+'.json')


def identity(d):
    return '{} · {} · {:.1f} GiB · GPT {}'.format(
        d['model'], d['device'], d['size'] / MIB / 1024, d['id'])


def plan(device, iso, remove):
    d = inspect(device)
    d['device'] = device
    receipt = receipt_path(d)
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
        size = max(512, (validate_iso(iso)+MIB-1)//MIB + 96) * MIB
        require(d['slots'] and d['free'] >= size, 'Need {} MiB contiguous unallocated space and a free GPT slot.'.format(size//MIB))
        entry = dict(size=size, disk=d['id'], nonce=uuid.uuid4().hex)
        title = 'Create {} MiB FAT32 in unallocated space for {}.'.format(size//MIB, iso.name)
    phrase = ('DELETE ' if remove else 'CREATE ') + d['id'][-8:]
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


def execute(d, entry, iso, remove, typed, phrase):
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
    expected = hash_file(iso)
    if iso.name.lower() == RAYE_NAME:
        require(expected == RAYE_SHA256, 'Raye 3.0.1 failed SHA-256 verification. Check your download.')
    require(inspect(device) == current, 'Disk layout changed during verification.')
    efi, menu = resource('side.efi'), resource('menu.cfg')
    require(efi[:2] == b'MZ' and len(efi) > 102400, 'Invalid EFI resource.')
    receipt.parent.mkdir(parents=True, mode=0o700, exist_ok=True)
    require(not receipt.parent.is_symlink() and not receipt.exists(), 'Check receipt storage.')
    if WIN:
        result = windows('create', device=device, before=current, size=entry['size'])
        entry.update(guid=result['guid'], offset=result['offset'])
        root = Path(result['drive'] + ':\\')
        partition(inspect(device), entry)
    else:
        dev = linux_create(device, d, entry)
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
        (root/'ISO').mkdir()
        out = root/'ISO/boot.iso'
        with iso.open('rb') as src, out.open('xb') as dest:
            shutil.copyfileobj(src, dest, length=4*MIB)
        require(expected == hash_file(out), 'Copied ISO failed verification.')
    else:
        run('mcopy', '-i', dev, '-', '::/'+MARKER, input=saved)
        for folder in ('EFI', 'EFI/BOOT', 'EFI/FentoySide', 'ISO'):
            run('mmd', '-i', dev, '::/'+folder)
        for name, data in files[1:]:
            run('mcopy', '-i', dev, '-', '::/'+name, input=data)
            require(run('mtype', '-i', dev, '::/'+name) == data, 'File verification failed.')
        run('mcopy', '-i', dev, iso.resolve(), '::/ISO/boot.iso')
        h = hashlib.sha256()
        with subprocess.Popen(['mtype', '-i', dev, '::/ISO/boot.iso'], stdout=subprocess.PIPE) as proc:
            for chunk in iter(lambda: proc.stdout.read(4*MIB), b''):
                h.update(chunk)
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
        gui(args.remove)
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
    app.title('Fentoy Side  ·  Preview')
    app.resizable(False, False)
    app.configure(bg='#f2f7f3')
    body = tk.Frame(app, bg='#f2f7f3', padx=26, pady=20)
    body.pack(fill='both')
    font = 'Segoe UI' if WIN else 'DejaVu Sans'

    def label(text, size=10, color='#173d2d', bold=False):
        x = tk.Label(body, text=text, wraplength=480, justify='left', bg='#f2f7f3', fg=color,
                     font=(font, size, 'bold' if bold else 'normal'))
        x.pack(anchor='w', pady=4)
        return x

    label('FENTOY     /     SIDE', 9, '#176644', True)
    label('Remove the boot partition' if removal else 'Boot a live ISO without USB', 17, bold=True)
    label('x64 UEFI  ·  GPT disk  ·  Secure Boot off  ·  Administrator access')
    label('Back up your data and recovery keys first. Partition changes can cause data loss. '
          'Do not erase the source disk from the installer.', 10, '#934817')
    label('Windows disk number' if WIN else 'Whole disk device', bold=True)
    disk = ttk.Entry(body, width=50, font=(font, 11))
    disk.pack(fill='x', pady=4)
    label('Check Disk Management for the disk number.' if WIN else
          'Check lsblk first. Example: /dev/nvme0n1', 9)
    iso = tk.StringVar()
    if not removal:
        label('Linux live ISO  ·  under 4 GiB', bold=True)
        row = tk.Frame(body, bg='#f2f7f3')
        row.pack(fill='x')
        ttk.Entry(row, textvariable=iso, font=(font, 10)).pack(side='left', fill='x', expand=True)
        def browse():
            path = filedialog.askopenfilename(filetypes=[('ISO images', '*.iso *.ISO')])
            if path:
                iso.set(path)
        ttk.Button(row, text='Browse…', command=browse).pack(side='right', padx=(6, 0))
        label('Uses unallocated space. No shrinking or boot order changes. '
              'The firmware must support Boot from file.', 9)
    else:
        label('Only the partition matching your saved Side receipt can be removed. '
              'Start from a different operating system and close all files on the partition.')
    status = label('Review the disk and size before confirming.', 10)
    q = queue.Queue()

    def switch_mode():
        app.destroy()
        gui(not removal)

    alternate = ttk.Button(body, text='Create a boot partition' if removal else 'Remove an existing Side partition…',
                           command=switch_mode)
    alternate.pack(side='bottom', pady=(8, 0))

    def poll():
        if q.empty():
            app.after(150, poll)
            return
        ok, text = q.get()
        app.protocol('WM_DELETE_WINDOW', app.destroy)
        primary.config(state='normal')
        alternate.config(state='normal')
        status.config(text='Complete' if ok else 'Stopped. Check the disk before retrying.')
        (messagebox.showinfo if ok else messagebox.showerror)('Fentoy Side', text)

    def review():
        try:
            path = None if removal else Path(iso.get())
            d, entry, phrase, title = plan(disk.get().strip(), path, removal)
            typed = simpledialog.askstring('Confirm partition change',
                title + '\n\nBack up your data first. Type ' + phrase + ' to continue.', parent=app)
            if typed != phrase:
                status.config(text='Cancelled. No changes made.')
                return
        except Exception as exc:
            messagebox.showerror('Cannot continue', str(exc))
            return
        def apply_change():
            try:
                q.put((True, execute(d, entry, path, removal, typed, phrase)))
            except Exception as exc:
                q.put((False, str(exc)))
        app.protocol('WM_DELETE_WINDOW', lambda: None)
        primary.config(state='disabled')
        alternate.config(state='disabled')
        status.config(text='Working… Leave the disk connected until verification finishes.')
        threading.Thread(target=apply_change).start()
        poll()

    primary = tk.Button(body, text='Review removal' if removal else 'Review partition',
                        font=(font, 11, 'bold'), fg='white', bg='#883722' if removal else '#12633e',
                        relief='flat', padx=18, pady=9, command=review)
    primary.pack(fill='x', pady=(8, 0))
    app.mainloop()


if __name__ == '__main__':
    try:
        main()
    except Exception as exc:
        if sys.stderr:
            print('Side: ' + str(exc), file=sys.stderr)
        sys.exit(1)
