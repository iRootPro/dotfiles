#!/usr/bin/env sh

THEME_FILE="${DOTFILES_THEME_DIR:-$HOME/.local/state/dotfiles/theme}/sketchybar.env"
[ -f "$THEME_FILE" ] && . "$THEME_FILE"

SKETCHYBAR_DIM="${SKETCHYBAR_DIM:-0xff6c7086}"
SKETCHYBAR_FG="${SKETCHYBAR_FG:-0xffcdd6f4}"

sketchybar --set "$NAME" \
  icon.color="$SKETCHYBAR_DIM" \
  label.color="$SKETCHYBAR_FG" \
  label="$(date '+%a %d %b %H:%M')"
