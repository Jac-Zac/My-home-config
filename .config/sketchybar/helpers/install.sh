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

# Build against the same Lua that runs sketchybarrc.
lua_prefix=/opt/homebrew/opt/lua
lua="$lua_prefix/bin/lua"
version=$("$lua" -E -e 'print(assert(_VERSION:match("^Lua (%d+%.%d+)$")))')
rev=dba9cc421b868c918d5c23c408544a28aadf2f2f
module="$HOME/.local/share/sketchybar_lua/$version"
check_module() {
  LUA_CPATH="$1/?.so" LUA_PATH= LUA_INIT= "$lua" -e 'assert(require("sketchybar").exec)'
}
if [[ ! -f "$module/$rev" || ! -f "$module/sketchybar.so" ]] || ! check_module "$module"; then
  mkdir -p "$module"
  tmp=$(mktemp -d "$module/.build.XXXXXX")
  trap 'rm -rf "$tmp"' EXIT
  git init -q "$tmp/src"
  git -C "$tmp/src" fetch --quiet --depth=1 https://github.com/FelixKratz/SbarLua.git "$rev"
  git -C "$tmp/src" checkout --quiet --detach "$rev"
  if ! cc -std=c99 -O3 -bundle -I"$lua_prefix/include/lua" "$tmp/src"/src/*.c \
      -L"$lua_prefix/lib" -llua -framework CoreFoundation -o "$tmp/sketchybar.so" \
      || ! check_module "$tmp"; then
    printf 'SbarLua could not be built and loaded with Lua %s.\n' "$version" >&2
    exit 1
  fi
  mv -f "$tmp/sketchybar.so" "$module/sketchybar.so"
  touch "$module/$rev"
fi
if [[ ${1:-} == --module-only ]]; then exit 0; fi
make -C "$dir"
if [[ $# == 0 ]]; then
  bash "$dir/service.sh"
fi
