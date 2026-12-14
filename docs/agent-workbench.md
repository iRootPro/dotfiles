# Agent workbench: Kitty + tmux + workmux

Portable macOS/Linux workflow for two or three concurrent coding agents.

```text
Kitty OS window
└── tmux session (one project)
    └── agent-* window (one task/worktree)
        ├── Pi, Codex, Claude, or OpenCode
        └── shell for review, tests, and logs
```

## Responsibilities

- **Kitty** is the outer terminal. Its startup wrapper attaches to the persistent
  `workspace` tmux session; use `TMUX_DEFAULT_SESSION` to change that name.
- **tmux** owns sessions, windows, panes, clipboard integration, and portable
  keybindings.
- **sesh** opens or changes project sessions (`t` in Fish).
- **workmux** creates a Git worktree and one tmux window per agent task. The
  global defaults start Pi in the first pane and leave a shell in the second.

## First-time setup

```bash
cd ~/dotfiles
./install.sh --dry-run
./install.sh
```

For Pi, use the [Pi restore instructions](../pi.md#установка--восстановление).
The extension in this repository reports `waiting` when the questionnaire
or permission extension signals that it needs user input; otherwise it tracks
activity and completion.

For other agents, run `workmux setup --hooks` interactively and accept only
the integrations you need. Decline any offer to replace the Pi extension if
you want to keep its waiting status support.

Reload a running tmux server after installation:

```bash
dotfiles tmux reload
```

## Daily workflow

Start Kitty normally, then select a project session with `t` (`sesh connect`).
`Cmd+Shift+N` first asks which mode to use:

- **Quick review** starts Pi or Codex in a new tmux window inside the current
  checkout, without a worktree. Pi is limited to `read`, `grep`, `find`, and
  `ls`; Codex uses the `read-only` sandbox.
- **Isolated task** creates a worktree for edits or parallel implementation.

The isolated workflow is:

```bash
# Default agent: Pi
wm add docs-runbook -p 'Document the router backup process and validate links.'

# Use another supported agent for this task
wm add ui-audit -a codex -p 'Audit the settings page and propose focused fixes.'

wm list
wm status
```

This creates a branch/worktree next to the main repository and an
`agent-<task>` tmux window. Review changes and run tests before integrating:

```bash
wm merge docs-runbook
# Or after a PR is merged:
wm remove docs-runbook
```

## Agent Center hotkeys

| Hotkey | Action |
| --- | --- |
| `Cmd+Shift+N` | Popup wizard: choose a read-only Quick review in the current project or an isolated worktree task, then select the agent and describe work |
| `Cmd+Shift+A` | Open Agent Center (workmux dashboard) |
| `Cmd+Shift+G` | Jump to the latest completed or waiting agent |

Inside tmux the equivalents are `prefix Ctrl+A`, `prefix M`, and `prefix G`.
Russian-layout aliases `prefix Ь` and `prefix П` mirror `M` and `G`.

## Verify the setup

From a project checkout inside tmux, run:

```bash
tmux -V
infocmp tmux-256color
workmux --version
workmux status
dotfiles doctor --summary
```

Press `prefix M` to confirm that the dashboard opens. After a tracked agent
finishes or asks for input, `prefix G` should switch to its window.

## Project-specific setup

Do not put generic `post_create`, `.env` copying, dev-server commands, or cache
symlinks in the global workmux config. Those settings vary by project and can
leak secrets or create port conflicts. Add a reviewed `.workmux.yaml` only to
the project that needs it:

```yaml
panes:
  - command: <agent>
    focus: true
  - command: npm test -- --watch
    split: horizontal
```

Worktrees isolate working directories and indexes, not secrets, Docker, ports,
package registries, migrations, or external APIs. Give concurrent agents
non-overlapping ownership.

## Compatibility

- Outside tmux, Kitty uses `xterm-kitty`; inside, panes use `tmux-256color`.
- On SSH hosts, attach to remote tmux and install `tmux-256color` terminfo if
  necessary—do not force `TERM` by hand.
- Clipboard uses `set-clipboard external` so arbitrary pane programs cannot
  silently set the system clipboard through tmux.

Useful sources: [tmux FAQ](https://github.com/tmux/tmux/wiki/FAQ),
[Kitty FAQ](https://sw.kovidgoyal.net/kitty/faq/), and
[workmux documentation](https://workmux.raine.dev/).
