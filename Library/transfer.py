"""GUI download backends, cancellation, and transfer rate reporting."""
from collections import deque
from contextlib import contextmanager
from pathlib import Path
import importlib.util
import os
from queue import Empty, Queue, SimpleQueue
import re
import shutil
import ssl
import subprocess
import threading
import time
from types import SimpleNamespace
from urllib.error import HTTPError, URLError
from urllib.request import build_opener, Request

import links
import recovery

ARIA_IDLE_START = 7
RATE_WINDOW = 10
DATA_STALL = 3
ROOT = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location('fentoy_tools', ROOT / 'fentoy-tools.py')
tools = importlib.util.module_from_spec(spec)
spec.loader.exec_module(tools)


def aria_binary():
    bundled = ROOT / ('aria2c.exe' if os.name == 'nt' else 'aria2c')
    return str(bundled) if bundled.is_file() else shutil.which('aria2c')


def rate_label(rate):
    if rate >= 1024**2:
        return '{:.1f} MiB/s'.format(rate / 1024**2)
    if rate >= 1024:
        return '{:.1f} KiB/s'.format(rate / 1024)
    if rate > 0:
        return '{} B/s'.format(max(1, round(rate)))
    return 'Waiting for data'


def eta_label(remaining, rate):
    if not rate or remaining <= 0:
        return 'ETA —'
    seconds = max(1, round(remaining / rate))
    hours, seconds = divmod(seconds, 3600)
    minutes, seconds = divmod(seconds, 60)
    if hours:
        return f'~{hours}h {minutes:02}m left'
    if minutes:
        return f'~{minutes}m {seconds:02}s left'
    return f'~{seconds}s left'


class Interrupted(Exception):
    pass


class AriaUnavailable(ValueError):
    pass


class Transfer:
    def __init__(self, report, engine='HTTP'):
        self.report = report
        self.engine = engine
        self.stop = threading.Event()
        self.discard = False
        self.samples = deque()
        self.last_report = 0

    def interrupt(self, discard=False):
        self.discard = discard
        self.stop.set()

    @contextmanager
    def open(self, request, timeout=8):
        reads = SimpleQueue()
        results = SimpleQueue()

        def fetch():
            # Only the download thread writes the partial file. It can stop
            # while this worker waits for the server or its socket timeout.
            try:
                with build_opener(links.SecureRedirect).open(request, timeout=timeout) as response:
                    results.put(((response.status, response.headers), None))
                    while (length := reads.get()) is not None:
                        results.put((response.read1(length), None))
            except Exception as error:
                results.put((None, error))

        def receive(idle=None):
            while True:
                self.check_stop()
                try:
                    value, error = results.get(timeout=.1)
                except Empty:
                    if idle is not None:
                        idle()
                    continue
                self.check_stop()
                if error is not None:
                    raise error
                return value

        def read1(length, idle=None):
            self.check_stop()
            reads.put(length)
            return receive(idle)

        self.check_stop()
        threading.Thread(target=fetch, daemon=True).start()
        try:
            status, headers = receive()
            yield SimpleNamespace(status=status, headers=headers, read1=read1)
        finally:
            reads.put(None)

    def check_stop(self):
        if self.stop.is_set():
            raise Interrupted('Download canceled.' if self.discard else
                              'Paused. Open Recover downloads to continue.')

    def verify(self):
        self.check_stop()
        self.report('Checking SHA-256…', None)

    def progress(self, done, size, rate=None):
        now = time.monotonic()
        if rate is None:
            if not self.samples or now - self.samples[-1][0] >= .2:
                self.samples.append((now, done))
            while len(self.samples) > 1 and now - self.samples[1][0] > RATE_WINDOW:
                self.samples.popleft()
            start, first = self.samples[0]
            rate = max(0, done - first) / (now - start) if now - start >= .6 else 0
        if now - self.last_report < .5 and done < size:
            return
        self.last_report = now
        pct = min(100, 100 * done / size)
        text = f'{pct:.0f}%   ·   {done/1024**2:,.1f} / {size/1024**2:,.1f} MiB'
        self.report(f'{text}   ·   {rate_label(rate)}   ·   {eta_label(size-done, rate)}', pct)

    def http(self, url, partial, size, expected):
        for attempt in range(3):
            self.check_stop()
            offset = partial.stat().st_size if partial.exists() else 0
            if offset == size:
                return
            validator_file = partial.with_suffix('.http-etag')
            tag = None
            if not expected and offset:
                if (validator_file.is_symlink() or not validator_file.is_file()
                        or validator_file.stat().st_size > 512):
                    raise ValueError('This partial has no verified resume information. Cancel the transfer to discard it.')
                tag = validator_file.read_text(encoding='ascii')
                if not re.fullmatch(r'"[\x21\x23-\x7e]*"', tag):
                    raise ValueError('Invalid download resume information. Cancel to discard the partial.')
            headers = {'User-Agent': 'Fentoy/1.1.28', 'Accept-Encoding': 'identity'}
            if offset:
                headers['Range'] = f'bytes={offset}-'
                if tag:
                    headers['If-Range'] = tag
            self.samples.clear()
            self.progress(offset, size)
            try:
                request = Request(links.https(url), headers=headers)
                with self.open(request) as response:
                    end = size - 1
                    if response.status == 206:
                        match = re.fullmatch(r'bytes (\d+)-(\d+)/(\d+)',
                                             response.headers.get('Content-Range', ''))
                        if not match or tuple(map(int, match.groups())) != (offset, end, size):
                            raise ValueError('Unexpected byte range from the server. Check the link or choose aria2c.')
                    elif response.status != 200 or offset:
                        raise ValueError('The server refused to resume this file. Cancel to discard the partial and start over.')
                    if response.headers.get('Content-Encoding', 'identity').lower() != 'identity':
                        raise ValueError('The server sent a compressed response. Choose a direct ISO link.')
                    length = response.headers.get('Content-Length')
                    if length is not None and (not length.isdecimal() or int(length) != size-offset):
                        raise ValueError('The file size changed on the server. Check the download source.')
                    if response.headers.get_content_type().startswith('text/'):
                        raise ValueError('The server returned a web page. Use a direct ISO link.')
                    etag = response.headers.get('ETag', '')
                    if tag and etag != tag:
                        raise ValueError('The source file changed. Cancel to discard the partial and start over.')
                    if not expected and not offset and re.fullmatch(r'"[\x21\x23-\x7e]*"', etag) and len(etag) <= 512:
                        if validator_file.exists() or validator_file.is_symlink():
                            validator_file.unlink()
                        with validator_file.open('x', encoding='ascii') as marker:
                            marker.write(etag)
                    with partial.open('ab' if offset else 'wb', buffering=512*1024) as output:
                        done = offset
                        last_data = time.monotonic()

                        def waiting():
                            if time.monotonic() - last_data >= DATA_STALL:
                                self.progress(done, size, 0)

                        while done < size:
                            self.check_stop()
                            block = response.read1(min(256*1024, size-done), waiting)
                            if not block:
                                raise ConnectionError('The server closed the connection early.')
                            output.write(block)
                            done += len(block)
                            last_data = time.monotonic()
                            self.progress(done, size)
                        self.check_stop()
                        output.flush()
                        os.fsync(output.fileno())
                return
            except HTTPError as exc:
                if exc.code not in (408, 429, 500, 502, 503, 504):
                    raise ValueError(f'The download server returned HTTP {exc.code}.') from exc
            except (TimeoutError, URLError, ConnectionError):
                pass
            self.check_stop()
            if attempt < 2:
                self.report('Connection interrupted. Retrying…', None)
                if self.stop.wait(2**attempt):
                    self.check_stop()
        raise ValueError('The connection stalled. The partial file was kept for recovery.')

    def aria(self, url, partial, size):
        binary = aria_binary()
        if not binary:
            raise AriaUnavailable('aria2c is unavailable.')
        command = [binary, '--no-conf=true', '--continue=true', '--file-allocation=none',
                   '--allow-overwrite=false', '--auto-file-renaming=false',
                   '--check-certificate=true', '--max-tries=3', '--retry-wait=2',
                   '--connect-timeout=8', '--timeout=8',
                   '--max-connection-per-server=4', '--split=4', '--min-split-size=8M',
                   '--summary-interval=1', '--human-readable=false',
                   '--show-console-readout=true', '--truncate-console-readout=false',
                   '--auto-save-interval=1', '--enable-color=false', '--enable-rpc=false',
                   '--follow-torrent=false', '--follow-metalink=false',
                   '--user-agent=Fentoy/1.1.28', '--dir=' + str(partial.parent),
                   '--out=' + partial.name]
        ca_bundle = ssl.get_default_verify_paths().cafile
        if ca_bundle:
            command.append('--ca-certificate=' + ca_bundle)
        command.append(links.https(url))
        flags = subprocess.CREATE_NO_WINDOW if os.name == 'nt' else 0
        samples = Queue()
        with subprocess.Popen(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                              text=True, encoding='utf8', errors='replace', creationflags=flags) as proc:
            def read_stats():
                for line in proc.stdout:
                    samples.put(line)
                samples.put(None)
            reader = threading.Thread(target=read_stats, daemon=True)
            reader.start()
            last = 0
            last_update = started = time.monotonic()
            while True:
                if self.stop.is_set():
                    if proc.poll() is None:
                        if self.discard:
                            proc.kill()
                        else:
                            proc.terminate()
                            try:
                                proc.wait(timeout=4)
                            except subprocess.TimeoutExpired:
                                proc.kill()
                    self.check_stop()
                if last == 0 and time.monotonic() - started >= ARIA_IDLE_START:
                    if not partial.exists() or partial.stat().st_size == 0:
                        if proc.poll() is None:
                            proc.kill()
                        raise AriaUnavailable('aria2c did not receive any data.')
                try:
                    line = samples.get(timeout=.25)
                except Empty:
                    if time.monotonic() - last_update > 4:
                        self.progress(min(last,size), size, 0)
                    continue
                if line is None:
                    break
                match = re.search(r'(\d+)B?/(\d+)B?\(\d+%\).*?DL:(\d+)', line)
                if match:
                    last, _, speed = map(int, match.groups())
                    self.progress(min(last,size), size, speed)
                    last_update = time.monotonic()
            proc.wait()
        self.check_stop()
        if proc.returncode:
            reason = {3:'Image unavailable at the publisher.',9:'Insufficient space on the drive.',
                      32:'Checksum failed. Discard the incomplete file and retry.'}
            raise AriaUnavailable(reason.get(proc.returncode,
                                  'Download stopped. Check the connection and retry.')
                                  + f' (aria2c {proc.returncode})')

    def acquire(self, url, partial, size, expected):
        self.check_stop()
        control = Path(str(partial) + '.aria2')
        use_aria = self.engine == 'aria2c'
        if use_aria and not expected and not control.exists():
            self.report('Using HTTP for an image without a publisher checksum…', None)
            use_aria = False
        if use_aria:
            try:
                self.aria(url, partial, size)
            except (AriaUnavailable, OSError):
                self.check_stop()
                # aria2 can write segments out of order. An HTTP resume may
                # only take over if there are no aria2 bytes to preserve.
                if partial.exists() and partial.stat().st_size:
                    raise
                self.report('aria2c could not start. Switching to HTTPS…', None)
            else:
                with partial.open('r+b') as handle:
                    os.fsync(handle.fileno())
                return
        if control.exists():
            if partial.exists() and partial.stat().st_size:
                raise ValueError('Select aria2c to resume this partial, or discard it in Recover downloads to start over with HTTPS.')
            control.unlink()
        self.engine = 'HTTP'
        self.http(url, partial, size, expected)

    def download(self, item, folder, agreed):
        partial = recovery.partial_path(folder, item)
        record = partial.with_suffix('.resume.json')
        etag = partial.with_suffix('.http-etag')
        try:
            self.check_stop()
            if item['id'] == 'link':
                path = links.download(item, folder, self, tools)
            else:
                args = tools.argparse.Namespace(image=item['id'], directory=folder, accept_raye_terms=agreed)
                path = tools.fetch(args, acquire=self.acquire, verify=self.verify)['path']
        except (Interrupted, OSError, ValueError):
            if self.stop.is_set() and self.discard:
                recovery.discard(folder, item)
                raise Interrupted('Download canceled. Partial files removed.') from None
            raise
        for file in (record, etag):
            if not file.is_symlink() and file.is_file():
                file.unlink()
        return path
