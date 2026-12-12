# init.zsh: entry point of these dotfiles (zsh only).
#
# Add to ~/.zshrc:
#     source "$HOME/Documents/dotfiles/init.zsh"
#
# $DOTFILES is detected from this file's location unless already set.
# Safe to source repeatedly (that is what `Reload` does).

# Do nothing when sourced by another shell.
[[ -n ${ZSH_VERSION-} ]] || return 0

export DOTFILES="${DOTFILES:-${${(%):-%x}:A:h}}"
export EDITOR="${EDITOR:-nano}"
export VISUAL="${VISUAL:-$EDITOR}"

# Alias files loaded so far; `Help` only lists these.
typeset -gaU DOTFILES_LOADED

# Load <topic>: source aliases/<topic>.zsh, warning when it does not exist.
function Load {
    local file="$DOTFILES/aliases/${1}.zsh"
    if [[ ! -r $file ]]; then
        print -u2 "dotfiles: no alias file for '$1' ($file)"
        return 1
    fi
    source "$file" && DOTFILES_LOADED+=("$file")
}

() {
    local topic
    for topic in rust git util video; do
        Load "$topic"
    done
    [[ $OSTYPE == darwin* ]] && Load ios
    return 0
}
