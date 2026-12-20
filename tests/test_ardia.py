import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]


class ArdiaRestore(unittest.TestCase):
    def test_restore_is_repeatable_and_backs_up_changes(self):
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp)
            config = home / ".config/ardia/config.json"
            config.parent.mkdir(parents=True)
            config.write_text('{"theme":"previous"}')
            plugin = config.parent / "plugins/local"
            plugin.parent.mkdir()
            plugin.write_text("keep")

            for _ in range(2):
                subprocess.run([sys.executable, ROOT / "browser/setup.py"],
                               env=dict(os.environ, HOME=tmp), cwd=tmp,
                               check=True, stdout=subprocess.PIPE)

            backups = list(config.parent.glob("ardia-backup-*/config.json"))
            self.assertEqual([p.read_text() for p in backups], ['{"theme":"previous"}'])
            self.assertEqual(plugin.read_text(), "keep")
            self.assertEqual(config.read_bytes(), (ROOT / ".config/ardia/config.json").read_bytes())
            data = json.loads(config.read_text())
            self.assertTrue((config.parent / "themes" / (data["theme"] + ".json")).is_file())
            self.assertEqual(data["settings"]["shortcuts"]["focusCommandBar"], "cmd+e")

            share = home / ".local/share"
            self.assertTrue((share / "docskeys/manifest.json").is_file())
            imports = share / "ardia-imports"
            styles = json.loads((imports / "stylus.json").read_text())
            self.assertEqual(len(styles), 131)
            for style in styles:
                self.assertTrue(style["sourceCode"] and style["usercssData"] and style["sections"])
                self.assertTrue(style["updateUrl"].startswith("https://github.com/catppuccin/userstyles/"))
            vimium = json.loads((imports / "vimium.json").read_text())
            self.assertIn("map J nextTab", vimium["keyMappings"])
