#!/bin/sh
set -eu

host=${1:?Expected an SSH host alias}
case "$host" in
    -*|*[!a-zA-Z0-9_.-]*)
        printf 'Invalid SSH host alias: %s\n' "$host" >&2
        exit 1
        ;;
esac

command="exec ssh -- '$host'"
session="ssh-$host"
# Reuse sessions made by older configs only if they target this same host.
legacy=$(printf '%s' "$session" | tr '.' '_')
if [ "$legacy" != "$session" ] && ! tmux has-session -t "=$session" 2>/dev/null &&
    [ "$(tmux show-options -qv -t "=$legacy" default-command 2>/dev/null || true)" = "$command" ]; then
    session=$legacy
fi

if tmux has-session -t "=$session" 2>/dev/null; then
    target=$(tmux display-message -p -t "=$session:" '#{session_id}')
    # Avoid reusing an unrelated session with the same name.
    if [ "$(tmux show-options -qv -t "$target" default-command)" != "$command" ]; then
        printf 'Session %s already exists with a different command.\n' "$session" >&2
        exit 1
    fi
else
    target=$(tmux new-session -d -P -F '#{session_id}' -s "$session" -n "$host" "$command")
    tmux set-option -t "$target" default-command "$command"
fi

tmux switch-client -c "${TMUX_SSH_CLIENT:?Expected the SSH picker client}" -t "$target"
