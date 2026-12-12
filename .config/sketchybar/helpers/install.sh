#!/bin/bash
# Standalone setup, or just the build step after Homebrew Bundle.
set -euo pipefail
dir="$(cd "$(dirname "$0")" && pwd)"
if [[ $# == 0 ]]; then
  brew tap felixkratz/formulae
  brew trust --formula felixkratz/formulae/sketchybar
  brew install felixkratz/formulae/sketchybar lua
  [[ -x /usr/bin/jq ]] || brew install jq
  brew install --cask sf-symbols font-sf-pro font-sf-mono font-hack-nerd-font
fi

# SbarLua embeds Lua. Keep other versions available for rollback.
lua=/opt/homebrew/opt/lua/bin/lua
"$lua" -e 'assert(_VERSION == "Lua 5.5", "This SbarLua build requires Lua 5.5")'
rev=dba9cc421b868c918d5c23c408544a28aadf2f2f
module="$HOME/.local/share/sketchybar_lua/5.5"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
if [[ ! -f "$module/$rev" || ! -f "$module/sketchybar.so" ]]; then
  git init -q "$tmp/src"
  git -C "$tmp/src" fetch --quiet --depth=1 https://github.com/FelixKratz/SbarLua.git "$rev"
  git -C "$tmp/src" checkout --quiet --detach "$rev"
  make -j2 -C "$tmp/src" install INSTALL_DIR="$tmp/module"
  LUA_CPATH="$tmp/module/?.so" "$lua" -e 'assert(require("sketchybar").exec)'
  mkdir -p "$module"
  install -m 755 "$tmp/module/sketchybar.so" "$module/sketchybar.so"
  touch "$module/$rev"
fi
LUA_CPATH="$module/?.so" "$lua" -e 'assert(require("sketchybar").exec)'
if [[ ${1:-} == --module-only ]]; then exit 0; fi
make -C "$dir"
if [[ $# == 0 ]]; then
  bash "$dir/service.sh"
fi
