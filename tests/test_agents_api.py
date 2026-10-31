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
