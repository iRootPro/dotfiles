#!/usr/bin/env bash
set -uo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
OS="$(uname -s)"
mode="full"
checks=0
failures=0
warnings=0

green() { printf "\033[32m%s\033[0m\n" "$1"; }
yellow() { printf "\033[33m%s\033[0m\n" "$1"; }
red() { printf "\033[31m%s\033[0m\n" "$1"; }
dim() { printf "\033[2m%s\033[0m\n" "$1"; }
emit() { [ "$mode" = "full" ] && printf '%s\n' "$1"; }

pass() {
  checks=$((checks + 1))
  [ "$mode" = "full" ] && green "  OK   $1"
}

warn() {
  checks=$((checks + 1))
  warnings=$((warnings + 1))
  [ "$mode" = "full" ] && yellow "  WARN $1"
}

fail() {
  checks=$((checks + 1))
  failures=$((failures + 1))
  [ "$mode" = "full" ] && red "  FAIL $1"
}

section() {
  [ "$mode" = "full" ] || return 0
  printf '\n'
  green "-- $1 --"
}

check_command() {
  local cmd="$1"
  if command -v "$cmd" >/dev/null 2>&1; then
    pass "$cmd"
  else
    fail "$cmd not found"
  fi
}

check_optional_command() {
  local cmd="$1"
  if command -v "$cmd" >/dev/null 2>&1; then
    pass "$cmd"
  else
    warn "$cmd not found"
  fi
}

version_at_least() {
  local version="$1" minimum="$2"
  local major minor patch min_major min_minor min_patch

  IFS=. read -r major minor patch _ <<<"$version"
  IFS=. read -r min_major min_minor min_patch _ <<<"$minimum"
  major="${major//[!0-9]/}"; minor="${minor//[!0-9]/}"; patch="${patch//[!0-9]/}"
  min_major="${min_major//[!0-9]/}"; min_minor="${min_minor//[!0-9]/}"; min_patch="${min_patch//[!0-9]/}"
  major="${major:-0}"; minor="${minor:-0}"; patch="${patch:-0}"
  min_major="${min_major:-0}"; min_minor="${min_minor:-0}"; min_patch="${min_patch:-0}"

  [ "$major" -gt "$min_major" ] && return 0
  [ "$major" -lt "$min_major" ] && return 1
  [ "$minor" -gt "$min_minor" ] && return 0
  [ "$minor" -lt "$min_minor" ] && return 1
  [ "$patch" -ge "$min_patch" ]
}

check_link() {
  local src="$1" dst="$2"
  [ -e "$src" ] || return 0

  if [ -e "$dst" ] && [ "$(realpath "$dst" 2>/dev/null)" = "$(realpath "$src" 2>/dev/null)" ]; then
    pass "$dst -> $src"
  elif [ -L "$dst" ] && [ "$(readlink "$dst")" = "$src" ]; then
    pass "$dst -> $src"
  elif [ -L "$dst" ]; then
    warn "$dst points to $(readlink "$dst"), expected $src"
  elif [ -e "$dst" ]; then
    warn "$dst exists but is not a symlink"
  else
    fail "$dst missing"
  fi
}

check_required_commands() {
  section "Commands"
  for cmd in git tmux fish nvim fzf sesh eza jq rg fd bat delta starship zoxide; do
    check_command "$cmd"
  done
  check_optional_command kitty
  check_optional_command qutebrowser
  check_optional_command cmux
  check_optional_command gitmux
  check_optional_command workmux
  check_optional_command lazygit
  check_optional_command btop
  check_optional_command opencode
}

check_tool_versions() {
  section "Tool Versions"

  local line version
  if command -v nvim >/dev/null 2>&1; then
    IFS= read -r line < <(nvim --version 2>/dev/null || true)
    version="${line#NVIM v}"
    version="${version%% *}"
    if version_at_least "$version" "0.12.0"; then
      pass "nvim $version >= 0.12.0"
    else
      fail "nvim $version is older than required 0.12.0"
    fi
  fi

  if command -v tmux >/dev/null 2>&1; then
    IFS= read -r line < <(tmux -V 2>/dev/null || true)
    version="${line#tmux }"
    version="${version%% *}"
    if version_at_least "$version" "3.3"; then
      pass "tmux $version >= 3.3"
    else
      warn "tmux $version may be too old for popups/passthrough"
    fi
  fi
}

check_dev_tools() {
  section "Dev Tools"
  for cmd in lua-language-server gopls clangd yaml-language-server stylua prettier goimports dlv clang-format; do
    check_optional_command "$cmd"
  done
}

check_primary_shell() {
  section "Primary Shell"

  local fish_path login_shell
  fish_path="$(command -v fish 2>/dev/null || true)"
  if [ -n "$fish_path" ]; then
    pass "fish at $fish_path"
  else
    fail "fish not found"
    return 0
  fi

  login_shell=""
  if [ "$OS" = "Darwin" ] && command -v dscl >/dev/null 2>&1; then
    login_shell="$(dscl . -read "/Users/$USER" UserShell 2>/dev/null | awk '{print $2}')"
  elif command -v getent >/dev/null 2>&1; then
    login_shell="$(getent passwd "$USER" 2>/dev/null | cut -d: -f7)"
  fi

  case "${login_shell##*/}" in
    fish) pass "login shell $login_shell" ;;
    "") warn "login shell unknown; expected fish" ;;
    *) warn "login shell $login_shell; expected fish" ;;
  esac
}

check_config_drift() {
  section "Config Drift"

  local old_path="Downloads/dotfiles"
  local old_refs
  old_refs="$(git -C "$ROOT" grep -nF "$old_path" -- ':!doctor.sh' 2>/dev/null || true)"
  if [ -z "$old_refs" ]; then
    pass "no tracked $old_path references"
  else
    fail "tracked $old_path references remain"
    [ "$mode" = "full" ] && printf '%s\n' "$old_refs"
  fi

  if [ -f "$ROOT/.config/alacritty/shared.toml" ]; then
    if grep -Eq '^[[:space:]]*program[[:space:]]*=[[:space:]]*"fish"' "$ROOT/.config/alacritty/shared.toml"; then
      pass "Alacritty shell fish"
    else
      warn "Alacritty shell is not fish"
    fi
  fi

  if [ -f "$ROOT/.config/kitty/kitty.conf" ]; then
    if grep -Eq '^[[:space:]]*shell[[:space:]]+(.*/)?(fish(-shell)?|kitty-tmux-shell)([[:space:]]|$)' "$ROOT/.config/kitty/kitty.conf" "$ROOT/.config/kitty/kitty-tmux.conf" 2>/dev/null; then
      pass "Kitty shell starts the Fish/tmux workflow"
    else
      warn "Kitty shell does not start the Fish/tmux workflow"
    fi
  fi

  if [ -f "$ROOT/.config/tmux/tmux.conf" ]; then
    if grep -Eq '^[[:space:]]*set -g renumber-windows on' "$ROOT/.config/tmux/tmux.conf"; then
      pass "tmux renumber-windows on"
    else
      warn "tmux renumber-windows is not on"
    fi

    if grep -Eq 'default-shell.*fish|command -v fish' "$ROOT/.config/tmux/tmux.conf"; then
      pass "tmux config prefers fish"
    else
      warn "tmux config does not prefer fish"
    fi
  fi
}

check_symlinks() {
  section "Symlinks"

  local config_dirs=(
    agents
    alacritty
    bat
    btop
    fish
    kitty
    lofi-player
    mc
    nvim
    opencode
    sesh
    starship
    tmux
    workmux
  )

  if [ "$OS" = "Darwin" ]; then
    config_dirs+=(cmux ghostty sketchybar)
  fi

  for dir in "${config_dirs[@]}"; do
    check_link "$ROOT/.config/$dir" "$HOME/.config/$dir"
  done

  local config_files=(
    gh/config.yml
    git/ignore
  )

  for file in "${config_files[@]}"; do
    check_link "$ROOT/.config/$file" "$HOME/.config/$file"
  done

  check_link "$ROOT/.zshrc" "$HOME/.zshrc"
  check_link "$ROOT/.tmux.conf" "$HOME/.tmux.conf"

  if [ "$OS" = "Darwin" ]; then
    check_link "$ROOT/.config/qutebrowser/config.py" "$HOME/.qutebrowser/config.py"
    check_link "$ROOT/.skhdrc" "$HOME/.skhdrc"
    check_link "$ROOT/.yabairc" "$HOME/.yabairc"
  fi
}

is_managed_script_file() {
  local path="$1" rest="$1" parent="$ROOT" boundary="$ROOT" root
  shift
  for root in "$@"; do
    case "$path" in "$root"/*) boundary="$ROOT/$root"; break ;; esac
  done
  # An explicitly managed root may have its own Git ancestor (e.g. tmux).
  # Only nested checkouts below that boundary are foreign; never follow symlinks.
  while [[ "$rest" == */* ]]; do
    parent="$parent/${rest%%/*}"
    rest="${rest#*/}"
    if [ -L "$parent" ]; then
      return 1
    fi
    if [[ "$parent" == "$boundary/"* ]] && [ -e "$parent/.git" ]; then
      return 1
    fi
  done
  [ -f "$ROOT/$path" ] && [ ! -L "$ROOT/$path" ]
}

collect_managed_scripts() {
  shell_scripts=()
  fish_scripts=()
  local prefix path excluded inventory root
  local roots=(scripts tests bin .config/fish .config/tmux/scripts .config/sketchybar/plugins)
  local paths=(':(top,glob)*.sh')
  for root in "${roots[@]}"; do
    paths+=("$root/")
  done
  for excluded in .git node_modules vendor .venv venv .worktrees worktrees .cache cache caches __pycache__ fixtures backups secrets; do
    paths+=(":(exclude,glob)**/$excluded/**")
  done
  for excluded in '.env*' '*token*' '*credentials*' 'client_secret*'; do
    paths+=(":(exclude,glob)**/$excluded" ":(exclude,glob)**/$excluded/**")
  done

  if ! prefix="$(git -C "$ROOT" rev-parse --show-prefix 2>/dev/null)" || [ -n "$prefix" ]; then
    fail "managed script inventory requires the Git repository root"
    return 1
  fi

  # Bash 3.2 cannot wait for process substitutions. A private NUL-list lets us
  # check Git's status before parsing, without losing spaces/newlines in names.
  if ! inventory="$(mktemp "${TMPDIR:-/tmp}/dotfiles-doctor.XXXXXX" 2>/dev/null)"; then
    fail "managed script inventory cannot create a private temporary file"
    return 1
  fi
  if ! git -C "$ROOT" ls-files --cached --others --exclude-standard -z -- "${paths[@]}" >"$inventory" 2>/dev/null; then
    rm -f -- "$inventory"
    fail "managed script inventory failed (git ls-files)"
    return 1
  fi
  while IFS= read -r -d '' path; do
    case "$path" in *.sh|*.fish) ;; *) continue ;; esac
    is_managed_script_file "$path" "${roots[@]}" || continue
    case "$path" in
      *.sh) shell_scripts+=("$ROOT/$path") ;;
      *.fish) fish_scripts+=("$ROOT/$path") ;;
    esac
  done <"$inventory"
  rm -f -- "$inventory"
  return 0
}

check_shell_scripts() {
  section "Shell Scripts"
  [ "${#shell_scripts[@]}" -gt 0 ] || return 0

  local script
  for script in "${shell_scripts[@]}"; do
    if bash -n "$script" 2>/dev/null; then
      pass "syntax ${script#$ROOT/}"
    else
      fail "syntax ${script#$ROOT/}"
    fi

    if [ -x "$script" ]; then
      pass "executable ${script#$ROOT/}"
    else
      warn "not executable ${script#$ROOT/}"
    fi
  done
}

check_fish_config() {
  section "Fish Config"
  if ! command -v fish >/dev/null 2>&1; then
    fail "fish not found"
    return 0
  fi

  local fn has_config=0
  if [ "${#fish_scripts[@]}" -gt 0 ]; then
    for fn in "${fish_scripts[@]}"; do
      [ "$fn" = "$ROOT/.config/fish/config.fish" ] && has_config=1
      # Fish accepts one script; subsequent positional arguments are its argv.
      if fish --no-config -n "$fn" 2>/dev/null; then
        pass "fish syntax ${fn#$ROOT/}"
      else
        fail "fish syntax ${fn#$ROOT/}"
      fi
    done
  fi
  if [ "$has_config" -eq 0 ]; then
    fail "managed .config/fish/config.fish missing or excluded"
  fi
}

check_dotfiles_cli() {
  section "Dotfiles CLI"

  if [ -x "$ROOT/bin/dotfiles" ]; then
    pass "bin/dotfiles executable"
  else
    fail "bin/dotfiles missing or not executable"
    return 0
  fi

  if bash -n "$ROOT/bin/dotfiles" 2>/dev/null; then
    pass "syntax bin/dotfiles"
  else
    fail "syntax bin/dotfiles"
  fi

  if "$ROOT/bin/dotfiles" commands --check >/dev/null 2>&1; then
    pass "dotfiles commands --check"
  else
    fail "dotfiles commands --check"
  fi

  if "$ROOT/bin/dotfiles" apps --check >/dev/null 2>&1; then
    pass "dotfiles apps --check"
  else
    fail "dotfiles apps --check"
  fi

  if "$ROOT/bin/dotfiles" open --check >/dev/null 2>&1; then
    pass "dotfiles open --check"
  else
    fail "dotfiles open --check"
  fi

  if "$ROOT/bin/dotfiles" actions --check >/dev/null 2>&1; then
    pass "dotfiles actions --check"
  else
    fail "dotfiles actions --check"
  fi

  local installed
  installed="$(command -v dotfiles 2>/dev/null || true)"
  if [ -n "$installed" ]; then
    if [ "$(realpath "$installed" 2>/dev/null)" = "$(realpath "$ROOT/bin/dotfiles" 2>/dev/null)" ]; then
      pass "dotfiles in PATH -> $ROOT/bin/dotfiles"
      if dotfiles commands --check >/dev/null 2>&1; then
        pass "installed dotfiles commands --check"
      else
        fail "installed dotfiles commands --check"
      fi
    else
      warn "dotfiles in PATH points to $installed"
    fi
  fi
}

probe_brewfile() {
  # 0 = satisfied, 1 = recognized unmet formulae/casks, 2 = query/protocol error.
  brewfile_unmet=()
  local output status line banner=0 footer=0
  local reason='^→ (Formula|Cask) ([^[:space:]]+) needs to be installed( or updated)?\.$'
  if output="$(
    # These filters would hide outdated/missing entries. Clear them only here.
    unset HOMEBREW_BUNDLE_NO_UPGRADE HOMEBREW_BUNDLE_BREW_SKIP HOMEBREW_BUNDLE_CASK_SKIP
    unset HOMEBREW_BUNDLE_CHECK_ALREADY_OUTPUT_FORMULAE_ERRORS
    HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ANALYTICS=1 HOMEBREW_NO_COLOR=1 \
      brew bundle check --verbose --file="$ROOT/Brewfile" "$@" 2>&1
  )"; then
    [ "$output" = "The Brewfile's dependencies are satisfied." ] && return 0
    return 2
  else
    status=$?
  fi
  [ "$status" -eq 1 ] || return 2

  # Exit 1 alone also means invalid Brewfile/query failure. Require the complete
  # known bundle diagnostic; do not guess from arbitrary error text.
  while IFS= read -r line; do
    case "$line" in
      "brew bundle can't satisfy your Brewfile's dependencies.") banner=1 ;;
      'Satisfy missing dependencies with `brew bundle install`.') footer=1 ;;
      '') ;;
      *)
        [[ "$line" =~ $reason ]] || return 2
        if [ "${1:-}" = "--no-upgrade" ] && [ -n "${BASH_REMATCH[3]}" ]; then
          return 2
        fi
        brewfile_unmet+=("${BASH_REMATCH[1]} ${BASH_REMATCH[2]}")
        ;;
    esac
  done <<<"$output"
  [ "$banner" -eq 1 ] && [ "$footer" -eq 1 ] && [ "${#brewfile_unmet[@]}" -gt 0 ] || return 2
  return 1
}

check_brewfile() {
  [ "$OS" = "Darwin" ] || return 0
  [ -f "$ROOT/Brewfile" ] || return 0

  section "Homebrew"
  if ! command -v brew >/dev/null 2>&1; then
    fail "brew not found"
    return 0
  fi

  local status file item candidate found missing="" outdated=""
  printf -v file '%q' "$ROOT/Brewfile"
  local hint="inspect: brew bundle check --verbose --file=$file"
  if probe_brewfile; then
    pass "Brewfile satisfied"
    return 0
  else
    status=$?
  fi
  if [ "$status" -ne 1 ]; then
    fail "Homebrew Brewfile check failed or returned unsupported output; $hint"
    return 0
  fi
  local all_unmet=("${brewfile_unmet[@]}")
  if probe_brewfile --no-upgrade; then
    :
  else
    status=$?
    if [ "$status" -ne 1 ]; then
      fail "Homebrew Brewfile check failed or returned unsupported output; $hint"
      return 0
    fi
  fi

  if [ "${#brewfile_unmet[@]}" -gt 0 ]; then
    for item in "${brewfile_unmet[@]}"; do
      found=0
      for candidate in "${all_unmet[@]}"; do
        [ "$item" = "$candidate" ] && found=1
      done
      if [ "$found" -eq 0 ]; then
        fail "Homebrew Brewfile check failed (inconsistent snapshots); $hint"
        return 0
      fi
      missing="${missing:+$missing, }$item"
    done
  fi
  for item in "${all_unmet[@]}"; do
    found=0
    if [ "${#brewfile_unmet[@]}" -gt 0 ]; then
      for candidate in "${brewfile_unmet[@]}"; do
        [ "$item" = "$candidate" ] && found=1
      done
    fi
    [ "$found" -eq 1 ] || outdated="${outdated:+$outdated, }$item"
  done
  [ -z "$missing" ] || warn "Brewfile missing packages: $missing; review then install missing entries; $hint --no-upgrade"
  [ -z "$outdated" ] || warn "Brewfile outdated packages: $outdated; review targeted upgrades; $hint"
}

check_git_safety() {
  section "Git Safety"

  if ! git -C "$ROOT" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    fail "$ROOT is not a git repository"
    return 0
  fi

  local tracked_secret=0
  local path
  while IFS= read -r path; do
    case "$path" in
      .env|.env.*|*.pem|*.key|*token*|*credentials*|client_secret*.json|client_secrets*.json|.config/gh/hosts.yml|.config/fish/fish_variables|pi/agent/auth.json|pi/agent/sessions/*|pi/youtube_credentials/*)
        [ "$mode" = "full" ] && red "  FAIL tracked secret-like path: $path"
        tracked_secret=1
        ;;
    esac
  done < <(git -C "$ROOT" ls-files)

  if [ "$tracked_secret" -eq 0 ]; then
    pass "no tracked secret-like paths"
  else
    failures=$((failures + 1))
    checks=$((checks + 1))
  fi

  if git -C "$ROOT" diff --cached --quiet; then
    pass "no staged changes"
  else
    warn "there are staged changes"
  fi
}

check_tmux_live() {
  section "Tmux"
  if ! command -v tmux >/dev/null 2>&1; then
    fail "tmux not found"
    return 0
  fi

  if tmux list-keys -T prefix U >/dev/null 2>&1; then
    pass "tmux key table readable"
  else
    warn "tmux server not running or key table unavailable"
  fi

  local default_shell default_command
  default_shell="$(tmux show-options -gv default-shell 2>/dev/null || true)"
  case "${default_shell##*/}" in
    fish) pass "tmux default-shell $default_shell" ;;
    "") warn "tmux default-shell unavailable" ;;
    *) warn "tmux default-shell $default_shell; expected fish" ;;
  esac

  default_command="$(tmux show-options -gv default-command 2>/dev/null || true)"
  if [ -z "$default_command" ] || [ "$default_command" = "exec fish" ]; then
    pass "tmux default-command ${default_command:-empty}"
  else
    warn "tmux default-command $default_command; expected empty or exec fish"
  fi

  if [ -x "$ROOT/.config/tmux/scripts/tmux-new-session.sh" ]; then
    pass "tmux-new-session.sh executable"
  else
    fail "tmux-new-session.sh is missing or not executable"
  fi
}

check_macos_bar_stack() {
  [ "$OS" = "Darwin" ] || return 0

  section "SketchyBar / Window Manager"

  local theme_file="$HOME/.local/state/dotfiles/theme/sketchybar.env"
  local expected_height actual_external bar_json bar_height agent_drawing current_theme line

  check_optional_command sketchybar
  check_optional_command yabai
  check_optional_command skhd

  if command -v launchctl >/dev/null 2>&1; then
    local launchctl_list
    launchctl_list="$(launchctl list 2>/dev/null || true)"

    if printf '%s\n' "$launchctl_list" | grep -q 'homebrew.mxcl.sketchybar'; then
      pass "SketchyBar launch agent loaded"
    else
      warn "SketchyBar launch agent not loaded"
    fi

    if printf '%s\n' "$launchctl_list" | grep -q 'com.koekeishiya.skhd'; then
      pass "skhd launch agent loaded"
    else
      warn "skhd launch agent not loaded"
    fi

    if printf '%s\n' "$launchctl_list" | grep -Eq 'com\.asmvik\.yabai|com\.koekeishiya\.yabai'; then
      pass "yabai launch agent loaded"
    else
      warn "yabai launch agent not loaded"
    fi
  fi

  if [ -f "$theme_file" ]; then
    pass "SketchyBar theme generated"
  else
    current_theme="catppuccin-mocha"
    if IFS= read -r line <"$HOME/.local/state/dotfiles/theme/current" 2>/dev/null; then
      current_theme="${line:-$current_theme}"
    fi
    warn "SketchyBar theme missing; run: dotfiles theme set $current_theme"
  fi

  expected_height="34"
  if [ -f "$theme_file" ]; then
    while IFS= read -r line; do
      case "$line" in
        'export SKETCHYBAR_HEIGHT='*)
          expected_height="${line#export SKETCHYBAR_HEIGHT=}"
          break
          ;;
      esac
    done <"$theme_file"
    expected_height="${expected_height:-34}"
  fi

  if command -v sketchybar >/dev/null 2>&1; then
    bar_json="$(sketchybar --query bar 2>/dev/null || true)"
    if [ -n "$bar_json" ] && command -v jq >/dev/null 2>&1; then
      bar_height="$(printf '%s' "$bar_json" | jq -r '.height // empty' 2>/dev/null || true)"
      if [ "$bar_height" = "$expected_height" ]; then
        pass "SketchyBar height $bar_height"
      else
        warn "SketchyBar height ${bar_height:-unknown}; expected $expected_height"
      fi
    else
      warn "SketchyBar live query unavailable"
    fi

    if sketchybar --query agent_notify >/dev/null 2>&1; then
      agent_drawing="$(sketchybar --query agent_notify 2>/dev/null | jq -r '.geometry.drawing // empty' 2>/dev/null || true)"
      pass "SketchyBar agent_notify item${agent_drawing:+ ($agent_drawing)}"
    else
      warn "SketchyBar agent_notify item missing"
    fi
  fi

  if command -v yabai >/dev/null 2>&1; then
    actual_external="$(yabai -m config external_bar 2>/dev/null || true)"
    if [ "$actual_external" = "main:${expected_height}:0" ]; then
      pass "yabai external_bar $actual_external"
    else
      warn "yabai external_bar ${actual_external:-unknown}; expected main:${expected_height}:0"
    fi
  fi
}

main() {
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --summary) mode="summary" ;;
      --json) mode="json" ;;
      -h|--help)
        cat <<'EOF'
Usage: ./doctor.sh [--summary|--json]

Run dotfiles health checks.

Options:
  --summary  Print one-line machine-friendly status
  --json     Emit JSON summary (requires jq)
EOF
        return 0
        ;;
      *) echo "Unknown option for doctor.sh: $1" >&2; return 2 ;;
    esac
    shift
  done

  if [ "$mode" = "full" ]; then
    printf '\n'
    green "Dotfiles doctor"
    dim "root: $ROOT"
    dim "os:   $OS"
  fi

  check_required_commands
  check_tool_versions
  check_dev_tools
  check_primary_shell
  check_config_drift
  check_symlinks
  if collect_managed_scripts; then
    check_shell_scripts
    check_fish_config
  fi
  check_dotfiles_cli
  check_brewfile
  check_git_safety
  check_tmux_live
  check_macos_bar_stack

  [ "$mode" = "full" ] && printf '\n'

  if [ "$mode" = "json" ]; then
    if command -v jq >/dev/null 2>&1; then
      jq -n \
        --arg root "$ROOT" \
        --arg os "$OS" \
        --argjson checks "$checks" \
        --argjson failures "$failures" \
        --argjson warnings "$warnings" \
        '{ok: ($failures == 0), root: $root, os: $os, checks: $checks, failures: $failures, warnings: $warnings}'
    else
      printf '{"ok":%s,"root":"%s","os":"%s","checks":%s,"failures":%s,"warnings":%s}\n' \
        "$([ "$failures" -eq 0 ] && printf true || printf false)" "$ROOT" "$OS" "$checks" "$failures" "$warnings"
    fi
  elif [ "$mode" = "summary" ]; then
    if [ "$failures" -gt 0 ]; then
      printf 'FAIL %s failures, %s warnings, %s checks\n' "$failures" "$warnings" "$checks"
    elif [ "$warnings" -gt 0 ]; then
      printf 'WARN %s warnings, %s checks\n' "$warnings" "$checks"
    else
      printf 'OK %s checks\n' "$checks"
    fi
  elif [ "$failures" -gt 0 ]; then
    red "Result: $failures failures, $warnings warnings, $checks checks"
  elif [ "$warnings" -gt 0 ]; then
    yellow "Result: $warnings warnings, $checks checks"
  else
    green "Result: all $checks checks passed"
  fi

  if [ "$failures" -gt 0 ]; then
    exit 1
  fi
}

main "$@"
