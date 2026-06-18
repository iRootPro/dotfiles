#!/usr/bin/env bash
set -euo pipefail

mode="${1:-info}"
title="${2:-agent}"
detail="${3:-}"
ttl="${DOTFILES_AGENT_NOTIFY_TTL:-10}"
style="${DOTFILES_AGENT_NOTIFY_STYLE:-status}"
popup_width="${DOTFILES_AGENT_NOTIFY_POPUP_WIDTH:-44}"
popup_height="${DOTFILES_AGENT_NOTIFY_POPUP_HEIGHT:-7}"
popup_x="${DOTFILES_AGENT_NOTIFY_POPUP_X:-R}"
popup_y="${DOTFILES_AGENT_NOTIFY_POPUP_Y:-1}"
theme_file="${DOTFILES_THEME_DIR:-$HOME/.local/state/dotfiles/theme}/sketchybar.env"
[ -f "$theme_file" ] && . "$theme_file"

SKETCHYBAR_BG="0xff000000"
SKETCHYBAR_FG="0xffe7e7e7"
SKETCHYBAR_SURFACE="0xff171717"
SKETCHYBAR_ACCENT="${SKETCHYBAR_ACCENT:-0xffcba6f7}"
SKETCHYBAR_WARN="${SKETCHYBAR_WARN:-0xfff9e2af}"
SKETCHYBAR_SUCCESS="${SKETCHYBAR_SUCCESS:-0xffa6e3a1}"

[ "${DOTFILES_AGENT_NOTIFY:-1}" != "0" ] || exit 0

clear_notification() {
  tmux set-option -gq @agent_notify_message '' >/dev/null 2>&1 || true
  tmux set-option -gq @agent_notify_at '' >/dev/null 2>&1 || true
  tmux set-option -gq @agent_notify_kind '' >/dev/null 2>&1 || true
  if command -v sketchybar >/dev/null 2>&1; then
    sketchybar --set agent_notify drawing=off label='' >/dev/null 2>&1 || true
  fi
}

waiting_detail() {
  local session state path pane

  while IFS= read -r session; do
    [ -n "$session" ] || continue
    state="$(tmux show-options -qv -t "$session" @opencode_state 2>/dev/null || true)"
    [ "$state" = waiting ] || continue
    path="$(tmux show-options -qv -t "$session" @opencode_path 2>/dev/null || true)"
    [ -n "$path" ] || path="$(tmux display-message -p -t "$session" '#{pane_current_path}' 2>/dev/null || true)"
    printf '%s needs input\n' "$(basename "${path:-opencode}")"
    return 0
  done < <(tmux list-sessions -F '#{session_name}' 2>/dev/null || true)

  while IFS='|' read -r pane path; do
    [ -n "$pane" ] || continue
    state="$(tmux show-options -pqv -t "$pane" @opencode_state 2>/dev/null || true)"
    [ "$state" = waiting ] || continue
    printf '%s needs input\n' "$(basename "${path:-opencode}")"
    return 0
  done < <(tmux list-panes -a -F '#{pane_id}|#{pane_current_path}' 2>/dev/null || true)

  return 1
}

waiting_targets() {
  local session state pane

  while IFS= read -r session; do
    [ -n "$session" ] || continue
    state="$(tmux show-options -qv -t "$session" @opencode_state 2>/dev/null || true)"
    [ "$state" = waiting ] || continue
    printf 'session|%s\n' "$session"
  done < <(tmux list-sessions -F '#{session_name}' 2>/dev/null || true)

  while IFS='|' read -r session pane; do
    [[ "$session" == opencode-* ]] && continue
    [ -n "$pane" ] || continue
    state="$(tmux show-options -pqv -t "$pane" @opencode_state 2>/dev/null || true)"
    [ "$state" = waiting ] || continue
    printf 'pane|%s\n' "$pane"
  done < <(tmux list-panes -a -F '#{session_name}|#{pane_id}' 2>/dev/null || true)
}

host_client() {
  tmux list-clients -F '#{client_name}|#{session_name}' 2>/dev/null | while IFS='|' read -r client session; do
    [[ "$session" == opencode-* ]] && continue
    printf '%s\n' "$client"
    break
  done
}

jump_target() {
  local kind_target="$1" kind target client target_session
  kind="${kind_target%%|*}"
  target="${kind_target#*|}"
  client="$(host_client)"

  case "$kind" in
    session)
      if [ -n "$client" ]; then
        tmux switch-client -c "$client" -t "=$target" 2>/dev/null || return 1
      else
        tmux switch-client -t "=$target" 2>/dev/null || return 1
      fi
      ;;
    pane)
      target_session="$(tmux display-message -p -t "$target" '#{session_name}' 2>/dev/null || true)"
      [ -n "$target_session" ] || return 1
      if [ -n "$client" ]; then
        tmux switch-client -c "$client" -t "=$target_session" 2>/dev/null || return 1
      else
        tmux switch-client -t "=$target_session" 2>/dev/null || return 1
      fi
      tmux select-window -t "$target" 2>/dev/null || true
      tmux select-pane -t "$target" 2>/dev/null || true
      ;;
    *) return 1 ;;
  esac
}

if [ "$mode" = "clear" ]; then
  clear_notification
  exit 0
fi

if [ "$mode" = "sync" ]; then
  if detail="$(waiting_detail)"; then
    DOTFILES_AGENT_NOTIFY_TTL=0 "$0" waiting opencode "$detail"
    exit 0
  fi
  clear_notification
  exit 1
fi

if [ "$mode" = "open" ]; then
  clear_notification
  mapfile -t targets < <(waiting_targets)
  if [ "${#targets[@]}" -eq 1 ] && jump_target "${targets[0]}"; then
    exit 0
  fi
  if [ -x "$HOME/.config/tmux/scripts/tmux-opencode-session-manager.sh" ]; then
    "$HOME/.config/tmux/scripts/tmux-opencode-session-manager.sh" list >/dev/null 2>&1 &
  fi
  exit 0
fi

case "$mode" in
  waiting) kind="WAIT" ;;
  done) kind="DONE" ;;
  *) kind="INFO" ;;
esac

message="$kind $title"
[ -z "$detail" ] || message="$message: $detail"

now="$(date +%s)-$$-${RANDOM:-0}"

tmux set-option -gq @agent_notify_at "$now" >/dev/null 2>&1 || true
tmux set-option -gq @agent_notify_kind "$mode" >/dev/null 2>&1 || true
if [ "${DOTFILES_AGENT_NOTIFY_TMUX_STATUS:-0}" != "0" ]; then
  tmux set-option -gq @agent_notify_message "$message" >/dev/null 2>&1 || true
else
  tmux set-option -gq @agent_notify_message '' >/dev/null 2>&1 || true
fi

if command -v sketchybar >/dev/null 2>&1; then
  case "$mode" in
    waiting) border="$SKETCHYBAR_WARN" ;;
    done) border="$SKETCHYBAR_SUCCESS" ;;
    *) border="$SKETCHYBAR_ACCENT" ;;
  esac
  sketchybar --set agent_notify \
    drawing=on \
    icon="$kind" \
    icon.color="$border" \
    label="${detail:-$title}" \
    label.color="$SKETCHYBAR_FG" \
    background.color="$SKETCHYBAR_SURFACE" \
    background.border_color="$border" \
    >/dev/null 2>&1 || true
fi

seen_ttys=$'\n'
while IFS='|' read -r client tty; do
  [ -n "$client" ] || continue

  case "$style" in
    popup|both)
      popup_text="$(printf '%s\n\n%s\n' "$kind" "${detail:-$title}")"
      tmux display-popup \
        -c "$client" \
        -x "$popup_x" \
        -y "$popup_y" \
        -w "$popup_width" \
        -h "$popup_height" \
        -T " $title " \
        -E \
        -e "DOTFILES_AGENT_POPUP_TEXT=$popup_text" \
        -e "DOTFILES_AGENT_POPUP_TTL=$ttl" \
        'printf "%s" "$DOTFILES_AGENT_POPUP_TEXT"; sleep "$DOTFILES_AGENT_POPUP_TTL"' \
        >/dev/null 2>&1 &
      ;;
  esac

  case "$style" in
    message|both) tmux display-message -c "$client" "$message" 2>/dev/null || true ;;
  esac

  [ "${DOTFILES_AGENT_NOTIFY_BELL:-1}" != "0" ] || continue
  [ -n "$tty" ] || continue
  case "$seen_ttys" in
    *$'\n'"$tty"$'\n'*) continue ;;
  esac
  seen_ttys="$seen_ttys$tty"$'\n'
  printf '\a' >"$tty" 2>/dev/null || true
done < <(tmux list-clients -F '#{client_name}|#{client_tty}' 2>/dev/null || true)

if [[ "$ttl" =~ ^[0-9]+$ ]] && [ "$ttl" -gt 0 ]; then
  (
    sleep "$ttl"
    current="$(tmux show-options -gqv @agent_notify_at 2>/dev/null || true)"
    [ "$current" = "$now" ] || exit 0
    clear_notification
  ) >/dev/null 2>&1 &
fi
