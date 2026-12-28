"""Run with python3 scripts/test-tools.py. No network or physical devices required."""
import argparse
import hashlib
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location('ft', Path(__file__).resolve().parents[1] / 'INSTALL/fentoy-tools.py')
ft = importlib.util.module_from_spec(spec)
spec.loader.exec_module(ft)


class Toolkit(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.content = b'test data'
        self.sha = hashlib.sha256(self.content).hexdigest()

    def test_pins(self):
        items = ft.catalog()
        self.assertEqual(len(items), len({i['filename'] for i in items}))
        raye = next(i for i in items if i['id'] == 'raye')
        self.assertEqual(raye['bytes'], 3225722880)
        self.assertEqual(raye['sha256'], 'fad7530dbe41145db9b4c3f76744060de402dda37c64649ce00e607e59423116')
        args = argparse.Namespace(image='raye', directory=self.root, accept_raye_terms=False)
        with self.assertRaisesRegex(ValueError, 'terms'):
            ft.fetch(args)

    def test_bad_image_cannot_override_catalog_with_local_hash(self):
        name = ft.catalog()[0]['filename']
        (self.root / name).write_bytes(self.content)
        (self.root / (name+'.sha256')).write_text(self.sha)
        report = ft.Report('health')
        ft.check_images(report, self.root)
        self.assertEqual(report.result()['counts']['error'], 1)

    def test_duplicates_and_empty_files(self):
        for name in ['a.iso', 'b.iso']:
            (self.root / name).write_bytes(self.content)
            (self.root / (name+'.sha256')).write_text(self.sha)
        (self.root / 'empty.iso').touch()
        report = ft.Report('health')
        ft.check_images(report, self.root)
        self.assertEqual(report.result()['counts'], dict(ok=2, warning=1, error=1))

    def test_download_is_staged_and_never_overwrites(self):
        path = self.root / 'sample.iso'
        item = dict(id='sample', filename=path.name, bytes=len(self.content),
                    sha256=self.sha, url='https://example.org/sample.iso')
        args = argparse.Namespace(image='sample', directory=self.root)
        def transfer(command, **kwargs):
            self.assertIn('--continue=true', command)
            self.assertIn('--checksum=sha-256='+self.sha, command)
            self.assertFalse(path.exists())
            (self.root / 'sample.iso.part').write_bytes(self.content)
            return argparse.Namespace(returncode=0)
        with patch.object(ft, 'catalog', return_value=[item]), patch.object(ft.shutil, 'which', return_value='aria2c'), \
                patch.object(ft.subprocess, 'run', side_effect=transfer) as req:
            self.assertTrue(ft.fetch(args)['verified'])
            self.assertTrue(ft.fetch(args)['verified'])
            req.assert_called_once()
            path.write_bytes(b'other')
            with self.assertRaises(ValueError):
                ft.fetch(args)
            self.assertEqual(path.read_bytes(), b'other')

    def test_offline_doctor(self):
        for d in ['etc', 'boot', 'var/log']:
            (self.root / d).mkdir(parents=True)
        (self.root/'etc/fstab').write_text('UUID=gone / ext4 defaults 0 1\n')
        (self.root/'var/log/syslog').write_text('I/O error, dev sda. secret text\n')
        (self.root/'boot/vmlinuz-1').write_bytes(b'kernel')
        report = ft.Report('rescue')
        with patch.object(ft.sys, 'platform', 'linux'), patch.object(ft, 'mounted_sources', return_value='UUID="other"'):
            ft.doctor(report, self.root)
        result = json.dumps(report.result())
        self.assertNotIn('secret text', result)
        self.assertIn('Storage I/O', result)
        self.assertIn('UUID missing', result)
        self.assertIn('initramfs', result)


if __name__ == '__main__':
    unittest.main()
