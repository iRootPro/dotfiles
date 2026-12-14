#!/usr/bin/env bash
set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
OS="$(uname -s)"
DRY_RUN=0
BACKUP=0

# --- Цвета ---
green() { printf "\033[32m%s\033[0m\n" "$1"; }
yellow() { printf "\033[33m%s\033[0m\n" "$1"; }
red() { printf "\033[31m%s\033[0m\n" "$1"; }

# --- Симлинки ---
check_parent_dirs() {
  local parent="${1%/*}"
  while [ "$parent" != "${HOME%/}" ]; do
    if [ -L "$parent" ] || { [ -e "$parent" ] && [ ! -d "$parent" ]; }; then
      red "  Конфликт: родительский путь $parent — не обычный каталог" >&2
      return 1
    fi
    parent="${parent%/*}"
  done
}

link_config() {
  local src="$1" dst="$2" action="$3" backup="" src_real dst_real
  if [ ! -e "$src" ]; then
    red "  Отсутствует источник: $src" >&2
    return 1
  fi
  src_real="$(realpath "$src")" || return 1
  if [ -e "$dst" ]; then
    dst_real="$(realpath "$dst" 2>/dev/null)" || return 1
    [ "$dst_real" != "$src_real" ] || return 0
  fi

  check_parent_dirs "$dst" || return 1

  if [ -e "$dst" ] || [ -L "$dst" ]; then
    if [ "$BACKUP" -eq 0 ]; then
      red "  Конфликт: $dst уже существует (для замены с бэкапом: --backup)" >&2
      return 1
    fi
    if [ "$action" != "apply" ]; then
      yellow "  Бэкап и замена: $dst → $src"
      return 0
    fi
    backup="$(mktemp -d "${dst}.bak.XXXXXXXX")" || return 1
    if ! mv "$dst" "$backup/original"; then
      rmdir "$backup"
      return 1
    fi
    yellow "  Бэкап: $dst → $backup/original"
  elif [ "$action" != "apply" ]; then
    green "  Ссылка: $dst → $src"
    return 0
  fi

  mkdir -p "${dst%/*}" || return 1
  if ! ln -ns "$src" "$dst"; then
    if [ -n "$backup" ] && [ ! -e "$dst" ] && [ ! -L "$dst" ]; then
      mv "$backup/original" "$dst" && rmdir "$backup"
    fi
    return 1
  fi
  green "  ✓ $dst → $src"
}

# --- Установка пакетов ---
install_linux_packages() {
  local manager="$1"
  shift
  local package status failed=0

  for package in "$@"; do
    case "$manager" in
      apt)
        status="$(dpkg-query -W -f='${db:Status-Status}' "$package" 2>/dev/null)" || status=""
        [ "$status" != "installed" ] || continue
        sudo apt install --no-upgrade -y -qq "$package" >/dev/null 2>&1 || failed=1
        ;;
      dnf)
        rpm -q "$package" >/dev/null 2>&1 && continue
        sudo dnf install -y "$package" >/dev/null 2>&1 || failed=1
        ;;
      pacman)
        pacman -Q "$package" >/dev/null 2>&1 && continue
        sudo pacman -S --noconfirm --needed "$package" >/dev/null 2>&1 || failed=1
        ;;
    esac
  done

  [ "$failed" -eq 0 ] || yellow "  Некоторые пакеты не установились; попробую fallback-установщики"
}

install_packages() {
  if [ "$OS" = "Darwin" ]; then
    local brew_bin
    if ! command -v brew &>/dev/null; then
      if [ ! -x /opt/homebrew/bin/brew ] && [ ! -x /usr/local/bin/brew ]; then
        yellow "Установка Homebrew..."
        /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
      fi
      for brew_bin in /opt/homebrew/bin/brew /usr/local/bin/brew; do
        [ -x "$brew_bin" ] || continue
        export PATH="${brew_bin%/*}:$PATH"
        break
      done
    fi
    green "Установка недостающих пакетов через brew bundle..."
    HOMEBREW_NO_AUTO_UPDATE=1 brew bundle install --no-upgrade --file="$DOTFILES/Brewfile"

  elif [ "$OS" = "Linux" ]; then
    if command -v apt &>/dev/null; then
      green "Установка пакетов через apt..."
      sudo apt update -qq
      install_linux_packages apt git curl fontconfig xz-utils neovim tmux fish kitty fzf ripgrep fd-find bat jq direnv zsh-autosuggestions zsh-syntax-highlighting golang-go cargo btop
      # Пакеты которых нет в apt — через cargo/go/binary
      install_from_binary
    elif command -v dnf &>/dev/null; then
      green "Установка пакетов через dnf..."
      install_linux_packages dnf git curl fontconfig xz neovim tmux fish kitty fzf ripgrep fd-find bat jq direnv zsh-autosuggestions zsh-syntax-highlighting golang cargo btop
      install_from_binary
    elif command -v pacman &>/dev/null; then
      green "Установка пакетов через pacman..."
      install_linux_packages pacman git curl fontconfig xz neovim tmux fish kitty fzf ripgrep fd bat eza git-delta starship zoxide jq direnv lazygit btop go rust
      install_from_binary
    else
      red "Неизвестный пакетный менеджер. Установи пакеты вручную."
      return 1
    fi
  fi
}

install_from_binary() {
  # starship
  if ! command -v starship &>/dev/null; then
    yellow "Установка starship..."
    curl -sS https://starship.rs/install.sh | sh -s -- -y
  fi
  # zoxide
  if ! command -v zoxide &>/dev/null; then
    yellow "Установка zoxide..."
    curl -sSfL https://raw.githubusercontent.com/ajeetdsouza/zoxide/main/install.sh | sh
  fi
  # eza
  if ! command -v eza &>/dev/null; then
    yellow "Установка eza..."
    cargo install eza 2>/dev/null || yellow "  Пропущено (нужен cargo)"
  fi
  # delta
  if ! command -v delta &>/dev/null; then
    yellow "Установка delta..."
    cargo install git-delta 2>/dev/null || yellow "  Пропущено (нужен cargo)"
  fi
  # lazygit
  if ! command -v lazygit &>/dev/null; then
    yellow "Установка lazygit..."
    go install github.com/jesseduffield/lazygit@latest 2>/dev/null || yellow "  Пропущено (нужен go)"
  fi
  # sesh
  if ! command -v sesh &>/dev/null; then
    yellow "Установка sesh..."
    go install github.com/joshmedeski/sesh/v2@latest 2>/dev/null || yellow "  Пропущено (нужен go)"
  fi
  # workmux: portable agent-worktree helper. Homebrew installs it on macOS;
  # on Linux Cargo is the documented fallback.
  if ! command -v workmux &>/dev/null; then
    yellow "Установка workmux..."
    cargo install workmux 2>/dev/null || yellow "  Пропущено (нужен cargo; установи workmux вручную)"
  fi
  # gitmux
  if ! command -v gitmux &>/dev/null; then
    yellow "Установка gitmux..."
    go install github.com/arl/gitmux@latest 2>/dev/null || yellow "  Пропущено (нужен go)"
  fi
  # bat на Ubuntu называется batcat
  if command -v batcat &>/dev/null && ! command -v bat &>/dev/null &&
     [ ! -e "$HOME/.local/bin/bat" ] && [ ! -L "$HOME/.local/bin/bat" ]; then
    mkdir -p "$HOME/.local/bin"
    ln -s "$(command -v batcat)" "$HOME/.local/bin/bat"
    green "  ✓ batcat → bat"
  fi
  # fd на Ubuntu называется fdfind
  if command -v fdfind &>/dev/null && ! command -v fd &>/dev/null &&
     [ ! -e "$HOME/.local/bin/fd" ] && [ ! -L "$HOME/.local/bin/fd" ]; then
    mkdir -p "$HOME/.local/bin"
    ln -s "$(command -v fdfind)" "$HOME/.local/bin/fd"
    green "  ✓ fdfind → fd"
  fi
}

# --- Линковка конфигов ---
link_configs() {
  local action="$1" platform src dst failed=0
  [ -r "$DOTFILES/config/links.tsv" ] || return 1
  while IFS=$'\t' read -r platform src dst; do
    case "$platform:$OS" in
      all:*|darwin:Darwin) ;;
      *) continue ;;
    esac
    if ! link_config "$DOTFILES/$src" "$HOME/$dst" "$action"; then
      [ "$action" != "apply" ] || return 1
      failed=1
    fi
  done <"$DOTFILES/config/links.tsv"
  return "$failed"
}

init_config_file() {
  local dst="$1" action="$2" template="${3:-}"
  [ ! -e "$dst" ] && [ ! -L "$dst" ] || return 0
  check_parent_dirs "$dst" || return 1
  if [ -n "$template" ] && [ ! -r "$template" ]; then
    red "  Не удалось прочитать шаблон: $template" >&2
    return 1
  fi
  if [ "$action" != "apply" ]; then
    green "  Создать: $dst"
    return 0
  fi
  mkdir -p "${dst%/*}" || return 1
  if [ -n "$template" ]; then
    (umask 077; set -o noclobber; cat "$template" >"$dst") || return 1
    yellow "  Скопирован .gitconfig.template → ~/.gitconfig — заполни имя и email!"
  else
    (set -o noclobber; : >"$dst")
  fi
}

configure() {
  local action="$1"
  link_configs "$action" &&
    init_config_file "$HOME/.gitconfig" "$action" "$DOTFILES/.gitconfig.template" &&
    init_config_file "$HOME/.local/state/sesh/projects.toml" "$action"
}

# --- Tmux Plugin Manager ---
install_tpm() {
  local tpm_dir="$HOME/.config/tmux/plugins/tpm"

  if [ -x "$tpm_dir/tpm" ]; then
    green "TPM уже установлен"
    return
  fi

  if ! command -v git &>/dev/null; then
    yellow "Git не найден — TPM пропущен"
    return
  fi

  yellow "Установка TPM..."
  mkdir -p "$(dirname "$tpm_dir")"
  git clone --depth=1 https://github.com/tmux-plugins/tpm "$tpm_dir"
  green "  ✓ TPM установлен"
}

# --- Установка шрифтов ---
install_fonts() {
  if fc-list 2>/dev/null | grep -qi "meslo" || [ -f "$HOME/Library/Fonts/MesloLGLDZNerdFontMono-Regular.ttf" ]; then
    green "Nerd Font уже установлен"
    return
  fi

  yellow "Установка MesloLGLDZ Nerd Font..."
  local font_dir
  if [ "$OS" = "Darwin" ]; then
    font_dir="$HOME/Library/Fonts"
  else
    font_dir="$HOME/.local/share/fonts"
    mkdir -p "$font_dir"
  fi

  local tmp
  tmp=$(mktemp -d)
  curl -sL "https://github.com/ryanoasis/nerd-fonts/releases/latest/download/Meslo.tar.xz" -o "$tmp/Meslo.tar.xz"
  tar -xf "$tmp/Meslo.tar.xz" -C "$font_dir"
  rm -rf "$tmp"

  if [ "$OS" = "Linux" ]; then
    fc-cache -fv >/dev/null 2>&1
  fi
  green "  ✓ Nerd Font установлен"
}

# --- Go tools ---
install_go_tools() {
  if ! command -v go &>/dev/null; then
    yellow "Go не установлен — пропускаю Go-утилиты"
    return
  fi

  local gobin gopath
  gobin="$(go env GOBIN)"
  if [ -z "$gobin" ]; then
    gopath="$(go env GOPATH)"
    gobin="${gopath%%:*}/bin"
  fi
  if ! command -v dlv &>/dev/null && [ ! -x "$gobin/dlv" ]; then
    go install github.com/go-delve/delve/cmd/dlv@latest
  fi
  if ! command -v gopls &>/dev/null && [ ! -x "$gobin/gopls" ]; then
    go install golang.org/x/tools/gopls@latest
  fi
}

# --- Main ---
usage() {
  cat <<'EOF'
Usage: ./install.sh [--packages-only | --links-only] [--dry-run] [--backup]

Default: install missing packages, apply configs, then install TPM.
  --packages-only  Install missing packages, fonts and Go tools; skip config links and TPM.
  --links-only     Apply config links and create missing local config files.
  --dry-run        Preview the selected steps without writing files or running installers.
  --backup         Move conflicting destinations to adjacent .bak.* directories before linking.
EOF
}

main() {
  local mode="all"
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --packages-only|--links-only)
        if [ "$mode" != "all" ]; then usage >&2; return 2; fi
        mode="$1"
        ;;
      --dry-run) DRY_RUN=1 ;;
      --backup) BACKUP=1 ;;
      -h|--help) usage; return 0 ;;
      *) usage >&2; return 2 ;;
    esac
    shift
  done

  if [ "$mode" != "--packages-only" ]; then
    configure "preview" || return 1
  fi
  if [ "$DRY_RUN" -eq 1 ]; then
    [ "$mode" = "--links-only" ] || green "  Установка недостающих пакетов, шрифтов и Go-утилит ($OS)"
    [ "$mode" != "all" ] || green "  Установка TPM при его отсутствии"
    return 0
  fi
  # Apply and bootstrap operations in different checkouts can target the same HOME.
  INSTALL_LOCK="$HOME/.dotfiles-install.lock"
  if ! mkdir "$INSTALL_LOCK"; then
    red "Не удалось создать $INSTALL_LOCK. Проверь, не запущена ли другая установка." >&2
    return 1
  fi
  trap 'rmdir "$INSTALL_LOCK"' EXIT

  if [ "$mode" != "--links-only" ]; then
    install_packages
    [ "$OS" = "Darwin" ] || install_fonts
    install_go_tools
  fi
  if [ "$mode" != "--packages-only" ]; then
    configure "apply" || return 1
  fi
  if [ "$mode" = "all" ]; then
    install_tpm
  fi
  rmdir "$INSTALL_LOCK"
  trap - EXIT
  green "Готово. Для проверки запусти ./doctor.sh"
}

main "$@"
