# Ardia on macOS

My dark theme uses the Catppuccin Mocha background, T3 Code’s muted text and a green accent. The sidebar hides automatically. The command bar opens in the centre. The controls are at 110% and pages open at 100%.

![Ardia tab search with the Catppuccin T3 theme](../.assets/ardia-search.png)

## Restore the browser

From the repository root, run the following on a new Mac with Homebrew and Python 3 installed. Skip the first command if Ardia is already installed.

```sh
brew install --cask ardia
python3 browser/setup.py
open -a Ardia
```

The script copies [config.json](../.config/ardia/config.json) and [both themes](../.config/ardia/themes) to `~/.config/ardia`. It installs the [DocsKeys fork](docskeys/) under `~/.local/share/docskeys` and prepares the two extension backups under `~/.local/share/ardia-imports`. It skips identical files and backs up changed files beside the originals before replacing them. The main dotfiles installer also copies the tracked Ardia configuration and themes.

Ardia stores the sidebar colour separately per profile. For my opaque `#1b1b27` background, open the profile’s theme editor and use that hex colour with zero grain and translucency. Alternatively, with Ardia running and its official Command Line plugin enabled, apply [the saved look](profile.json) to the default profile with `python3 browser/setup.py profile`. The plugin grants broad control over the browser and is optional. The setup does not enable it.

## Shortcuts

| Keys | Behaviour |
| --- | --- |
| ⌘0 | Open Ardia via [Rift](../.config/rift/config.toml) |
| ⌘E | Open the command bar. Replaces Use Selection for Find and frees ⌘L |
| ⌘S | Toggle the sidebar |
| ⌥1–8 / ⌥9 | Select a numbered tab / the last tab |
| Ctrl+Tab | Switch between recently used tabs |
| Ctrl+N / Ctrl+P | Next / previous command bar result |
| Ctrl+J / Ctrl+K | Same navigation with the optional helper |

Swipe with two fingers over the sidebar address field to change tabs. To install only the Rift binding, set `"Meta + 0" = { exec = ["open", "-a", "/Applications/Ardia.app"] }` in the existing `[keys]` section of `~/.config/rift/config.toml` and run `rift-cli execute config reload`.

### Optional Vim navigation

Run `python3 browser/setup.py vim` with Xcode Command Line Tools installed. This builds [ArdiaVim](ArdiaVim.swift) and registers a per-user login agent. In **System Settings → Privacy & Security → Accessibility**, use **+** and press **⌘⇧G** to select `~/.local/share/ardia-vim/ArdiaVim`. Allow it and switch back to Ardia. Test Ctrl+J/K in Search Tabs.

The helper listens only to Ardia and checks the focused field’s English accessibility label. It leaves normal web editors alone. If an update changes those labels, use Ctrl+N/P. To stop the helper and remove automatic startup, run the following.

```sh
launchctl bootout "gui/$(id -u)/local.ardia-vim"
rm "$HOME/Library/LaunchAgents/local.ardia-vim.plist"
```

## Extensions

Install the extensions you want in the intended profile. Open the unpacked build only once and keep the store version of DocsKeys disabled. Ardia retains control of extension permissions and sign-ins.

- **uBlock Origin** comes with Ardia. In its dashboard, open **Filter lists → Import**, paste the [0xMH Shorts list](https://raw.githubusercontent.com/0xMH/ublock-youtube-shorts/main/youtube-shorts.txt) URL below, and choose **Apply changes**. Leave cosmetic filtering and automatic updates enabled. Reload YouTube.
- **[Stylus](https://chromewebstore.google.com/detail/clngdbkpkpeebahjckkjfobafhncgmne)** → Manage → Import → `~/.local/share/ardia-imports/stylus.json`. The [Catppuccin userstyles](https://github.com/catppuccin/userstyles) snapshot includes 131 styles with my saved options, including teal on YouTube and sapphire on GitHub. [MIT licence](stylus-LICENSE.txt).
- **[Vimium](https://chromewebstore.google.com/detail/dbepggeogbaibhgnhhndojpepiihcmeb)** → Options → Restore from backup → `~/.local/share/ardia-imports/vimium.json`. This replaces Vimium settings, including my site exclusions, J/K tab mappings and link hint colours. Export existing settings first if needed.
- **[DocsKeys](docskeys/)** → Settings → Profiles → Extensions → … → Load Unpacked Extension → `~/.local/share/docskeys`. Reload Google Docs.
- I also use [SponsorBlock](https://chromewebstore.google.com/detail/mnjggcdmjocbbbhaepdhchncahnbgone), [Grammarly](https://chromewebstore.google.com/detail/kbfnbcaeplbcioakkpcpgfkobkghlhen), [Simplify](https://chromewebstore.google.com/detail/pbanhockgagggenencehbnadejlgchfc) and [iCloud Passwords](https://chromewebstore.google.com/detail/pejdijmoenmkgeppbflobdenhhabjlaj). I pin only uBlock Origin. Paperpile and Keepa stay disabled.

```text
https://raw.githubusercontent.com/0xMH/ublock-youtube-shorts/main/youtube-shorts.txt
```

The backups exclude sessions, credentials, browsing history, cookies and browser databases. Screenshots show the public [Catppuccin homepage](https://catppuccin.com/) in Ardia.
