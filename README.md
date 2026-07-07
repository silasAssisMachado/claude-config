# claude-config

My portable Claude Code config. Sync across machines with [GNU Stow](https://www.gnu.org/software/stow/) + symlinks.

## What's here

```
claude-config/
├── claude/                    # stow package (target = $HOME)
│   └── .claude/
│       ├── settings.json          # permissions (auto mode), statusline, theme, plugins
│       ├── statusline-command.sh  # bottom bar: ctx window %, 5h + 7d rate-limit bars
│       └── skills/                # custom skills
└── .gitignore                 # blocks secrets + machine state
```

## Why Stow

Stow symlinks a package folder's contents into a target dir (`$HOME`).
Edit once in this repo, symlink does the rest — live, no copy step.
Add more packages later (`zsh/`, `git/`, `vim/`) in the same repo.

## New machine setup

```bash
# 1. install stow
sudo apt install stow            # debian/ubuntu/wsl
# brew install stow              # macos

# 2. clone
git clone git@github.com:<you>/claude-config.git ~/projects/claude-config
cd ~/projects/claude-config

# 3. symlink the claude package into $HOME
stow -t "$HOME" claude
```

Result: `~/.claude/settings.json` → symlink → `~/projects/claude-config/claude/.claude/settings.json`.

Verify:
```bash
ls -la ~/.claude/settings.json     # should show '-> .../claude-config/...'
```

If `~/.claude/settings.json` already exists as a real file, stow refuses to overwrite.
Back it up and retry:
```bash
mv ~/.claude/settings.json ~/.claude/settings.json.bak
stow -t "$HOME" claude
```

## Daily use

```bash
cd ~/projects/claude-config
git pull                 # get changes from another machine
# ...edit files (they're symlinked, so edits in ~/.claude work too)...
git add -A && git commit -m "update config" && git push
```

## Statusline

`statusline-command.sh` renders the bottom bar in the Claude Code TUI:
context-window usage %, plus 5-hour and 7-day rate-limit bars with reset countdowns.
Wired via `settings.json` → `"statusLine"`. Uses `node` (no `jq` needed).

## Remove symlinks

```bash
cd ~/projects/claude-config
stow -D -t "$HOME" claude
```

## What is NOT committed

Secrets (`.credentials.json`, `.claude.json`) and machine state (`history.jsonl`,
`projects/`, `sessions/`, `plugins/`, caches). See `.gitignore`.
Auth tokens live in `.credentials.json` — keep it local, never push.
