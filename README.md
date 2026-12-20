<h1 align="center">
   My-home-config ⌘
</h1>

<p align="center">
  <img width="60%" height="100%" src=".assets/logo.png"/>
</p>

<p align="center">
<a href="#Configuration-computer"><img width="180" style="padding: 5px 5px;" src=".assets/config.png"></a>
<a href="#Installation-memo"><img width="180" style="padding: 5px 5px;" src=".assets/install.png"></a>
<a href="#arch-linux"><img width="180" style="padding: 5px 5px;" src=".assets/arch.png"></a>
<a href="#Keybinds"><img width="180" style="padding: 5px 5px;" src=".assets/keys.png"></a>
</p>
<hr>

<p align="center">
	This repo contains everything I use to set up my Mac from scratch and keep it up to date. I also have a smaller setup for remote Linux machines.
</p>

## Configuration :computer:<img alt="" align="right" src="https://img.shields.io/github/repo-size/Jac-Zac/My-Home-Config?color=green&style=flat-square"/>

<img src=".assets/new_showcase.png" alt="My macOS desktop setup" align="right" width="400"/>

#### Welcome to my configuration showcase

:octocat: _Those are some details about my setup_

- **OS** • `macOS`
- **WM** • [`rift`](https://github.com/acsandmann/rift) (tiling + hotkeys)
- **Bar** • [`SketchyBar`](https://github.com/FelixKratz/SketchyBar) + [`JankyBorders`](https://github.com/FelixKratz/JankyBorders)
- **Shell** • [`zsh`](https://www.zsh.org/) -> [`powerlevel10k`](https://github.com/romkatv/powerlevel10k)
- **Terminal** • [`Ghostty`](https://github.com/ghostty-org/ghostty)
- **Fuzzy Finder** • [`Television`](https://github.com/alexpasmantier/television)
- **Session Manager** • [`sesh`](https://github.com/joshmedeski/sesh) + [`tmux`](https://github.com/tmux/tmux)
- **Editor** • [`Neovim`](https://github.com/neovim/neovim/) / [`Zed`](https://zed.dev)
- **AI tools** • [`T3 Code`](https://t3.codes/)
- **Terminal theme** • [`Nord`](.config/ghostty/config)
- **Font** • [`Inconsolata Nerd`](https://github.com/ryanoasis/nerd-fonts)
- **System information** • [`fastfetch`](https://github.com/fastfetch-cli/fastfetch)
- **Launcher** • [`Raycast`](https://www.raycast.com/)
- **Browser** • [`Ardia`](https://ardia.dev/)
- **Wallpapers** • [`Southern Live Oak`](https://www.unitus.it/wp-content/uploads/2024/09/pexels-veeterzy-38136-scaled.jpg)

<br clear="right"/>

## Motivation 💭

_I mainly created this to always have my config with me, but I would really be happy if anybody wanted to try it. Furthermore I think that if I can help someone with this it is worth sharing it._

### Updating :calendar:

Run `./installer.sh -u` from the checkout. It pulls with `--ff-only`, updates
Homebrew packages, restores tracked files and updates plugins. A failed pull
stops the update. Use `./installer.sh -r` to restore the current checkout
without upgrading Homebrew packages.

### Customizations 🔧

##### This setup is made for macOS. The [HPC setup](#hpc-and-remote-linux-setup) is for Linux.

<details>
	<summary><strong>System Settings</strong></summary>

I hide the menu bar automatically, show scroll bars only when scrolling and turn off wallpaper tinting. You can find these options by searching for “menu bar”, “scroll bars” and “wallpaper tinting” in System Settings.

I use `./installer.sh -p` for keyboard repeat, Dock settings, trackpad gestures, desktop shortcuts, Finder and screenshots. It asks before applying the changes and restarts the Dock, Finder and SystemUIServer.

</details>

<details>
	<summary><strong>Edit your shell configurations</strong></summary>

I usually open one [Ghostty](.config/ghostty/config) window and split it into panes with [tmux](.config/tmux/tmux.conf). I use [sesh](.config/sesh/sesh.toml) to switch between projects.

My shell config lives in [`.zshrc`](.config/zsh/.zshrc). You can also edit the [Powerlevel10k prompt](.config/zsh/.p10k.zsh) and [Fastfetch layout](.config/fastfetch/config.jsonc).

</details>

<details>
	<summary><strong>Television + sesh</strong></summary>

The tmux prefix is `Ctrl+A`.

- `Cmd+S` in Ghostty or `prefix + s` opens the sesh picker with previews. With `separator_aware = true`, typing `my home` finds `My-home-config`.
- `prefix + %` splits the pane side by side. `prefix + "` stacks panes vertically.
- `prefix + S` opens Television’s SSH launcher to create or resume a host session.
- `prefix + t` shows the tmux clock.
- Television handles `Ctrl+T` for autocomplete, `Ctrl+R` for history and `f` for zoxide directories.

The Brewfile supplies the tools. My custom channels live in [the cable directory](.config/television/cable).

</details>

<details>
	<summary><strong>Ardia browser</strong></summary>

I use [Ardia](https://ardia.dev/) with a Catppuccin Mocha theme matched to my T3 Code setup. The sidebar hides while I read. I keep the browser controls at 110% and web pages at 100%.

![Ardia with the sidebar open on the Catppuccin homepage](.assets/ardia.png)

**⌘0** brings Ardia forward through Rift. **⌘E** opens the command bar, and **Ctrl+Tab** switches between recently used tabs. My optional macOS helper adds **Ctrl+J/K** for moving down and up through results.

![Ardia tab search filtering open tabs by Catppuccin](.assets/ardia-search.png)

Run `python3 browser/setup.py` from the repo root to restore the browser files. The [Ardia setup guide](browser/README.md) covers the profile colour, extensions, Vim shortcuts and YouTube Shorts filter.

</details>

<details>
	<summary><strong>My nvim configuration</strong></summary>

![My Neovim setup in 2022](.assets/nvim.png)

My Neovim config lives in its own repo: [`astronvim_jaczac`](https://github.com/Jac-Zac/astronvim_jaczac), built on top of [AstroNvim](https://github.com/AstroNvim/AstroNvim). The installer clones it with `./installer.sh -n`.

</details>

<details>
	<summary><strong>Zed</strong></summary>

> I also use [`Zed`](https://zed.dev) with vim mode, mostly for remote development over ssh and notebooks. The config is in [`.config/zed`](.config/zed) (settings, keymap and a task to preview Typst documents).

</details>

<details>
	<summary><strong>T3 Code</strong></summary>

> I use [`T3 Code`](https://t3.codes/) to work with coding agents.

[Watch the video on YouTube](https://www.youtube.com/watch?v=uLGxb4F3SyI).

![T3 Code on my desktop](.assets/t3-code.png)

</details>

<details>
	<summary><strong>rift (window manager)</strong></summary>

> [`rift`](https://github.com/acsandmann/rift) tiles windows and handles every hotkey itself (no skhd, no SIP changes). Config: [`.config/rift`](.config/rift).

- **Workspaces** — rift workspaces are virtual: each macOS desktop has nine of them (`01`–`09` in the bar). Switching is instant because nothing moves between macOS Spaces.
- **Main display — bsp.** Every new window splits the focused one exactly 50/50. Close one and its neighbour takes the space back. <kbd>cmd + shift + s</kbd> turns the current workspace into the strip.
- **Second display — the "strip".** When the laptop is connected to a monitor, the display without the menu bar (the laptop) always uses a niri-style scrolling layout: windows sit side by side as columns (one window fills the screen, two are half and half), and the strip scrolls sideways. <kbd>cmd + j/k</kbd> step through the columns and then on to the next workspace.
- **Trackpad** — a three-finger swipe moves between rift workspaces; in the strip it scrolls through the columns first, then carries on to the next workspace. Four fingers still move between macOS desktops.
- **Other layouts**, per workspace: master-stack (master half + the rest stacked evenly), floating, and back to bsp — see the keybinds below. The bar shows the current one next to the app name.
- **App rules** — Ghostty opens on `02`, T3 Code on `03` and Slack on `05`. Settings-like apps (System Settings, Finder, Mail, Calculator, Activity Monitor…) always float.
- **Mouse** — <kbd>alt</kbd> + drag moves a window; drop it on another to swap them. Resize by dragging window edges.
- **macOS desktops** — switch with <kbd>ctrl + ←/→</kbd> or a four-finger swipe.

The strip logic lives in [`rift/strip_key.sh`](.config/rift/strip_key.sh) (the keys) and [`sketchybar/helpers/rift.lua`](.config/sketchybar/helpers/rift.lua) (keeps the scrolling layout on the second display). The three-finger swipe needs macOS's own three-finger swipe turned off; `./installer.sh -p` does it.

</details>

<details>
	<summary><strong>SketchyBar</strong></summary>

![SketchyBar with Rift workspace 03 active, T3 Code and the bsp layout](.assets/sketchybar.png)

My [SketchyBar config](.config/sketchybar) is written in Lua. Click a Rift workspace to switch to it. The bar shows the front app and layout, battery, volume, Wi-Fi, keyboard layout, calendar and AI usage. See the [widget setup](.config/sketchybar/README.md).

</details>

## Installation :memo:

On an Apple silicon Mac, clone the repo and preview the files that would change.

```sh
git clone --depth=1 https://github.com/Jac-Zac/My-home-config.git
cd My-home-config
./installer.sh --dry-run
```

Run `./installer.sh` for the guided setup. It asks about Homebrew packages and apps, macOS preferences and Neovim separately. Open a new terminal afterwards.

| Command | What it does on macOS |
| --- | --- |
| `./installer.sh --dry-run` | Preview config files and the `~/.zprofile` link |
| `./installer.sh -r` | Restore the current checkout and sync plugins |
| `./installer.sh -u` | Pull with `--ff-only`, update Homebrew packages and restore the config |
| `./installer.sh -p` | Apply my macOS preferences |
| `./installer.sh -n` | Install or update my Neovim config |

The installer asks before copying config files and backs up replaced files with a timestamp. Set `DOTFILES_YES=1` to approve the copy in an unattended restore.

The full setup uses Homebrew to manage Rift, Borders and SketchyBar. It backs up
the legacy Rift agent outside LaunchAgents. Use `brew bundle check --global --no-upgrade`
to check dependencies. The Brewfile accepts system jq and existing Raycast and
ChatGPT applications. Machine-specific shortcuts belong in `~/.config/aliases/local.zsh`.

Config sync keeps your existing sesh and Zed settings, including SSH connections. Git reads shared
defaults from `~/.config/git/config`, which includes the untracked `~/.config/git/local`
for your name, email and personal overrides. Sync preserves your existing Git identity.
On macOS, the installer also installs a login agent that shares the shell's Claude,
Codex, T3 and npm paths with apps. Reopen already-running apps to pick up changes.


## Maintenance :gear:

- [`mole`](https://github.com/tw93/Mole) to clean up any junk that has built up.
- [`ncdu`](https://github.com/rofl0r/ncdu) / [`gdu`](https://github.com/dundee/gdu) to find large files and directories I can delete
- [`upterm`](https://upterm.dev/) for instant terminal sharing and pair programming
- [`sesh`](https://github.com/joshmedeski/sesh) to improve my tmux experience
- [`Television`](https://github.com/alexpasmantier/television) a fast, fuzzy picker for everything (including history with `Ctrl-r`)
- [`lazygit`](https://github.com/jesseduffield/lazygit) for git (`prefix + g` opens it in a tmux popup)

## Keybinds

All shortcuts, and how they change inside the scrolling strip, are in
**[docs/keybindings.md](docs/keybindings.md)**. The essentials:

| Keybind                             | Action                                                   |
| ----------------------------------- | -------------------------------------------------------- |
| <kbd>command + 1-9</kbd> / <kbd>j/k</kbd> | Workspace N / previous / next — <kbd>j/k</kbd> walk the columns first in the strip |
| <kbd>command + h/l</kbd>            | Focus window (or column) left / right                    |
| <kbd>command + shift + 1-9</kbd>    | Send window to workspace N                               |
| <kbd>command + shift + b / e / s / f</kbd>     | Layout: bsp / master-stack / scrolling / floating |
| <kbd>ctrl + ←/→</kbd>               | Previous / next macOS desktop                            |
| <kbd>command + shift + enter</kbd>  | Terminal (Ghostty)                                       |
| <kbd>prefix + s</kbd> (tmux, prefix <kbd>ctrl + a</kbd>) | Sesh session picker                 |

## HPC and remote Linux setup

Run in a small CPU allocation on a cluster, or on a Runpod CPU machine:

```bash
curl -fsSL https://raw.githubusercontent.com/Jac-Zac/My-home-config/master/HPC_config/bootstrap.sh | HPC_ROOT="$SCRATCH" bash
```

Use your assigned scratch path, or `/workspace` on Runpod after checking its persistent mount. 
Needs Git, curl, tar, xz, `sha256sum`, make, a C compiler and ncurses development headers; no root access. 
Installs missing uv/zsh under `~/.local` and configures scratch-backed caches without moving existing data.
A small hook in `~/.bash_profile` starts zsh automatically for interactive logins;
`~/.bashrc` is left untouched. Log out and back in afterward.

On Linux, `installer.sh` uses this same HPC setup, including for `--restore` and `--update`.

Change the storage root in `~/.config/shell/local.sh`. 
Shared exports are in `~/.config/shell/profile` (source it in batch jobs); interactive config stays in `~/.config/zsh/.zshrc`. 
Downloads/plugins are pinned; existing uv/zsh are reused. For an exact config revision, replace the final `bash` with `bash -s -- <commit>`. The bootstrap prints the commit it used.

## Other things 📚

For the README.md I took inspiration from [this repo](https://github.com/owl4ce/dotfiles), and for the bootstrap script I took inspiration from [this repo instead](https://github.com/natelandau/dotfiles).
I also have many aliases ([`.config/aliases/aliasrc`](.config/aliases/aliasrc)), for example if you write `intel` in front of any command it will run under Rosetta, and `ngshare <port>` exposes a local port through ngrok.

---

<h2 align="center" id="arch-linux">Arch Linux</h2>

<p align="center"><em>My old Arch Linux setup on a Raspberry Pi 4 with <a href="https://dwm.suckless.org/">dwm</a>, kept here for reference.</em></p>

![My Arch Linux desktop in 2022](.assets/Arch_rice.jpg)

The Linux installer now uses the [HPC setup](#hpc-and-remote-linux-setup).

---

### Problems ❌

If you run into any problems, feel free to open an issue. I’d be happy to hear how it works for you.
