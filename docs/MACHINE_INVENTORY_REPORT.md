# Personal Workstation Inventory & Configuration Report

Hostname: `seif` · User: `seif` (`uid=1000`, groups incl. `docker`) · Last Audited: `2026-12-04`

---

## 1. Hardware, OS & Kernel Baseline

| Component | Specification |
| :--- | :--- |
| **OS** | Ubuntu 26.04.1 LTS (*Resolute Raccoon*) `x86_64` |
| **Kernel** | `7.0.0-44-generic` (`PREEMPT_DYNAMIC`) |
| **CPU** | Intel Core i7-8750H @ 2.20 GHz (6 cores / 12 threads) |
| **Memory** | 16 GB physical (`14 GiB` usable) |
| **Swap Stack** | `7.5 GiB` zRAM (`zstd`, priority `100`) + `4 GiB` `/swap.img` fallback (priority `-1`) |
| **GPUs** | Hybrid: Intel UHD Graphics 630 (iGPU) + NVIDIA GeForce GTX 1050 Mobile 4 GB (`580.178.04` proprietary driver) |
| **Networking** | Intel Cannon Lake CNVi Wi-Fi + Realtek RTL8111/8168 Gigabit Ethernet |
| **Desktop** | GNOME Shell `50.1` + CoolerControl (`coolercontrold.service`) |

---

## 2. Storage, Swap & Backup Topology

```mermaid
flowchart LR
  subgraph NVMe["nvme0n1 — SK hynix 128 GB NVMe"]
    EFI["nvme0n1p1 (1 GB vfat)<br/>/boot/efi"]
    ROOT["nvme0n1p2 (118 GB ext4)<br/>/ — OS, $HOME, Workspaces (~19% used)"]
    SWAPIMG["/swap.img (4 GB)<br/>Fallback Swap (prio -1)"]
  end

  subgraph RAM["Memory Tier"]
    ZRAM["/dev/zram0 (7.5 GB zstd)<br/>Primary Swap (prio 100)"]
  end

  subgraph HDD["sda — Seagate 1 TB HDD"]
    DATA["sda1 (916 GB ext4, noatime,nofail)<br/>/mnt/data (~2% used)"]
    DOCKER["/mnt/data/docker<br/>Docker data-root"]
    TS["/mnt/data/timeshift<br/>RSYNC OS Snapshots"]
    DEJA["/mnt/data/home-backups<br/>Déjà Dup $HOME Backups"]
    DATA --> DOCKER
    DATA --> TS
    DATA --> DEJA
  end
```

- **`/etc/fstab`**: Mounts `/` and `/boot/efi` by UUID on NVMe, `/swap.img`, and `sda1` at `/mnt/data` with `defaults,noatime,nofail 0 2`.
- **Timeshift** (`/etc/timeshift/timeshift.json`): Targeting `sda1` in `RSYNC` mode; **Daily schedule enabled** (`keep 5`), **Boot schedule disabled**, excluding `/home/seif/**` and `/root/**`.
- **SSD Maintenance**: `fstrim.timer` enabled.

---

## 3. System-Level Tuning & Services (`/etc` + `systemd`)

Tracked in [`system/etc/`](../system/etc) and deployed idempotently via [`scripts/install.sh`](../scripts/install.sh):

| Subsystem | Repo Source | Active Settings |
| :--- | :--- | :--- |
| **Kernel / Network / zRAM** | [`99-performance.conf`](../system/etc/sysctl.d/99-performance.conf) | TCP `bbr` + `fq`; `vfs_cache_pressure=50`; `inotify` (`1M` watches) + `vm.max_map_count=262144`; zRAM `swappiness=150`, `page-cluster=0`, proactive watermarks |
| **DNS** | [`dns_over_tls.conf`](../system/etc/systemd/resolved.conf.d/dns_over_tls.conf) | Cloudflare (`1.1.1.1`) + Quad9 (`9.9.9.9`), `DNSOverTLS=opportunistic` |
| **zRAM Swap** | [`zram-generator.conf`](../system/etc/systemd/zram-generator.conf) | `ram / 2` (`7.5G`), `zstd`, `swap-priority = 100` |
| **Systemd Journal** | [`00-size-limit.conf`](../system/etc/systemd/journald.conf.d/00-size-limit.conf) | `SystemMaxUse=200M`, `RuntimeMaxUse=50M` |
| **Docker Engine** | [`daemon.json`](../system/etc/docker/daemon.json) | `data-root: /mnt/data/docker`, BuildKit enabled, `json-file` logs capped at `3 × 10m` |
| **Docker Maintenance** | [`docker-prune.timer`](../system/etc/systemd/system/docker-prune.timer) + [`docker-prune.service`](../system/etc/systemd/system/docker-prune.service) | Runs weekly (`Sun 04:00`), prunes dangling images & BuildKit cache `>168h` |
| **Storage Maintenance** | [`system-maintenance.timer`](../system/etc/systemd/system/system-maintenance.timer) + [`system-maintenance`](../system/usr/local/sbin/system-maintenance) | Runs weekly (`Sun 04:15`, idle I/O), purges APT `.deb` cache, orphans, and disabled Snap revisions (`refresh.retain=2`) |
| **Drive SMART Watchdog** | `smartd.service` (`smartmontools`) | Continuous NVMe (`nvme0n1`) + 1 TB HDD (`sda`) SMART health monitoring |
| **User Health Watchdog** | [`workstation-health.timer`](../systemd/.config/systemd/user/workstation-health.timer) + [`uv-cache-prune.timer`](../systemd/.config/systemd/user/uv-cache-prune.timer) | Runs every `6h` (silent when healthy; critical GNOME `notify-send` alert on failed units, disk `>80%`, unmounted `/mnt/data`, stale Timeshift `>48h`, or overheating) + weekly `uv` wheel prune |
| **Power / USB** | [`90-disable-mouse-wakeup.rules`](../system/etc/udev/rules.d/90-disable-mouse-wakeup.rules) | Disables suspend wake from Logitech USB receiver (`046d:c53f`) |
| **Thermals** | `coolercontrold.service` | Enabled daemon + GUI (`org.coolercontrol.CoolerControl`) |
| **Firewall (`ufw`)** | `ufw.service` | Configured in `install.sh` (`default deny incoming`, `default allow outgoing`) |

---

## 4. Package Sources & Installed Toolchain

### Custom APT Repositories (`/etc/apt/sources.list.d/`)
1. **Docker CE** (`docker.list` — `download.docker.com`)
2. **HashiCorp** (`hashicorp.list` — `apt.releases.hashicorp.com`)
3. **Kubernetes `v1.32`** (`kubernetes.list` — `pkgs.k8s.io`)
4. **Helm** (`helm-stable-debian.list` — `packages.buildkite.com/helm-linux`)
5. **Azure CLI** (`azure-cli.list` — `packages.microsoft.com/repos/azure-cli`)
6. **NodeSource Node 22.x** (`nodesource.sources` — `deb.nodesource.com/node_22.x`)
7. **VS Code** (`vscode.sources` — `packages.microsoft.com/repos/code`)
8. **CoolerControl** (`coolercontrol.sources` — `apt.coolercontrol.org`)

### DevOps, Cloud & Language Runtimes

| Category | Tool | Version | Install Method / Path |
| :--- | :--- | :--- | :--- |
| **Containers & K8s** | `docker` + `compose` + `buildx` | `29.10.1` | Official APT (`/usr/bin/docker`) |
| | `kubectl` | `v1.32.13` | Official APT (`/usr/bin/kubectl`) |
| | `helm` | `v4.3.0` | Official APT (`/usr/sbin/helm`) |
| **IaC & Config Mgmt** | `terraform` | `v1.17.2` | Official APT (`/usr/bin/terraform`) |
| | `ansible-core` | `2.22.1` | `uv tool` (`~/.local/bin/ansible*` on Python 3.14) |
| **Cloud CLIs** | `az` (Azure CLI) | `2.93.0` | Official APT (`/usr/bin/az`) |
| **Languages / Pkg Mgrs** | `python3` | `3.14.4` | System APT (`/usr/bin/python3`) |
| | `uv` / `uvx` | `0.13.10` | Standalone binary (`~/.local/bin/uv`) |
| | `node` / `npm` | `v22.23.5` / `10.9.9` | NodeSource APT (`/usr/bin/node`) |
| **Modern UNIX CLI** | `git` + `delta` | `2.53.0` + `0.18.2` | APT |
| | `rg` / `fdfind` / `batcat` / `eza` | `15.1` / `10.3` / `0.25` / `eza` | APT |
| | `fzf` / `zoxide` | `0.67.0` / `0.9.8` | APT |
| | `jq` / `yq` | `1.8.1` / `3.4.3` | APT |
| | `btop` / `htop` | `1.4.6` / `3.4.1` | APT |
| **AI & IDEs** | Antigravity (`agy`) | `1.5.24` | `~/.local/bin/agy` + plugins (`gmail`, `gcalendar`) |
| | `aider` (`aider-chat`) | `v0.86.2` | `uv tool` (`~/.local/bin/aider`) |
| | VS Code (`code`) | `1.148.0` | Microsoft APT ([`vscode/extensions.txt`](../vscode/extensions.txt)) |
| | Neovim (`nvim` / `vim`) | `v0.11.6` | APT |

### Snaps
Standard Ubuntu desktop snaps: `firefox` (`154.0`), `snap-store`, `desktop-security-center`, `firmware-updater`, `prompting-client`, `hwctl`, `gnome-46-2404`, `mesa-2404`, `core24`, `gtk-common-themes`, `snapd-desktop-integration`, `bare`, `snapd`.

---

## 5. Shell, Terminal, Editor & Security Architecture

- **Zsh (`5.9`) + XDG Hygiene** ([`zsh/.zshrc`](../zsh/.zshrc)):
  - History stored at `~/.local/state/zsh/history` (`50k` lines, `HIST_IGNORE_SPACE` enabled to keep prefixed secret commands out of history).
  - Completion cache stored at `~/.cache/zsh/zcompdump-$ZSH_VERSION` (rebuilt once every 24h *after* `sheldon` populates `fpath`).
  - `sheldon` (`0.8.5`) via [`plugins.toml`](../zsh/.config/sheldon/plugins.toml) with `zsh-defer` for zero-lag autosuggestions, syntax highlighting, and cloud CLI completions (`kubectl`, `helm`, `azure-cli`).
  - `starship` (`1.27.0`) via [`starship.toml`](../zsh/.config/starship.toml) (`200ms` timeout, noisy cloud prompt modules disabled).
- **Tmux (`3.6`)** ([`tmux/.tmux.conf`](../tmux/.tmux.conf)):
  - `Ctrl+a` prefix, `100k` scrollback, `10ms` escape-time, pane broadcast sync (`Prefix+S`), XDG pane logging (`Prefix+P` -> `~/.local/state/tmux/`), Wayland/X11 clipboard copy, Tokyo Night theme.
- **Terminal Emulator**: GNOME **Ptyxis** with [`tokyonight.palette`](../terminal/.local/share/org.gnome.Ptyxis/palettes/tokyonight.palette), **JetBrainsMono Nerd Font**, and GNOME animations disabled via `dconf`.
- **Git & SSH Hardening**:
  - [`git/.gitconfig`](../git/.gitconfig): SSH commit & tag signing (`~/.ssh/id_ed25519.pub` + `~/.ssh/allowed_signers`), `delta` side-by-side diffs, `zdiff3` conflict markers, `histogram` diff algorithm, `rerere`, `pull.rebase`, and `fetch.prune`.
  - [`ssh/config`](../ssh/config): Deployed at `0600` to `~/.ssh/config` with `ControlMaster auto` multiplexing (`~/.ssh/sockets/`, `10m` persist), `ServerAliveInterval 30`, and `HashKnownHosts yes`.
- **Aider** ([`aider/.config/aider/aider.conf.yml`](../aider/.config/aider/aider.conf.yml)): Chat, input, and LLM logs isolated under `~/.local/state/aider/`.
