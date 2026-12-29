"""Small modal dialogs for the Fentoy boot Library."""
import tkinter as tk
from tkinter import messagebox, ttk
from urllib.parse import urlsplit
import links

WHITE = '#ffffff'
GREEN = '#096342'
DARK = '#073324'
PALE = '#e1f4eb'
FONT = 'DejaVu Sans'


def panel(parent, title):
    win = tk.Toplevel(parent, bg=WHITE, padx=20, pady=16)
    win.title(title)
    win.transient(parent)
    win.grab_set()
    tk.Label(win, text=title, bg=WHITE, fg=DARK, font=(FONT, 15, 'bold')).pack(anchor='w', pady=(0, 10))
    return win


def button(parent, title, action, primary=False):
    return tk.Button(parent, text=title, command=action, relief='flat', bd=0, padx=12,
                     pady=7, cursor='hand2', font=(FONT, 10, 'bold'),
                     bg=GREEN if primary else PALE, fg=WHITE if primary else GREEN)


def note(parent, text):
    label = tk.Label(parent, text=text, wraplength=545, anchor='w', justify='left',
                     fg='#345746', bg=WHITE, font=(FONT, 10))
    label.pack(fill='x', pady=(4, 5))
    return label


def by_link(app, initial=''):
    win = panel(app.app, 'Download by link')
    note(win, 'Direct HTTPS link to an .iso file')
    url = ttk.Entry(win, width=62)
    url.pack(fill='x', ipady=5)
    url.insert(0, initial or getattr(app, 'last_link', ''))
    note(win, 'Publisher SHA-256 (optional)')
    sha = ttk.Entry(win, width=62)
    sha.pack(fill='x', ipady=5)
    warning = note(win, 'Only download from a trusted source. Without a publisher checksum, '
                        'a custom image cannot be marked verified.')
    def submit():
        try:
            item = links.direct(url.get(), sha.get(), app.entries)
        except ValueError as exc:
            warning.config(text=str(exc), fg='#98331c')
            return
        if not item['sha256'] and not messagebox.askokcancel(
                'Unverified image', 'Download ' + item['name'] + ' without a trusted checksum?',
                icon='warning', default='cancel', parent=win):
            return
        app.last_link = url.get()
        win.destroy()
        app.start(item)
    button(win, 'Download', submit, True).pack(side='right', pady=(8, 0))
    button(win, 'Cancel', win.destroy).pack(side='left', pady=(8, 0))
    win.bind('<Escape>', lambda _: win.destroy())
    win.bind('<Return>', lambda _: submit())
    url.focus_set()
