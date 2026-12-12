#!/bin/bash
# Use one Homebrew service and keep its stock executable intact.
# https://github.com/FelixKratz/SketchyBar/pull/892
set -euo pipefail
prefix=$(brew --prefix sketchybar)
if [[ ${1:-} == --stock || $(sw_vers -productVersion) != 27.* ||
      $("$prefix/bin/sketchybar" --version) != sketchybar-v2.24.1 ]]; then
  exec brew services restart sketchybar
fi

# On macOS 27 the hidden native menu bar intercepts widget clicks. The
# patch lifts SketchyBar only while the native menu is hidden. Include the
# upstream JSON escaping fixes used by our Rift display queries.
base=4d9cd1e22da6c4fac519146e457d46b9005da9a5
fix=527f407d40f3364366e34914a4b5a1950ace1feb
dir="$HOME/.local/share/sketchybar/${base:0:8}-${fix:0:8}"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
if [[ ! -x "$dir/sketchybar" ]]; then
  git init -q "$tmp/src"
  (
    cd "$tmp/src"
    git fetch --quiet --depth=4 https://github.com/FelixKratz/SketchyBar.git "$base" "$fix"
    git checkout --quiet --detach "$base"
    git diff "$fix~3" "$fix" | git apply -
    case $(uname -m) in
      arm64) make -j2 arm64 ;;
      x86_64) make -j2 x86 ;;
    esac
    codesign --force -s - bin/sketchybar
    bin/sketchybar --version
    mkdir -p "$dir"
    install -m 755 bin/sketchybar "$dir/sketchybar"
  )
fi

# --file copies the service definition into LaunchAgents. A normal
# 'brew services restart sketchybar' restores the packaged version.
plist="$tmp/sh.brew.sketchybar.plist"
cp "$prefix/sh.brew.sketchybar.plist" "$plist"
/usr/libexec/PlistBuddy -c "Set :ProgramArguments:0 $dir/sketchybar" "$plist"
[[ $(plutil -extract ProgramArguments raw "$plist") == 1 ]]
plutil -lint "$plist"
if brew services restart sketchybar --file="$plist"; then
  # launchd can accept a job that exits before the configuration loads.
  for attempt in {1..20}; do
    if "$prefix/bin/sketchybar" --query widgets.battery 2>/dev/null |
        jq -e '.name == "widgets.battery"' >/dev/null 2>&1; then
      exit 0
    fi
    sleep 0.25
  done
fi
echo "SketchyBar did not load the widgets. Restoring the packaged service." >&2
brew services restart sketchybar
exit 1
