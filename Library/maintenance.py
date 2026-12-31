"""Boot Library dialogs for recovery and USB Doctor."""
from datetime import datetime
import json
import tkinter as tk
from urllib.parse import urlsplit
from tkinter import messagebox, ttk

import doctor
import live
from panels import button, note, panel
import recovery


def scope(app):
    selected = app.folder.get()
    device = app.devices.get(selected)
    if not device:
        messagebox.showinfo('Select a USB', 'Select your Fentoy USB, then open the tool again.')
        return None
    return selected, device


def show_recovery(app):
    target = scope(app)
    if target is None:
        return
    win = panel(app.app, 'Recover downloads')
    win.bind('<Escape>', lambda _: win.destroy())
    status = note(win, 'Looking for incomplete downloads…')
    container = tk.Frame(win, bg='white')
    container.pack(fill='both', expand=True)
    names = tk.Listbox(container, width=65, height=8, exportselection=False)
    names.pack(side='left', fill='both', expand=True)
    scroll = ttk.Scrollbar(container, command=names.yview)
    scroll.pack(side='right', fill='y')
    names.config(yscrollcommand=scroll.set)
    items = []

    def scan():
        with live.data_root(*target) as root:
            return recovery.find(root / 'ISO', app.entries)

    def resume():
        if not names.curselection():
            return
        item = items[names.curselection()[0]]
        if item['id'] == 'raye' and not app.agree.get():
            accepted = messagebox.askyesno(
                'Raye download terms',
                'Have you reviewed and accepted the publisher’s terms?\n\n' + item['page'],
                default='no', parent=win)
            if not accepted:
                return
            app.agree.set(True)
        if not item['sha256'] and not messagebox.askokcancel(
                'Unverified image', 'Resume this ISO without a trusted checksum?',
                icon='warning', default='cancel', parent=win):
            return
        win.destroy()
        if item.get('resume_engine'):
            app.engine.set(item['resume_engine'])
        app.start(item, resuming=True)

    def discard():
        selected = names.curselection()
        if not selected:
            return
        item = items[selected[0]]
        if not messagebox.askyesno('Discard partial download', f'Discard {item["name"]} and its resume information?',
                                   default='no', parent=win):
            return
        go.config(state='disabled')
        remove.config(state='disabled')
        status.config(text='Removing partial files…')

        def work():
            recovery.discard(live.destination(*target), item)
            return scan()

        app.background(work, scanned)

    def scanned(result, error):
        if not win.winfo_exists():
            return
        names.delete(0, 'end')
        items[:] = result or ()
        for item in items:
            names.insert('end', '{}   ·   {:.0f} MiB   ·   {}'.format(
                item['name'], item['bytes'] / 1048576, urlsplit(item['url']).hostname))
        if items:
            names.selection_set(0)
            names.focus_set()
            go.config(state='normal')
            remove.config(state='normal')
        status.config(text=error or ('Select a transfer to resume.' if items else
                                     'No resumable downloads were found on this USB.'))
    note(win, 'For older custom links or links with query strings, enter the original URL and checksum again.')
    button(win, 'Close', win.destroy).pack(side='left', pady=(8, 0))
    go = button(win, 'Resume', resume, True)
    go.config(state='disabled')
    go.pack(side='right', pady=(8, 0))
    remove = button(win, 'Discard partial', discard)
    remove.config(state='disabled')
    remove.pack(side='right', padx=8, pady=(8, 0))
    win.bind('<Return>', lambda _: resume())
    app.background(scan, scanned)


def show_doctor(app):
    target = scope(app)
    if target is None:
        return
    win = panel(app.app, 'USB Doctor')
    win.geometry('735x460')
    win.bind('<Escape>', lambda _: win.destroy())
    status = note(win, 'Checking the USB layout, free space and boot files…')
    footer = tk.Frame(win, bg='white')
    footer.pack(side='bottom', fill='x', pady=(8, 0))
    content = tk.Frame(win, bg='white')
    content.pack(fill='both', expand=True)
    output = tk.Text(content, state='disabled', wrap='word', padx=8, pady=8,
                     relief='flat', background='#eef5f1')
    output.pack(side='left', fill='both', expand=True)
    scroll = ttk.Scrollbar(content, command=output.yview)
    scroll.pack(side='right', fill='y')
    output.config(yscrollcommand=scroll.set)
    result = None

    def begin(full=False):
        status.config(text='Checking image SHA-256 values. Large images may take several minutes…'
                      if full else 'Checking the USB layout, free space and boot files…')
        hashes.config(state='disabled')
        export.config(state='disabled')
        app.background(lambda: doctor.inspect(*target, check_images=full), done)

    def done(report, error):
        nonlocal result
        if not win.winfo_exists():
            return
        result = report
        hashes.config(state='normal')
        if error:
            status.config(text=error)
            return
        counts = result['counts']
        status.config(text='{} passed   ·   {} warnings   ·   {} errors'.format(
            counts['ok'], counts['warning'], counts['error']))
        output.config(state='normal')
        output.delete('1.0', 'end')
        for check in result['checks']:
            output.insert('end', '{status}   {name}\n{message}\n\n'.format(**check))
        output.config(state='disabled')
        export.config(state='normal')

    def save():
        export.config(state='disabled')
        report = result

        def write():
            folder = live.destination(*target)
            name = 'fentoy-usb-report-' + datetime.now().strftime('%Y%m%d-%H%M%S-%f') + '.json'
            with (folder / name).open('x', encoding='utf-8') as stream:
                json.dump(report, stream, indent=2, ensure_ascii=True)
                stream.write('\n')
            return 'Report saved to ISO/' + name

        def saved(path, error):
            if win.winfo_exists():
                status.config(text=error or path)
                export.config(state='normal')

        app.background(write, saved)

    button(footer, 'Close', win.destroy).pack(side='left')
    hashes = button(footer, 'Verify ISO checksums', lambda: begin(True), True)
    hashes.pack(side='right')
    export = button(footer, 'Save report to USB', save)
    export.pack(side='right', padx=8)
    begin()
