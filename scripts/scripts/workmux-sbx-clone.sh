#!/bin/bash
set -euo pipefail
export PATH="$PATH:$HOME/.local/bin:/opt/homebrew/bin"

main_checkout=$(git worktree list --porcelain | sed -n '1s/^worktree //p')
branch=$(git branch --show-current)
if [[ -z "$branch" ]]; then
    printf 'Check out a task branch before starting its sandbox.\n' >&2
    exit 1
fi

slug=$(printf '%s' "$branch" | LC_ALL=C tr '[:upper:]' '[:lower:]' | LC_ALL=C sed 's/[^a-z0-9]/-/g' | cut -c1-32)
task_id=$(printf '%s\n' "$main_checkout" "$branch" | git hash-object --stdin)
sandbox="wm-${slug}-${task_id:0:12}"

if [[ ${1:-} == --name ]]; then
    printf '%s\n' "$sandbox"
    exit 0
fi

if ! sbx inspect "$sandbox" >/dev/null 2>&1; then
    sbx create --clone --name "$sandbox" codex "$main_checkout"
fi

# Retry branch setup if a previous launch stopped after creating the sandbox.
sbx exec --no-progress "$sandbox" sh -ec '
    if ! git show-ref --verify --quiet "refs/heads/$1"; then
        git fetch /run/sandbox/source "refs/heads/$1"
        git switch -c "$1" FETCH_HEAD
    fi
' sh "$branch"

printf '\nSandbox: %s\nFetch commits from the host pane with: git fetch sandbox-%s\n\n' "$sandbox" "$sandbox"
exec sbx run --name "$sandbox"
