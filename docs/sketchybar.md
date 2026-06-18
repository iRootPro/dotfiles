# SketchyBar

SketchyBar is the quiet desktop status line for this setup. It should stay
useful without becoming a second notification center.

## Layout

- Left: visible spaces and the current app.
- Center: empty, so the MacBook notch does not overlap content.
- Right: agent notification, clock, battery, and transient volume.

The bar is intentionally fixed black with no blur. Its height is `34`, and
`yabai` reserves the same top inset with `external_bar main:34:0`.

## Agent Notifications

The opencode/tmux integration uses SketchyBar as the primary notification
surface.

- `WAIT` stays visible while at least one opencode session is waiting for input.
- `DONE` is a short toast when work finishes.
- Normal working/idle state stays quiet.
- Clicking the agent item jumps to the waiting opencode session when there is a
  single waiting session.
- If there are multiple waiting sessions, the click opens the opencode session
  list instead.

The fallback tmux status indicator is disabled by default. Enable it only when
SketchyBar is unavailable:

```bash
export DOTFILES_AGENT_NOTIFY_TMUX_STATUS=1
```

## Volume And Battery

Volume is hidden during normal use. It appears briefly after volume changes, and
stays visible when muted, zero, or very low.

Battery is calm in normal state, changes color while charging, and warns at low
charge thresholds.

## Reload

Use the dotfiles reload path after editing SketchyBar, yabai, skhd, or theme
files:

```bash
dotfiles reload
```

Theme changes regenerate the SketchyBar runtime theme file:

```bash
dotfiles theme set kanagawa
dotfiles reload
```

Generated theme state lives at:

```bash
~/.local/state/dotfiles/theme/sketchybar.env
```

## Troubleshooting

Run the health checks first:

```bash
dotfiles doctor --summary
```

Useful direct checks:

```bash
sketchybar --query bar
sketchybar --query agent_notify
yabai -m config external_bar
launchctl print "gui/$(id -u)/homebrew.mxcl.sketchybar"
launchctl print "gui/$(id -u)/com.koekeishiya.skhd"
```

If the bar has stale content, reload it:

```bash
dotfiles reload
```

If skhd does not respond to reload, restart its launch agent:

```bash
launchctl kickstart -k "gui/$(id -u)/com.koekeishiya.skhd"
```
