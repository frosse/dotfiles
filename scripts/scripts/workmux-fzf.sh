#!/bin/bash
set -euo pipefail
export PATH="$PATH:$HOME/.local/bin:/opt/homebrew/bin"

action=${1:-}
case "$action" in
    open|remove|close) ;;
    *) printf 'Usage: %s {open|remove|close}\n' "${0##*/}" >&2; exit 2 ;;
esac

worktrees=$(workmux list --json | jq -r --arg action "$action" '
    .[] | select((.is_main | not) or $action == "open")
    | select($action != "close" or .is_open)
    | [.handle, .branch] | @tsv
')
[[ -n "$worktrees" ]] || exit 0
selection=$(printf '%s\n' "$worktrees" | fzf --delimiter=$'\t' --prompt="$action worktree > ") || exit 0
handle=${selection%%$'\t'*}
[[ -n "$handle" ]] || exit 0

if [[ "$action" == open ]] && worktree=$(workmux path -- "$handle"); then
    if "$HOME/.local/bin/wm-task" lookup "$worktree" >/dev/null; then
        exec workmux open --config "$HOME/.config/workmux/task.yaml" -- "$handle"
    fi
    if sandbox=$(cd "$worktree" && "$HOME/scripts/workmux-sbx-clone.sh" --name 2>/dev/null) &&
       sbx inspect "$sandbox" >/dev/null 2>&1; then
        exec workmux open --config "$HOME/.config/workmux/sbx-clone.yaml" -- "$handle"
    fi
fi

exec workmux "$action" -- "$handle"
