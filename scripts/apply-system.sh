#!/usr/bin/env bash
set -euo pipefail

DOTFILES_DIR="$HOME/.dotfiles"

echo "==> 1. Applying unified kernel & zRAM sysctl tuning (99-performance.conf)..."
sudo rm -f /etc/sysctl.d/99-devops-workstation.conf
sudo install -m 644 -o root -g root \
  "$DOTFILES_DIR/system/etc/sysctl.d/99-performance.conf" \
  /etc/sysctl.d/99-performance.conf
sudo sysctl --system > /dev/null
echo "    Active vm.swappiness=$(cat /proc/sys/vm/swappiness), vm.page-cluster=$(cat /proc/sys/vm/page-cluster)"

echo "==> 2. Installing & enabling SMART drive health daemon (smartmontools)..."
if ! dpkg -s smartmontools &>/dev/null; then
  sudo apt-get update && sudo apt-get install -y smartmontools
fi
sudo systemctl enable --now smartd

echo "==> 3. Deploying weekly system-maintenance service & timer..."
sudo install -m 755 -o root -g root \
  "$DOTFILES_DIR/system/usr/local/sbin/system-maintenance" \
  /usr/local/sbin/system-maintenance
sudo install -m 644 -o root -g root \
  "$DOTFILES_DIR/system/etc/systemd/system/system-maintenance.service" \
  /etc/systemd/system/system-maintenance.service
sudo install -m 644 -o root -g root \
  "$DOTFILES_DIR/system/etc/systemd/system/system-maintenance.timer" \
  /etc/systemd/system/system-maintenance.timer
sudo systemctl daemon-reload
sudo systemctl enable --now system-maintenance.timer

echo "==> 4. Running initial NVMe APT & disabled Snap cleanup..."
sudo systemctl start system-maintenance.service

echo "==> 5. Enabling UFW host firewall baseline..."
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw --force enable

echo "==> All system-level performance & maintenance jobs are active!"
