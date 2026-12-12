import contextlib
import hashlib
import importlib.util
import io
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('agents_api', ROOT / '.config/sketchybar/helpers/agents_api.py')
api = importlib.util.module_from_spec(spec)
spec.loader.exec_module(api)


class CredentialTests(unittest.TestCase):
    def test_expiry_leaves_login_and_cached_limits_untouched(self):
        with tempfile.TemporaryDirectory() as tmp:
            auth, cache = Path(tmp) / 'auth.json', Path(tmp) / 'limits.json'
            login = json.dumps({'tokens': dict(access_token='expired', account_id='test', refresh_token='private')})
            auth.write_text(login)
            cache.write_text('last good result')
            error = api.urllib.error.HTTPError('https://example.org', 401, 'expired', {}, None)
            with patch.object(api, 'CODEX_AUTH', str(auth)), patch.object(api, 'CODEX_OUT', str(cache)), \
                    patch.object(api.urllib.request, 'urlopen', side_effect=error) as request, \
                    contextlib.redirect_stderr(io.StringIO()):
                self.assertFalse(api.fetch_codex())
                request.assert_called_once()
                self.assertGreater(api.backoff_left(str(cache)), 0)
            self.assertEqual(auth.read_text(), login)
            self.assertEqual(cache.read_text(), 'last good result')

    def test_limit_cache_is_private_and_minimal(self):
        with tempfile.TemporaryDirectory() as tmp:
            auth, cache = Path(tmp) / 'auth.json', Path(tmp) / 'limits.json'
            auth.write_text(json.dumps({'tokens': dict(access_token='fake', account_id='test')}))
            data = dict(account_id='test', email='a@example.org', plan_type='example',
                        rate_limit={'primary_window': {'used_percent': 42, 'limit_window_seconds': 18000}})
            with patch.object(api, 'CODEX_AUTH', str(auth)), patch.object(api, 'CODEX_OUT', str(cache)), \
                    patch.object(api.urllib.request, 'urlopen') as request, contextlib.redirect_stdout(io.StringIO()):
                request.return_value.__enter__.return_value.read.return_value = json.dumps(data).encode()
                self.assertTrue(api.fetch_codex())
            self.assertEqual(set(json.loads(cache.read_text())), {'t', 'cx5', 'cx5r'})
            self.assertEqual(cache.stat().st_mode & 0o777, 0o600)
            self.assertEqual(set(Path(tmp).iterdir()), {auth, cache})

    def test_environment_then_launchctl_then_default(self):
        with patch.dict(os.environ, {'CODEX_HOME': '/custom/codex'}, clear=True), \
                patch.object(api.subprocess, 'run') as run:
            self.assertEqual(api.config_dir('CODEX_HOME', '.codex'), '/custom/codex')
            run.assert_not_called()
        for value in ('', None):
            env = {} if value is None else {'CODEX_HOME': value}
            with patch.dict(os.environ, env, clear=True), patch.object(api.sys, 'platform', 'darwin'), \
                    patch.object(api.subprocess, 'run') as run:
                run.return_value.stdout = '/login/codex\n'
                self.assertEqual(api.config_dir('CODEX_HOME', '.codex'), '/login/codex')
                run.return_value.stdout = ''
                self.assertEqual(api.config_dir('CODEX_HOME', '.codex'), str(Path(api.HOME) / '.codex'))

    def test_reads_scoped_keychain_without_trying_another_account(self):
        directory = '/custom/claude'
        expected = 'Claude Code-credentials-' + hashlib.sha256(directory.encode()).hexdigest()[:8]
        with patch.dict(os.environ, {'CLAUDE_CONFIG_DIR': directory}, clear=True), \
                patch.object(api.subprocess, 'check_output', return_value=json.dumps({'claudeAiOauth': {'accessToken': 'test-token'}})) as read:
            self.assertEqual(api.claude_token(), 'test-token')
            self.assertIn(expected, read.call_args.args[0])
        with patch.dict(os.environ, {'CLAUDE_SECURESTORAGE_CONFIG_DIR': ''}, clear=True):
            self.assertEqual(api.claude_keychain_service(), 'Claude Code-credentials')

    def test_doctor_does_not_treat_empty_directories_as_credentials(self):
        with tempfile.TemporaryDirectory() as tmp, patch.object(api, 'CLAUDE_DIR', tmp), \
                patch.object(api, 'CODEX_AUTH', str(Path(tmp) / 'auth.json')), \
                patch.object(api, 'claude_token', return_value=None), \
                contextlib.redirect_stdout(io.StringIO()) as output:
            api.doctor()
            self.assertNotIn('✓ Claude Code', output.getvalue())
            self.assertNotIn('✓ Codex', output.getvalue())


if __name__ == '__main__':
    unittest.main()
