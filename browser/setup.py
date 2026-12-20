#!/usr/bin/env python3
"""Restore the portable parts of my macOS Ardia setup."""
import argparse
import gzip
import json
import os
from pathlib import Path
import plistlib
import shutil
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
HOME = Path.home()
CONFIG = HOME / ".config/ardia"
SHARE = HOME / ".local/share"
CLI = shutil.which("ardia") or HOME / ".local/bin/ardia"


def install(path, data):
    if path.is_file() and path.read_bytes() == data:
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    if path.exists() or path.is_symlink():
        backup = Path(tempfile.mkdtemp(prefix="ardia-backup-", dir=path.parent)) / path.name
        shutil.copy2(path, backup)
        print("Saved previous file at", backup)
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as tmp:
        tmp.write(data)
    os.replace(tmp.name, path)
    print("Installed", path)


def restore():
    src = HERE.parent / ".config/ardia"
    for path in [*sorted((src / "themes").glob("*.json")), src / "config.json"]:
        data = path.read_bytes()
        json.loads(data)
        install(CONFIG / path.relative_to(src), data)
    for path in (HERE / "docskeys").rglob("*"):
        if path.is_file() and not path.name.startswith("."):
            install(SHARE / path.relative_to(HERE), path.read_bytes())
    data = gzip.decompress((HERE / "stylus.json.gz").read_bytes())
    json.loads(data)
    install(SHARE / "ardia-imports/stylus.json", data)
    install(SHARE / "ardia-imports/vimium.json", (HERE / "vimium.json").read_bytes())
    print("Import the two JSON files from", SHARE / "ardia-imports")
    print("See browser/README.md for the profile, extensions and optional shortcuts.")


def profile():
    look = json.loads((HERE / "profile.json").read_text())
    profiles = json.loads(subprocess.check_output([CLI, "call", "profiles.list", "--json"]))
    current = next(p for p in profiles if p["default"])
    subprocess.run([CLI, "call", "profiles.setLook", "--params",
                    json.dumps(dict(look, profile=current["id"]))], check=True)


def vim():
    label = "local.ardia-vim"
    exe = SHARE / "ardia-vim/ArdiaVim"
    source = exe.with_suffix(".swift")
    install(source, (HERE / source.name).read_bytes())
    if not exe.exists() or source.stat().st_mtime > exe.stat().st_mtime:
        subprocess.run(["swiftc", source, "-o", exe], check=True)
    plist = HOME / "Library/LaunchAgents" / (label + ".plist")
    install(plist, plistlib.dumps(dict(Label=label, ProgramArguments=[str(exe)],
                                      RunAtLoad=True, ProcessType="Interactive")))
    domain = f"gui/{os.getuid()}"
    subprocess.run(["launchctl", "bootout", f"{domain}/{label}"], stderr=subprocess.DEVNULL)
    subprocess.run(["launchctl", "bootstrap", domain, plist], check=True)
    print("Allow this executable in System Settings → Privacy & Security → Accessibility", exe)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", nargs="?", default="restore", choices=["restore", "profile", "vim"])
    action = parser.parse_args().action
    {"restore": restore, "profile": profile, "vim": vim}[action]()
