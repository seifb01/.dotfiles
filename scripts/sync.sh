#!/usr/bin/env bash
set -euo pipefail

DOTFILES_DIR="$HOME/.dotfiles"

sync_file() {
  local src="$1"
  local dest="$2"
  if [[ ! -e "$src" ]]; then
    echo "Skipped (not found): $src"
    return 0
  fi
  if [[ -e "$dest" && "$src" -ef "$dest" ]]; then
    echo "Already stowed (in sync): $src"
    return 0
  fi
  mkdir -p "$(dirname "$dest")"
  cp -L "$src" "$dest"
  echo "Synced: $src -> $dest"
}

# Stow-managed dotfiles (safe no-op when symlinked; copies if materialized)
sync_file "$HOME/.zshenv" "$DOTFILES_DIR/zsh/.zshenv"
sync_file "$HOME/.zshrc" "$DOTFILES_DIR/zsh/.zshrc"
sync_file "$HOME/.config/starship.toml" "$DOTFILES_DIR/zsh/.config/starship.toml"
sync_file "$HOME/.config/sheldon/plugins.toml" "$DOTFILES_DIR/zsh/.config/sheldon/plugins.toml"
sync_file "$HOME/.tmux.conf" "$DOTFILES_DIR/tmux/.tmux.conf"
sync_file "$HOME/.gitconfig" "$DOTFILES_DIR/git/.gitconfig"
sync_file "$HOME/.config/aider/aider.conf.yml" "$DOTFILES_DIR/aider/.config/aider/aider.conf.yml"
sync_file "$HOME/.local/bin/workstation-healthcheck" "$DOTFILES_DIR/systemd/.local/bin/workstation-healthcheck"
sync_file "$HOME/.config/systemd/user/workstation-health.service" "$DOTFILES_DIR/systemd/.config/systemd/user/workstation-health.service"
sync_file "$HOME/.config/systemd/user/workstation-health.timer" "$DOTFILES_DIR/systemd/.config/systemd/user/workstation-health.timer"
sync_file "$HOME/.config/systemd/user/uv-cache-prune.service" "$DOTFILES_DIR/systemd/.config/systemd/user/uv-cache-prune.service"
sync_file "$HOME/.config/systemd/user/uv-cache-prune.timer" "$DOTFILES_DIR/systemd/.config/systemd/user/uv-cache-prune.timer"
sync_file \
  "$HOME/.local/share/org.gnome.Ptyxis/palettes/tokyonight.palette" \
  "$DOTFILES_DIR/terminal/.local/share/org.gnome.Ptyxis/palettes/tokyonight.palette"

# SSH config (copied rather than stowed so ~/.ssh/config keeps strict 0600 permissions)
sync_file "$HOME/.ssh/config" "$DOTFILES_DIR/ssh/config"
[[ -f "$DOTFILES_DIR/ssh/config" ]] && chmod 644 "$DOTFILES_DIR/ssh/config"

# Ptyxis & GNOME dconf dumps (stored in dconf/ outside Stow packages)
if command -v dconf &>/dev/null; then
  mkdir -p "$DOTFILES_DIR/dconf"
  dconf dump /org/gnome/Ptyxis/ > "$DOTFILES_DIR/dconf/ptyxis.dconf" || true
  dconf dump /org/gnome/desktop/interface/ | grep -E "^\[/|enable-animations" > "$DOTFILES_DIR/dconf/gnome-interface.dconf" || true
  echo "Dumped dconf settings."
fi

# VS Code extensions manifest
if command -v code &>/dev/null; then
  mkdir -p "$DOTFILES_DIR/vscode"
  code --list-extensions | LC_ALL=C sort > "$DOTFILES_DIR/vscode/extensions.txt"
  echo "Exported VS Code extensions."
fi

# System-level configs (/etc)
sync_file "/etc/docker/daemon.json" "$DOTFILES_DIR/system/etc/docker/daemon.json"
sync_file "/etc/systemd/system/docker-prune.service" "$DOTFILES_DIR/system/etc/systemd/system/docker-prune.service"
sync_file "/etc/systemd/system/docker-prune.timer" "$DOTFILES_DIR/system/etc/systemd/system/docker-prune.timer"
sync_file "/etc/systemd/system/system-maintenance.service" "$DOTFILES_DIR/system/etc/systemd/system/system-maintenance.service"
sync_file "/etc/systemd/system/system-maintenance.timer" "$DOTFILES_DIR/system/etc/systemd/system/system-maintenance.timer"
sync_file "/usr/local/sbin/system-maintenance" "$DOTFILES_DIR/system/usr/local/sbin/system-maintenance"
sync_file "/etc/systemd/journald.conf.d/00-size-limit.conf" "$DOTFILES_DIR/system/etc/systemd/journald.conf.d/00-size-limit.conf"
sync_file "/etc/systemd/resolved.conf.d/dns_over_tls.conf" "$DOTFILES_DIR/system/etc/systemd/resolved.conf.d/dns_over_tls.conf"
sync_file "/etc/sysctl.d/99-performance.conf" "$DOTFILES_DIR/system/etc/sysctl.d/99-performance.conf"
sync_file "/etc/systemd/zram-generator.conf" "$DOTFILES_DIR/system/etc/systemd/zram-generator.conf"
sync_file "/etc/udev/rules.d/90-disable-mouse-wakeup.rules" "$DOTFILES_DIR/system/etc/udev/rules.d/90-disable-mouse-wakeup.rules"

echo "Sync complete."
