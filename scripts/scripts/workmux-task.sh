#!/bin/bash
set -eu
read -r -p "New or existing sandbox task: " branch || exit 0
[[ -n "$branch" ]] || exit 0
exec "$HOME/.local/bin/wm-task" start "$branch" "${1:-codex}"
