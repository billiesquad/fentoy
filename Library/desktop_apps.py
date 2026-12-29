"""Launch browser and terminal as the live-session user."""
import os
from pathlib import Path
import subprocess
from tkinter import messagebox

import live

firefox = None


def run_user(*args):
    return subprocess.Popen(
        ['runuser', '-u', 'fentoy', '--', 'env',
         'HOME=/home/fentoy', 'XDG_RUNTIME_DIR=/run/user/1000',
         'DISPLAY=' + os.environ['DISPLAY'], 'XAUTHORITY=' + os.environ['XAUTHORITY'],
         *args], cwd='/home/fentoy', start_new_session=True)


def browser(parent, url=None):
    global firefox
    if firefox is not None and firefox.poll() is None:
        if url:
            parent.clipboard_clear()
            parent.clipboard_append(url)
            messagebox.showinfo('Firefox', 'The address is copied. Switch to Firefox and paste it into the address bar.',
                                parent=parent)
        else:
            messagebox.showinfo('Firefox', 'Firefox is open or starting. Use Alt+Tab to switch to it.',
                                parent=parent)
        return
    if not Path('/usr/bin/firefox-esr').is_file():
        messagebox.showerror('Firefox', 'Firefox ESR is missing from this desktop image.', parent=parent)
        return
    desktop = Path('/home/fentoy')
    download = desktop / 'Downloads'
    try:
        boot_device = Path('/run/fentoy-boot-device').read_text().strip()
        match = next((name for name, dev in live.media().items() if dev == boot_device), '')
        folder = live.destination(match, boot_device)
        writable = subprocess.run(['runuser', '-u', 'fentoy', '--', 'test', '-w', str(folder)])
        if writable.returncode == 0:
            download = folder
    except (OSError, ValueError):
        pass
    if download == desktop / 'Downloads':
        messagebox.showinfo('Firefox downloads',
                            'The USB folder is unavailable to Firefox. Temporary downloads are lost at restart. '
                            'Use the Image Library to save an ISO to the USB.', parent=parent)
    profile = desktop / '.mozilla/fentoy'
    # Keep settings outside the browser profile's writable directory until first launch.
    if not profile.exists():
        from json import dumps
        subprocess.run(['runuser', '-u', 'fentoy', '--', 'mkdir', '-p', str(profile)], check=True)
        settings = (
            'user_pref("browser.download.folderList", 2);\n'
            'user_pref("browser.download.dir", ' + dumps(str(download)) + ');\n'
            'user_pref("browser.download.manager.addToRecentDocs", false);\n'
            'user_pref("browser.shell.checkDefaultBrowser", false);\n'
            'user_pref("browser.aboutwelcome.enabled", false);\n'
            'user_pref("browser.startup.homepage_override.mstone", "ignore");\n'
        )
        subprocess.run(['runuser', '-u', 'fentoy', '--', 'tee', str(profile / 'user.js')],
                       input=settings.encode(), stdout=subprocess.DEVNULL, check=True)
    homepage = 'https://www.rayelinux.com/en/download/' if live.edition() == 'raye' else 'about:blank'
    firefox = run_user('/usr/bin/firefox-esr', '--profile', str(profile), url or homepage)


def terminal():
    run_user('/usr/bin/xterm', '-fa', 'DejaVu Sans Mono', '-fs', '12',
             '-bg', '#111c20', '-fg', '#e4f6ed', '-cr', '#7fe0a4', '-T', 'Fentoy Terminal')

