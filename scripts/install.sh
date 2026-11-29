#!/usr/bin/env bash
set -euo pipefail

DOTFILES_DIR="$HOME/.dotfiles"

sudo apt-get update && sudo apt-get install -y stow

cd "$DOTFILES_DIR"
stow --adopt -t "$HOME" zsh tmux terminal
[[ -f "$DOTFILES_DIR/git/.gitconfig" ]] && stow --adopt -t "$HOME" git

if command -v dconf &>/dev/null; then
  [[ -s "$DOTFILES_DIR/terminal/ptyxis.dconf" ]] && dconf load /org/gnome/Ptyxis/ < "$DOTFILES_DIR/terminal/ptyxis.dconf"
  [[ -s "$DOTFILES_DIR/terminal/gnome-interface.dconf" ]] && dconf load /org/gnome/desktop/interface/ < "$DOTFILES_DIR/terminal/gnome-interface.dconf"
fi

# Deploy /etc/docker/daemon.json if Docker is installed
if [[ -f "$DOTFILES_DIR/system/etc/docker/daemon.json" ]]; then
  sudo mkdir -p /etc/docker
  sudo install -m 644 -o root -g root "$DOTFILES_DIR/system/etc/docker/daemon.json" /etc/docker/daemon.json
  if systemctl is-active --quiet docker; then
    sudo systemctl restart docker
  fi
  echo "Installed /etc/docker/daemon.json."
fi

echo "Dotfiles stowed and system configs restored."
