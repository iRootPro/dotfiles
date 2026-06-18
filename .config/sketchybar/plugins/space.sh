#!/usr/bin/env sh

THEME_FILE="${DOTFILES_THEME_DIR:-$HOME/.local/state/dotfiles/theme}/sketchybar.env"
[ -f "$THEME_FILE" ] && . "$THEME_FILE"

SKETCHYBAR_BG="0xff000000"
SKETCHYBAR_FG="0xffe7e7e7"
SKETCHYBAR_SURFACE="0xff171717"
SKETCHYBAR_BORDER="0xff2a2a2a"
SKETCHYBAR_DIM="0xff8a8a8a"
SKETCHYBAR_ACCENT="${SKETCHYBAR_ACCENT:-0xffcba6f7}"

sid="${NAME#space.}"
count="0"

if command -v yabai >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
  count="$(yabai -m query --spaces --space "$sid" 2>/dev/null | jq -r '.windows | length' 2>/dev/null || printf '0')"
fi

case "${SELECTED:-false}" in
  true|on|1)
    sketchybar --set "$NAME" \
      drawing=on \
      icon.color="$SKETCHYBAR_ACCENT" \
      label.drawing=off \
      background.drawing=on \
      background.color="$SKETCHYBAR_SURFACE" \
      background.border_color="$SKETCHYBAR_ACCENT"
    ;;
  *)
    if [ "${count:-0}" -gt 0 ] 2>/dev/null; then
      sketchybar --set "$NAME" \
        drawing=on \
        icon.color="$SKETCHYBAR_FG" \
        label.drawing=off \
        background.drawing=on \
        background.color="$SKETCHYBAR_SURFACE" \
        background.border_color="$SKETCHYBAR_BORDER"
    else
      sketchybar --set "$NAME" \
        drawing=off \
        icon.color="$SKETCHYBAR_DIM" \
        label.drawing=off \
        background.drawing=off
    fi
    ;;
esac
