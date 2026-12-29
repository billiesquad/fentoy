"""Regression checks for catalog and custom-link partial discovery."""
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'Library'))
import links
import recovery


class Recovery(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.folder = Path(temp.name)
        self.item = dict(id='sample', name='Sample', filename='Sample.iso', bytes=88000,
                         sha256='a'*64, url='https://example.org/Sample.iso')

    def test_existing_catalog_partial(self):
        (self.folder / 'Sample.iso.part').write_bytes(b'partial')
        self.assertEqual(recovery.find(self.folder, [self.item]), [self.item])
        (self.folder / 'Sample.iso').touch()
        self.assertEqual(recovery.find(self.folder, [self.item]), [])

    def test_custom_identity_and_query_privacy(self):
        url = 'https://example.org/My%20image.iso'
        item = links.direct(url, 'b'*64, [])
        item['bytes'] = 45000
        part = links.partial_path(self.folder, item)
        part.write_bytes(b'partial')
        recovery.remember(self.folder, item)
        self.assertEqual(recovery.find(self.folder, []), [item])
        record = part.with_suffix('.resume.json')
        record.write_text(record.read_text().replace('45000', '55000'))
        self.assertEqual(recovery.find(self.folder, []), [])
        item['url'] += '?token=sample'
        recovery.remember(self.folder, item)
        self.assertFalse(links.partial_path(self.folder, item).with_suffix('.resume.json').exists())


if __name__ == '__main__':
    unittest.main()

