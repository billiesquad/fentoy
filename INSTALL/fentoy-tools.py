#!/usr/bin/env python3
"""Read-only USB checks, offline Linux diagnostics and verified catalog downloads."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import stat
import subprocess
import sys
from urllib.parse import urlparse

ROOT = Path(__file__).resolve().parent
EXTENSIONS = {'.iso', '.img', '.wim', '.vhd', '.vhdx', '.efi'}
CHUNK = 4 * 1024 * 1024


def catalog():
    source = (ROOT / 'library/catalog.js').read_text(encoding='utf-8')
    entries = json.loads(source.split('=', 1)[1].strip().rstrip(';'))
    for entry in entries:
        url = urlparse(entry['url'])
        name = url.path.rsplit('/', 1)[-1]
        if (url.scheme != 'https' or not re.fullmatch(r'[A-Za-z0-9][\w.-]*\.iso', name)
                or not re.fullmatch('[a-f0-9]{64}', entry['sha256']) or entry['bytes'] <= 0):
            raise ValueError('Invalid catalog entry')
        entry['filename'] = name
    return entries


def digest(path):
    value = hashlib.sha256()
    with path.open('rb') as stream:
        info = os.fstat(stream.fileno())
        if not stat.S_ISREG(info.st_mode):
            raise ValueError('Expected a regular file')
        for data in iter(lambda: stream.read(CHUNK), b''):
            value.update(data)
        if stream.tell() != info.st_size or path.stat().st_mtime_ns != info.st_mtime_ns:
            raise OSError('File changed during verification')
    return value.hexdigest()


def fetch(args, transfer=None, binary=None, verify=None, acquire=None):
    """Use the same staging and verification for desktop, boot and CLI downloads."""
    item = next((entry for entry in catalog() if entry['id'] == args.image), None)
    if not item:
        raise ValueError('Unknown image. Run catalog to list image IDs.')
    if args.image == 'raye' and not args.accept_raye_terms:
        raise ValueError('Review ' + item['page'] + ' and pass --accept-raye-terms if you agree.')
    dest = args.directory.resolve(strict=True)
    if not dest.is_dir():
        raise ValueError('Choose an existing destination folder.')
    target = dest / item['filename']
    partial = target.with_suffix('.iso.part')
    control = Path(str(partial) + '.aria2')
    checksum = Path(str(target) + '.sha256')
    expected = item['sha256']
    for path in (partial, control, target, checksum):
        if path.is_symlink() or (path.exists() and
                (not path.is_file() or path.stat().st_nlink != 1)):
            raise ValueError('Unsafe destination entry: ' + path.name)
    if checksum.exists() and read_reference(checksum) != expected:
        raise ValueError('A conflicting checksum already exists. Choose a different folder.')
    if target.exists():
        if target.stat().st_size != item['bytes'] or digest(target) != expected:
            raise ValueError('A different file already exists. Choose a different folder.')
    else:
        have = partial.stat().st_size if partial.exists() else 0
        if have > item['bytes']:
            raise ValueError('Invalid partial file. Choose a new folder or move the .part file.')
        if shutil.disk_usage(str(dest)).free < item['bytes'] - have:
            raise ValueError('Insufficient free space on the destination.')
        if have != item['bytes'] or control.exists():
            if acquire:
                acquire(item['url'], partial, item['bytes'], expected)
            else:
                binary = binary or shutil.which('aria2c')
                if not binary:
                    raise ValueError('Install aria2c for CLI downloads, or use HTTP in the Image Library.')
                command = [binary, '--no-conf=true', '--continue=true', '--file-allocation=none',
                           '--allow-overwrite=false', '--auto-file-renaming=false',
                           '--check-certificate=true', '--max-tries=4', '--retry-wait=3',
                           '--max-connection-per-server=4', '--split=4', '--min-split-size=8M',
                           '--check-integrity=true', '--checksum=sha-256=' + expected,
                           '--dir=' + str(dest), '--out=' + partial.name, item['url']]
                if transfer:
                    result = transfer(command, item['bytes'])
                else:
                    result = subprocess.run(command, stdout=sys.stderr)
                if result.returncode:
                    raise ValueError('aria2c stopped (exit {}). Retry to resume, or use a clean folder '
                                     'after a checksum error.'.format(result.returncode))
        if verify:
            verify()
        # A partial stays out of the boot menu until both checks pass.
        if (control.exists() or partial.is_symlink() or partial.stat().st_size != item['bytes']
                or digest(partial) != expected):
            raise ValueError('Download failed verification. The file remains a .part file.')
        # Reserve a new path exclusively, including on exFAT where links are unavailable.
        with target.open('xb'):
            pass
        try:
            os.replace(str(partial), str(target))
        except OSError:
            target.unlink()
            raise
    if not checksum.exists():
        with checksum.open('x', encoding='ascii', newline='\n') as out:
            out.write(expected + '  ' + target.name + '\n')
    return {'path': str(target), 'sha256': expected, 'verified': True}


def read_reference(path):
    if path.is_symlink() or not path.is_file() or path.stat().st_size > 16384:
        raise ValueError('Invalid sidecar file')
    text = path.read_text(encoding='utf-8-sig').strip()
    match = (re.fullmatch(r'([a-fA-F0-9]{64})(?:[ \t]+[^\r\n]*)?', text)
             or re.fullmatch(r'SHA256\s*\(.*\)\s*=\s*([a-f0-9]{64})', text, re.I))
    if not match:
        raise ValueError('Invalid SHA-256 reference')
    return match.group(1).lower()


class Report:
    def __init__(self, mode):
        self.mode = mode
        self.checks = []

    def add(self, status, name, message, **data):
        self.checks.append(dict(status=status, name=name, message=message, **data))

    def result(self):
        counts = {level: sum(c['status'] == level for c in self.checks)
                  for level in ('ok', 'warning', 'error')}
        return dict(check=self.mode, counts=counts, checks=self.checks)


def space(report, root, name):
    usage = shutil.disk_usage(str(root))
    low = usage.free < min(512 * 1024**2, usage.total // 20)
    report.add('warning' if low else 'ok', name,
               '{:.1f} MiB available{}'.format(usage.free / 1024**2,
               '. Back up files and free space.' if low else ''), free_bytes=usage.free)
    if hasattr(os, 'statvfs'):
        info = os.statvfs(str(root))
        if info.f_files and info.f_favail == 0:
            report.add('error', name, 'No free inodes. Check for excessive small files.')


def inside(root, relative):
    # Refuse symlink traversal, including absolute links into the running live system.
    current = root
    for part in Path(relative).parts:
        if part == '..' or os.path.isabs(part):
            raise ValueError('Expected a relative path')
        current = current / part
        if current.is_symlink() or getattr(current, 'is_junction', lambda: False)():
            raise ValueError('Skipped a linked path: ' + str(relative))
    return current


def boot_files(report, root):
    if not root:
        report.add('warning', 'Boot partition', 'Unchecked. Supply --efi with the mounted Fentoy EFI partition.')
        return
    root = root.resolve(strict=True)
    for name in ['EFI/BOOT/BOOTX64.EFI', 'EFI/BOOT/grubx64_real.efi', 'grub/grub.cfg']:
        try:
            path = inside(root, name)
            if not path.is_file():
                raise OSError('Missing boot file')
            with path.open('rb') as f:
                data = f.read(1024 * 1024)
            if name.endswith('.cfg'):
                version = re.search(rb'set FENTOY_VERSION="([^"]{1,32})"', data)
                if not version:
                    raise ValueError('Missing version in GRUB configuration')
                report.add('ok', name, 'Fentoy ' + version[1].decode('ascii'))
            elif data[:2] == b'MZ' and len(data) >= 1024 and data[60:64]:
                offset = int.from_bytes(data[60:64], 'little')
                if data[offset:offset+6] != b'PE\0\0\x64\x86':
                    raise ValueError('Invalid x64 PE header')
                report.add('ok', name, 'Readable x64 EFI header')
            else:
                raise ValueError('Incomplete EFI executable')
        except (OSError, ValueError) as exc:
            report.add('error', name, str(exc) + '. Confirm the EFI mount and back up your data before Update.')


def check_images(report, root):
    pinned = {entry['filename']: entry['sha256'] for entry in catalog()}
    seen = {}
    count = 0

    def inaccessible(exc):
        report.add('error', 'Directory', str(exc))

    for base, dirs, files in os.walk(str(root), onerror=inaccessible):
        dirs[:] = sorted(d for d in dirs if not (Path(base) / d).is_symlink()
                          and not os.path.ismount(os.path.join(base, d))
                          and not getattr(Path(base) / d, 'is_junction', lambda: False)())
        for name in sorted(files):
            path = Path(base) / name
            if path.suffix.lower() not in EXTENSIONS:
                continue
            label = str(path.relative_to(root))
            count += 1
            try:
                if path.is_symlink() or not path.is_file() or not path.stat().st_size:
                    raise ValueError('Empty image, link or special file')
                expected = pinned.get(name)
                sidecar = Path(str(path) + '.sha256')
                if sidecar.exists() or sidecar.is_symlink():
                    reference = read_reference(sidecar)
                    if expected and expected != reference:
                        raise ValueError('Sidecar conflicts with the catalog. Check the publisher digest.')
                    expected = reference
                actual = digest(path)
                if expected and actual != expected:
                    report.add('error', label, 'Mismatch. Get a fresh copy from the publisher.', sha256=actual)
                elif expected:
                    report.add('ok', label, 'Verified against ' + ('catalog' if name in pinned else 'sidecar'), sha256=actual)
                else:
                    report.add('warning', label, 'No reference. Compare with the publisher digest.', sha256=actual)
                if actual in seen:
                    report.add('warning', label, 'Duplicate of ' + seen[actual])
                seen.setdefault(actual, label)
            except (OSError, ValueError) as exc:
                report.add('error', label, str(exc))
    if not count:
        report.add('warning', 'Images', 'No supported images found. Check the data folder.')

def mounted_sources():
    # Use the running system's inventory only. Never execute files from the target.
    tool = shutil.which('lsblk')
    if not tool:
        return None
    scan = subprocess.run([tool, '-P', '-o', 'UUID,PARTUUID,LABEL,PARTLABEL'],
                          stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=15)
    if scan.returncode:
        # Older util-linux releases lack PARTLABEL.
        scan = subprocess.run([tool, '-P', '-o', 'UUID,LABEL'],
                              stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=15)
    if scan.returncode:
        return None
    return scan.stdout.decode('utf-8', 'replace')


def check_mounts(report, root):
    mounts = set()
    table = inside(root, 'etc/fstab')
    if not table.is_file():
        report.add('warning', 'fstab', 'No static mount table. Check whether this system uses automatic mounts.')
        return mounts
    inventory = mounted_sources()
    if not inventory:
        report.add('warning', 'Disk inventory', 'Unavailable. Compare the configured devices with lsblk -f.')
    with table.open('r', encoding='utf-8', errors='replace') as source:
        for index, line in enumerate(source, 1):
            fields = line.split('#', 1)[0].split()
            if not fields:
                continue
            if len(fields) < 4:
                report.add('error', 'fstab line {}'.format(index), 'Incomplete entry. Compare with a known good backup.')
                continue
            device, mount, kind, options = fields[:4]
            mounts.add(mount)
            if mount in ('/boot', '/boot/efi', '/efi') and not os.path.ismount(str(inside(root, mount[1:]))):
                report.add('warning', mount, 'Separate partition is unmounted. Mount it read-only below the target and rerun.')
            key, _, identifier = device.partition('=')
            if key not in ('UUID', 'PARTUUID', 'LABEL', 'PARTLABEL') or not inventory:
                continue
            identifier = identifier.strip('"')
            values = re.findall(r'(?:^|\s)' + key + r'="([^"]*)"', inventory)
            if not values:
                report.add('warning', mount, key + ' lookup unavailable. Compare with lsblk -f.')
            elif not identifier or identifier not in values:
                optional = {'nofail', 'noauto'} & set(options.split(','))
                report.add('warning' if optional or mount != '/' else 'error', 'fstab line {}'.format(index),
                           key + ' missing from the live system inventory. Check disconnected drives, encrypted volumes '
                           'and LVM before editing the mount table.')
    return mounts


def doctor(report, root):
    if not sys.platform.startswith('linux'):
        raise ValueError('Run Linux Doctor from a Linux live system.')
    if not inside(root, 'etc').is_dir():
        raise ValueError('Select the installed Linux root containing etc, mounted below the live system.')
    space(report, root, 'Root filesystem')
    mounts = check_mounts(report, root)
    boot = inside(root, 'boot')
    if '/boot' in mounts and not os.path.ismount(str(boot)):
        return
    if not boot.is_dir():
        report.add('warning', '/boot', 'Missing. Check the system root and any separate boot partition.')
        return
    if os.path.ismount(str(boot)):
        space(report, boot, 'Boot filesystem')
    names = {p.name for p in boot.iterdir() if not p.is_symlink() and p.is_file() and p.stat().st_size}
    kernels = sorted(n for n in names if n.startswith(('vmlinuz', 'vmlinux', 'bzImage')))
    initrds = {n for n in names if n.startswith(('initrd', 'initramfs'))}
    if not kernels:
        report.add('warning', 'Kernel', 'No conventional kernel under /boot. Check the mount and unified EFI images.')
    for kernel in kernels:
        version = kernel.partition('-')[2]
        pair = any(version in name for name in initrds) if version else bool(initrds)
        report.add('ok' if pair else 'warning', kernel,
                   'Found an accompanying initramfs.' if pair else
                   'No matching initramfs. Check your distribution’s initramfs recovery procedure.')
    candidates = ('boot/grub/grub.cfg', 'boot/grub2/grub.cfg', 'boot/loader/entries',
                  'boot/efi/EFI', 'efi/EFI', 'boot/EFI/Linux')
    found = []
    for path in candidates:
        try:
            file = inside(root, path)
            if (file.is_file() and file.stat().st_size) or (file.is_dir() and any(file.iterdir())):
                found.append(path)
        except ValueError:
            continue
    report.add('ok' if found else 'warning', 'Boot configuration',
               ', '.join(found) if found else 'No common boot entries found. Check EFI and /boot mounts first.')
    # Report categories only, since logs may contain credentials, paths or hostnames.
    patterns = [('Storage I/O', r'buffer I/O error|I/O error, dev|medium error',
                 'Prioritize a backup. Check storage and cabling before attempting filesystem repairs.'),
                ('Filesystem errors', r'EXT4-fs error|BTRFS error|XFS.*corruption',
                 'Back up data and consult the filesystem-specific offline repair guide.'),
                ('Failed mounts', r'failed to mount|dependency failed for .*file systems',
                 'Compare the mount table with lsblk -f and check missing devices.'),
                ('Out of space', r'no space left on device',
                 'Check space and inode use on the affected filesystem.')]
    logs = 0
    for name in ('var/log/syslog', 'var/log/messages', 'var/log/kern.log', 'var/log/boot.log'):
        try:
            path = inside(root, name)
            if not path.is_file():
                continue
            with path.open('rb') as stream:
                stream.seek(max(0, path.stat().st_size - 524288))
                text = stream.read(524288).decode('utf-8', 'replace')
            logs += 1
            for title, pattern, advice in patterns:
                if re.search(pattern, text, re.I):
                    report.add('warning', title, 'Found in ' + name + '. ' + advice)
        except (ValueError, OSError):
            report.add('warning', name, 'Log unavailable or linked. Check it from the live system.')
    if not logs:
        report.add('warning', 'Boot logs', 'No readable text logs. For persistent journals, use journalctl --root=PATH -b -1 -p err.')


def main():
    parser = argparse.ArgumentParser(description='Fentoy diagnostics and image downloads')
    modes = parser.add_subparsers(dest='command')
    modes.add_parser('catalog', help='Show pinned images')
    download = modes.add_parser('fetch', help='Download a catalog image with aria2c')
    download.add_argument('image')
    download.add_argument('directory', type=Path)
    download.add_argument('--accept-raye-terms', action='store_true')
    health = modes.add_parser('health', help='Read a data folder and optional x64 EFI partition')
    health.add_argument('root', type=Path)
    health.add_argument('--efi', type=Path, help='Mounted EFI partition root')
    recovery = modes.add_parser('rescue', help='Diagnose a mounted Linux system')
    recovery.add_argument('root', type=Path, help='Linux root mounted from a live system')
    for command in modes.choices.values():
        command.add_argument('--json', action='store_true')
    args = parser.parse_args()
    if not args.command:
        parser.print_help()
        return 2
    try:
        if args.command == 'catalog':
            data = catalog()
            if not args.json:
                for entry in data:
                    print('{id:<10} {name} {version}  {bytes:,} bytes\n           {page}'.format(**entry))
                return 0
        elif args.command == 'fetch':
            data = fetch(args)
            if not args.json:
                print('Verified ' + data['path'])
                return 0
        else:
            report = Report(args.command)
            root = args.root.resolve(strict=True)
            if not root.is_dir():
                raise ValueError('Choose a mounted directory.')
            if args.command == 'health':
                space(report, root, 'Data filesystem')
                boot_files(report, args.efi)
                check_images(report, root)
            else:
                doctor(report, root)
            data = report.result()
            if not args.json:
                for row in report.checks:
                    line = '[{status}] {name}  {message}'.format(**row)
                    print(''.join(c if c.isprintable() else '?' for c in line))
                print('{ok} passed, {warning} warnings, {error} errors'.format(**data['counts']))
            else:
                print(json.dumps(data))
            return 1 if data['counts']['error'] else 0
        print(json.dumps(data))
        return 0
    except (OSError, ValueError, RuntimeError, subprocess.TimeoutExpired) as exc:
        if args.json:
            print(json.dumps({'error': str(exc)}))
        else:
            print('Fentoy: ' + str(exc), file=sys.stderr)
        return 2


if __name__ == '__main__':
    sys.exit(main())
