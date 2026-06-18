#!/usr/bin/env sh

THEME_FILE="${DOTFILES_THEME_DIR:-$HOME/.local/state/dotfiles/theme}/sketchybar.env"
[ -f "$THEME_FILE" ] && . "$THEME_FILE"

SKETCHYBAR_BG="${SKETCHYBAR_BG:-0xff1e1e2e}"
SKETCHYBAR_FG="${SKETCHYBAR_FG:-0xffcdd6f4}"
SKETCHYBAR_SURFACE="${SKETCHYBAR_SURFACE:-0xff313244}"
SKETCHYBAR_DIM="${SKETCHYBAR_DIM:-0xff6c7086}"
SKETCHYBAR_ACCENT="${SKETCHYBAR_ACCENT:-0xffcba6f7}"

sid="${NAME#space.}"
count="0"

if command -v yabai >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
  count="$(yabai -m query --spaces --space "$sid" 2>/dev/null | jq -r '.windows | length' 2>/dev/null || printf '0')"
fi

case "${SELECTED:-false}" in
  true|on|1)
    sketchybar --set "$NAME" \
      icon.color="$SKETCHYBAR_ACCENT" \
      label.drawing=off \
      background.drawing=on \
      background.color="$SKETCHYBAR_SURFACE" \
      background.border_color="$SKETCHYBAR_ACCENT"
    ;;
  *)
    if [ "${count:-0}" -gt 0 ] 2>/dev/null; then
      sketchybar --set "$NAME" \
        icon.color="$SKETCHYBAR_FG" \
        label.drawing=off \
        background.drawing=on \
        background.color="$SKETCHYBAR_SURFACE" \
        background.border_color="$SKETCHYBAR_BORDER"
    else
      sketchybar --set "$NAME" \
        icon.color="$SKETCHYBAR_DIM" \
        label.drawing=off \
        background.drawing=off
    fi
    ;;
esac
