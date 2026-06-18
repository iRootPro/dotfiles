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

[ "${DOTFILES_AGENT_NOTIFY:-1}" != "0" ] || exit 0

clear_notification() {
  tmux set-option -gq @agent_notify_message '' >/dev/null
  tmux set-option -gq @agent_notify_at '' >/dev/null
  tmux set-option -gq @agent_notify_kind '' >/dev/null
}

if [ "$mode" = "clear" ]; then
  clear_notification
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
tmux set-option -gq @agent_notify_message "$message" >/dev/null
tmux set-option -gq @agent_notify_at "$now" >/dev/null
tmux set-option -gq @agent_notify_kind "$mode" >/dev/null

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
