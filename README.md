# `.dotfiles` — Ubuntu DevOps Workstation

Declarative dotfiles, XDG-clean shell setup, and idempotent system tuning for my Ubuntu 26.04 LTS workstation, managed with **GNU Stow** and automated bootstrap/sync scripts.

Full hardware, OS, service, and package audit: **[`docs/MACHINE_INVENTORY_REPORT.md`](docs/MACHINE_INVENTORY_REPORT.md)**.

---

## Repository Structure

| Directory | Managed Via | Contents |
| :--- | :--- | :--- |
| `zsh/` | GNU Stow (`~`) | `.zshenv` (`skip_global_compinit=1`, XDG vars), `.zshrc` (`zsh-defer`), `starship.toml`, `sheldon/plugins.toml` |
| `tmux/` | GNU Stow (`~`) | `.tmux.conf` (Tokyo Night, Wayland clipboard, sync-panes, XDG session logging) |
| `git/` | GNU Stow (`~`) | `.gitconfig` (Ed25519 SSH commit signing, `delta` side-by-side, `zdiff3`, `rerere`) |
| `aider/` | GNU Stow (`~`) | `.config/aider/aider.conf.yml` (XDG state isolation under `~/.local/state/aider/`) |
| `systemd/` | GNU Stow (`~`) | User timers: `workstation-health.timer` (6h silent watchdog + GNOME alerts) & `uv-cache-prune.timer` |
| `terminal/` | GNU Stow (`~`) | Ptyxis Tokyo Night palette |
| `dconf/` | `dconf load` | Ptyxis & GNOME interface `dconf` dumps |
| `ssh/` | `install -m 600` | OpenSSH client multiplexing (`ControlMaster`), keepalives, and Ed25519 defaults |
| `vscode/` | `code` CLI | [`extensions.txt`](vscode/extensions.txt) manifest exported/restored by scripts |
| `system/` | `install` (`root`) | `/etc` & `/usr/local/sbin`: Docker `daemon.json`, `docker-prune.timer`, `system-maintenance.timer`, BBR/zRAM/inotify `sysctl`, `zram`, `journald`, DoT `resolved`, Logitech `udev` rule |
| `scripts/` | Bash | [`install.sh`](scripts/install.sh) (full bootstrap), [`apply-system.sh`](scripts/apply-system.sh) (fast `/etc` + timer deploy), & [`sync.sh`](scripts/sync.sh) |
| `docs/` | Markdown | [`MACHINE_INVENTORY_REPORT.md`](docs/MACHINE_INVENTORY_REPORT.md) |

---

## Storage & Backup Architecture

Dual-drive workstation layout designed to keep the 128 GB NVMe OS drive lean while offloading snapshots, user backups, and container volumes to the 1 TB secondary HDD.

| Device | Partition | Filesystem | Mount Point | Purpose |
| :--- | :--- | :--- | :--- | :--- |
| `nvme0n1` (128 GB) | `nvme0n1p1` | `vfat` | `/boot/efi` | UEFI boot partition |
| `nvme0n1` (128 GB) | `nvme0n1p2` | `ext4` | `/` | Ubuntu OS, `$HOME`, active code/workspaces |
| `sda` (1 TB) | `sda1` (`data_1tb`) | `ext4` | `/mnt/data` | Mounted via UUID in `/etc/fstab` (`defaults,noatime,nofail`) |

### `/mnt/data` Subdirectory Layout
* `/mnt/data/timeshift` — System OS snapshots (`RSYNC` mode, Daily keep 5, Boot disabled, `/home/seif/**` and `/root/**` excluded)
* `/mnt/data/home-backups` — Encrypted incremental `$HOME` backups via Déjà Dup (`Downloads` and `.cache` excluded)
* `/mnt/data/docker` — Relocated Docker `data-root` configured via [`system/etc/docker/daemon.json`](system/etc/docker/daemon.json)

---

## Fresh Reinstall & Sync Workflow

1. Mount `sda1` (`data_1tb`) at `/mnt/data` via UUID in `/etc/fstab` (`defaults,noatime,nofail 0 2`) — **do not reformat `sda1`** so existing Timeshift and Déjà Dup archives stay intact.
2. Clone and bootstrap:
   ```bash
   git clone git@github.com:seifb01/.dotfiles.git ~/.dotfiles
   ~/.dotfiles/scripts/install.sh
   ```
3. Capture live host updates (`dconf`, `/etc` configs, VS Code extensions) back into the repository:
   ```bash
   ~/.dotfiles/scripts/sync.sh
   ```
