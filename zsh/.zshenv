# Skip Ubuntu's redundant uncached /etc/zsh/zshrc compinit (prevents ~/.zcompdump leak & ~80ms startup hit)
skip_global_compinit=1

# XDG Base Directories & CLI State Locations
export XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
export XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"
export XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
export XDG_STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"

export DOTNET_CLI_HOME="$XDG_DATA_HOME/dotnet"
export DOTNET_CLI_TELEMETRY_OPTOUT=1
export ANSIBLE_HOME="$XDG_DATA_HOME/ansible"
export AZURE_CONFIG_DIR="$XDG_CONFIG_HOME/azure"
