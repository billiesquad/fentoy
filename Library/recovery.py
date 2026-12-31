"""Find resumable transfers in the selected USB's ISO directory."""
import json
from pathlib import Path
from urllib.parse import urlsplit

import links


def regular(path):
    return not path.is_symlink() and path.is_file() and path.stat().st_nlink == 1


def remember(folder, item):
    # Signed URLs often carry credentials in their query string.
    if urlsplit(item['url']).query:
        return
    partial = links.partial_path(folder, item)
    record = partial.with_suffix('.resume.json')
    if record.exists() or record.is_symlink():
        return
    with record.open('x', encoding='utf-8') as stream:
        json.dump({key: item[key] for key in ('url', 'sha256', 'bytes')}, stream)


def partial_path(folder, item):
    if item['id'] == 'link':
        return links.partial_path(folder, item)
    return (folder / item['filename']).with_suffix('.iso.part')


def discard(folder, item):
    partial = partial_path(folder, item)
    paths = (partial, Path(str(partial) + '.aria2'),
             partial.with_suffix('.resume.json'), partial.with_suffix('.http-etag'))
    for path in paths:
        if path.is_symlink() or (path.exists() and not regular(path)):
            raise ValueError('Unsafe partial file. Nothing removed.')
    for path in paths:
        path.unlink(missing_ok=True)


def find(folder, catalog):
    if not folder.exists():
        return []
    if folder.is_symlink() or not folder.is_dir():
        raise ValueError('The ISO folder must be a regular directory.')
    catalog_names = {item['filename'].casefold(): item for item in catalog}
    found = []
    for path in sorted(folder.glob('*.part')):
        try:
            if not regular(path):
                continue
            item = catalog_names.get(path.name[:-5].casefold())
            if item is None:
                record = path.with_suffix('.resume.json')
                if not regular(record) or record.stat().st_size > 8192:
                    continue
                metadata = json.loads(record.read_text(encoding='utf-8'))
                item = links.direct(metadata['url'], metadata['sha256'], catalog)
                if (item['id'] != 'link' or urlsplit(item['url']).query or
                        type(metadata['bytes']) is not int or metadata['bytes'] < 32774):
                    continue
                item['bytes'] = metadata['bytes']
                if path.name != links.partial_path(folder, item).name:
                    continue
            if (folder / item['filename']).exists() or path.stat().st_size > item['bytes']:
                continue
            control = Path(str(path) + '.aria2')
            found.append(dict(item, resume_engine='aria2c') if regular(control) and path.stat().st_size else item)
        except (OSError, ValueError, AttributeError, KeyError, TypeError):
            continue
    return found
