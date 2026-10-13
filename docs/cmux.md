# cmux experiment

Use cmux as a macOS-only AI-agent cockpit next to the existing Kitty/tmux setup.
Do not remove tmux: it remains the portable/remote/headless layer.

## Install

```bash
brew bundle --file ~/dotfiles/Brewfile
~/dotfiles/install.sh
```

This links:

- `~/.config/cmux/cmux.json` — cmux app settings, shortcuts, commands, notifications.
- `~/.config/ghostty/config` — terminal rendering config read by cmux.

Reload cmux config after edits:

```bash
cmux reload-config
```

## Trial workflow

Run these in cmux for 1–2 weeks:

- Pi / Codex / Claude / OpenCode agent sessions.
- Frontend tasks that need terminal + browser side by side.
- Local agent QA where notifications matter.

Keep using Kitty/tmux for:

- SSH/headless work.
- Existing `sesh` project switching.
- Mature tmux command palette scripts.

## Key mappings

The cmux config intentionally mirrors the most common Kitty→tmux muscle memory:

| Key | cmux action |
| --- | --- |
| `Cmd+T` | New surface/tab |
| `Cmd+W` | Close tab |
| `Cmd+E` | Split down |
| `Cmd+Shift+E` | Split right |
| `Cmd+H/J/K/L` | Focus split pane when terminal is focused |
| `Cmd+P` | Workspace switcher |
| `Cmd+Shift+P` | cmux Command Palette |
| `Cmd+I` | Notifications |
| `Cmd+Shift+U` | Jump to latest unread |

## Defaults for the agent workflow

- Workspace order is stable: notifications do not reshuffle the sidebar. Use `Cmd+Shift+U` to jump to the newest unread item.
- A first click on an inactive cmux window both activates it and focuses that pane.
- `Pi — new tab` and `OpenCode — new tab` in Command Palette always launch the agent in a dedicated tab, preserving the current shell, dev server, or test run.
- Ghostty scrollback is capped at 10 MB per terminal, which keeps multi-agent workspaces from accumulating excessive memory use.

## Agent notifications

cmux has native agent integrations enabled for Pi, Codex, Claude and Gemini.
OpenCode's cmux-status plugin is intentionally **not** part of this portable
cmux setup yet; enable and document it later only after its configuration has
been reviewed separately.

## Evaluation checklist

Keep cmux if it clearly improves at least two of these:

- Easier to notice which agent needs input.
- Faster switching between parallel agent tasks.
- Built-in browser reduces qutebrowser/yabai sidecar usage.
- Session restore works well enough for local agents.
- Sidebar git/ports/status metadata is useful.

Drop or keep as occasional tool if it mostly duplicates Kitty/tmux without reducing friction.
