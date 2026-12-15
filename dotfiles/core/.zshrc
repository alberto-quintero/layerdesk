# layerdesk managed (symlink into the repo). Machine-local stuff goes in ~/.zshrc.local.

typeset -U path
path=("$HOME/.local/bin" $path)

# mise: dev CLIs and editors (terraform, aws-cli, starship, opencode, neovim, fzf) at the pinned/per-project version.
# Must run before anything below that looks for those tools.
command -v mise >/dev/null && eval "$(mise activate zsh)"
export EDITOR="emacsclient -t -a ''"
export VISUAL="$EDITOR"

HISTFILE=~/.zsh_history
HISTSIZE=100000
SAVEHIST=100000
setopt share_history hist_ignore_all_dups hist_reduce_blanks inc_append_history
setopt auto_cd interactive_comments no_beep

bindkey -e
autoload -Uz compinit && compinit -d "${XDG_CACHE_HOME:-$HOME/.cache}/zcompdump"
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}'

# First existing file wins. Paths differ per OS (Arch/Void, Debian/Fedora, FreeBSD/macOS).
_layerdesk_source_first() {
  local f
  for f in "$@"; do [[ -r $f ]] && { source "$f"; return 0; }; done
  return 1
}

# Completions for mise-managed tools (aws_completer ships with aws-cli v2).
command -v aws_completer >/dev/null && { autoload -Uz bashcompinit && bashcompinit && complete -C aws_completer aws; }
command -v terraform >/dev/null && { autoload -Uz bashcompinit && bashcompinit && complete -o nospace -C "$(mise which terraform 2>/dev/null || command -v terraform)" terraform tf; }

_layerdesk_source_first ~/.config/zsh/aliases.zsh
command -v fzf >/dev/null && source <(fzf --zsh) # key bindings + completion; fzf comes from mise
_layerdesk_source_first /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh \
  /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh \
  /usr/local/share/zsh-autosuggestions/zsh-autosuggestions.zsh
_layerdesk_source_first ~/.zshrc.local

command -v starship >/dev/null && eval "$(starship init zsh)"

# Must be last.
_layerdesk_source_first /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh \
  /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh \
  /usr/local/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
