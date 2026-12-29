"""Build the platform-specific Side app after build-efi.sh, from a clean staging directory."""
import os
import shutil
import subprocess
import sys
import tempfile
import zipapp
from pathlib import Path

here = Path(__file__).resolve().parent
destination = Path(sys.argv[1]).resolve()
destination.mkdir(parents=True, exist_ok=True)
with tempfile.TemporaryDirectory() as tmp:
    staging = Path(tmp)
    for name in ['__main__.py', 'menu.cfg', 'storage.ps1']:
        shutil.copyfile(here / name, staging / name)
    shutil.copyfile(Path(sys.argv[2]) if len(sys.argv) > 2 else here / 'side.efi', staging / 'side.efi')
    shutil.copyfile(here.parent / 'fentoy-brand/assets/fern_logo_512.png', staging / 'fern.png')
    if sys.platform == 'win32' and '--linux' not in sys.argv:
        cmd = [sys.executable, '-m', 'PyInstaller', '--onefile', '--windowed', '--uac-admin', '--noupx',
               '--distpath', str(destination), '--name', 'FentoySide',
               '--icon', str(here.parent / 'Fentoy2Disk/Fentoy2Disk/Res/fentoy.ico')]
        for name in ['menu.cfg', 'side.efi', 'storage.ps1', 'fern.png']:
            cmd += ['--add-data', name + os.pathsep + '.']
        subprocess.run(cmd + ['__main__.py'], cwd=tmp, check=True)
    else:
        zipapp.create_archive(staging, destination / 'FentoySide', interpreter='/usr/bin/env python3')
