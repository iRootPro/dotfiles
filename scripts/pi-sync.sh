#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="$ROOT/pi/agent"
DEST="${PI_CODING_AGENT_DIR:-$HOME/.pi/agent}"
DRY_RUN=0

usage() {
  cat <<'EOF'
Usage: scripts/pi-sync.sh [--dry-run] <backup|restore|status>

Synchronize non-secret Pi coding agent config between this dotfiles repo and
~/.pi/agent. This script never copies auth.json, sessions, OAuth credentials,
or other secret-bearing runtime state.

Synced assets: extensions, skills, prompts, themes, global AGENTS.md, and
selected safe package config files such as intercom/config.json.
Logs, JSONL history, caches and dependency directories are excluded.

Both directions merge: matching files may be overwritten, but destination-only
assets are kept. Stale files must be reviewed and removed manually.
--dry-run previews changes without creating directories or copying files.
EOF
}

rsync_safe() {
  # Merge only: an older snapshot must not delete newer destination assets.
  local args=(-a)
  if [ "$DRY_RUN" = "1" ]; then
    args+=(-n -i)
  fi

  rsync "${args[@]}" \
    --exclude '__pycache__/' \
    --exclude '*.pyc' \
    --exclude 'logs/' \
    --exclude '*.log' \
    --exclude '*.jsonl' \
    --exclude '*.pid' \
    --exclude '*.sock' \
    --exclude 'cache/' \
    --exclude 'caches/' \
    --exclude '.cache/' \
    --exclude 'node_modules/' \
    --exclude '.env' \
    --exclude '.env.*' \
    --exclude '*.pem' \
    --exclude '*.key' \
    --exclude '*token*' \
    --exclude '*Token*' \
    --exclude '*credentials*' \
    --exclude '*Credentials*' \
    --exclude 'client_secret*.json' \
    --exclude 'client_secrets*.json' \
    --exclude 'auth.json' \
    --exclude 'sessions/' \
    --exclude 'npm/' \
    --exclude 'git/' \
    --exclude 'run-history.jsonl' \
    --exclude 'pi-codex-image-gen-install.json' \
    "$@"
}

secret_scan() {
  local found
  found="$(find "$SRC" -type f \( \
    -name '.env' -o -name '.env.*' -o \
    -iname '*token*' -o -iname '*credentials*' -o \
    -iname 'client_secret*.json' -o -iname 'client_secrets*.json' -o \
    -name '*.pem' -o -name '*.key' \
  \) -print 2>/dev/null || true)"

  if [ -n "$found" ]; then
    echo "Refusing: possible secret files found in repo Pi config:" >&2
    printf '%s\n' "$found" >&2
    return 1
  fi
}

status() {
  echo "Repo Pi config: $SRC"
  echo "Live Pi config: $DEST"
  echo ""
  echo "Tracked files:"
  find "$SRC" -type f | sed "s#^$ROOT/##" | sort || true
  echo ""
  if [ -d "$DEST/sessions" ]; then
    du -sh "$DEST/sessions" 2>/dev/null | sed 's/^/Live sessions: /'
  fi
}

backup() {
  if [ "$DRY_RUN" = "0" ]; then
    mkdir -p "$SRC/extensions" "$SRC/skills" "$SRC/themes"
  fi

  if [ -d "$DEST/extensions" ]; then
    rsync_safe "$DEST/extensions/" "$SRC/extensions/"
  fi

  if [ -d "$DEST/skills" ]; then
    rsync_safe "$DEST/skills/" "$SRC/skills/"
  fi

  if [ -d "$DEST/prompts" ]; then
    if [ "$DRY_RUN" = "0" ]; then
      mkdir -p "$SRC/prompts"
    fi
    rsync_safe "$DEST/prompts/" "$SRC/prompts/"
  fi

  if [ -d "$DEST/themes" ]; then
    if [ "$DRY_RUN" = "0" ]; then
      mkdir -p "$SRC/themes"
    fi
    rsync_safe "$DEST/themes/" "$SRC/themes/"
  fi

  if [ -f "$DEST/AGENTS.md" ]; then
    rsync_safe "$DEST/AGENTS.md" "$SRC/AGENTS.md"
  fi

  if [ -f "$DEST/intercom/config.json" ]; then
    if [ "$DRY_RUN" = "0" ]; then
      mkdir -p "$SRC/intercom"
    fi
    rsync_safe "$DEST/intercom/config.json" "$SRC/intercom/config.json"
  fi

  if [ "$DRY_RUN" = "0" ]; then
    secret_scan
  fi

  if [ "$DRY_RUN" = "1" ]; then
    echo "Dry run: would merge non-secret Pi assets into $SRC; no files changed."
  else
    echo "Backed up non-secret Pi assets into $SRC (destination-only assets kept)."
  fi
  echo "Review the git diff before committing. Secrets and excluded runtime state are not synced."
}

restore() {
  if [ "$DRY_RUN" = "0" ]; then
    mkdir -p "$DEST/extensions" "$DEST/skills" "$DEST/themes"
  fi

  if [ -d "$SRC/extensions" ]; then
    rsync_safe "$SRC/extensions/" "$DEST/extensions/"
  fi

  if [ -d "$SRC/skills" ]; then
    rsync_safe "$SRC/skills/" "$DEST/skills/"
  fi

  if [ -d "$SRC/prompts" ]; then
    if [ "$DRY_RUN" = "0" ]; then
      mkdir -p "$DEST/prompts"
    fi
    rsync_safe "$SRC/prompts/" "$DEST/prompts/"
  fi

  if [ -d "$SRC/themes" ]; then
    if [ "$DRY_RUN" = "0" ]; then
      mkdir -p "$DEST/themes"
    fi
    rsync_safe "$SRC/themes/" "$DEST/themes/"
  fi

  if [ -f "$SRC/AGENTS.md" ]; then
    rsync_safe "$SRC/AGENTS.md" "$DEST/AGENTS.md"
  fi

  if [ -f "$SRC/intercom/config.json" ]; then
    if [ "$DRY_RUN" = "0" ]; then
      mkdir -p "$DEST/intercom"
    fi
    rsync_safe "$SRC/intercom/config.json" "$DEST/intercom/config.json"
  fi

  if [ "$DRY_RUN" = "1" ]; then
    echo "Dry run: left $DEST/settings.json unchanged."
  elif [ ! -e "$DEST/settings.json" ] && [ ! -L "$DEST/settings.json" ] && [ -f "$SRC/settings.template.json" ]; then
    cp "$SRC/settings.template.json" "$DEST/settings.json"
    chmod 600 "$DEST/settings.json" 2>/dev/null || true
    echo "Created $DEST/settings.json from template."
  else
    echo "Left existing $DEST/settings.json unchanged."
  fi

  if [ "$DRY_RUN" = "1" ]; then
    echo "Dry run: would merge non-secret Pi assets into $DEST; no files changed."
  else
    echo "Restored non-secret Pi assets into $DEST (destination-only assets kept)."
    echo "Run: pi list"
  fi
}

cmd=""
for arg in "$@"; do
  case "$arg" in
    -n|--dry-run) DRY_RUN=1 ;;
    status|backup|restore) cmd="$arg" ;;
    -h|--help|help) usage; exit 0 ;;
    *) usage; exit 2 ;;
  esac
done

case "$cmd" in
  status) status ;;
  backup) backup ;;
  restore) restore ;;
  *) usage; exit 2 ;;
esac
