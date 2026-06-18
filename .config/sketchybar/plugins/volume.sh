#!/usr/bin/env sh

THEME_FILE="${DOTFILES_THEME_DIR:-$HOME/.local/state/dotfiles/theme}/sketchybar.env"
[ -f "$THEME_FILE" ] && . "$THEME_FILE"

SKETCHYBAR_DIM="0xff8a8a8a"
SKETCHYBAR_FG="0xffe7e7e7"

VOLUME="${INFO:-}"
[ -n "$VOLUME" ] || VOLUME="$(osascript -e 'output volume of (get volume settings)' 2>/dev/null || printf '0')"
MUTED="$(osascript -e 'output muted of (get volume settings)' 2>/dev/null || printf 'false')"

case "$MUTED:$VOLUME" in
  true:*) ICON="󰖁"; LABEL="muted"; DRAWING=on ;;
  *:[6-9][0-9]|*:100) ICON="󰕾"; LABEL="$VOLUME%" ;;
  *:[3-5][0-9]) ICON="󰖀"; LABEL="$VOLUME%" ;;
  *:[1-9]|*:[1-2][0-9]) ICON="󰕿"; LABEL="$VOLUME%" ;;
  *) ICON="󰖁"; LABEL="0%"; DRAWING=on ;;
esac

case "$VOLUME" in
  [1-9]) DRAWING=on ;;
esac

DRAWING="${DRAWING:-off}"

sketchybar --set "$NAME" \
  drawing="$DRAWING" \
  icon="$ICON" \
  icon.color="$SKETCHYBAR_DIM" \
  label.color="$SKETCHYBAR_FG" \
  label="$LABEL"
