"""Build the uncompressed GRUB tarfs resource for F5 / F8."""
import hashlib
from pathlib import Path
import sys
import tarfile

kernel, initrd, output = map(Path, sys.argv[1:])
with tarfile.open(output, 'w', format=tarfile.USTAR_FORMAT) as archive:
    for source, name in [(kernel, 'vmlinuz'), (initrd, 'initrd')]:
        item = tarfile.TarInfo(name)
        item.size = source.stat().st_size
        with source.open('rb') as stream:
            archive.addfile(item, stream)
with output.open('rb') as stream:
    print(output.stat().st_size, hashlib.file_digest(stream, 'sha256').hexdigest())
