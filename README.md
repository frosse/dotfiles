# dotfiles

macOS configuration, managed with [GNU Stow](https://www.gnu.org/software/stow/).
Each top-level directory is a package that mirrors `$HOME`.

| Package | Installs |
|---|---|
| `zsh` | `~/.zshrc`, `~/.zprofile` (Oh My Zsh, fzf, zoxide, nvm, sdkman) |
| `tmux` | `~/.tmux.conf`, including the workmux menu (`prefix w`) |
| `git` | `~/.gitconfig`, global ignore files |
| `nvim` | `~/.config/nvim` (lazy.nvim) |
| `sesh` | `~/.config/sesh` |
| `workmux` | `~/.config/workmux` layouts |
| `scripts` | `~/scripts`, the workmux popup helpers |
| `wm-task` | `~/.local/bin/wm-task`, `wm-task-status` and their guest scripts in `~/.config/wm-task` |

## Install

    brew install stow
    ./install.sh -n     # dry run
    ./install.sh        # or: ./install.sh tmux nvim

Stow will not overwrite real files. Move an existing file aside, then run it again.

Git identity is kept out of the repo. Put it in `~/.gitconfig.local`:

    [user]
        name = Your Name
        email = you@example.com

## wm-task

`wm-task` starts Claude or Codex in a Docker Sandboxes (`sbx`) VM on its own workmux worktree.
`wm-task-status` relays the agent's status from the sandbox to the workmux dashboard. Data flows from the guest to the host only.
Per-project settings stay local and are ignored here: `~/.config/wm-task/projects.json`, plus the GitHub App key and id if you use one.
