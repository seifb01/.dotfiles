#!/usr/bin/env bash
set -euo pipefail

DOTFILES_DIR="$HOME/.dotfiles"

copy_if_exists() {
  local src="$1"
  local dest="$2"
  if [[ -e "$src" ]]; then
    mkdir -p "$(dirname "$dest")"
    cp -L "$src" "$dest"
    echo "Copied: $src -> $dest"
  else
    echo "Skipped (not found): $src"
  fi
}

# Zsh, Starship, Sheldon
copy_if_exists "$HOME/.zshrc" "$DOTFILES_DIR/zsh/.zshrc"
copy_if_exists "$HOME/.config/starship.toml" "$DOTFILES_DIR/zsh/.config/starship.toml"
copy_if_exists "$HOME/.config/sheldon/plugins.toml" "$DOTFILES_DIR/zsh/.config/sheldon/plugins.toml"

# Tmux
copy_if_exists "$HOME/.tmux.conf" "$DOTFILES_DIR/tmux/.tmux.conf"

# Ptyxis Terminal Palette & dconf
copy_if_exists \
  "$HOME/.local/share/org.gnome.Ptyxis/palettes/tokyonight.palette" \
  "$DOTFILES_DIR/terminal/.local/share/org.gnome.Ptyxis/palettes/tokyonight.palette"

if command -v dconf &>/dev/null; then
  dconf dump /org/gnome/Ptyxis/ > "$DOTFILES_DIR/terminal/ptyxis.dconf" || true
  dconf dump /org/gnome/desktop/interface/ | grep -E "^\[/|enable-animations" > "$DOTFILES_DIR/terminal/gnome-interface.dconf" || true
  echo "Dumped dconf settings."
fi

# Git
copy_if_exists "$HOME/.gitconfig" "$DOTFILES_DIR/git/.gitconfig"

# System-level configs (/etc)
copy_if_exists "/etc/docker/daemon.json" "$DOTFILES_DIR/system/etc/docker/daemon.json"
copy_if_exists "/etc/systemd/journald.conf.d/00-size-limit.conf" "$DOTFILES_DIR/system/etc/systemd/journald.conf.d/00-size-limit.conf"
copy_if_exists "/etc/systemd/resolved.conf.d/dns_over_tls.conf" "$DOTFILES_DIR/system/etc/systemd/resolved.conf.d/dns_over_tls.conf"
copy_if_exists "/etc/sysctl.d/99-performance.conf" "$DOTFILES_DIR/system/etc/sysctl.d/99-performance.conf"
copy_if_exists "/etc/systemd/zram-generator.conf" "$DOTFILES_DIR/system/etc/systemd/zram-generator.conf"
copy_if_exists "/etc/udev/rules.d/90-disable-mouse-wakeup.rules" "$DOTFILES_DIR/system/etc/udev/rules.d/90-disable-mouse-wakeup.rules"

echo "Sync complete."
