#!/usr/bin/env bash
set -euo pipefail

DOTFILES_DIR="$HOME/.dotfiles"
BACKUP_DIR="$HOME/.dotfiles-backup-$(date +%Y%m%d-%H%M%S)"
ARCH=$(dpkg --print-architecture)
CODENAME=$(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}")

# Helper: deploy /etc file only if changed; returns 0 if updated, 1 if unchanged
deploy_etc() {
  local src="$1"
  local dest="$2"
  [[ -f "$src" ]] || return 1
  if [[ -f "$dest" ]] && sudo cmp -s "$src" "$dest"; then
    return 1
  fi
  sudo mkdir -p "$(dirname "$dest")"
  sudo install -m 644 -o root -g root "$src" "$dest"
  echo "Updated: $dest"
  return 0
}

# Helper: back up conflicting non-symlink files before Stow runs
backup_if_conflict() {
  local target="$1"
  if [[ -e "$target" && ! -L "$target" ]]; then
    mkdir -p "$BACKUP_DIR"
    mv "$target" "$BACKUP_DIR/"
    echo "Backed up existing $target -> $BACKUP_DIR/"
  fi
}

# 1. Core packages & APT repo prerequisites
sudo apt-get update && sudo apt-get install -y \
  ca-certificates curl gnupg lsb-release apt-transport-https \
  git jq stow zsh tmux \
  ripgrep fd-find bat git-delta eza \
  systemd-zram-generator

sudo install -m 0755 -d /etc/apt/keyrings

# 2. Configure official APT repos (Docker, HashiCorp Terraform, Kubernetes)
if [[ ! -f /etc/apt/sources.list.d/docker.list ]]; then
  curl -fsSL https://download.docker.com/linux/ubuntu/gpg \
    | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
  sudo chmod a+r /etc/apt/keyrings/docker.gpg
  echo "deb [arch=${ARCH} signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu ${CODENAME} stable" \
    | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null
fi

if [[ ! -f /etc/apt/sources.list.d/hashicorp.list ]]; then
  curl -fsSL https://apt.releases.hashicorp.com/gpg \
    | sudo gpg --dearmor -o /etc/apt/keyrings/hashicorp.gpg
  sudo chmod a+r /etc/apt/keyrings/hashicorp.gpg
  echo "deb [arch=${ARCH} signed-by=/etc/apt/keyrings/hashicorp.gpg] https://apt.releases.hashicorp.com ${CODENAME} main" \
    | sudo tee /etc/apt/sources.list.d/hashicorp.list > /dev/null
fi

if [[ ! -f /etc/apt/sources.list.d/kubernetes.list ]]; then
  K8S_MINOR=$(curl -fsSL https://dl.k8s.io/release/stable.txt | cut -d. -f1,2)
  curl -fsSL "https://pkgs.k8s.io/core:/stable:/${K8S_MINOR}/deb/Release.key" \
    | sudo gpg --dearmor -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg
  sudo chmod a+r /etc/apt/keyrings/kubernetes-apt-keyring.gpg
  echo "deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/${K8S_MINOR}/deb/ /" \
    | sudo tee /etc/apt/sources.list.d/kubernetes.list > /dev/null
fi

# 3. Install Docker Engine, Terraform, and kubectl
sudo apt-get update && sudo apt-get install -y \
  docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin \
  terraform kubectl

if ! groups "$USER" | grep -q '\bdocker\b'; then
  sudo usermod -aG docker "$USER"
  echo "Added $USER to docker group (re-login required)."
fi
sudo systemctl enable --now docker

# 4. Install Starship & Sheldon if missing
if ! command -v starship &>/dev/null; then
  curl -sS https://starship.rs/install.sh | sh -s -- -y
fi

if ! command -v sheldon &>/dev/null; then
  curl --proto '=https' -fLsS https://rossmacarthur.github.io/install/crate.sh \
    | bash -s -- --repo rossmacarthur/sheldon --to "$HOME/.local/bin"
fi

# 5. Safe Stow (backs up OS defaults instead of clobbering repo with --adopt)
backup_if_conflict "$HOME/.zshrc"
backup_if_conflict "$HOME/.tmux.conf"
backup_if_conflict "$HOME/.gitconfig"
backup_if_conflict "$HOME/.config/starship.toml"
backup_if_conflict "$HOME/.config/sheldon/plugins.toml"

cd "$DOTFILES_DIR"
stow --restow -t "$HOME" zsh tmux terminal
[[ -f "$DOTFILES_DIR/git/.gitconfig" ]] && stow --restow -t "$HOME" git

# 6. Set Zsh as default shell
if [[ "${SHELL:-}" != "$(command -v zsh)" ]]; then
  chsh -s "$(command -v zsh)"
  echo "Default shell changed to zsh (takes effect on next login)."
fi

# 7. Restore GNOME / Ptyxis dconf settings (skip safely on headless SSH/TTY)
if command -v dconf &>/dev/null && [[ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]]; then
  [[ -s "$DOTFILES_DIR/terminal/ptyxis.dconf" ]] && dconf load /org/gnome/Ptyxis/ < "$DOTFILES_DIR/terminal/ptyxis.dconf"
  [[ -s "$DOTFILES_DIR/terminal/gnome-interface.dconf" ]] && dconf load /org/gnome/desktop/interface/ < "$DOTFILES_DIR/terminal/gnome-interface.dconf"
fi

# 8. Docker daemon.json (portable: strips data-root if /mnt/data isn't mounted)
if [[ -f "$DOTFILES_DIR/system/etc/docker/daemon.json" ]]; then
  TMP_DOCKER_JSON=$(mktemp)
  trap 'rm -f "$TMP_DOCKER_JSON"' EXIT

  if mountpoint -q /mnt/data; then
    cp "$DOTFILES_DIR/system/etc/docker/daemon.json" "$TMP_DOCKER_JSON"
  else
    jq 'del(."data-root")' "$DOTFILES_DIR/system/etc/docker/daemon.json" > "$TMP_DOCKER_JSON"
  fi

  if deploy_etc "$TMP_DOCKER_JSON" "/etc/docker/daemon.json"; then
    sudo systemctl restart docker
  fi
fi

# 9. journald size cap & SSD TRIM
if deploy_etc "$DOTFILES_DIR/system/etc/systemd/journald.conf.d/00-size-limit.conf" \
              "/etc/systemd/journald.conf.d/00-size-limit.conf"; then
  sudo systemctl restart systemd-journald
fi
sudo systemctl enable --now fstrim.timer

# 10. systemd-resolved DNS-over-TLS
if deploy_etc "$DOTFILES_DIR/system/etc/systemd/resolved.conf.d/dns_over_tls.conf" \
              "/etc/systemd/resolved.conf.d/dns_over_tls.conf"; then
  sudo systemctl restart systemd-resolved
fi

# 11. sysctl performance tuning (BBR + VFS cache)
if deploy_etc "$DOTFILES_DIR/system/etc/sysctl.d/99-performance.conf" \
              "/etc/sysctl.d/99-performance.conf"; then
  sudo sysctl --system > /dev/null
fi

# 12. zRAM compressed swap (avoid restarting if already active and unchanged)
if deploy_etc "$DOTFILES_DIR/system/etc/systemd/zram-generator.conf" \
              "/etc/systemd/zram-generator.conf"; then
  sudo systemctl daemon-reload
  if ! zramctl | grep -q zram0; then
    sudo systemctl start systemd-zram-setup@zram0.service
  else
    echo "zram-generator.conf updated; new size applies on next reboot."
  fi
fi

# 13. udev rule: prevent Logitech mouse receiver (046d:c53f) from waking system
if deploy_etc "$DOTFILES_DIR/system/etc/udev/rules.d/90-disable-mouse-wakeup.rules" \
              "/etc/udev/rules.d/90-disable-mouse-wakeup.rules"; then
  sudo udevadm control --reload-rules
  sudo udevadm trigger --action=add --subsystem-match=usb --attr-match=idVendor=046d --attr-match=idProduct=c53f
fi

echo "Bootstrap complete."
