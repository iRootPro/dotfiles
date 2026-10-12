#!/usr/bin/env bash
# Keyboard-first workmux launcher. Run inside a tmux popup.
set -euo pipefail

self="$0"
fzf_bin="${FZF_BIN:-fzf}"
workmux_bin="${WORKMUX_BIN:-workmux}"
fzf_colors='bg+:#313244,bg:#1e1e2e,spinner:#f5e0dc,hl:#89b4fa,fg:#cdd6f4,header:#6c7086,info:#6c7086,pointer:#cba6f7,marker:#a6e3a1,fg+:#cdd6f4,prompt:#89b4fa,hl+:#cba6f7,border:#45475a,label:#cba6f7'
[ -f "${DOTFILES_THEME_DIR:-$HOME/.local/state/dotfiles/theme}/fzf-colors" ] && fzf_colors="$(cat "${DOTFILES_THEME_DIR:-$HOME/.local/state/dotfiles/theme}/fzf-colors")"

require_cmd() {
  command -v "$1" >/dev/null 2>&1 && return 0
  printf '%s is not installed. Press Enter to close...' "$1"
  IFS= read -r _ || true
  exit 1
}

slugify() {
  local input="$1" slug
  slug="$(printf '%s' "$input" | tr '[:upper:]' '[:lower:]' | tr -cs 'a-z0-9' '-' | sed -E 's/^-+|-+$//g')"
  if [ -z "$slug" ]; then
    slug="task-$(date +%Y%m%d-%H%M%S)"
  fi
  printf 'agent/%s\n' "${slug:0:48}"
}

choose_mode() {
  printf '%s\n' \
    $'quick\tQuick review\tCurrent project, no worktree, read-only agent tools' \
    $'isolated\tIsolated task\tNew worktree and tmux window; use for edits' \
    | "$fzf_bin" \
      --delimiter=$'\t' \
      --with-nth=2,3 \
      --border --border-label=' task mode ' \
      --prompt='mode › ' \
      --header='Enter select · Esc cancel' \
      --height=45% --layout=reverse \
      --pointer='▌' --marker='✓' \
      --color="$fzf_colors" \
    | awk -F $'\t' '{print $1}'
}

choose_agent() {
  local mode="$1"
  if [ "$mode" = quick ]; then
    printf '%s\n' \
      $'pi\tPi\tRead-only review in the current project' \
      $'codex\tCodex\tRead-only review in the current project'
  else
    printf '%s\n' \
      $'pi\tPi\tDefault agent for an isolated coding task' \
      $'codex\tCodex\tOpenAI coding agent' \
      $'opencode\tOpenCode\tOpenCode coding agent'
  fi | "$fzf_bin" \
    --delimiter=$'\t' \
    --with-nth=2,3 \
    --border --border-label=' new agent ' \
    --prompt='agent › ' \
    --header='Enter select · Esc cancel' \
    --height=45% --layout=reverse \
    --pointer='▌' --marker='✓' \
    --color="$fzf_colors" \
    | awk -F $'\t' '{print $1}'
}

quick_command() {
  local agent="$1" task="$2"
  case "$agent" in
    pi)
      printf '%q ' pi --tools read,grep,find,ls -- "$task"
      ;;
    codex)
      printf '%q ' codex --sandbox read-only -- "$task"
      ;;
  esac
}

launch() {
  local mode agent title task branch project_root command window_name
  require_cmd "$fzf_bin"
  require_cmd git

  project_root="$(git rev-parse --show-toplevel 2>/dev/null || true)"
  if [ -z "$project_root" ]; then
    printf 'Open this launcher from inside a Git repository.\nPress Enter to close...'
    IFS= read -r _ || true
    exit 1
  fi

  mode="$(choose_mode || true)"
  [ -n "$mode" ] || exit 0
  agent="$(choose_agent "$mode" || true)"
  [ -n "$agent" ] || exit 0
  require_cmd "$agent"

  printf '\nTask title: '
  IFS= read -r title || exit 0
  [ -n "$title" ] || exit 0

  printf 'Task for %s: ' "$agent"
  IFS= read -r task || exit 0
  [ -n "$task" ] || task="$title"

  branch="$(slugify "$title")"
  cd "$project_root"

  if [ "$mode" = quick ]; then
    require_cmd tmux
    command="$(quick_command "$agent" "$task")"
    window_name="ask-${branch#agent/}"
    printf '\nOpening read-only %s review in the current project…\n' "$agent"
    tmux new-window -n "$window_name" -c "$project_root" "$command"
    exit 0
  fi

  require_cmd "$workmux_bin"
  printf '\nCreating %s with %s…\n' "$branch" "$agent"
  exec "$workmux_bin" add "$branch" -a "$agent" -p "$task"
}

case "${1:-launch}" in
  --help|-h)
    printf 'Interactive keyboard-first launcher for workmux.\n'
    ;;
  --slug)
    slugify "${2:-}"
    ;;
  launch|*)
    launch
    ;;
esac
