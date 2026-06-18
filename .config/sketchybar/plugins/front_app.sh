#!/usr/bin/env sh

THEME_FILE="${DOTFILES_THEME_DIR:-$HOME/.local/state/dotfiles/theme}/sketchybar.env"
[ -f "$THEME_FILE" ] && . "$THEME_FILE"

SKETCHYBAR_DIM="${SKETCHYBAR_DIM:-0xff6c7086}"
SKETCHYBAR_ACCENT="${SKETCHYBAR_ACCENT:-0xffcba6f7}"

app="${INFO:-}"
title=""

if command -v yabai >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
  focused="$(yabai -m query --windows --window 2>/dev/null || true)"
  if [ -n "$focused" ]; then
    app="$(printf '%s' "$focused" | jq -r '.app // empty' 2>/dev/null || true)"
    title="$(printf '%s' "$focused" | jq -r '.title // empty' 2>/dev/null || true)"
  fi
fi

[ -n "$app" ] || app="${INFO:-App}"

if [ -n "$title" ] && [ "$title" != "$app" ]; then
  label="$app · $title"
else
  label="$app"
fi

case "$app" in
  kitty|Alacritty|Terminal|iTerm2) icon="" ;;
  Arc|Safari|Firefox|Google\ Chrome) icon="󰖟" ;;
  Telegram) icon="" ;;
  Mail) icon="󰇮" ;;
  Finder) icon="󰀶" ;;
  *) icon="" ;;
esac

sketchybar --set "$NAME" \
  icon="$icon" \
  icon.color="$SKETCHYBAR_DIM" \
  label="$label" \
  label.color="$SKETCHYBAR_DIM"
