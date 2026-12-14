# New Machine Bootstrap

This repo is the source of truth for portable, non-secret dotfiles. Runtime state,
auth tokens, credentials, sessions, and machine-local files are restored outside
git.

## macOS

```bash
git clone git@github.com:iRootPro/dotfiles.git ~/dotfiles
cd ~/dotfiles
./install.sh --dry-run
./install.sh
./doctor.sh
```

`install.sh` installs Homebrew when missing, runs `brew bundle install --no-upgrade` from `Brewfile`,
links dotfiles into `$HOME`, installs tmux TPM, fonts, and Go dev tools.
Installation skips existing targets, but a package manager may still upgrade
dependencies needed by a missing package. Use `--links-only` to avoid package changes.

If `brew bundle` reports missing apps later:

```bash
brew bundle install --no-upgrade --file ~/dotfiles/Brewfile
```

## Linux

```bash
git clone git@github.com:iRootPro/dotfiles.git ~/dotfiles
cd ~/dotfiles
./install.sh --dry-run
./install.sh
./doctor.sh
```

Linux package support is best-effort for `apt`, `dnf`, and `pacman`. Some tools
are installed via Go/cargo/binary fallback when distro packages are unavailable.

## Manual Restore

After `install.sh`, restore local state that must not live in git:

- Fill `~/.gitconfig` from `.gitconfig.template`.
- Run `gh auth login` if GitHub CLI is needed.
- Restore SSH keys and add them to the agent.
- Restore app/service credentials from the password manager.
- Restore Pi secrets outside this repo's tracked files.
- Reopen terminal/tmux so shell and tmux configs reload cleanly.

## Update Existing Machine

```bash
cd ~/dotfiles
git pull
./install.sh --links-only --dry-run
./install.sh --links-only
./doctor.sh
```

Use `./update.sh` for plugin/tool updates and `./cleanup.sh` for audit-only
cleanup suggestions.

`./doctor.sh` should stay green after changes. It catches shell drift, stale
old-clone path references, broken symlinks, and tracked secret-like paths.

## Expected Layout

- Repo lives at `~/dotfiles` on new machines.
- `config/links.tsv` defines managed paths. OpenCode uses individual managed
  entries in an ordinary app directory. A matching existing directory link
  still works; migrating away from it requires moving that link aside first.
- Existing destinations are preserved by default. Review `./install.sh
  --dry-run --backup` before explicitly opting into replacement. To restore
  a destination, move the new link aside and move `.bak.*/original` back.
- Themes are chosen separately with `dotfiles theme set`.
- Fish is the primary login/terminal/tmux shell; Bash is used for scripts.
- Home files like `.zshrc` and `.tmux.conf` are symlinked; `.skhdrc` and `.yabairc` are macOS-only.
- Personal identity and secrets are restored manually or from a password manager.
