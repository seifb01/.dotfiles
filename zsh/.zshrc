# --- PATH ---
export PATH="$HOME/.local/bin:$PATH"

# --- History (deduped, shared across sessions, 50k lines) ---
HISTFILE="$HOME/.zsh_history"
HISTSIZE=50000
SAVEHIST=50000
setopt HIST_IGNORE_ALL_DUPS
setopt HIST_FIND_NO_DUPS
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

# --- Fast Cached Completion System (rebuilds dump once every 24h) ---
fpath=("$HOME/.zsh/completions" $fpath)
autoload -Uz compinit
if [[ -n ${ZDOTDIR:-$HOME}/.zcompdump(#qN.mh+24) ]]; then
  compinit
else
  compinit -C
fi
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}' # Case-insensitive tab completion

# --- Load Sheldon Plugins (autosuggestions + syntax highlighting deferred) ---
eval "$(sheldon source)"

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
alias ll='ls -alFh --color=auto'
alias grep='grep --color=auto'
alias d='docker'
alias dc='docker compose'
alias ls="eza --icons --group-directories-first"
alias ll="eza -la --icons --git --group-directories-first"
alias cat="batcat --paging=never"
alias fd="fdfind"
alias zzz='systemctl suspend'
