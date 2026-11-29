#!/usr/bin/env bash
set -euo pipefail

DOTFILES_DIR="$HOME/.dotfiles"

sudo apt-get update && sudo apt-get install -y \
  stow ripgrep fd-find bat git-delta eza systemd-zram-generator

cd "$DOTFILES_DIR"
stow --adopt -t "$HOME" zsh tmux terminal
[[ -f "$DOTFILES_DIR/git/.gitconfig" ]] && stow --adopt -t "$HOME" git

if command -v dconf &>/dev/null; then
  [[ -s "$DOTFILES_DIR/terminal/ptyxis.dconf" ]] && dconf load /org/gnome/Ptyxis/ < "$DOTFILES_DIR/terminal/ptyxis.dconf"
  [[ -s "$DOTFILES_DIR/terminal/gnome-interface.dconf" ]] && dconf load /org/gnome/desktop/interface/ < "$DOTFILES_DIR/terminal/gnome-interface.dconf"
fi

# Deploy /etc/docker/daemon.json
if [[ -f "$DOTFILES_DIR/system/etc/docker/daemon.json" ]]; then
  sudo mkdir -p /etc/docker
  sudo install -m 644 -o root -g root "$DOTFILES_DIR/system/etc/docker/daemon.json" /etc/docker/daemon.json
  if systemctl is-active --quiet docker; then
    sudo systemctl restart docker
  fi
fi

# Deploy journald size cap & enable SSD TRIM
if [[ -f "$DOTFILES_DIR/system/etc/systemd/journald.conf.d/00-size-limit.conf" ]]; then
  sudo mkdir -p /etc/systemd/journald.conf.d
  sudo install -m 644 -o root -g root \
    "$DOTFILES_DIR/system/etc/systemd/journald.conf.d/00-size-limit.conf" \
    /etc/systemd/journald.conf.d/00-size-limit.conf
  sudo systemctl restart systemd-journald
  sudo systemctl enable --now fstrim.timer
fi

# Deploy systemd-resolved DNS-over-TLS
if [[ -f "$DOTFILES_DIR/system/etc/systemd/resolved.conf.d/dns_over_tls.conf" ]]; then
  sudo mkdir -p /etc/systemd/resolved.conf.d
  sudo install -m 644 -o root -g root \
    "$DOTFILES_DIR/system/etc/systemd/resolved.conf.d/dns_over_tls.conf" \
    /etc/systemd/resolved.conf.d/dns_over_tls.conf
  sudo systemctl restart systemd-resolved
fi

# Deploy sysctl performance tuning (BBR + VFS cache)
if [[ -f "$DOTFILES_DIR/system/etc/sysctl.d/99-performance.conf" ]]; then
  sudo mkdir -p /etc/sysctl.d
  sudo install -m 644 -o root -g root \
    "$DOTFILES_DIR/system/etc/sysctl.d/99-performance.conf" \
    /etc/sysctl.d/99-performance.conf
  sudo sysctl --system > /dev/null
fi

# Deploy zRAM compressed swap
if [[ -f "$DOTFILES_DIR/system/etc/systemd/zram-generator.conf" ]]; then
  sudo install -m 644 -o root -g root \
    "$DOTFILES_DIR/system/etc/systemd/zram-generator.conf" \
    /etc/systemd/zram-generator.conf
  sudo systemctl daemon-reload
  sudo systemctl restart systemd-zram-setup@zram0.service
fi

echo "Dotfiles stowed and system configs restored."
