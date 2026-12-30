"""Offline tests for the boot Library. Network access is not needed."""
import hashlib
import importlib.util
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

root = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(root / 'Library'))
import links

spec = importlib.util.spec_from_file_location('tools', root / 'INSTALL/fentoy-tools.py')
tools = importlib.util.module_from_spec(spec)
spec.loader.exec_module(tools)


class LinkTests(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.folder = Path(folder.name)
        self.data = bytes(32769) + b'CD001' + bytes(8)
        self.sha = hashlib.sha256(self.data).hexdigest()
        self.url = 'https://downloads.example/test.iso?a=b&c=1'

    def test_bad_links(self):
        for url in ['file:///tmp/one.iso', 'http://example.org/a.iso', 'https://a:b@example.org/a.iso',
                    'https://example.org/%2e%2e%2fother.iso', 'https://example.org/x.iso\n--help',
                    'https://example.org/path/', 'https://example.org/page.html']:
            with self.subTest(url=url), self.assertRaises(ValueError):
                links.direct(url, '', [])
        with self.assertRaises(ValueError):
            links.direct(self.url, 'garbage', [])

    def test_pins(self):
        items = tools.catalog()
        self.assertEqual([x['id'] for x in items if x['id'].startswith('ultramarine-')],
                         ['ultramarine-plasma', 'ultramarine-gnome', 'ultramarine-niri',
                          'ultramarine-xfce', 'ultramarine-surface'])
        for item in items:
            self.assertEqual(links.direct(item['url'], '', items), item)
            with self.assertRaises(ValueError):
                links.direct(item['url'], 'f'*64, items)

    def transfer(self, expected):
        item = links.direct(self.url, expected, [])
        item['bytes'] = len(self.data)

        class Fake:
            def run(_, cmd, size):
                self.assertEqual(cmd[-1], self.url)
                self.assertEqual(size, len(self.data))
                name = next(arg[6:] for arg in cmd if arg.startswith('--out='))
                (self.folder / name).write_bytes(self.data)

            def verify(_):
                pass

        with patch.object(links.os, 'sync', create=True):
            return links.download(item, self.folder, 'aria2c', Fake(), tools)

    def test_verified_copy_and_collision(self):
        path = Path(self.transfer(self.sha))
        self.assertEqual(path.read_bytes(), self.data)
        self.assertIn(self.sha, (self.folder / 'test.iso.sha256').read_text())
        with self.assertRaises(ValueError):
            self.transfer(self.sha)

    def test_unverified_has_no_sidecar(self):
        self.assertTrue(Path(self.transfer('')).exists())
        self.assertFalse((self.folder / 'test.iso.sha256').exists())

    def test_wrong_digest_or_html(self):
        with self.assertRaises(ValueError):
            self.transfer('0'*64)
        self.assertFalse((self.folder / 'test.iso').exists())
        self.data = bytes(len(self.data))
        with self.assertRaises(ValueError):
            self.transfer('')
        self.assertFalse((self.folder / 'test.iso').exists())


if __name__ == '__main__':
    unittest.main()
