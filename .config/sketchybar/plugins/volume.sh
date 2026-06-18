#!/usr/bin/env sh

THEME_FILE="${DOTFILES_THEME_DIR:-$HOME/.local/state/dotfiles/theme}/sketchybar.env"
[ -f "$THEME_FILE" ] && . "$THEME_FILE"

SKETCHYBAR_DIM="0xff9a9a9a"
SKETCHYBAR_FG="0xffe7e7e7"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles/sketchybar"
TOKEN_FILE="$STATE_DIR/volume-token"
SHOW_TTL="${SKETCHYBAR_VOLUME_TTL:-4}"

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

if [ "${SENDER:-}" = volume_change ] && [ "${DRAWING:-off}" = off ]; then
  DRAWING=on
  mkdir -p "$STATE_DIR"
  token="$(date +%s)-$$"
  printf '%s\n' "$token" >"$TOKEN_FILE"
  (
    sleep "$SHOW_TTL"
    current=""
    IFS= read -r current <"$TOKEN_FILE" 2>/dev/null || true
    [ "$current" = "$token" ] || exit 0
    sketchybar --set "$NAME" drawing=off >/dev/null 2>&1 || true
  ) >/dev/null 2>&1 &
fi

DRAWING="${DRAWING:-off}"

sketchybar --set "$NAME" \
  drawing="$DRAWING" \
  icon="$ICON" \
  icon.color="$SKETCHYBAR_DIM" \
  label.color="$SKETCHYBAR_FG" \
  label="$LABEL"
