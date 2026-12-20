#!/usr/bin/env bash
# JacZac's dotfiles installer.
#   ./installer.sh            guided install (fresh machine)
#   ./installer.sh -r         restore config only (no packages)
#   ./installer.sh -u         update: git pull + sync config + plugins + packages
# Run ./installer.sh -h for all options. Safe to re-run: existing files that
# differ are backed up as <file>.before-<timestamp> before being replaced.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STAMP="$(date +%Y%m%d-%H%M%S)-$$"
OS="$(uname)"

############################
#      Set echo Colors     #
############################

red=$(tput setaf 1 2>/dev/null || true)
green=$(tput setaf 2 2>/dev/null || true)
yellow=$(tput setaf 3 2>/dev/null || true)
reset=$(tput sgr0 2>/dev/null || true)
bold=$(tput bold 2>/dev/null || true)

############################
#     General functions    #
############################

_info_() { echo "${bold}==> $*${reset}"; }
_ok_() { echo "${green}$*${reset}"; }
_warn_() { echo "${yellow}$*${reset}" >&2; }
_die_() { echo "${red}$*${reset}" >&2; exit 1; }

_seekConfirmation_() {
  echo "${bold}$*${reset}"
  while true; do
    read -r -p " (y/n) " yn || return 1
    case $yn in
      [Yy]*) return 0 ;;
      [Nn]*) return 1 ;;
      *) echo "Please answer yes or no" ;;
    esac
  done
}

# Clone a repo, or fast-forward it if it is already there
_gitSync_() {
  local url=$1 dest=$2
  if [ -d "$dest/.git" ]; then
    git -C "$dest" pull --ff-only --quiet
  else
    git clone --depth=1 --quiet "$url" "$dest"
  fi
}

# Symlink $2 -> $1, backing up whatever real file was there
_link_() {
  local target=$1 link=$2
  if [ -L "$link" ] && [ "$(readlink "$link")" = "$target" ]; then return 0; fi
  if [ -e "$link" ] || [ -L "$link" ]; then
    mv "$link" "$link.before-$STAMP"
    _warn_ "Backed up $link -> $link.before-$STAMP"
  fi
  ln -s "$target" "$link"
}

############################
#       Help Texts         #
############################

_usage_() {
  cat <<EOF
Usage: ./installer.sh [option]

  No option           Guided setup on macOS, HPC setup on Linux
  -d, --dry-run       Preview macOS config files and the ~/.zprofile link only
  -r, --restore       Restore config and sync plugins without installing Brew packages
  -u, --update        Pull changes and restore. On macOS also upgrade Homebrew packages
  -n, --nvim          Install or update my Neovim configuration
  -p, --preferences   Apply macOS preferences after confirmation
  -h, --help          Show this help

On macOS, replaced config files get a .before-<timestamp> backup.
Set DOTFILES_YES=1 to approve config copies non-interactively.
Linux restore and update run HPC_config/setup.sh and install missing uv/zsh.
EOF
}

############################
#          Config          #
############################

# Use one checked manifest for preview and copy. Preserve non-executable
# permission bits (e.g. a private htop config) and existing Zed connections.
_syncConfig_() (
  local mode=${1:-apply} file changes profile link identity key value needs_link=0
  local config="$HOME/.config" source="$REPO/.config"
  profile="$config/shell/profile"
  link="$HOME/.zprofile"
  identity="$config/git/local"
  manifest=$(mktemp)
  trap 'rm -f "$manifest"' EXIT
  local paths=(.) profile_tracked=0 picker_tracked=0 modes=
  for file in zed/settings.json sesh/sesh.toml; do
    if [ -e "$config/$file" ] || [ -L "$config/$file" ]; then
      paths+=(":(exclude)$file")
      _info_ "Keeping existing $config/$file"
    fi
  done
  git -C "$source" ls-files -z -- "${paths[@]}" > "$manifest" || return $?
  [ -s "$manifest" ] || _die_ "No tracked configuration files found"
  while IFS= read -r -d '' file; do
    [ -f "$source/$file" ] || _die_ "Missing tracked file: $file"
    case "$file" in
      shell/profile) profile_tracked=1 ;;
      tmux/scripts/sesh-picker.sh) picker_tracked=1 ;;
    esac
    # Apple's rsync does not report --executability in itemized dry runs.
    if [[ -f "$config/$file" && ( ( -x "$source/$file" && ! -x "$config/$file" ) ||
                                  ( ! -x "$source/$file" && -x "$config/$file" ) ) ]]; then
      modes="$modes $file"
    fi
  done < "$manifest"
  [ "$profile_tracked" = 1 ] || _die_ "Missing tracked shell profile"
  if [ -f "$source/tmux/tmux.conf" ] && [ "$picker_tracked" != 1 ]; then
    _die_ "Missing tracked sesh picker"
  fi
  local args=(-lc --executability --from0 --files-from="$manifest")
  changes=$(rsync "${args[@]}" -i -n "$source/" "$config/") || return $?
  # Without -t, openrsync still reports timestamps it will never change.
  changes=$(printf '%s\n' "$changes" | sed '/^\.f\.\.T\.\.\.\. /d')
  if [ -n "$modes" ]; then changes="$changes"$'\n'"Update executable bits:$modes"; fi
  if [ ! -L "$link" ] || [ "$(readlink "$link")" != "$profile" ]; then
    needs_link=1
    _info_ "Link $link to $profile"
  fi
  if [ -n "$changes" ]; then
    _info_ "Config changes in $config"
    local entry path
    while IFS= read -r entry; do
      case "$entry" in
        ?[fdL]???????\ *)
          path=${entry#* }
          if [ -e "$config/$path" ] || [ -L "$config/$path" ]; then
            echo "  Update  $path"
          else
            echo "  Add     $path"
          fi
          ;;
        ?*) echo "  $entry" ;;
      esac
    done <<< "$changes"
  fi
  if [ -z "$changes" ] && [ "$needs_link" = 0 ]; then
    _ok_ "Config already up to date"
  fi
  if [ "$mode" = preview ]; then return 0; fi
  if [ -n "$changes" ] || [ "$needs_link" = 1 ]; then
    if [ "${DOTFILES_YES:-}" != 1 ] && ! _seekConfirmation_ "Apply config changes and back up replaced files?"; then
      _warn_ "Config sync cancelled"
      return 1
    fi
  fi

  mkdir -p "$config" "$HOME/.cache/zsh" "$HOME/.cache/wget"
  if [ -n "$changes" ]; then
    # Preserve the active identity before the profile selects git/config.
    for key in user.name user.email; do
      value=$(git config --global --get "$key" || true)
      if [ -n "$value" ] && ! git config --file "$identity" --get "$key" >/dev/null 2>&1; then
        mkdir -p "$config/git"
        (umask 077; git config --file "$identity" "$key" "$value") || return $?
      fi
    done
    # Prepare the matching module before a running bar can reload its config.
    if [ -f "$source/sketchybar/helpers/install.sh" ] && command -v sketchybar >/dev/null; then
      bash "$source/sketchybar/helpers/install.sh" --module-only || return $?
    fi
    rsync "${args[@]}" --backup --suffix=".before-$STAMP" "$source/" "$config/" || return $?
    _ok_ "Config synced (backup suffix .before-$STAMP)"
  fi
  [ -f "$profile" ] || _die_ "Restore failed: missing $profile"
  _link_ "$profile" "$link"
)

# Login apps need the same paths as terminal shells.
_appEnvironment_() {
  local label=com.jaczac.shell.environment
  local plist="$HOME/Library/LaunchAgents/$label.plist"
  mkdir -p "$HOME/Library/LaunchAgents"
  if [ -f "$plist" ] && ! cmp -s "$REPO/launchd/$label.plist" "$plist"; then
    cp "$plist" "$plist.before-$STAMP"
  fi
  cp "$REPO/launchd/$label.plist" "$plist" || return $?
  launchctl bootout "gui/$(id -u)/$label" 2>/dev/null || true
  launchctl bootstrap "gui/$(id -u)" "$plist" || return $?
  _info_ "Reopen existing apps to use the updated paths"
}

# zsh plugins, prompt and tmux plugin manager
_shellPlugins_() {
  _info_ "Installing / updating shell plugins"
  mkdir -p "$HOME/.config/shell" "$HOME/.config/tmux/plugins"
  _gitSync_ https://github.com/zsh-users/zsh-autosuggestions.git "$HOME/.config/shell/zsh-autosuggestions"
  _gitSync_ https://github.com/zdharma-continuum/fast-syntax-highlighting.git "$HOME/.config/shell/fast-syntax-highlighting"
  _gitSync_ https://github.com/romkatv/powerlevel10k.git "$HOME/.config/shell/powerlevel10k"
  _gitSync_ https://github.com/tmux-plugins/tpm "$HOME/.config/tmux/plugins/tpm"

  local tpm="$HOME/.config/tmux/plugins/tpm/bin"
  if command -v tmux >/dev/null && [ -x "$tpm/install_plugins" ]; then
    "$tpm/install_plugins"
    "$tpm/update_plugins" all
  fi
}

_shellConfig_() {
  if [ "$OS" != "Darwin" ]; then
    bash "$REPO/HPC_config/setup.sh"
    return $?
  fi
  _syncConfig_
  _appEnvironment_
  _shellPlugins_
  if [ "$(basename "${SHELL:-}")" != "zsh" ] && command -v zsh >/dev/null; then
    _info_ "Changing default shell to zsh"
    chsh -s "$(command -v zsh)" || _warn_ "chsh failed, run: chsh -s $(command -v zsh)"
  fi
}

############################
#       macOS install      #
############################

_commandLineTools_() {
  _info_ "Checking for Command Line Tools"
  if xcode-select --print-path &>/dev/null; then
    _ok_ "Command Line Tools installed"
    return
  fi
  xcode-select --install >/dev/null 2>&1
  until xcode-select --print-path &>/dev/null; do sleep 5; done
  _ok_ "Command Line Tools installed"
}

_brewInstallation_() {
  _info_ "Checking for Homebrew"
  if ! command -v brew >/dev/null; then
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" \
      || _die_ "Homebrew installation failed"
  fi
  # A fresh install is not on PATH yet in this shell
  [ -x /opt/homebrew/bin/brew ] && eval "$(/opt/homebrew/bin/brew shellenv)"
  [ -x /usr/local/bin/brew ] && eval "$(/usr/local/bin/brew shellenv)"
  command -v brew >/dev/null || _die_ "brew not found on PATH"
  brew update
  _ok_ "Homebrew ready"
}

_packagesInstallation_() {
  _info_ "Installing Brewfile packages (this takes a while)"
  # Limit trust to the packages this config actually loads.
  brew trust --formula acsandmann/tap/rift felixkratz/formulae/{borders,sketchybar} \
    anomalyco/tap/opencode-v2 teamookla/speedtest/speedtest oven-sh/bun/bun
  brew trust --cask owenthereal/upterm/upterm
  brew bundle install --no-upgrade --file="$REPO/.config/brewfile/Brewfile"
}

_startServices_() {
  _info_ "Starting Rift, Borders and SketchyBar"
  local domain="gui/$(id -u)" old=git.acsandmann.rift
  local plist="$HOME/Library/LaunchAgents/$old.plist"
  # Retire only the obsolete agent. Keep its definition and all logs.
  if launchctl print "$domain/$old" >/dev/null 2>&1; then
    launchctl bootout "$domain/$old"
  fi
  if [ -f "$plist" ]; then
    mkdir -p "$HOME/.local/state/home-config"
    mv "$plist" "$HOME/.local/state/home-config/$old.$STAMP.plist"
  fi
  brew services start rift
  brew services start borders
  bash "$HOME/.config/sketchybar/helpers/service.sh"
  _warn_ "Grant Accessibility permissions to Rift in System Settings if asked"
}

_macSystemPrefs_() {
  [ "$OS" = "Darwin" ] || { _warn_ "macOS preferences only apply on macOS"; return 0; }
  _seekConfirmation_ "Apply my keyboard, Dock, trackpad, Finder and screenshot settings and restart Dock, Finder and SystemUIServer?" || return 0

  if _seekConfirmation_ "Change the computer name and host names?"; then
    sudo -v
    read -r -p "What would you like the name to be? " COMPUTER_NAME
    sudo scutil --set ComputerName "${COMPUTER_NAME}"
    sudo scutil --set HostName "${COMPUTER_NAME}"
    sudo scutil --set LocalHostName "${COMPUTER_NAME}"
    sudo defaults write /Library/Preferences/SystemConfiguration/com.apple.smb.server NetBIOSName -string "${COMPUTER_NAME}"
  fi

  echo "Configuring keyboard repeat..."
  defaults write -g KeyRepeat -int 1
  defaults write -g InitialKeyRepeat -int 15

  echo "Configuring Dock..."
  defaults write com.apple.dock autohide-delay -float 0
  defaults write com.apple.dock autohide-time-modifier -float 0
  defaults write com.apple.dock autohide -bool true
  defaults write com.apple.dock static-only -bool true
  # Keep desktops in a fixed order
  defaults write com.apple.dock mru-spaces -bool false

  echo "Configuring trackpad swipes (3 fingers = rift, 4 fingers = macOS desktops)..."
  # rift's workspace / column swipe uses 3 fingers, so macOS must not:
  # System Settings > Trackpad > More Gestures > "Swipe between full-screen
  # applications" = four fingers. Written to the built-in and Bluetooth
  # trackpad domains and the per-host keys System Settings reads.
  for domain in com.apple.AppleMultitouchTrackpad com.apple.driver.AppleBluetoothMultitouch.trackpad; do
    defaults write "$domain" TrackpadThreeFingerHorizSwipeGesture -int 0
    defaults write "$domain" TrackpadFourFingerHorizSwipeGesture -int 2
  done
  defaults -currentHost write -g com.apple.trackpad.threeFingerHorizSwipeGesture -int 0
  defaults -currentHost write -g com.apple.trackpad.fourFingerHorizSwipeGesture -int 2
  _warn_ "Trackpad swipes apply after logging out and back in"

  echo "Configuring desktop switching (ctrl + left / right)..."
  defaults write com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add 79 \
    '{enabled = 1; value = {parameters = (65535, 123, 8650752); type = standard;};}'
  defaults write com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add 81 \
    '{enabled = 1; value = {parameters = (65535, 124, 8650752); type = standard;};}'
  /System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings -u
  _warn_ "If ctrl + left/right don't switch desktops, re-tick 'Move left/right a space' in System Settings > Keyboard > Keyboard Shortcuts > Mission Control"

  echo "Configuring Finder..."
  # Avoid creating .DS_Store files on network or USB volumes
  defaults write com.apple.desktopservices DSDontWriteNetworkStores -bool true
  defaults write com.apple.desktopservices DSDontWriteUSBStores -bool true
  defaults write com.apple.finder DisableAllAnimations -bool true

  # Reduce Motion: desktop-switch slide becomes a fast fade and lowers
  # WindowServer work. Personal preference.
  # echo "Enabling Reduce Motion..."
  # defaults write com.apple.universalaccess reduceMotion -bool true

  echo "Configuring screenshot settings..."
  defaults write com.apple.screencapture type -string "png"
  defaults write com.apple.screencapture location -string "${HOME}/Downloads"

  echo "Restarting affected applications..."
  killall Dock Finder SystemUIServer 2>/dev/null || true

  _ok_ "macOS system preferences configuration complete!"
}

_nvim_() {
  _info_ "Installing nvim configuration"
  if [ -d "$HOME/.config/nvim/.git" ] && [ -n "$(git -C "$HOME/.config/nvim" status --porcelain)" ]; then
    _warn_ "Skipping Neovim because its checkout has local changes"
    return 0
  fi
  _gitSync_ https://github.com/Jac-Zac/astronvim_jaczac "$HOME/.config/nvim"
  command -v nvim >/dev/null && nvim --headless "+Lazy! sync" +qa
  _ok_ "nvim configuration ready"
}

############################
#          Update          #
############################

_update_() {
  _info_ "Pulling latest configuration"
  git -C "$REPO" pull --ff-only
  if [ "$OS" != "Darwin" ]; then
    _shellConfig_
    _ok_ "HPC configuration updated"
    return 0
  fi
  brew update
  _packagesInstallation_
  brew upgrade
  _shellConfig_
  bash "$HOME/.config/sketchybar/helpers/install.sh" --build-only
  if [ -d "$HOME/.config/nvim/.git" ]; then _nvim_; fi
  _ok_ "Configuration and packages updated"
}

####################################
#          Main function           #
####################################

_mainScript_() {
  _info_ "Welcome to JacZac's dotfiles"

  if [ "$OS" = "Darwin" ]; then
    _commandLineTools_
    local full=0
    if _seekConfirmation_ "Install Homebrew packages and apps, then start Rift, Borders and SketchyBar?"; then
      full=1
      _brewInstallation_
      _packagesInstallation_
    fi
    _shellConfig_
    if [ "$full" = 1 ]; then
      bash "$HOME/.config/sketchybar/helpers/install.sh" --build-only
      _startServices_
    fi
    _macSystemPrefs_
  else
    _shellConfig_
    return $?
  fi

  if _seekConfirmation_ "Install or update my Neovim configuration?"; then _nvim_; fi
  _ok_ "Selected steps completed. Open a new terminal to load the configuration."
}

############################
#         Get flags        #
############################

if [ "${BASH_SOURCE[0]}" != "$0" ]; then return 0; fi
if [ "$#" -gt 1 ]; then _die_ "Choose one option at a time. Run ./installer.sh --help for usage."; fi

case "${1:-}" in
  "") _mainScript_ ;;
  -h | --help) _usage_ ;;
  -d | --dry-run)
    [ "$OS" = Darwin ] || _die_ "Config preview is available only on macOS"
    _syncConfig_ preview
    ;;
  -u | --update) _update_ ;;
  -r | --restore) _shellConfig_ ;;
  -n | --nvim) _nvim_ ;;
  -p | --preferences) _macSystemPrefs_ ;;
  *) _usage_ >&2; _die_ "invalid option: '$1'" ;;
esac
