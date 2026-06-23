#!/usr/bin/env bash
set -euo pipefail

self="$0"
mode="${1:-pick}"
fzf_colors='bg+:#313244,bg:#1e1e2e,spinner:#f5e0dc,hl:#89b4fa,fg:#cdd6f4,header:#6c7086,info:#6c7086,pointer:#cba6f7,marker:#a6e3a1,fg+:#cdd6f4,prompt:#89b4fa,hl+:#cba6f7,border:#45475a,label:#cba6f7'
[ -f "${DOTFILES_THEME_DIR:-$HOME/.local/state/dotfiles/theme}/fzf-colors" ] && fzf_colors="$(cat "${DOTFILES_THEME_DIR:-$HOME/.local/state/dotfiles/theme}/fzf-colors")"

list_sessions() {
  local current_session_id
  current_session_id="$(tmux display-message -p '#{session_id}' 2>/dev/null || true)"

  tmux list-sessions -F '#{session_id}	#{session_name}	#{session_windows}	#{session_attached}' |
    while IFS=$'\t' read -r session_id session_name session_windows session_attached; do
      [ -n "$session_id" ] || continue
      [ "$session_id" = "$current_session_id" ] && continue
      printf '%s\t%s\t%s\t%s\t%-24s  %2s windows  %s attached\n' \
        "$session_id" "$session_name" "$session_windows" "$session_attached" "$session_name" "$session_windows" "$session_attached"
    done
}

preview_session() {
  local target_session_id="${1:-}" current_session current_window current_path target_name target_windows target_attached
  [ -n "$target_session_id" ] || exit 0

  current_session="$(tmux display-message -p '#S' 2>/dev/null || true)"
  current_window="$(tmux display-message -p '#I:#W' 2>/dev/null || true)"
  current_path="$(tmux display-message -p '#{pane_current_path}' 2>/dev/null || true)"

  target_name="$(tmux display-message -p -t "$target_session_id" '#S' 2>/dev/null || true)"
  target_windows="$(tmux display-message -p -t "$target_session_id" '#{session_windows}' 2>/dev/null || true)"
  target_attached="$(tmux display-message -p -t "$target_session_id" '#{session_attached}' 2>/dev/null || true)"

  printf '\033[1;34mMove current tmux window\033[0m\n\n'
  printf 'From session:\n  %s\n\n' "$current_session"
  printf 'Window:\n  %s\n\n' "$current_window"
  [ -n "$current_path" ] && printf 'Path:\n  %s\n\n' "$current_path"
  printf 'Target session:\n  %s\n\n' "${target_name:-$target_session_id}"
  [ -n "$target_windows" ] && printf 'Target windows:\n  %s\n' "$target_windows"
  [ -n "$target_attached" ] && printf 'Target attached clients:\n  %s\n' "$target_attached"
  printf '\nEnter moves this tmux window and follows it.\n'
  printf 'This does not move macOS windows or qutebrowser.\n'
}

move_current_window() {
  local target_session_id="${1:-}" current_session_id current_window_id target_name
  [ -n "$target_session_id" ] || exit 0

  current_session_id="$(tmux display-message -p '#{session_id}' 2>/dev/null || true)"
  current_window_id="$(tmux display-message -p '#{window_id}' 2>/dev/null || true)"

  [ -n "$current_session_id" ] || exit 0
  [ -n "$current_window_id" ] || exit 0
  [ "$target_session_id" = "$current_session_id" ] && exit 0

  if ! tmux has-session -t "$target_session_id" 2>/dev/null; then
    tmux display-message 'move window: target session not found'
    exit 0
  fi

  target_name="$(tmux display-message -p -t "$target_session_id" '#S' 2>/dev/null || printf '%s' "$target_session_id")"

  if ! tmux move-window -s "$current_window_id" -t "$target_session_id:" 2>/dev/null; then
    if ! tmux move-window -a -s "$current_window_id" -t "$target_session_id:" 2>/dev/null; then
      tmux display-message "move window: failed to move to $target_name"
      exit 0
    fi
  fi

  tmux move-window -r -t "$target_session_id" 2>/dev/null || true
  if tmux has-session -t "$current_session_id" 2>/dev/null; then
    tmux move-window -r -t "$current_session_id" 2>/dev/null || true
  fi

  tmux switch-client -t "$target_session_id" 2>/dev/null || true
  tmux select-window -t "$current_window_id" 2>/dev/null || true
  tmux display-message "moved window to $target_name"
}

pick_session() {
  local selected target_session_id

  selected="$(
    list_sessions | fzf-tmux -p 66%,46% \
      --ansi \
      --no-sort \
      --delimiter=$'\t' \
      --with-nth=5 \
      --border \
      --border-label=' tmux · move window to session ' \
      --prompt='target session › ' \
      --pointer='▶' \
      --marker='✓' \
      --info=inline-right \
      --layout=reverse \
      --header='enter move+follow · c-r reload · esc/q cancel' \
      --bind="esc:abort,q:abort,ctrl-c:abort,ctrl-r:reload($self list)" \
      --preview="$self preview {1}" \
      --preview-window='right:48%,border-left,wrap' \
      --color="$fzf_colors"
  )" || exit 0

  [ -n "$selected" ] || exit 0
  target_session_id="${selected%%$'\t'*}"
  move_current_window "$target_session_id"
}

case "$mode" in
  list) list_sessions ;;
  preview) preview_session "${2:-}" ;;
  move) move_current_window "${2:-}" ;;
  pick|*) pick_session ;;
esac
