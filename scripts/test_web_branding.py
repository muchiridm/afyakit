"""Exercise packaging in an isolated fixture; never rebuild accepted applications."""
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


class BrandingTest(unittest.TestCase):
    def test_notification_hosting_dependencies(self):
        source = Path(__file__).resolve().parents[1]
        for name in ('afyakit', 'danabtmc', 'rpmoc', 'afyakit-hq',
                     'dawapap', 'afyatracker', 'occuwell'):
            config = json.loads((source / 'firebase/hosting' / (name + '.json')).read_text())
            policies = [h['value'] for rule in config['hosting']['headers']
                        for h in rule['headers'] if h['key'] == 'Content-Security-Policy']
            self.assertEqual(len(policies), 1)
            connect = next(p for p in policies[0].split(';') if p.strip().startswith('connect-src'))
            for host in ('https://firebaseinstallations.googleapis.com',
                         'https://fcmregistrations.googleapis.com'):
                self.assertIn(host, connect.split())

    def test_existing_assets_and_custom_output(self):
        source = Path(__file__).resolve().parents[1]
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            shutil.copytree(source / 'scripts', root / 'scripts')
            shutil.copytree(source / 'web', root / 'web', symlinks=True)
            output = root / 'separate-output'
            output.mkdir()
            for tenant, app in [('afyakit', 'afyakit'), ('hq', 'afyakit'),
                                ('danabtmc', 'danabtmc'), ('rpmoc', 'rpmoc')]:
                subprocess.run(['bash', str(root / 'scripts/apply_web_branding.sh'),
                                tenant, app, str(output)], check=True,
                               capture_output=True)
                manifest = json.loads((output / 'manifest.webmanifest').read_text())
                self.assertTrue((output / 'favicon.png').is_file())
                for icon in manifest['icons']:
                    self.assertTrue((output / icon['src'].split('?')[0]).is_file())
            denied = subprocess.run(['bash', str(root / 'scripts/apply_web_branding.sh'),
                                     'unknown', 'unknown', str(output)], capture_output=True)
            self.assertNotEqual(denied.returncode, 0)
            self.assertFalse((root / 'build/web').exists())
            (root / 'web/tenants/afyakit/icons/Icon-192.png').unlink()
            denied = subprocess.run(['bash', str(root / 'scripts/apply_web_branding.sh'),
                                     'hq', 'afyakit', str(output)], capture_output=True)
            self.assertNotEqual(denied.returncode, 0)


if __name__ == '__main__':
    unittest.main()
