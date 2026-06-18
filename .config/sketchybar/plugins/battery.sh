#!/usr/bin/env sh

THEME_FILE="${DOTFILES_THEME_DIR:-$HOME/.local/state/dotfiles/theme}/sketchybar.env"
[ -f "$THEME_FILE" ] && . "$THEME_FILE"

SKETCHYBAR_DIM="${SKETCHYBAR_DIM:-0xff6c7086}"
SKETCHYBAR_FG="${SKETCHYBAR_FG:-0xffcdd6f4}"
SKETCHYBAR_WARN="${SKETCHYBAR_WARN:-0xfff9e2af}"
SKETCHYBAR_ERROR="${SKETCHYBAR_ERROR:-0xfff38ba8}"
SKETCHYBAR_SUCCESS="${SKETCHYBAR_SUCCESS:-0xffa6e3a1}"

PERCENTAGE="$(pmset -g batt | grep -Eo "[0-9]+%" | cut -d% -f1 | head -1)"
CHARGING="$(pmset -g batt | grep 'AC Power')"

if [ "$PERCENTAGE" = "" ]; then
  exit 0
fi

case "${PERCENTAGE}" in
  9[0-9]|100) ICON=""; COLOR="$SKETCHYBAR_SUCCESS"
  ;;
  [6-8][0-9]) ICON=""; COLOR="$SKETCHYBAR_FG"
  ;;
  [3-5][0-9]) ICON=""; COLOR="$SKETCHYBAR_DIM"
  ;;
  [1-2][0-9]) ICON=""; COLOR="$SKETCHYBAR_WARN"
  ;;
  *) ICON=""; COLOR="$SKETCHYBAR_ERROR"
esac

if [ -n "$CHARGING" ]; then
  ICON=""
  COLOR="$SKETCHYBAR_SUCCESS"
fi

sketchybar --set "$NAME" \
  icon="$ICON" \
  icon.color="$COLOR" \
  label.color="$COLOR" \
  label="${PERCENTAGE}%"
