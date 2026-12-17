#!/bin/bash
set -euo pipefail
export PATH="$PATH:$HOME/.local/bin:/opt/homebrew/bin"

read -r -p "Task branch: " branch || exit 0
[[ -n "$branch" ]] || exit 0
exec workmux add --config "$HOME/.config/workmux/sbx-clone.yaml" -- "$branch"
