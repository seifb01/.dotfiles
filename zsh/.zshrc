# --- XDG Base Directories & Tooling Hygiene ---
export XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
export XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"
export XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
export XDG_STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"

export DOTNET_CLI_HOME="$XDG_DATA_HOME/dotnet"
export DOTNET_CLI_TELEMETRY_OPTOUT=1

# --- PATH (auto-deduplicated) ---
typeset -U path PATH
export PATH="$HOME/.local/bin:$PATH"

# --- History (XDG state, deduped, secret-safe with leading space, 50k lines) ---
[[ -d "$XDG_STATE_HOME/zsh" ]] || mkdir -p "$XDG_STATE_HOME/zsh"
HISTFILE="$XDG_STATE_HOME/zsh/history"
HISTSIZE=50000
SAVEHIST=50000
setopt HIST_IGNORE_ALL_DUPS
setopt HIST_FIND_NO_DUPS
setopt HIST_IGNORE_SPACE                        # Prefix command with space to omit from history
setopt HIST_REDUCE_BLANKS
setopt SHARE_HISTORY
setopt EXTENDED_HISTORY

# --- Shell Behavior & Keybindings ---
setopt AUTO_CD
setopt INTERACTIVE_COMMENTS
bindkey -e                                      # Emacs keybindings (Ctrl+A, Ctrl+E, Ctrl+R)
bindkey '^[[1;5C' forward-word                  # Ctrl+Right
bindkey '^[[1;5D' backward-word                 # Ctrl+Left
bindkey '^[[3~' delete-char                     # Delete key

# --- Load Sheldon Plugins First (populates fpath for zsh-completions; defers UI plugins) ---
fpath=("$HOME/.zsh/completions" $fpath)
eval "$(sheldon source)"

# --- Fast Cached Completion System (XDG cache, rebuilds dump once every 24h) ---
[[ -d "$XDG_CACHE_HOME/zsh" ]] || mkdir -p "$XDG_CACHE_HOME/zsh"
ZCOMPDUMP="$XDG_CACHE_HOME/zsh/zcompdump-$ZSH_VERSION"
autoload -Uz compinit
if [[ -n ${ZCOMPDUMP}(#qN.mh+24) || ! -f "$ZCOMPDUMP" ]]; then
  compinit -d "$ZCOMPDUMP"
else
  compinit -C -d "$ZCOMPDUMP"
fi
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}' # Case-insensitive tab completion

# --- Modern CLI Integrations ---
eval "$(starship init zsh)"
eval "$(zoxide init zsh --cmd cd)"              # Replaces 'cd' with smart frecency jump
source /usr/share/doc/fzf/examples/key-bindings.zsh 2>/dev/null || true
source /usr/share/doc/fzf/examples/completion.zsh 2>/dev/null || true

# --- Deferred Cloud/DevOps Completions (avoids ~250ms startup penalty) ---
if command -v kubectl &>/dev/null; then
  zsh-defer -c 'source <(kubectl completion zsh)'
  alias k=kubectl
  zsh-defer -c 'compdef __start_kubectl k'
fi

if command -v helm &>/dev/null; then
  zsh-defer -c 'source <(helm completion zsh)'
fi

if command -v terraform &>/dev/null; then
  autoload -U +X bashcompinit && bashcompinit
  complete -o nospace -C /usr/bin/terraform terraform
  alias tf=terraform
fi

# Azure CLI completion (uses bashcompinit if installed via apt)
if [[ -f /etc/bash_completion.d/azure-cli ]]; then
  autoload -U +X bashcompinit && bashcompinit
  zsh-defer source /etc/bash_completion.d/azure-cli
fi

# --- High-Signal Aliases ---
alias grep='grep --color=auto'
alias wget='wget --hsts-file="$XDG_CACHE_HOME/wget-hsts"'
alias d='docker'
alias dc='docker compose'
alias ls="eza --icons --group-directories-first"
alias ll="eza -la --icons --git --group-directories-first"
alias cat="batcat --paging=never"
alias fd="fdfind"
alias health="workstation-healthcheck --verbose"
alias zzz='systemctl suspend'
