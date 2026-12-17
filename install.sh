#!/bin/sh
# Symlink the packages into $HOME with GNU Stow (brew install stow).
#
#   ./install.sh            stow every package
#   ./install.sh tmux nvim  stow only these
#   ./install.sh -n         dry run: show what would change
#
# --no-folding links individual files, never whole directories, so files a
# tool writes next to them (caches, local secrets) stay out of this repo.
# Stow refuses to replace an existing real file: move it aside first.
set -eu
cd "$(dirname "$0")"
command -v stow >/dev/null || { echo 'Install GNU Stow first: brew install stow' >&2; exit 1; }
flags=''
if [ "${1-}" = -n ]; then flags='-n -v'; shift; fi
if [ $# -eq 0 ]; then set -- */; fi
for pkg do
    pkg=${pkg%/}
    echo "stow $pkg"
    # shellcheck disable=SC2086
    stow $flags --no-folding --target="$HOME" --restow "$pkg"
done
[ -e "$HOME/.gitconfig.local" ] || echo 'Note: create ~/.gitconfig.local with your [user] name and email.'
