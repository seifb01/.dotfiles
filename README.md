
## Storage & Backup Architecture

Dual-drive workstation layout designed to keep the 128 GB NVMe OS drive lean while offloading snapshots, user backups, and container volumes to the 1 TB secondary HDD.

| Device | Partition | Filesystem | Mount Point | Purpose |
| :--- | :--- | :--- | :--- | :--- |
| `nvme0n1` (128 GB) | `nvme0n1p1` | `vfat` | `/boot/efi` | UEFI boot partition |
| `nvme0n1` (128 GB) | `nvme0n1p2` | `ext4` | `/` | Ubuntu OS, `$HOME`, active code/workspaces |
| `sda` (1 TB) | `sda1` (`data_1tb`) | `ext4` | `/mnt/data` | Mounted via UUID in `/etc/fstab` (`defaults,noatime,nofail`) |

### `/mnt/data` Subdirectory Layout
* `/mnt/data/timeshift` — System OS snapshots (`RSYNC` mode, Daily keep 3 / Boot keep 2, `$HOME` excluded)
* `/mnt/data/home-backups` — Encrypted incremental `$HOME` backups via Déjà Dup (`Downloads` and `.cache` excluded)
* `/mnt/data/docker` — Relocated Docker `data-root` configured via `system/etc/docker/daemon.json`

### Fresh Reinstall Recovery Notes
1. Mount `sda1` (`data_1tb`) at `/mnt/data` via UUID in `/etc/fstab` (`defaults,noatime,nofail 0 2`) — **do not reformat `sda1`** so existing Timeshift and Déjà Dup archives stay intact.
2. Run `~/.dotfiles/scripts/install.sh` to restore Stow symlinks, `dconf` profiles, and `/etc/docker/daemon.json`.
