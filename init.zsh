# init.zsh: entry point of these dotfiles (zsh only).
#
# Add to ~/.zshrc (setup.sh does it):
#     source "$HOME/Documents/dotfiles/init.zsh"
#
# Order inside: mise (puts tools on PATH) → oh-my-zsh + spaceship → fzf key
# bindings → alias files. Override ZSH_THEME or plugins by setting them before
# sourcing this file. Safe to source repeatedly (that is what `Reload` does).

# Do nothing when sourced by another shell.
[[ -n ${ZSH_VERSION-} ]] || return 0

export DOTFILES="${DOTFILES:-${${(%):-%x}:A:h}}"
export EDITOR="${EDITOR:-nano}"
export VISUAL="${VISUAL:-$EDITOR}"

# mise first: the tools it installs (eza, bat, fzf…) must be on PATH before the
# alias files check for them.
if (( $+commands[mise] )) && (( ! $+functions[_mise_hook] )); then
    eval "$(mise activate zsh)"
fi

# oh-my-zsh with the spaceship prompt (both installed by setup.sh).
if [[ -r $HOME/.oh-my-zsh/oh-my-zsh.sh ]]; then
    export ZSH="$HOME/.oh-my-zsh"
    ZSH_THEME="${ZSH_THEME:-spaceship}"
    (( ${+plugins} )) || plugins=(git)
    source "$ZSH/oh-my-zsh.sh"
fi

# fzf key bindings: ctrl-r (history), ctrl-t (files), alt-c (cd).
if (( $+commands[fzf] )); then
    source <(fzf --zsh)
fi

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
