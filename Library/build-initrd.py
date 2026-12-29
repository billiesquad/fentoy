"""Merge the GUI into the Linux newc root before its terminal entry (Python 3.14)."""
from compression import zstd
from pathlib import Path
import io
import sys

repo = Path(__file__).resolve().parents[1]
src, dst, reader = map(Path, sys.argv[1:])
buf = io.BytesIO()


def add(name, data, mode):
    path = name.encode() + b'\0'
    fields = (buf.tell() + 1, mode, 0, 0, 1, 1, len(data), 0, 0, 0, 0, len(path), 0)
    buf.write(b'070701' + ''.join('%08x' % x for x in fields).encode() + path)
    buf.write(bytes(-buf.tell() % 4))
    buf.write(data)
    buf.write(bytes(-buf.tell() % 4))


add('opt/library/library', b'', 0o40755)
add('FENTOY', b'', 0o40755)
for name in ['init', 'FENTOY/init']:
    add(name, (repo / 'Library/init').read_bytes(), 0o100755)
add('opt/library/fentoy-reader', reader.read_bytes(), 0o100755)
add('opt/library/html5gum-LICENSE', (repo / 'Library/reader/html5gum-LICENSE').read_bytes(), 0o100644)
for name in ['library.py', 'live.py', 'transfer.py', 'links.py', 'panels.py', 'maintenance.py', 'recovery.py', 'doctor.py']:
    add('opt/library/' + name, (repo / 'Library' / name).read_bytes(), 0o100644)
for name in ['fentoy-tools.py', 'library/catalog.js']:
    add('opt/library/' + name, (repo / 'INSTALL' / name).read_bytes(), 0o100644)
add('TRAILER!!!', b'', 0)
with zstd.open(src, 'rb') as image:
    raw = image.read()
offset = raw.rfind(b'TRAILER!!!') - 110
if offset < 0 or offset % 4 or raw[offset:offset+6] != b'070701':
    raise ValueError('Expected an aligned newc archive')
with zstd.open(dst, 'wb', level=1) as image:
    image.write(raw[:offset])
    image.write(buf.getvalue())
