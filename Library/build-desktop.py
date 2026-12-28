"""Assemble the x64 desktop launcher with a private copy of aria2."""
import argparse
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

here = Path(__file__).resolve().parent
repo = here.parent
parser = argparse.ArgumentParser()
parser.add_argument('out', type=Path)
parser.add_argument('aria', type=Path, help='Unpacked official Windows aria2 release or Linux portable aria directory')
parser.add_argument('--linux', action='store_true')
args = parser.parse_args()
out = args.out.resolve()
out.mkdir(parents=True, exist_ok=True)
shutil.copyfile(repo/'COPYING', out/'COPYING')
with tempfile.TemporaryDirectory() as tmp:
    stage = out if args.linux else Path(tmp)
    for name in ['library.py', 'transfer.py', 'live.py']:
        shutil.copyfile(here/name, stage/name)
    shutil.copyfile(repo/'INSTALL/fentoy-tools.py', stage/'fentoy-tools.py')
    (stage/'library').mkdir(exist_ok=True)
    shutil.copyfile(repo/'INSTALL/library/catalog.js', stage/'library/catalog.js')
    if args.linux:
        shutil.copytree(args.aria, out/'aria', dirs_exist_ok=True)
        for name in ['aria2c', 'FentoyLibrary']:
            shutil.copyfile(here/name, out/name)
            (out/name).chmod(0o755)
    else:
        for name in ['COPYING', 'LICENSE.OpenSSL', 'AUTHORS']:
            shutil.copyfile(args.aria/name, out/('aria2-'+name))
        shutil.copyfile(args.aria/'aria2c.exe', stage/'aria2c.exe')
        subprocess.run([sys.executable, '-m', 'PyInstaller', '--onefile', '--windowed', '--noupx',
                        '--distpath', str(out), '--name', 'FentoyLibrary',
                        '--icon', str(repo/'Fentoy2Disk/Fentoy2Disk/Res/fentoy.ico'),
                        '--add-data', 'fentoy-tools.py;.', '--add-data', 'library/catalog.js;library',
                        '--add-binary', 'aria2c.exe;.', 'library.py'], cwd=tmp, check=True)
