#!/bin/sh
set -eu

set -- picker --icons --preview
base_config=${XDG_CONFIG_HOME:-$HOME/.config}/sesh/sesh.toml
ssh_sessions=$(tmux list-sessions -f '#{m/r:^ssh-[A-Za-z0-9_.-]+$,#{session_name}}' -F '#{session_name}') || exec sesh "$@"
if [ -z "$ssh_sessions" ] || [ ! -r "$base_config" ]; then
    exec sesh "$@"
fi

picker_config=$(mktemp "${base_config%/*}/.sesh-picker.XXXXXXXX") || exec sesh "$@"
trap 'rm -f "$picker_config"' EXIT

# Match the live session by name so sessions sharing its path keep their own icons.
{
    cat "$base_config"
    while IFS= read -r session; do
        printf '\n[[session]]\nname = "%s"\nicon = "󰒋"\n' "$session"
    done <<EOF
$ssh_sessions
EOF
} > "$picker_config"

sesh -C "$picker_config" "$@" --hide-duplicates
