"""Fentoy Desktop launcher and first-class tools."""
import subprocess
import time
import tkinter as tk
from tkinter import messagebox

import desktop_apps
import library
import live

edition = live.edition()
RAYE = edition == 'raye'
BG, CARD, EDGE, ACCENT, MUTED = (
    ('#151322', '#231e34', '#403455', '#c4a9ff', '#c3b9d1') if RAYE else
    ('#12221e', '#1b3028', '#38564a', '#9de9ba', '#bfd1c8'))
INK = '#f6f7f6'
FONT = 'DejaVu Sans'


class Desktop:
    def __init__(self, app):
        self.app = app
        self.window = None
        app.title('Fentoy Desktop')
        app.configure(bg=BG)
        app.attributes('-type', 'desktop')
        app.geometry(f'{app.winfo_screenwidth()}x{app.winfo_screenheight()}+0+0')
        app.protocol('WM_DELETE_WINDOW', self.restart)
        top = tk.Frame(app, bg=CARD, height=60, padx=30)
        top.pack(fill='x')
        self.text(top, 'Fentoy', 17, ACCENT, bold=True).pack(side='left', pady=14)
        if RAYE:
            self.text(top, '  Raye Linux edition', 11, MUTED).pack(side='left')
        tk.Button(top, text='Restart', command=self.restart, bg=CARD, fg=INK,
                  activebackground=EDGE, activeforeground=INK, relief='flat', padx=15,
                  highlightthickness=0, font=(FONT, 10, 'bold')).pack(side='right', pady=11)

        width = min(960, app.winfo_screenwidth() - 48)
        hub = tk.Frame(app, bg=BG)
        hub.place(relx=.5, rely=.50, anchor='center', width=width)
        self.text(hub, 'Fentoy Desktop', 31, INK, bold=True).pack(anchor='w')
        self.text(hub, 'Download boot images, check your USB, and get back to boot.', 12, MUTED).pack(
            anchor='w', pady=(3, 21))
        actions = [
            ('Image Library', 'Browse the catalog or paste an ISO link.', lambda: self.tools('library')),
            ('Firefox', 'Browse the web and manage downloads.', lambda: desktop_apps.browser(self.app)),
            ('Recover downloads', 'Resume a paused Library transfer.', lambda: self.tools('recover')),
            ('USB Doctor', 'Check the drive, verify images and export a report.', lambda: self.tools('doctor')),
            ('Terminal', 'Open a shell in the live session.', desktop_apps.terminal),
            ('Wi-Fi', 'Join a wireless network.', lambda: self.tools('wifi')),
        ]
        rows = tk.Frame(hub, bg=BG)
        rows.pack(fill='x')
        rows.columnconfigure((0, 1), weight=1, uniform='column')
        for index, (title, subtitle, action) in enumerate(actions):
            card = tk.Frame(rows, bg=CARD, highlightbackground=EDGE, highlightthickness=1,
                            padx=16, pady=11, cursor='hand2')
            card.grid(row=index // 2, column=index % 2, sticky='nsew', padx=(0, 8), pady=(0, 8))
            items = [
                self.text(card, title, 13, ACCENT, bold=True),
                self.text(card, subtitle, 10, INK, wraplength=width // 2 - 45),
            ]
            for element in items:
                element.pack(anchor='w')
            for widget in [card, *items]:
                widget.bind('<Button-1>', lambda _, launch=action: launch())
            card.config(takefocus=True)
            card.bind('<Return>', lambda _, launch=action: launch())
            card.bind('<space>', lambda _, launch=action: launch())
            card.bind('<FocusIn>', lambda _, el=card: el.config(highlightbackground=ACCENT))
            card.bind('<FocusOut>', lambda _, el=card: el.config(highlightbackground=EDGE))
        self.text(hub, 'Changes to the desktop session are temporary. Files saved to the USB persist.',
                  10, MUTED).pack(anchor='w', pady=(8, 0))

        mode = live.boot_mode()
        if mode in ('library', 'doctor', 'recover'):
            app.after_idle(lambda: self.tools(mode))

    @staticmethod
    def text(parent, title, size, color, bold=False, **kwargs):
        return tk.Label(parent, text=title, bg=parent['bg'], fg=color, justify='left',
                        font=(FONT, size, 'bold' if bold else 'normal'), **kwargs)

    def tools(self, mode):
        if self.window and self.window.winfo_exists():
            self.window.lift()
            if self.library.transfer:
                return
            if mode == 'wifi':
                self.library.wifi()
            elif mode in ('recover', 'doctor'):
                action = {'recover': library.maintenance.show_recovery,
                          'doctor': library.maintenance.show_doctor}[mode]
                action(self.library)
            return
        self.window = tk.Toplevel(self.app)
        self.library = library.Library(self.window, desktop=True, mode=mode)

    def restart(self):
        if self.window and self.window.winfo_exists():
            messagebox.showinfo('Restart', 'Close the Image Library before restarting.', parent=self.app)
        elif messagebox.askokcancel('Restart', 'Return to the Fentoy boot menu?', parent=self.app):
            self.app.destroy()


if __name__ == '__main__':
    deadline = time.monotonic() + 85
    while True:
        try:
            root = tk.Tk()
            break
        except tk.TclError:
            if time.monotonic() >= deadline:
                raise
            time.sleep(.25)
    subprocess.Popen(['openbox', '--sm-disable', '--config-file', '/opt/library/openbox.xml'])
    print('Fentoy Desktop display ready.', flush=True)
    Desktop(root)
    root.mainloop()

