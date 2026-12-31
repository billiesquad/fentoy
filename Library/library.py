"""Fentoy's graphical catalog, shared by desktop and boot sessions."""
from pathlib import Path
import os
import queue
import sys
import threading
import tkinter as tk
from tkinter import filedialog, messagebox, ttk
import webbrowser

from transfer import ROOT, Transfer, aria_binary, tools

BOOT = sys.platform.startswith('linux') and Path('/run/fentoy-library').exists()
if BOOT:
    import live, links, maintenance, panels, recovery
    boot_mode = next((arg.split('=', 1)[1] for arg in Path('/proc/cmdline').read_text().split()
                      if arg.startswith('library.mode=')), '')

PAPER = '#f1f6f3'
INK = '#102f24'
GREEN = '#116743'
MUTED = '#486458'
DARK = '#073324'
WHITE = '#ffffff'
FONT = 'Segoe UI' if os.name == 'nt' else 'DejaVu Sans'


def label(parent, text, size=10, color=INK, bold=False, **kwargs):
    return tk.Label(parent, text=text, fg=color, bg=parent['bg'], anchor='w',
                    font=(FONT, size, 'bold' if bold else 'normal'), **kwargs)


def button(parent, text, action, primary=False):
    return tk.Button(parent, text=text, command=action, relief='flat', bd=0, cursor='hand2',
                     font=(FONT, 10, 'bold'), padx=13, pady=7, highlightthickness=0,
                     bg=GREEN if primary else '#def1e6', fg=WHITE if primary else GREEN,
                     activebackground='#a8e7c2', activeforeground=INK)


def background(events, task, done):
    def work():
        try:
            result = task()
        except Exception as exc:
            events.put((done, None, str(exc)))
        else:
            events.put((done, result, None))
    threading.Thread(target=work, daemon=True).start()


def poll_events(events):
    while True:
        try:
            callback, result, error = events.get_nowait()
        except queue.Empty:
            return
        callback(result, error)


def show_wifi(parent, connected=None):
    existing = getattr(parent, 'wifi_window', None)
    if existing is not None and existing.winfo_exists():
        existing.lift()
        return existing

    win = parent.wifi_window = tk.Toplevel(parent, bg=WHITE, padx=22, pady=20)
    win.title('Wi-Fi')
    win.transient(parent)
    win.bind('<Escape>', lambda _: win.destroy())
    label(win, 'Wi-Fi', 15, GREEN, True).pack(anchor='w')
    networks = ttk.Combobox(win, width=38, state='readonly')
    networks.pack(fill='x', pady=8)
    label(win, 'Password  ·  leave blank for open networks', 9, MUTED).pack(anchor='w')
    key = ttk.Entry(win, show='•')
    key.pack(fill='x', pady=6)
    note = label(win, '', 9, MUTED, wraplength=340, justify='left')
    note.pack(fill='x', pady=5)
    events = queue.Queue()

    def poll():
        poll_events(events)
        if win.winfo_exists():
            win.after(100, poll)

    def scanned(items, error):
        scan.config(state='normal')
        networks['values'] = items or ()
        if networks.get() not in (items or []):
            networks.set(items[0] if items else '')
        connect.config(state='normal' if items else 'disabled')
        note.config(text=error or ('Choose a network.' if items else 'No networks found. Check your adapter.'))

    def refresh():
        scan.config(state='disabled')
        connect.config(state='disabled')
        note.config(text='Scanning…')
        background(events, live.wireless, scanned)

    def joined(ssid, error):
        if error is None:
            if connected is not None:
                connected()
            win.destroy()
        else:
            scan.config(state='normal')
            connect.config(state='normal')
            note.config(text='Connection failed. Check the network and password.')

    def join():
        ssid, password = networks.get(), key.get()
        key.delete(0, 'end')
        note.config(text='Connecting…')
        scan.config(state='disabled')
        connect.config(state='disabled')
        background(events, lambda: live.join(ssid, password), joined)

    scan = button(win, 'Rescan', refresh)
    scan.pack(side='left')
    connect = button(win, 'Connect', join, True)
    connect.pack(side='right')
    refresh()
    win.after(100, poll)
    return win


class Library:
    def __init__(self, app, desktop=False, mode=''):
        self.app = app
        self.desktop = desktop
        app.title('Fentoy Library')
        app.configure(bg=PAPER)
        app.protocol('WM_DELETE_WINDOW', self.close)
        if BOOT and not desktop:
            app.attributes('-fullscreen', True)
        elif desktop:
            width = min(1060, app.winfo_screenwidth() - 34)
            height = min(640, app.winfo_screenheight() - 44)
            app.geometry(f'{width}x{height}')
        else:
            app.geometry('840x590')
            app.minsize(720, 535)
        self.events = queue.Queue()
        self.transfer = None
        self.active_download = None
        self.paused_download = None
        self.devices = {}
        self.actions = []
        top = tk.Frame(app, bg=DARK, padx=24, pady=12)
        top.pack(fill='x')
        label(top, 'Fentoy', 18, WHITE, True).pack(side='left')
        label(top, '  /  Image library', 14, '#afe5c5').pack(side='left')
        if BOOT:
            button(top, 'Close' if desktop else 'Restart', self.close).pack(side='right')
            button(top, 'Wi-Fi', self.wifi).pack(side='right', padx=8)
            for title, action in (('USB Doctor', maintenance.show_doctor),
                                  ('Recover downloads', maintenance.show_recovery)):
                shortcut = button(top, title, lambda fn=action: fn(self))
                shortcut.pack(side='right', padx=(4, 0))
                self.actions.append(shortcut)
            self.pending_tool = {'recover': maintenance.show_recovery,
                                 'doctor': maintenance.show_doctor}.get(mode if desktop else boot_mode)
        else:
            button(top, 'Check local ISO', self.check).pack(side='right')
        main = tk.Frame(app, bg=PAPER, padx=22, pady=10)
        if BOOT and not desktop:
            main.place(relx=.5, rely=.54, anchor='center', width=min(950, app.winfo_screenwidth()-10))
        else:
            main.pack(fill='both', expand=True)
        label(main, 'USB destination   /   ISO folder' if BOOT else 'Save to', bold=True).pack(anchor='w')
        bar = tk.Frame(main, bg=PAPER)
        bar.pack(fill='x', pady=(3, 10))
        self.folder = tk.StringVar()
        if BOOT:
            self.place = ttk.Combobox(bar, textvariable=self.folder, state='readonly')
        else:
            downloads = Path.home() / 'Downloads'
            self.folder.set(str(downloads if downloads.is_dir() else Path.home()))
            self.place = ttk.Entry(bar, textvariable=self.folder, state='readonly')
        self.place.pack(side='left', fill='x', expand=True, ipady=4)
        self.browse = button(bar, 'Refresh' if BOOT else 'Change folder', self.choose)
        self.browse.pack(side='right', padx=(10, 0))
        self.agree = tk.BooleanVar()
        self.entries = tools.catalog()
        toolbar = tk.Frame(main, bg=PAPER)
        toolbar.pack(fill='x', pady=(0, 7))
        deck = tk.Frame(main, bg=PAPER)
        deck.pack(fill='x')
        popular = tk.Frame(deck, bg=PAPER)
        editions = tk.Frame(deck, bg=PAPER)
        def select(frame):
            for page, tab in ((popular, featured), (editions, ultra)):
                page.pack_forget()
                tab.config(bg=GREEN if page is frame else '#def1e6',
                           fg=WHITE if page is frame else GREEN)
            frame.pack(fill='x')
        featured = button(toolbar, 'Featured', lambda: select(popular))
        ultra = button(toolbar, 'Ultramarine 45', lambda: select(editions))
        featured.pack(side='left')
        ultra.pack(side='left', padx=6)
        select(popular)
        if BOOT:
            direct = button(toolbar, 'Download by link', lambda: panels.by_link(self), True)
            import desktop_apps
            browser = button(toolbar, 'Firefox', lambda: desktop_apps.browser(self.app))
            direct.pack(side='right')
            browser.pack(side='right', padx=6)
            self.actions.extend([browser, direct])
        for item in self.entries:
            parent = editions if item['id'].startswith('ultramarine-') else popular
            card = tk.Frame(parent, bg=WHITE, padx=14, pady=3)
            card.pack(fill='x', pady=(0, 4))
            action = button(card, 'Download', lambda x=item: self.start(x), True)
            action.pack(side='right', padx=(8, 0))
            self.actions.append(action)
            title = item['name'] + '  ' + item['version']
            label(card, title, 12, INK, True).pack(anchor='w')
            details = '{:,.0f} MiB   ·   {}'.format(item['bytes']/1048576, item['description'])
            label(card, details, 9, MUTED, wraplength=505, justify='left').pack(anchor='w')
            if item['id'] == 'raye':
                accept = tk.Checkbutton(card, variable=self.agree, text='I agree to the Raye download terms',
                                        bg=WHITE, activebackground=WHITE, fg=INK, font=(FONT, 9))
                accept.pack(side='left')
                link = label(card, 'rayelinux.com/en/download/', 9, GREEN, cursor='hand2')
                link.pack(side='left', padx=4)
                link.bind('<Button-1>', lambda event, url=item['page']: self.terms(url))
        engine = tk.Frame(main, bg=PAPER)
        engine.pack(fill='x', pady=(3, 0))
        label(engine, 'Downloader', 9, MUTED).pack(side='left', padx=(0, 7))
        self.engine = ttk.Combobox(engine, values=('HTTP', 'aria2c') if aria_binary() else ('HTTP',),
                                   width=10, state='readonly')
        self.engine.set('HTTP')
        self.engine.pack(side='left')
        self.status = label(main, 'Ready  ·  SHA-256 verification', 10, GREEN, True,
                            wraplength=630, justify='left')
        self.status.pack(anchor='w', pady=(3, 5))
        bottom = tk.Frame(main, bg=PAPER)
        bottom.pack(fill='x')
        self.meter = ttk.Progressbar(bottom, maximum=100)
        self.meter.pack(side='left', fill='x', expand=True)
        self.cancel_button = button(bottom, 'Cancel download', self.cancel)
        self.cancel_button.config(state='disabled')
        self.cancel_button.pack(side='right', padx=(8, 0))
        self.pause = button(bottom, 'Pause', self.pause_download)
        self.pause.config(state='disabled')
        self.pause.pack(side='right', padx=(12, 0))
        if BOOT:
            self.link_state = label(top, 'Checking connection…', 10, '#afe5c5')
            self.link_state.pack(side='right', padx=8)
            self.background(live.connection, self.update_connection)
            self.place.bind('<<ComboboxSelected>>', self.open_pending_tool)
            self.choose()
        app.after(100, self.poll)

    def update_connection(self, state, error):
        self.link_state.config(text=state or 'Network unavailable')
        self.app.after(10000, lambda: self.background(live.connection, self.update_connection))

    def terms(self, url):
        if BOOT:
            if self.desktop:
                import desktop_apps
                desktop_apps.browser(self.app, url)
            else:
                messagebox.showinfo('Raye Linux', 'Review the publisher’s terms before accepting.\n\n' + url)
        else:
            webbrowser.open(url)

    def background(self, task, done):
        background(self.events, task, done)

    def poll(self):
        poll_events(self.events)
        if self.app.winfo_exists():
            self.app.after(100, self.poll)

    def choose(self):
        if BOOT:
            self.browse.config(state='disabled')
            self.status.config(text='Looking for a Fentoy USB…')
            self.background(live.media, self.found)
        else:
            path = filedialog.askdirectory(initialdir=self.folder.get(), mustexist=True)
            if path:
                self.folder.set(path)

    def found(self, devices, error):
        self.browse.config(state='normal')
        self.devices = devices or {}
        self.place['values'] = tuple(self.devices)
        self.folder.set(next(iter(self.devices)) if len(self.devices) == 1 else '')
        self.status.config(text=error or ('Choose an image. Downloads resume automatically and are verified before use.' if devices else
                                'Connect your Fentoy USB and click Refresh.'))

        if self.pending_tool:
            self.open_pending_tool()
            if self.pending_tool and self.devices:
                self.status.config(text='Select your Fentoy USB to open the tool.')

    def open_pending_tool(self, event=None):
        if self.pending_tool and self.folder.get() in self.devices:
            action, self.pending_tool = self.pending_tool, None
            action(self)

    def progress(self, text, value):
        self.events.put((self.transfer_progress, text, value))

    def transfer_progress(self, text, value):
        if self.transfer and not self.transfer.stop.is_set():
            self.display(text, value)

    def display(self, text, value):
        self.status.config(text=text, fg=GREEN)
        if text.startswith(('Checking SHA-256', 'Pausing', 'Canceling')):
            self.pause.config(state='disabled')
            self.cancel_button.config(state='disabled')
        self.meter.stop()
        if value is None:
            self.meter.config(mode='indeterminate')
            self.meter.start(20)
        else:
            self.meter.config(mode='determinate', value=value)

    def busy(self, active):
        for action in self.actions + [self.browse]:
            action.config(state='disabled' if active else 'normal')
        self.place.config(state='disabled' if active else 'readonly')
        self.engine.config(state='disabled' if active else 'readonly')

    def check(self):
        if self.transfer:
            return
        path = filedialog.askopenfilename(filetypes=[('Disk image', '*.iso *.ISO')])
        if path:
            def check_file():
                sha = tools.digest(Path(path))
                match = next((x['name'] for x in tools.catalog() if x['sha256'] == sha), None)
                return 'Verified  ·  ' + match if match else 'No catalog match. SHA-256  ' + sha
            self.transfer = Transfer(self.progress)
            self.busy(True)
            self.display('Checking SHA-256…', None)
            self.background(check_file, self.finish)

    def start(self, item, *, resuming=False):
        if self.transfer:
            return
        agreed = self.agree.get()
        if item['id'] == 'raye' and not agreed:
            messagebox.showinfo('Raye Linux', 'Review and accept the Raye download terms first.')
            return
        selected = self.folder.get()
        if not selected:
            messagebox.showinfo('Save to', 'Choose your Fentoy USB first.')
            return
        engine = self.engine.get()
        transfer = self.transfer = Transfer(self.progress, engine)
        self.active_download = (item, selected, engine)
        self.paused_download = None
        self.busy(True)
        self.pause.config(text='Pause', state='normal')
        self.cancel_button.config(state='normal')
        self.display(('Resuming ' if resuming else 'Preparing ') + item['name'] + '…', None)

        def fetch():
            folder = live.destination(selected, self.devices.get(selected)) if BOOT else Path(selected)
            if item['id'] == 'link' and (not resuming or 'bytes' not in item):
                previous_size = item.get('bytes')
                links.measure(item, opener=transfer.open)
                if previous_size is not None and previous_size != item['bytes']:
                    raise ValueError('The publisher changed this file. Review the current link before starting again.')
            if BOOT and item['bytes'] >= 2**32 and live.call(
                    'findmnt', '-n', '-o', 'FSTYPE', '--target', str(folder)) == 'vfat':
                raise ValueError('This image exceeds the FAT32 file limit. Choose an exFAT, ext4 or NTFS USB.')
            transfer.check_stop()
            if BOOT and item['id'] == 'link':
                recovery.remember(folder, item)
            path = transfer.download(item, folder, agreed)
            if not item['sha256']:
                return 'Downloaded without a trusted checksum  ·  ' + Path(path).name
            if BOOT:
                return 'Verified  ·  ' + Path(path).name + '  ·  Restart to boot it.'
            return 'Verified  ·  ' + path
        self.background(fetch, self.finish)

    def finish(self, result, error):
        transfer = self.transfer
        if error and self.active_download and transfer.stop.is_set() and not transfer.discard:
            item, folder, _ = self.active_download
            self.paused_download = (item, folder, transfer.engine)
            error = 'Paused. Select Resume to continue.'
        self.transfer = None
        self.active_download = None
        if self.paused_download:
            self.pause.config(text='Resume', state='normal')
        else:
            self.pause.config(text='Pause', state='disabled')
        self.cancel_button.config(state='disabled')
        self.busy(False)
        self.display(error or result, 0 if error else 100)
        if result and 'without a trusted checksum' in result:
            self.status.config(fg='#923a1e')

    def pause_download(self):
        if self.transfer:
            self.transfer.interrupt()
            self.display('Pausing…', None)
        elif self.paused_download:
            item, folder, engine = self.paused_download
            self.folder.set(folder)
            self.engine.set(engine)
            self.start(item, resuming=True)

    def cancel(self):
        transfer = self.transfer
        if transfer and messagebox.askyesno(
                'Cancel download', 'Stop this download and discard its partial files?',
                parent=self.app, default='no'):
            if transfer is self.transfer and self.cancel_button['state'] == 'normal':
                transfer.interrupt(discard=True)
                self.display('Canceling…', None)

    def close(self):
        if self.transfer:
            messagebox.showinfo('Transfer active', 'Pause the download or wait for verification to finish.')
        elif BOOT and not self.desktop:
            if messagebox.askokcancel('Restart', 'Restart and return to the boot menu?'):
                os.sync()
                self.app.destroy()
        else:
            self.app.destroy()

    def wifi(self):
        show_wifi(self.app, lambda: self.link_state.config(text='Wi-Fi connected'))


if __name__ == '__main__':
    window = tk.Tk()
    Library(window)
    window.mainloop()
