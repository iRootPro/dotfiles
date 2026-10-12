#!/usr/bin/env bash
# Manage local sesh bookmarks without modifying the tracked dotfiles config.
set -euo pipefail

store="${SESH_PROJECTS_FILE:-$HOME/.local/state/sesh/projects.toml}"

notify() {
  local message="$1"
  if [ -n "${TMUX:-}" ] && command -v tmux >/dev/null 2>&1; then
    tmux display-message "$message" || true
  else
    printf '%s\n' "$message"
  fi
}

ensure_store() {
  mkdir -p "$(dirname "$store")"
  if [ ! -e "$store" ]; then
    cat >"$store" <<'EOF'
# Local sesh project bookmarks, managed by tmux-sesh-projects.sh.
# This file is intentionally outside the dotfiles repository.
EOF
  fi
}

toml_escape() {
  local value="$1"
  value="${value//\\/\\\\}"
  value="${value//\"/\\\"}"
  printf '%s' "$value"
}

strip_ansi() {
  perl -pe 's/\e\[[0-9;?]*[ -\/]*[@-~]//g'
}

session_from_row() {
  local clean
  clean="$(printf '%s' "$*" | strip_ansi)"
  clean="${clean#"${clean%%[![:space:]]*}"}"
  clean="${clean%"${clean##*[![:space:]]}"}"
  [ -n "$clean" ] || return 0
  if [[ "$clean" == *" "* ]]; then
    clean="${clean#* }"
  fi
  printf '%s' "$clean"
}

current_project() {
  local path root
  path="$(tmux display-message -p '#{pane_current_path}' 2>/dev/null || pwd)"
  root="$(git -C "$path" rev-parse --show-toplevel 2>/dev/null || true)"
  printf '%s\n' "${root:-$path}"
}

safe_name() {
  local name="$1"
  name="$(printf '%s' "$name" | tr '[:upper:]' '[:lower:]' | tr -cs 'a-z0-9_.-' '-')"
  name="${name#-}"
  name="${name%-}"
  printf '%s' "${name:-project}"
}

unique_name() {
  local base candidate number=2
  base="$1"
  candidate="$base"
  while grep -Fqx "name = \"$candidate\"" "$store" 2>/dev/null; do
    candidate="$base-$number"
    number=$((number + 1))
  done
  printf '%s' "$candidate"
}

add_current() {
  local path name escaped_path
  ensure_store
  path="$(current_project)"
  path="$(cd "$path" && pwd)"
  escaped_path="$(toml_escape "$path")"

  if grep -Fqx "path = \"$escaped_path\"" "$store" 2>/dev/null; then
    notify "sesh: already saved $(basename "$path")"
    exit 0
  fi

  name="$(unique_name "$(safe_name "$(basename "$path")")")"
  cat >>"$store" <<EOF

[[session]]
name = "$(toml_escape "$name")"
path = "$escaped_path"
preview_command = "eza --all --git --icons --color=always {}"
EOF
  notify "sesh: saved $name"
}

forget_saved() {
  local name tmp
  name="$(session_from_row "$@")"
  [ -n "$name" ] || exit 0
  ensure_store

  if ! grep -Fqx "name = \"$name\"" "$store" 2>/dev/null; then
    notify "sesh: $name is not a local bookmark"
    exit 0
  fi

  tmp="$(mktemp "${store}.XXXXXX")"
  awk -v target="name = \"$name\"" '
    function print_block() {
      if (block != "" && !remove_block) printf "%s", block
    }
    /^\[\[session\]\]$/ {
      print_block()
      block = $0 ORS
      remove_block = 0
      next
    }
    {
      block = block $0 ORS
      if ($0 == target) remove_block = 1
    }
    END { print_block() }
  ' "$store" >"$tmp"
  mv "$tmp" "$store"
  notify "sesh: removed $name"
}

case "${1:-}" in
  add-current) add_current ;;
  forget) shift; forget_saved "$@" ;;
  --help|-h)
    printf 'Usage: %s add-current | forget <sesh picker row>\n' "$0"
    ;;
  *)
    printf 'Usage: %s add-current | forget <sesh picker row>\n' "$0" >&2
    exit 2
    ;;
esac
