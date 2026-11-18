if [[ ! -o login && -r ~/.zprofile ]]; then
    source ~/.zprofile
fi

# Use a random ASCII illustration if one is available.
if command -v fastfetch >/dev/null; then
    ascii_art_files=("${ASCIICAT_DIR:-$HOME/.config/asciicat}"/*(N-.))
    if (( ${#ascii_art_files} )); then
        fastfetch -l "${ascii_art_files[RANDOM % ${#ascii_art_files} + 1]}"
    else
        fastfetch
    fi
    unset ascii_art_files
fi

# History in cache directory:
HISTSIZE=5000
SAVEHIST=5000
HISTFILE=~/.cache/zsh/zsh_history

# Additional recommended options
setopt SHARE_HISTORY
setopt EXTENDED_HISTORY
setopt HIST_EXPIRE_DUPS_FIRST
setopt HIST_IGNORE_DUPS
setopt HIST_IGNORE_SPACE
setopt INC_APPEND_HISTORY

# Load aliases and shortcuts if existent.
[ -f "${XDG_CONFIG_HOME:-$HOME/.config}/aliases/aliasrc" ] && source "${XDG_CONFIG_HOME:-$HOME/.config}/aliases/aliasrc"

# # Basic auto/tab complete:
autoload -U compinit
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list '' 'm:{a-zA-Z}={A-Za-z}' 'r:|[._-]=* r:|=*' 'l:|=* r:|=*'
zmodload zsh/complist
compinit
_comp_options+=(globdots)		# Include hidden files.

# VIM
#########################

# vi mode
bindkey -v
export KEYTIMEOUT=1

# Enable searching through history
bindkey '^R' history-incremental-pattern-search-backward

# Edit line in vim buffer ctrl-v
autoload edit-command-line; zle -N edit-command-line
# bindkey '^v' edit-command-line
# Enter vim buffer from normal mode
autoload -U edit-command-line && zle -N edit-command-line && bindkey -M vicmd "^v" edit-command-line

# Use vim keys in tab complete menu:
bindkey -M menuselect 'h' vi-backward-char
bindkey -M menuselect 'j' vi-down-line-or-history
bindkey -M menuselect 'k' vi-up-line-or-history
bindkey -M menuselect 'l' vi-forward-char
bindkey -M menuselect 'left' vi-backward-char
bindkey -M menuselect 'down' vi-down-line-or-history
bindkey -M menuselect 'up' vi-up-line-or-history
bindkey -M menuselect 'right' vi-forward-char
# Fix backspace bug when switching modes
bindkey "^?" backward-delete-char

# Change cursor shape for different vi modes.
function zle-keymap-select {
   if [[ ${KEYMAP} == vicmd ]] ||
      [[ $1 = 'block' ]]; then
     echo -ne '\e[1 q'
   elif [[ ${KEYMAP} == main ]] ||
        [[ ${KEYMAP} == viins ]] ||
        [[ ${KEYMAP} = '' ]] ||
        [[ $1 = 'beam' ]]; then
     echo -ne '\e[5 q'
   fi
 }
zle -N zle-keymap-select

# ci", ci', ci`, di", etc
autoload -U select-quoted
zle -N select-quoted
for m in visual viopp; do
  for c in {a,i}{\',\",\`}; do
    bindkey -M $m $c select-quoted
  done
done

# ci{, ci(, ci<, di{, etc
autoload -U select-bracketed
zle -N select-bracketed
for m in visual viopp; do
  for c in {a,i}${(s..)^:-'()[]{}<>bB'}; do
    bindkey -M $m $c select-bracketed
  done
done
zle-line-init() {
    zle -K viins # initiate `vi insert` as keymap (can be removed if `bindkey -V` has been set elsewhere)
    echo -ne "\e[5 q"
}
zle -N zle-line-init
echo -ne '\e[5 q' # Use beam shape cursor on startup.
precmd() { echo -ne '\e[5 q' ;} # Use beam shape cursor for each new prompt.

# Control bindings for programs
#
# bindkey -s "^g" "lc\n"
bindkey -s "^h" "history 1\n"
bindkey -s "^l" "clear\n"

# Disable annoying sounds
unsetopt BEEP

# Load fzf configurations
[ -f ~/.config/fzf/fzf.zsh ] && source ~/.config/fzf/fzf.zsh

# zsh auto-suggestion
source $HOME/.config/shell/zsh-autosuggestions/zsh-autosuggestions.zsh

# Load powerlevel10k
source $HOME/.config/shell/powerlevel10k/powerlevel10k.zsh-theme

# zsh syntax highlighting
if [[ -r "$HOME/.config/shell/fast-syntax-highlighting/fast-syntax-highlighting.plugin.zsh" ]]; then
    source "$HOME/.config/shell/fast-syntax-highlighting/fast-syntax-highlighting.plugin.zsh"
else
    source "$HOME/.config/shell/fast-syntax-highlighting/F-Sy-H.plugin.zsh"
fi

# # To customize prompt, run `p10k configure` or edit ~/.config/zsh/.p10k.zsh.
[[ ! -f ~/.config/zsh/.p10k.zsh ]] || source ~/.config/zsh/.p10k.zsh

# Set bindings
bindkey -s ^f "f\n"
bindkey -s "^g" 'lazygit\n'
bindkey -s ^t "t\n"

# Recent files search
function snack_recent_widget() {
  nvim +":lua require('snacks').picker.recent()"
}
zle -N snack_recent_widget
bindkey '^V' snack_recent_widget

# To add zoxide
eval "$(zoxide init zsh)"

# Television history integration; retain Tina's Ctrl+T tmux shortcut.
if command -v tv >/dev/null; then
    eval "$(tv init zsh | sed 's/history -n -1 0/fc -ln -1 0/')"
    bindkey -s ^t "t\n"
fi
