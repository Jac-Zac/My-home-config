# sketchybar

A Lua ([SbarLua](https://github.com/FelixKratz/SbarLua)) config for [SketchyBar](https://felixkratz.github.io/SketchyBar): a full-width top bar with dark, click-to-open popups.

## Full install

On a fresh Mac (Apple silicon, macOS 14+):

1. **Homebrew** — https://brew.sh
2. **Xcode Command Line Tools** (the helpers are small Swift/C programs):
   ```sh
   xcode-select --install
   ```
3. Run `./installer.sh` from the dotfiles checkout and select the full setup.
   For a standalone install, copy just `.config/sketchybar` to `~/.config/sketchybar`
   and run `bash ~/.config/sketchybar/helpers/install.sh`.
4. The helper installer pairs Lua 5.5 with a pinned SbarLua build, compiles
   the native helpers and starts the Homebrew service.
5. **Hide the macOS menu bar** — System Settings → Control Center →
   *Automatically hide and show the menu bar* → **Always**.
6. **One-time permissions** (macOS asks the first time you use each):
   - **Calendars** — open the calendar popup and allow `sketchybar`.
   - **Wi-Fi name** — macOS hides it from scripts; to mark the current
     network run `sudo ipconfig setverbose 1` (or create a Shortcut named
     *SketchyBar Wi-Fi* that returns the network name).
   - **Bluetooth** — the Control Center toggle.

Re-run `bash ~/.config/sketchybar/helpers/doctor.sh` any time something
looks off.

### Widget clicks on macOS 27

On macOS 27 with SketchyBar 2.24.1, the hidden system menu can intercept
clicks. [The service script](helpers/service.sh) builds a pinned copy with
[the proposed upstream fix](https://github.com/FelixKratz/SketchyBar/pull/892).
The bar sits above the hidden menu and yields when the system menu opens.
The Homebrew executable stays intact. Both modes use the same service label.

- To apply the fix, run `bash ~/.config/sketchybar/helpers/service.sh`.
- To restore the packaged build, run `brew services restart sketchybar`.
- On a different version, the script selects the packaged build automatically.

A new executable may need fresh Calendar and Bluetooth permissions. Open
the calendar and volume widgets after unlocking. The calendar popup links
to Privacy & Security if access is denied.

### Optional

- **Live Claude usage** — Claude Code passes its current rate limits to a
  statusline script on every update. Add to Claude's `settings.json` (in `$CLAUDE_CONFIG_DIR`, default `~/.claude`):
  ```json
  "statusLine": { "type": "command", "command": "~/.config/sketchybar/helpers/claude_statusline.lua" }
  ```
  (it also shows `ctx · 5h · wk` in Claude Code). This is optional: the bar
  also polls the CLIs' OAuth usage endpoints every 5 min. A failed pull keeps
  the last good snapshot (the popup shows its age; after 30 min the number is
  prefixed with `~`); local history is never scraped.
- **Calendar** — events come from every account in System Settings →
  Internet Accounts (Google, iCloud, Exchange…), i.e. whatever Calendar.app
  or Notion Calendar shows. *Calendar ↗* opens Notion Calendar, or
  Calendar.app if it isn't installed.
- [rift](https://github.com/acsandmann/rift) — workspace indicators + layout; click a workspace to switch to it.
- Claude Code, Codex, Tailscale — their parts hide when not installed.

## What's in the bar

**Left:** pixel cat (system stats, power actions) · spaces · front app · app menus

**Right:** next meeting (shows up 30 min before) · Claude / Codex usage ·
keyboard layout · Control Center (Wi-Fi, Bluetooth, Focus, brightness,
keyboard light, sound) · volume + outputs · Wi-Fi + saved networks + Tailscale ·
battery · date/time + calendar

Click a cell to open its popup; click it again or anywhere else to close.

### The cat

The Apple logo is a pixel cat that reacts to CPU load (checked every 5s):

| CPU | Cat | Colour |
|---|---|---|
| under 50% | sits and bats a ball; sleeps after 2 min of quiet | white |
| 50–80% | strolls | soft pink |
| 80–95% | walks fast | pink |
| 95%+ | sprints | lilac |

Walking speeds up with load. Memory at 85%+ turns a walking cat at least pink.
The cat pauses while the Mac sleeps. Tweak it in `helpers/cat.lua`: `REST`, the
`STAGES` table, `SLOW`/`FAST` speeds and the sleep delay in `MOODS`. The theme is
Catppuccin Mocha (`colors.lua`).

## Configure

`settings.lua`:

| Setting | Meaning |
|---|---|
| `calendars` | limit the calendar to these calendar names (as in Calendar.app); empty = all |
| `t3_activity` | Show the optional local T3 activity widget (off by default) |
| `calendar_app` | app opened by *Calendar ↗* (default Notion Calendar) |
| `next_event_minutes` | how early the next meeting appears (0 = only while it runs) |

Keep personal choices out of the repo in `settings.local.lua` (git-ignored);
it returns only the keys you change:

```lua
return { calendars = { "Work", "Holidays in Italy" }, calendar_app = "Calendar" }
```

Fonts are in `helpers/default_font.lua`, colors in `colors.lua`. Reload with
`sketchybar --reload`.

## How it fits together

- `items/` — one file per widget; `helpers/popup.lua` builds every popup
  (one grid, batched updates, rows created when each popup is first opened).
- `helpers/` — small native helpers (calendar, audio, keyboard, Control
  Center, click-away, calendar grid) rebuilt in the background when changed
  (the bar reloads after a successful build), and
  the Claude/Codex usage reader.
- Updates are event-driven where macOS offers events; the few timers are
  cheap (clock 30s, Wi-Fi 60s, Claude/Codex usage 5 min, battery/volume 2 min);
  popups read their data only when opened. Usage pulls are two small GETs per
  tick, independently per provider; cached values render before network
  replies arrive, and unchanged caches skip the reader entirely.

Logs: `/opt/homebrew/var/log/sketchybar/sketchybar.out.log`.

## Credits

[SketchyBar](https://felixkratz.github.io/SketchyBar) and
[SbarLua](https://github.com/FelixKratz/SbarLua) by Felix Kratz;
[sketchybar-island](https://github.com/garamnohhh/sketchybar-island) for the
popup design, agent-usage idea and the `audio`/`events` helpers;
[Nerd Fonts](https://www.nerdfonts.com).

## License

MIT — see [LICENSE](LICENSE).
