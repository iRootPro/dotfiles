#!/usr/bin/env sh

THEME_FILE="${DOTFILES_THEME_DIR:-$HOME/.local/state/dotfiles/theme}/sketchybar.env"
[ -f "$THEME_FILE" ] && . "$THEME_FILE"

SKETCHYBAR_DIM="0xff8a8a8a"
SKETCHYBAR_FG="0xffe7e7e7"

sketchybar --set "$NAME" \
  icon.color="$SKETCHYBAR_DIM" \
  label.color="$SKETCHYBAR_FG" \
  label="$(date '+%H:%M')"
