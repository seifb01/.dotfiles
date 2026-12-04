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

# 1. Core packages, CLI utilities, backup tools & prerequisites
sudo apt-get update && sudo apt-get install -y \
  ca-certificates curl gnupg lsb-release apt-transport-https unzip fontconfig \
  git jq yq stow zsh tmux neovim \
  ripgrep fd-find bat git-delta eza fzf zoxide btop htop \
  wl-clipboard xclip ufw timeshift deja-dup smartmontools \
  systemd-zram-generator

sudo install -m 0755 -d /etc/apt/keyrings

# 2. Configure official APT repos (Docker, HashiCorp, Kubernetes, Helm, Azure CLI, Node 22, VS Code, CoolerControl)
if [[ ! -f /etc/apt/sources.list.d/docker.list ]]; then
  curl -fsSL https://download.docker.com/linux/ubuntu/gpg \
    | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
  sudo chmod a+r /etc/apt/keyrings/docker.gpg
  echo "deb [arch=${ARCH} signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu ${CODENAME} stable" \
    | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null
fi

if [[ ! -f /etc/apt/sources.list.d/hashicorp.list ]]; then
  curl -fsSL https://apt.releases.hashicorp.com/gpg \
    | sudo gpg --dearmor -o /etc/apt/keyrings/hashicorp-archive-keyring.gpg
  sudo chmod a+r /etc/apt/keyrings/hashicorp-archive-keyring.gpg
  echo "deb [arch=${ARCH} signed-by=/etc/apt/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com ${CODENAME} main" \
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

if [[ ! -f /etc/apt/sources.list.d/helm-stable-debian.list ]]; then
  curl -fsSL https://packages.buildkite.com/helm-linux/helm-debian/gpgkey \
    | gpg --dearmor | sudo tee /etc/apt/keyrings/helm.gpg > /dev/null
  sudo chmod a+r /etc/apt/keyrings/helm.gpg
  echo "deb [signed-by=/etc/apt/keyrings/helm.gpg] https://packages.buildkite.com/helm-linux/helm-debian/any/ any main" \
    | sudo tee /etc/apt/sources.list.d/helm-stable-debian.list > /dev/null
fi

if [[ ! -f /etc/apt/sources.list.d/azure-cli.list || ! -f /etc/apt/sources.list.d/vscode.sources ]]; then
  curl -fsSL https://packages.microsoft.com/keys/microsoft.asc \
    | gpg --dearmor | sudo tee /etc/apt/keyrings/microsoft.gpg > /dev/null
  sudo chmod a+r /etc/apt/keyrings/microsoft.gpg

  if [[ ! -f /etc/apt/sources.list.d/azure-cli.list ]]; then
    echo "deb [arch=${ARCH} signed-by=/etc/apt/keyrings/microsoft.gpg] https://packages.microsoft.com/repos/azure-cli/ ${CODENAME} main" \
      | sudo tee /etc/apt/sources.list.d/azure-cli.list > /dev/null
  fi

  if [[ ! -f /etc/apt/sources.list.d/vscode.sources ]]; then
    sudo tee /etc/apt/sources.list.d/vscode.sources > /dev/null <<EOF
Types: deb
URIs: https://packages.microsoft.com/repos/code
Suites: stable
Components: main
Architectures: amd64,arm64,armhf
Signed-By: /etc/apt/keyrings/microsoft.gpg
EOF
  fi
fi

if [[ ! -f /etc/apt/sources.list.d/nodesource.sources ]]; then
  curl -fsSL https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key \
    | sudo gpg --dearmor -o /usr/share/keyrings/nodesource.gpg
  sudo chmod a+r /usr/share/keyrings/nodesource.gpg
  sudo tee /etc/apt/sources.list.d/nodesource.sources > /dev/null <<EOF
Types: deb
URIs: https://deb.nodesource.com/node_22.x
Suites: nodistro
Components: main
Architectures: ${ARCH}
Signed-By: /usr/share/keyrings/nodesource.gpg
EOF
fi

if [[ ! -f /etc/apt/sources.list.d/coolercontrol.sources ]]; then
  curl -fsSL https://apt.coolercontrol.org/coolercontrol.gpg \
    | sudo tee /usr/share/keyrings/coolercontrol-archive-keyring.gpg > /dev/null
  sudo chmod a+r /usr/share/keyrings/coolercontrol-archive-keyring.gpg
  sudo tee /etc/apt/sources.list.d/coolercontrol.sources > /dev/null <<EOF
Types: deb
URIs: https://apt.coolercontrol.org/ubuntu
Suites: stable
Components: main
Architectures: amd64 arm64
Signed-By: /usr/share/keyrings/coolercontrol-archive-keyring.gpg
EOF
fi

# 3. Install DevOps toolchain, Node.js, VS Code & CoolerControl
sudo apt-get update && sudo apt-get install -y \
  docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin \
  terraform kubectl helm azure-cli nodejs code coolercontrol

if ! groups "$USER" | grep -q '\bdocker\b'; then
  sudo usermod -aG docker "$USER"
  echo "Added $USER to docker group (re-login required)."
fi
sudo systemctl enable --now docker coolercontrold smartd

# 4. Install Starship, Sheldon, uv & uv-managed Python CLI tools (ansible-core, aider-chat)
export PATH="$HOME/.local/bin:$PATH"

if ! command -v starship &>/dev/null; then
  curl -sS https://starship.rs/install.sh | sh -s -- -y
fi

if ! command -v sheldon &>/dev/null; then
  curl --proto '=https' -fLsS https://rossmacarthur.github.io/install/crate.sh \
    | bash -s -- --repo rossmacarthur/sheldon --to "$HOME/.local/bin"
fi

if ! command -v uv &>/dev/null; then
  curl -LsSf https://astral.sh/uv/install.sh | sh
fi

uv tool install --python /usr/bin/python3 ansible-core
uv tool install aider-chat

# 5. Install JetBrainsMono Nerd Font if missing
FONT_DIR="$HOME/.local/share/fonts"
if [[ ! -f "$FONT_DIR/JetBrainsMonoNerdFontMono-Regular.ttf" && ! -f "$FONT_DIR/JetBrainsMonoNLNerdFont-Regular.ttf" ]]; then
  mkdir -p "$FONT_DIR"
  TMP_FONT_ZIP=$(mktemp --suffix=.zip)
  curl -fsSL "https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip" -o "$TMP_FONT_ZIP"
  unzip -oq "$TMP_FONT_ZIP" "*.ttf" -d "$FONT_DIR"
  rm -f "$TMP_FONT_ZIP"
  fc-cache -f "$FONT_DIR"
  echo "Installed JetBrainsMono Nerd Font."
fi

# 6. Prepare XDG directories & Safe Stow
mkdir -p "$HOME/.cache/zsh" "$HOME/.local/state/zsh" "$HOME/.local/state/tmux" "$HOME/.local/state/aider"

backup_if_conflict "$HOME/.zshenv"
backup_if_conflict "$HOME/.zshrc"
backup_if_conflict "$HOME/.tmux.conf"
backup_if_conflict "$HOME/.gitconfig"
backup_if_conflict "$HOME/.config/starship.toml"
backup_if_conflict "$HOME/.config/sheldon/plugins.toml"
backup_if_conflict "$HOME/.config/aider/aider.conf.yml"

cd "$DOTFILES_DIR"
stow --restow -t "$HOME" zsh tmux terminal aider systemd
[[ -f "$DOTFILES_DIR/git/.gitconfig" ]] && stow --restow -t "$HOME" git

if systemctl --user status &>/dev/null; then
  systemctl --user daemon-reload
  systemctl --user enable --now workstation-health.timer uv-cache-prune.timer
fi

# 7. SSH client config & Git SSH signing allowed_signers (strict permissions)
mkdir -m 700 -p "$HOME/.ssh" "$HOME/.ssh/sockets"
if [[ -f "$DOTFILES_DIR/ssh/config" && ! -f "$HOME/.ssh/config" ]]; then
  install -m 600 "$DOTFILES_DIR/ssh/config" "$HOME/.ssh/config"
fi
if [[ -f "$HOME/.ssh/id_ed25519.pub" ]]; then
  GIT_EMAIL=$(git config --global user.email || echo "seif.barouni11@gmail.com")
  echo "${GIT_EMAIL} $(cat "$HOME/.ssh/id_ed25519.pub")" > "$HOME/.ssh/allowed_signers"
  chmod 644 "$HOME/.ssh/allowed_signers"
fi

# 8. Restore VS Code extensions
if command -v code &>/dev/null && [[ -f "$DOTFILES_DIR/vscode/extensions.txt" ]]; then
  INSTALLED_EXTS=$(code --list-extensions | tr '[:upper:]' '[:lower:]')
  while IFS= read -r ext; do
    [[ -z "$ext" ]] && continue
    if ! grep -qxF "${ext,,}" <<< "$INSTALLED_EXTS"; then
      code --install-extension "$ext" --force || true
    fi
  done < "$DOTFILES_DIR/vscode/extensions.txt"
fi

# 9. Set Zsh as default shell
if [[ "${SHELL:-}" != "$(command -v zsh)" ]]; then
  chsh -s "$(command -v zsh)"
  echo "Default shell changed to zsh (takes effect on next login)."
fi

# Restoration of GNOME / Ptyxis dconf settings (skip safely on headless SSH/TTY)
if command -v dconf &>/dev/null && [[ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]]; then
  [[ -s "$DOTFILES_DIR/dconf/ptyxis.dconf" ]] && dconf load /org/gnome/Ptyxis/ < "$DOTFILES_DIR/dconf/ptyxis.dconf"
  [[ -s "$DOTFILES_DIR/dconf/gnome-interface.dconf" ]] && dconf load /org/gnome/desktop/interface/ < "$DOTFILES_DIR/dconf/gnome-interface.dconf"
fi

# 11. Docker daemon.json (portable: strips data-root if /mnt/data isn't mounted) & weekly prune timer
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

PRUNE_UPDATED=0
deploy_etc "$DOTFILES_DIR/system/etc/systemd/system/docker-prune.service" "/etc/systemd/system/docker-prune.service" && PRUNE_UPDATED=1 || true
deploy_etc "$DOTFILES_DIR/system/etc/systemd/system/docker-prune.timer" "/etc/systemd/system/docker-prune.timer" && PRUNE_UPDATED=1 || true
deploy_etc "$DOTFILES_DIR/system/etc/systemd/system/system-maintenance.service" "/etc/systemd/system/system-maintenance.service" && PRUNE_UPDATED=1 || true
deploy_etc "$DOTFILES_DIR/system/etc/systemd/system/system-maintenance.timer" "/etc/systemd/system/system-maintenance.timer" && PRUNE_UPDATED=1 || true
if [[ -f "$DOTFILES_DIR/system/usr/local/sbin/system-maintenance" ]]; then
  if [[ ! -f /usr/local/sbin/system-maintenance ]] || ! sudo cmp -s "$DOTFILES_DIR/system/usr/local/sbin/system-maintenance" /usr/local/sbin/system-maintenance; then
    sudo install -m 755 -o root -g root "$DOTFILES_DIR/system/usr/local/sbin/system-maintenance" /usr/local/sbin/system-maintenance
    echo "Updated: /usr/local/sbin/system-maintenance"
  fi
fi
if [[ "$PRUNE_UPDATED" -eq 1 ]]; then
  sudo systemctl daemon-reload
fi
sudo systemctl enable --now docker-prune.timer system-maintenance.timer

# 12. journald size cap & SSD TRIM
if deploy_etc "$DOTFILES_DIR/system/etc/systemd/journald.conf.d/00-size-limit.conf" \
              "/etc/systemd/journald.conf.d/00-size-limit.conf"; then
  sudo systemctl restart systemd-journald
fi
sudo systemctl enable --now fstrim.timer

# 13. systemd-resolved DNS-over-TLS
if deploy_etc "$DOTFILES_DIR/system/etc/systemd/resolved.conf.d/dns_over_tls.conf" \
              "/etc/systemd/resolved.conf.d/dns_over_tls.conf"; then
  sudo systemctl restart systemd-resolved
fi

# 14. sysctl performance & zRAM tuning (BBR + VFS cache + inotify + zRAM swappiness)
sudo rm -f /etc/sysctl.d/99-devops-workstation.conf
if deploy_etc "$DOTFILES_DIR/system/etc/sysctl.d/99-performance.conf" \
              "/etc/sysctl.d/99-performance.conf"; then
  sudo sysctl --system > /dev/null
fi

# 15. zRAM compressed swap (avoid restarting if already active and unchanged)
if deploy_etc "$DOTFILES_DIR/system/etc/systemd/zram-generator.conf" \
              "/etc/systemd/zram-generator.conf"; then
  sudo systemctl daemon-reload
  if ! zramctl | grep -q zram0; then
    sudo systemctl start systemd-zram-setup@zram0.service
  else
    echo "zram-generator.conf updated; new size applies on next reboot."
  fi
fi

# 16. udev rule: prevent Logitech mouse receiver (046d:c53f) from waking system
if deploy_etc "$DOTFILES_DIR/system/etc/udev/rules.d/90-disable-mouse-wakeup.rules" \
              "/etc/udev/rules.d/90-disable-mouse-wakeup.rules"; then
  sudo udevadm control --reload-rules
  sudo udevadm trigger --action=add --subsystem-match=usb --attr-match=idVendor=046d --attr-match=idProduct=c53f
fi

# 17. Host firewall baseline (UFW)
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw --force enable

echo "Bootstrap complete."
