#!/usr/bin/env bash
set -euo pipefail

self="$0"
mode="${1:-pick}"
fzf_colors='bg+:#313244,bg:#1e1e2e,spinner:#f5e0dc,hl:#89b4fa,fg:#cdd6f4,header:#6c7086,info:#6c7086,pointer:#cba6f7,marker:#a6e3a1,fg+:#cdd6f4,prompt:#89b4fa,hl+:#cba6f7,border:#45475a,label:#cba6f7'
[ -f "${DOTFILES_THEME_DIR:-$HOME/.local/state/dotfiles/theme}/fzf-colors" ] && fzf_colors="$(cat "${DOTFILES_THEME_DIR:-$HOME/.local/state/dotfiles/theme}/fzf-colors")"

dotfiles_bin() {
  if command -v dotfiles >/dev/null 2>&1; then
    command -v dotfiles
  elif [ -x "$HOME/dotfiles/bin/dotfiles" ]; then
    printf '%s\n' "$HOME/dotfiles/bin/dotfiles"
  fi
}

list_hotkeys() {
  local dotfiles
  dotfiles="$(dotfiles_bin)"
  [ -n "$dotfiles" ] || return 0
  command -v jq >/dev/null 2>&1 || return 0

  "$dotfiles" hotkeys --json 2>/dev/null | jq -r '
    .hotkeys
    | to_entries[]
    | [.key, .value.key, .value.group, .value.title, .value.description]
    | @tsv
  ' 2>/dev/null | while IFS=$'\t' read -r index key group title description; do
    printf '%s\t%-24s  %-12s  %s\t%s %s %s %s\n' \
      "$index" "$key" "$group" "$title" "$key" "$group" "$title" "$description"
  done || true
}

preview_hotkey() {
  local index="${1:-}" dotfiles
  [ -n "$index" ] || exit 0

  dotfiles="$(dotfiles_bin)"
  [ -n "$dotfiles" ] || exit 0
  command -v jq >/dev/null 2>&1 || exit 0

  "$dotfiles" hotkeys --json 2>/dev/null | jq -r --argjson index "$index" '
    .hotkeys[$index]
    | select(. != null)
    | "\u001b[1;34m" + .key + "\u001b[0m"
      + "\n" + .title
      + "\n\nGroup:\n  " + .group
      + "\n\nWhat:\n  " + .description
      + "\n\nWhen:\n  " + .when
      + (if (.related // "") != "" then "\n\nRelated:\n  " + ((.related | gsub("; "; "\n  "))) else "" end)
  ' 2>/dev/null || true
}

pick_hotkey() {
  local selected
  selected="$(list_hotkeys | fzf-tmux -p 74%,58% \
    --ansi \
    --delimiter=$'\t' \
    --with-nth=2 \
    --border \
    --border-label=' hotkeys ' \
    --prompt='hotkey > ' \
    --pointer='>' \
    --marker='+' \
    --info=inline-right \
    --layout=reverse \
    --header='key                       group         title          search only | enter/esc/q close | c-r reload' \
    --bind="esc:abort,q:abort,ctrl-c:abort,ctrl-r:reload($self list)" \
    --preview="$self preview {1}" \
    --preview-window='right:55%:wrap' \
    --color="$fzf_colors")" || exit 0

  [ -n "$selected" ] || exit 0
  exit 0
}

case "$mode" in
  list) list_hotkeys ;;
  preview) preview_hotkey "${2:-}" ;;
  pick|*) pick_hotkey ;;
esac
