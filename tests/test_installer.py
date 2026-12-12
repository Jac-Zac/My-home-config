import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]


class InstallerTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.home = self.root / 'home'
        self.repo = self.root / 'repo'
        self.home.mkdir()
        for name in ('git/config', 'shell/profile', 'zed/settings.json'):
            p = self.repo / '.config' / name
            p.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(ROOT / '.config' / name, p)
        subprocess.run(['git', 'init', '-q', str(self.repo)], check=True)
        subprocess.run(['git', '-C', str(self.repo), 'add', '.config'], check=True)
        self.library = self.root / 'installer-functions.sh'
        self.library.write_text((ROOT / 'installer.sh').read_text().split('case "${1:-}" in')[0])
        self.env = dict(os.environ, HOME=str(self.home), TERM='dumb', SHELL='/bin/zsh',
                        GIT_CONFIG_GLOBAL=str(self.home / '.config/git/gitconfig'),
                        GIT_CONFIG_NOSYSTEM='1', DOTFILES_YES='1')

    def run_installer(self, command, *, check=True):
        script = '. "$1"; REPO="$2"; OS=Darwin; _shellPlugins_() { :; }; _appEnvironment_() { :; }; ' + command
        return subprocess.run(['/bin/bash', '-c', script, 'test', str(self.library), str(self.repo)],
                              env=self.env, check=check, capture_output=True, text=True, input='', timeout=15)

    def test_manifest_preview_copy_and_cancel_fail_before_link_or_plugins(self):
        profile = self.home / '.zprofile'
        profile.write_text('my profile')
        for fault, code in [
            ('git() { return 37; }', 37),
            ('rsync() { return 12; }', 12),
            ('rsync() { [[ " $* " == *" -n "* ]] || return 23; command rsync "$@"; }', 23),
            ('DOTFILES_YES=0; _seekConfirmation_() { return 1; }', 1),
            ('unset DOTFILES_YES', 1),  # EOF
        ]:
            with self.subTest(fault=fault):
                result = self.run_installer(fault + '; _appEnvironment_() { exit 88; }; _shellConfig_', check=False)
                self.assertEqual(result.returncode, code, result)
                self.assertNotIn('Config synced', result.stdout)
                self.assertNotIn('already up to date', result.stdout)
                self.assertFalse(profile.is_symlink())
                self.assertEqual(profile.read_text(), 'my profile')
                self.assertFalse(list(self.home.rglob('*.before-*')))

    def test_backup_and_preserve_private_permissions(self):
        target = self.home / '.config/shell/profile'
        target.parent.mkdir(parents=True)
        target.write_text('private profile')
        target.chmod(0o600)
        link = self.home / '.zprofile'
        link.symlink_to('missing')
        self.run_installer('_syncConfig_; _syncConfig_')
        self.assertEqual(target.stat().st_mode & 0o777, 0o600)
        self.assertEqual(link.resolve(), target.resolve())
        self.assertEqual([p.read_text() for p in target.parent.glob('profile.before-*')], ['private profile'])
        self.assertEqual([os.readlink(p) for p in self.home.glob('.zprofile.before-*')], ['missing'])

    def test_missing_picker_is_detected_before_copy(self):
        tmux = self.repo / '.config/tmux'
        tmux.mkdir()
        shutil.copy2(ROOT / '.config/tmux/tmux.conf', tmux)
        subprocess.run(['git', '-C', str(self.repo), 'add', '.config'], check=True)
        result = self.run_installer('_syncConfig_', check=False)
        self.assertNotEqual(result.returncode, 0)
        self.assertFalse((self.home / '.config').exists())

    def test_restore_handles_mode_only_changes_and_ignores_mtime(self):
        script = self.repo / '.config/shell/profile'
        script.chmod(0o755)
        self.run_installer('_syncConfig_')
        target = self.home / '.config/shell/profile'
        target.chmod(0o600)
        self.run_installer('_syncConfig_')
        self.assertEqual(target.stat().st_mode & 0o777, 0o700)
        os.utime(target, (1, 1))
        result = self.run_installer('unset DOTFILES_YES; _syncConfig_')
        self.assertIn('already up to date', result.stdout)

    def test_hpc_preserves_existing_files_and_links(self):
        library = (ROOT / 'HPC_config/setup.sh').read_text().split('install_plugin()')[0]
        self.library.write_text(library)
        self.env['HPC_ROOT'] = str(self.home)
        target = self.home / '.vimrc'
        target.write_text('original')
        link = self.home / '.zshenv'
        link.symlink_to('previous')
        result = self.run_installer('install_file "$HOME/missing" "$HOME/.vimrc"', check=False)
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(target.read_text(), 'original')
        self.assertFalse(list(self.home.glob('*.install.*')))
        (self.home / 'source').write_text('new')
        for _ in range(2):
            self.run_installer('install_file "$HOME/source" "$HOME/.vimrc"; '
                               'install_link "$HOME/source" "$HOME/.zshenv"')
        self.assertEqual(target.read_text(), 'new')
        self.assertEqual(link.read_text(), 'new')
        self.assertEqual([p.read_text() for p in self.home.glob('.vimrc.before-*')], ['original'])
        self.assertEqual([os.readlink(p) for p in self.home.glob('.zshenv.before-*')], ['previous'])

    def test_packages_precede_shell_and_failure_stops_install(self):
        result = self.run_installer('''
            _commandLineTools_() { :; }
            _brewInstallation_() { :; }
            _seekConfirmation_() { return 0; }
            _packagesInstallation_() { echo packages; }
            _shellConfig_() { echo shell; return 34; }
            _startServices_() { exit 88; }
            _mainScript_
        ''', check=False)
        self.assertEqual(result.returncode, 34, result)
        self.assertIn('packages\nshell\n', result.stdout)
        self.assertNotIn('completed', result.stdout)

    def test_update_stops_at_failed_pull_or_package_install(self):
        for failure in ('pull', 'update', 'bundle', 'upgrade'):
            with self.subTest(failure=failure):
                self.env['FAIL_STEP'] = failure
                result = self.run_installer('''
                    git() { echo pull; [[ "$FAIL_STEP" != pull ]]; }
                    brew() { echo "$1"; [[ "$FAIL_STEP" != "$1" ]]; }
                    _shellConfig_() { exit 88; }
                    _update_
                ''', check=False)
                self.assertEqual(result.returncode, 1, result)
                self.assertEqual(result.stdout.splitlines()[-1], failure)

    def test_services_retire_legacy_agent_and_keep_one_rift_owner(self):
        old = self.home / 'Library/LaunchAgents/git.acsandmann.rift.plist'
        old.parent.mkdir(parents=True)
        old.write_text('legacy plist')
        result = self.run_installer('''
            launchctl() { echo "$*"; }
            brew() { echo "$*"; }
            bash() { echo "$*"; }
            rift() { exit 88; }
            _startServices_
        ''')
        self.assertIn('bootout gui/', result.stdout)
        self.assertIn('services start rift', result.stdout)
        self.assertNotIn('services restart rift', result.stdout)
        self.assertFalse(old.exists())
        self.assertEqual([p.read_text() for p in self.home.rglob('git.acsandmann.rift.*.plist')], ['legacy plist'])

    def test_preserves_identity_and_existing_zed_settings(self):
        old = self.home / '.config/git/gitconfig'
        old.parent.mkdir(parents=True)
        old.write_text('[user]\n name = Example User\n email = example@example.org\n')
        zed = self.home / '.config/zed/settings.json'
        zed.parent.mkdir()
        original = '// personal connections\n{"ssh_connections": [{"host": "mini"}]}\n'
        zed.write_text(original)
        self.run_installer('_shellConfig_; _shellConfig_')
        self.assertEqual(zed.read_text(), original)
        local = old.parent / 'local'
        self.assertEqual(local.stat().st_mode & 0o777, 0o600)
        env = dict(self.env, GIT_CONFIG_GLOBAL=str(old.parent / 'config'))
        identity = subprocess.check_output(['git', 'config', '--get', 'user.email'], env=env, text=True)
        self.assertEqual(identity.strip(), 'example@example.org')
        self.assertFalse(list(self.home.rglob('*.before-*')))

    def test_fresh_install_receives_zed_defaults(self):
        self.run_installer('_syncConfig_')
        self.assertEqual((self.home / '.config/zed/settings.json').read_bytes(),
                         (ROOT / '.config/zed/settings.json').read_bytes())
        self.assertFalse((self.home / '.config/git/local').exists())

    def test_fresh_non_login_shell_reads_config(self):
        rc = self.repo / '.config/zsh/.zshrc'
        rc.parent.mkdir(parents=True)
        rc.write_text('export STARTUP_CHECK=loaded\n')
        subprocess.run(['git', '-C', str(self.repo), 'add', '.config/zsh/.zshrc'], check=True)
        self.run_installer('_syncConfig_')
        env = dict(self.env)
        env.pop('ZDOTDIR', None)
        env.pop('STARTUP_CHECK', None)
        result = subprocess.check_output(['/bin/zsh', '-dic', 'print -r -- $STARTUP_CHECK'],
                                         env=env, text=True)
        self.assertEqual(result.strip(), 'loaded')

    def test_neovim_uses_tina_branch_and_locked_plugins(self):
        subprocess.run(['git', '-C', str(self.repo), '-c', 'user.name=Tester',
                        '-c', 'user.email=test@example.org', 'commit', '-qm', 'fixture'], check=True)
        subprocess.run(['git', '-C', str(self.repo), 'branch', '-M', 'main'], check=True)
        subprocess.run(['git', '-C', str(self.repo), 'branch', 'tina'], check=True)
        self.env.update(GIT_ALLOW_PROTOCOL='file', GIT_CONFIG_COUNT='1',
                        GIT_CONFIG_KEY_0=f'url.{self.repo.as_uri()}.insteadOf',
                        GIT_CONFIG_VALUE_0='https://github.com/Jac-Zac/astronvim_jaczac.git')
        result = self.run_installer('nvim() { echo "$*"; }; _nvim_; _nvim_')
        dest = self.home / '.config/nvim'
        branch = subprocess.check_output(['git', '-C', str(dest), 'branch', '--show-current'], text=True)
        self.assertEqual(branch.strip(), 'tina')
        self.assertEqual(result.stdout.count('--headless +Lazy! restore +qa'), 2)

    def test_neovim_preserves_other_branches_and_dirty_tina(self):
        dest = self.home / '.config/nvim'
        subprocess.run(['git', 'init', '-q', '-b', 'main', str(dest)], check=True)
        for branch in ('main', 'tina'):
            with self.subTest(branch=branch):
                if branch == 'tina':
                    subprocess.run(['git', '-C', str(dest), 'switch', '-qc', 'tina'], check=True)
                    (dest / 'local.lua').write_text('local edits')
                result = self.run_installer('nvim() { exit 88; }; _nvim_')
                self.assertIn('Leaving existing Neovim checkout alone', result.stdout + result.stderr)
        self.assertEqual((dest / 'local.lua').read_text(), 'local edits')

    def test_linux_uses_hpc_setup_only(self):
        setup = self.repo / 'HPC_config/setup.sh'
        setup.parent.mkdir()
        setup.write_text('#!/bin/bash\nmkdir -p "$HOME/.config"\nprintf hpc > "$HOME/.config/installed"\n')
        self.run_installer('OS=Linux; git() { :; }; _nvim_() { return 99; }; _mainScript_; _update_')
        self.assertEqual((self.home / '.config/installed').read_text(), 'hpc')
        self.assertFalse((self.home / '.config/shell/profile').exists())


if __name__ == '__main__':
    unittest.main()
