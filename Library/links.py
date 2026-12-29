"""HTTPS navigation and direct ISO downloads for the boot Library."""
import hashlib
import os
from pathlib import Path
import re
import shutil
import subprocess
from urllib.parse import urljoin, urlsplit, unquote
from urllib.request import build_opener, HTTPRedirectHandler, Request


def https(url):
    if (not url or len(url) > 2048 or not url.isascii() or '\\' in url or
            any(ord(c) < 33 or ord(c) == 127 for c in url)):
        raise ValueError('Enter an HTTPS address without spaces.')
    parsed = urlsplit(url)
    if parsed.scheme != 'https' or not parsed.hostname or parsed.username is not None or parsed.port == 0:
        raise ValueError('Use an HTTPS address without embedded credentials.')
    return parsed._replace(fragment='').geturl()


class SecureRedirect(HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return super().redirect_request(req, fp, code, msg, headers, https(newurl))


def request(url, probe=False):
    headers = {'User-Agent': 'Fentoy/1.1.24', 'Accept-Encoding': 'identity'}
    if probe:
        headers['Range'] = 'bytes=0-0'
    return build_opener(SecureRedirect).open(Request(https(url), headers=headers), timeout=12)


def browse(url):
    with request(url) as response:
        base = https(response.geturl())
        if response.headers.get_content_type() not in ('text/html', 'application/xhtml+xml', 'text/plain'):
            raise ValueError('Open a text or HTML page, or use Download by link for an ISO.')
        data = response.read(2*1024*1024)
    reader = Path(__file__).with_name('fentoy-reader')
    result = subprocess.run([str(reader)], input=data, stdout=subprocess.PIPE,
                            timeout=6, check=True).stdout.decode('utf8', 'replace')
    rows = []
    for line in result.splitlines():
        fields = line.split('\t', 2)
        if len(fields) == 2 and fields[0] == 'text':
            rows.append((fields[1], None))
        elif len(fields) == 3 and fields[0] == 'link':
            try:
                target = https(urljoin(base, fields[1]))
            except ValueError:
                continue
            if target != base:
                rows.append((fields[2] or target, target))
    if not rows:
        raise ValueError('No readable content. This page may require JavaScript.')
    return base, rows


def direct(url, sha, catalog):
    url = https(url.strip())
    sha = sha.strip().lower()
    if sha and not re.fullmatch('[a-f0-9]{64}', sha):
        raise ValueError('SHA-256 must contain exactly 64 hexadecimal characters.')
    name = unquote(urlsplit(url).path.rsplit('/', 1)[-1])
    if not re.fullmatch(r'[a-zA-Z0-9][a-zA-Z0-9._+ -]{0,148}\.[iI][sS][oO]', name):
        raise ValueError('Use a direct link ending in a simple .iso filename.')
    for entry in catalog:
        if name.casefold() == entry['filename'].casefold():
            if sha and sha != entry['sha256']:
                raise ValueError('This checksum conflicts with the catalog.')
            if url == entry['url']:
                return entry
            if entry['id'] == 'raye':
                raise ValueError('Choose Raye Linux from the catalog to review its terms.')
            sha = entry['sha256']
    return dict(id='link', url=url, name=name, filename=name, sha256=sha)


def measure(item):
    with request(item['url'], probe=True) as response:
        if response.headers.get_content_type().startswith('text/'):
            raise ValueError('The link returned a web page. Use a direct ISO link.')
        if response.status == 206:
            header = response.headers.get('Content-Range', '')
            match = re.fullmatch(r'bytes 0-0/([0-9]+)', header)
            size = int(match[1]) if match else 0
        else:
            size = int(response.headers.get('Content-Length', 0))
        if size < 32774:
            raise ValueError('The server did not report a valid ISO size.')
        item['bytes'] = size


def partial_path(folder, item):
    identity = (item['url'], item['sha256'], item['bytes'])
    key = hashlib.sha256(repr(identity).encode()).hexdigest()[:20]
    return folder / (item['filename'] + '.' + key + '.part')


def download(item, folder, binary, transfer, tools):
    target = folder / item['filename']
    expected = item['sha256']
    size = item['bytes']
    partial = partial_path(folder, item)
    control = Path(str(partial) + '.aria2')
    sidecar = Path(str(target) + '.sha256')
    for path in (target, partial, control, sidecar):
        if path.is_symlink() or (path.exists() and (not path.is_file() or path.stat().st_nlink != 1)):
            raise ValueError('Unsafe destination file. Choose a different location.')
    if target.exists() or sidecar.exists():
        raise ValueError('An ISO or checksum with this name already exists. Nothing overwritten.')
    have = partial.stat().st_size if partial.exists() else 0
    if have > size or shutil.disk_usage(folder).free < size - have:
        raise ValueError('Check available space and the size of the partial file.')
    if have < size or control.exists():
        command = [str(binary), '--no-conf=true', '--continue=true', '--file-allocation=none',
                   '--allow-overwrite=false', '--auto-file-renaming=false', '--check-certificate=true',
                   '--max-tries=3', '--max-connection-per-server=4', '--split=4',
                   '--dir=' + str(folder), '--out=' + partial.name]
        if expected:
            command.append('--checksum=sha-256=' + expected)
        transfer.run(command + [item['url']], size)
    if control.exists() or partial.is_symlink() or partial.stat().st_size != size:
        raise ValueError('Incomplete download. Choose the same link to resume.')
    transfer.verify()
    with partial.open('rb') as stream:
        stream.seek(32769)
        if stream.read(5) != b'CD001':
            raise ValueError('Invalid ISO 9660 header. The file remains incomplete.')
    actual = tools.digest(partial)
    if expected and actual != expected:
        raise ValueError('SHA-256 mismatch. File kept out of the boot menu.')
    with target.open('xb'):
        pass
    try:
        os.replace(partial, target)
    except OSError:
        target.unlink()
        raise
    if expected:
        with sidecar.open('x', encoding='ascii') as f:
            f.write(actual + '  ' + target.name + '\n')
    if hasattr(os, 'sync'):
        os.sync()
    return str(target)
