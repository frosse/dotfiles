#!/bin/bash
set -euo pipefail
export PATH="$PATH:$HOME/.local/bin:/opt/homebrew/bin"

read -r -p "Branch name: " branch || exit 0
[[ -n "$branch" ]] || exit 0
read -r -p "Agent prompt: " prompt || exit 0
[[ -n "$prompt" ]] || exit 0
exec workmux add --prompt="$prompt" -- "$branch"
