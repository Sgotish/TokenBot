"""Exercise actual PowerShell 5.1 repair with synthetic credentials and no network."""
import hashlib
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]

@unittest.skipUnless(os.name == 'nt', 'Requires Windows PowerShell 5.1')
class LoginRepairTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name) / '中文 & ! repair'
        self.app = self.root / 'app'
        (self.app / 'resources').mkdir(parents=True)
        (self.app / '.tokenbots-custom-copy').touch()
        self.key = 'sk-tb-' + 'a' * 64
        self.fingerprint = hashlib.sha256(self.key.encode()).hexdigest()[:16]
        (self.app / 'resources/tokenbots-native.json').write_text(json.dumps({'origin':'https://pilot.tokenbots.top','key':self.key}))
        self.home = self.root / '.tokenbots-native-homes' / self.fingerprint
        self.home.mkdir(parents=True)
        self.config = self.home / 'config.toml'
        self.original = ('model = "gpt-6.2-astra"\nmodel_provider = "tokenbots_partner_20261016"\n'
            'model_reasoning_effort = "high"\n[model_providers.tokenbots_partner_20261016]\n'
            'base_url = "https://pilot.tokenbots.top/v1"\nexperimental_bearer_token = "old-synthetic-key"\n'
            'wire_api = "responses"\n[projects."C:/my-project"]\ntrust_level = "trusted"\n')
        self.config.write_text(self.original)
        (self.home / 'history.jsonl').write_bytes(b'keep-original-history\n')

    def tearDown(self):
        self.temp.cleanup()

    def run_repair(self, status=200, readonly=False):
        helper=str(ROOT/'integrations/windows-codex/native-menu/repair-login.ps1').replace("'", "''")
        script=self.root/'run.ps1'
        script.write_text(f". '{helper}'\nfunction Test-TokenBotsAccess([string]$Key) {{ return {status} }}\n"
            "Repair-TokenBotsLogin (Join-Path $env:USERPROFILE 'app') " + ('-ReadOnly' if readonly else '') + ' | ConvertTo-Json\n', encoding='utf-8-sig')
        env=dict(os.environ)
        for k in list(env):
            if k.upper()=='USERPROFILE':del env[k]
        env['USERPROFILE']=str(self.root)
        r=subprocess.run(['powershell.exe','-NoLogo','-NoProfile','-ExecutionPolicy','Bypass','-File',str(script)],env=env,capture_output=True,timeout=30)
        self.assertEqual(r.returncode,0,r.stderr.decode(errors='replace'))
        self.assertNotIn(self.key.encode(),r.stdout+r.stderr)
        return json.loads(r.stdout)

    def test_valid_original_key_repairs_credentials_and_preserves_history_model_and_projects(self):
        result=self.run_repair()
        self.assertEqual(result['result'],'existing_configuration_repaired')
        self.assertEqual(result['fingerprint'],self.fingerprint)
        self.assertEqual(self.config.read_text(),self.original.replace('old-synthetic-key',self.key))
        self.assertEqual((self.home/'history.jsonl').read_bytes(),b'keep-original-history\n')
        backups=list(self.home.glob('config.toml.before-login-repair-*'))
        self.assertEqual(len(backups),1)
        self.assertEqual(backups[0].read_text(),self.original)
        self.assertEqual(self.run_repair()['result'],'key_and_configuration_valid')
        self.assertEqual(len(list(self.home.glob('config.toml.before-login-repair-*'))),1)

    def test_disabled_key_and_network_failure_never_change_configuration(self):
        for status,result in [(401,'key_rejected'),(503,'service_or_network_unavailable'),(0,'service_or_network_unavailable'),(302,'service_or_network_unavailable')]:
            self.assertEqual(self.run_repair(status)['result'],result)
            self.assertEqual(self.config.read_text(),self.original)
            self.assertFalse(list(self.home.glob('config.toml.before-login-repair-*')))

    def test_check_only_and_ambiguous_profiles_are_not_overwritten(self):
        self.assertEqual(self.run_repair(readonly=True)['result'],'configuration_repair_available')
        self.assertEqual(self.config.read_text(),self.original)
        for bad in [self.original+'\n[model_providers.tokenbots_partner_20261016]\n',self.original.replace('model_provider = "tokenbots_partner_20261016"','model_provider = "another-provider"')]:
            self.config.write_text(bad)
            self.assertEqual(self.run_repair()['result'],'configuration_needs_review')
            self.assertEqual(self.config.read_text(),bad)

    def test_missing_home_does_not_create_a_new_history_profile(self):
        self.config.unlink()
        self.assertEqual(self.run_repair()['result'],'existing_profile_not_found')
        self.assertFalse(self.config.exists())

    def test_windows_crlf_configuration_remains_crlf(self):
        self.config.write_bytes(self.original.replace('\n','\r\n').encode())
        self.assertEqual(self.run_repair()['result'],'existing_configuration_repaired')
        self.assertEqual(self.config.read_bytes(),self.original.replace('old-synthetic-key',self.key).replace('\n','\r\n').encode())
