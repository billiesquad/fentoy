"""Run the bundled aria2c and deliver progress events to the UI."""
from pathlib import Path
import importlib.util
import os
import re
import subprocess
import threading

ROOT = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location('fentoy_tools', ROOT / 'fentoy-tools.py')
tools = importlib.util.module_from_spec(spec)
spec.loader.exec_module(tools)


class Transfer:
    def __init__(self, report):
        self.report = report
        self.stop = threading.Event()

    def verify(self):
        if self.stop.is_set():
            raise ValueError('Paused. Choose the same image or open Recover downloads in the boot Library.')
        self.report('Checking SHA-256…', None)

    def run(self, command, size):
        command[1:1] = ['--summary-interval=1', '--human-readable=false',
                        '--show-console-readout=true', '--truncate-console-readout=false',
                        '--auto-save-interval=1', '--enable-color=false', '--enable-rpc=false',
                        '--follow-torrent=false', '--follow-metalink=false']
        if os.name == 'nt':
            command.insert(1, '--disable-ipv6=true')
        flags = subprocess.CREATE_NO_WINDOW if os.name == 'nt' else 0
        with subprocess.Popen(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                              universal_newlines=True, encoding='utf8', errors='replace',
                              creationflags=flags) as proc:
            def cancel():
                while proc.poll() is None:
                    if self.stop.wait(.2):
                        if proc.poll() is None:
                            proc.terminate()
                        return
            watcher = threading.Thread(target=cancel, daemon=True)
            watcher.start()
            for line in proc.stdout:
                match = re.search(r'(\d+)B?/(\d+)B?\((\d+)%\).*?DL:(\d+)', line)
                if match:
                    done, total, _, rate = map(int, match.groups())
                    text = '{:.0%}    {:.1f} / {:.1f} MiB    {:.1f} MiB/s'.format(
                        done/size, done/1048576, size/1048576, rate/1048576)
                    self.report(text, min(100, 100*done/size))
                elif 'Checksum' in line or 'verify' in line.lower():
                    self.report('Checking download…', None)
            proc.wait()
            watcher.join()
        if self.stop.is_set():
            raise ValueError('Paused. Choose the same image or open Recover downloads in the boot Library.')
        if proc.returncode:
            reason = {3:'Image unavailable at the publisher.', 9:'Insufficient space on the drive.',
                      32:'Checksum failed. Discard the incomplete file and retry.'}
            raise ValueError(reason.get(proc.returncode, 'Download stopped. Check the connection and retry.') +
                             '  (aria2c {})'.format(proc.returncode))
        return proc

    def download(self, item, folder, agreed):
        binary = ROOT / ('aria2c.exe' if os.name == 'nt' else 'aria2c')
        if not binary.is_file():
            raise ValueError('Extract the complete Fentoy Library package.')
        if item['id'] == 'link':
            import links
            return links.download(item, folder, binary, self, tools)
        args = tools.argparse.Namespace(image=item['id'], directory=folder, accept_raye_terms=agreed)
        self.report('Connecting…', None)
        result = tools.fetch(args, transfer=self.run, binary=str(binary), verify=self.verify)
        if hasattr(os, 'sync'):
            os.sync()
        return result['path']
