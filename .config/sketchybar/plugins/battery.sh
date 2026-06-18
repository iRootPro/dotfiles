#!/usr/bin/env sh

THEME_FILE="${DOTFILES_THEME_DIR:-$HOME/.local/state/dotfiles/theme}/sketchybar.env"
[ -f "$THEME_FILE" ] && . "$THEME_FILE"

SKETCHYBAR_DIM="0xff9a9a9a"
SKETCHYBAR_FG="0xffe7e7e7"
SKETCHYBAR_WARN="${SKETCHYBAR_WARN:-0xfff9e2af}"
SKETCHYBAR_ERROR="${SKETCHYBAR_ERROR:-0xfff38ba8}"
SKETCHYBAR_SUCCESS="${SKETCHYBAR_SUCCESS:-0xffa6e3a1}"

PERCENTAGE="$(pmset -g batt | grep -Eo "[0-9]+%" | cut -d% -f1 | head -1)"
CHARGING="$(pmset -g batt | grep 'AC Power')"

if [ "$PERCENTAGE" = "" ]; then
  exit 0
fi

case "${PERCENTAGE}" in
  9[0-9]|100) ICON="" ;;
  [6-8][0-9]) ICON="" ;;
  [3-5][0-9]) ICON="" ;;
  [1-2][0-9]) ICON="" ;;
  *) ICON="" ;;
esac

COLOR="$SKETCHYBAR_DIM"
if [ "$PERCENTAGE" -lt 10 ] 2>/dev/null; then
  COLOR="$SKETCHYBAR_ERROR"
elif [ "$PERCENTAGE" -lt 25 ] 2>/dev/null; then
  COLOR="$SKETCHYBAR_WARN"
fi

if [ -n "$CHARGING" ]; then
  ICON=""
  COLOR="$SKETCHYBAR_SUCCESS"
fi

sketchybar --set "$NAME" \
  icon="$ICON" \
  icon.color="$COLOR" \
  label.color="$COLOR" \
  label="${PERCENTAGE}%"
