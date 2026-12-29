"""Build the USB desktop archive and preserve the bootstrap's fixed SquashFS offset."""
from pathlib import Path
import hashlib
import sys
import tarfile


def pack(root, kernel, initrd, output):
    with root.open('rb') as stream:
        if stream.read(4) != b'hsqs':
            raise ValueError('Expected a SquashFS root')
    with tarfile.open(output, 'w', format=tarfile.USTAR_FORMAT) as archive:
        for path, name in [(root, 'root.squashfs'), (kernel, 'vmlinuz'), (initrd, 'initrd')]:
            info = tarfile.TarInfo(name)
            info.size = path.stat().st_size
            with path.open('rb') as stream:
                archive.addfile(info, stream)
    with tarfile.open(output) as archive:
        if archive.getmember('root.squashfs').offset_data != 512:
            raise ValueError('Expected the root at byte 512')
    digest = hashlib.sha256()
    with output.open('rb') as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b''):
            digest.update(chunk)
    print(f'{output.stat().st_size} bytes, SHA-256 {digest.hexdigest()}')


if __name__ == '__main__':
    pack(*map(Path, sys.argv[1:]))
