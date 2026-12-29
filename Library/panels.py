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


def browser(app):
    win = panel(app.app, 'Browse download pages')
    win.geometry('{}x{}'.format(min(850, win.winfo_screenwidth()-40),
                                min(600, win.winfo_screenheight()-70)))
    top = tk.Frame(win, bg=WHITE)
    top.pack(fill='x')
    address = tk.StringVar(value='https://ultramarine-linux.org/download/')
    history = []
    controls = []
    footer = tk.Frame(win, bg=WHITE)
    footer.pack(side='bottom', fill='x', pady=(6, 0))
    area = tk.Frame(win, bg=WHITE)
    status = note(win, 'Text and links only. Scripts, sign-ins and forms are unavailable.')
    area.pack(fill='both', expand=True)
    view = tk.Text(area, wrap='word', bg='#f4faf6', fg=DARK, font=(FONT, 10),
                   relief='flat', padx=9, pady=6, cursor='arrow', state='disabled')
    bar = ttk.Scrollbar(area, command=view.yview)
    view.config(yscrollcommand=bar.set)
    bar.pack(side='right', fill='y')
    view.pack(fill='both', expand=True)

    def visit(url, previous=False):
        if urlsplit(url).path.lower().endswith('.iso'):
            win.destroy()
            by_link(app, url)
            return
        try:
            url = links.https(url.strip())
        except ValueError as exc:
            status.config(text=str(exc))
            return
        for control in controls:
            control.config(state='disabled')
        status.config(text='Loading…')
        def loaded(page, error):
            if not win.winfo_exists():
                return
            for control in controls:
                control.config(state='normal')
            if error:
                status.config(text=error)
                return
            base, rows = page
            if previous:
                history.pop()
            elif not history or base != history[-1]:
                history.append(base)
            back.config(state='normal' if len(history)>1 else 'disabled')
            address.set(base)
            status.config(text='Select an ISO link to review its address and download.')
            view.config(state='normal')
            view.delete('1.0', 'end')
            for n, (text, href) in enumerate(rows):
                tag = 'link' + str(n)
                if href:
                    view.tag_configure(tag, foreground=GREEN, underline=True)
                    view.tag_bind(tag, '<Button-1>', lambda e, u=href: visit(u))
                    view.tag_bind(tag, '<Enter>', lambda e, u=href: status.config(text=u[:110]))
                    view.insert('end', text + '  ·  ' + urlsplit(href).netloc + '\n', tag)
                else:
                    view.insert('end', text + '\n')
            view.config(state='disabled')
        app.background(lambda: links.browse(url), loaded)

    back = button(top, 'Back', lambda: visit(history[-2], True) if len(history)>1 else None)
    back.pack(side='left')
    go = button(top, 'Open', lambda: visit(address.get()), True)
    go.pack(side='right')
    entry = ttk.Entry(top, textvariable=address)
    entry.pack(fill='x', expand=True, ipady=5, padx=6)
    controls.extend([back, go, entry])
    entry.bind('<Return>', lambda e: go.invoke())
    button(footer, 'Close', win.destroy).pack(side='right')
    win.bind('<Escape>', lambda e: win.destroy())
    entry.focus_set()
    entry.selection_range(0, 'end')
    visit(address.get())
