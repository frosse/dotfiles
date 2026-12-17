#!/bin/bash
set -euo pipefail
export PATH="$PATH:$HOME/.local/bin:/opt/homebrew/bin"

branches=$(git for-each-ref --format='%(if)%(symref)%(then)%(else)%(refname:short)%(end)' refs/heads refs/remotes)
base=$(printf '%s\n' "$branches" | sed '/^$/d' | fzf --prompt='Base branch > ') || exit 0
[[ -n "$base" ]] || exit 0
read -r -p "New branch name: " branch || exit 0
[[ -n "$branch" ]] || exit 0
exec workmux add --base "$base" -- "$branch"
