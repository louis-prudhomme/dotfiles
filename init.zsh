# init.zsh: entry point of these dotfiles (zsh only).
#
# Add to ~/.zshrc (setup.sh does it):
#     source "$HOME/Documents/dotfiles/init.zsh"
#
# Order inside: mise (puts tools on PATH) → oh-my-zsh (robbyrussell theme) →
# autosuggestions → fzf key bindings → alias files → syntax highlighting (last,
# so it sees every widget). Override ZSH_THEME or plugins by setting them before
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

# oh-my-zsh (installed by setup.sh) with its default robbyrussell theme: one line,
# far cheaper to load than spaceship (~70ms). Other themes: set ZSH_THEME.
if [[ -r $HOME/.oh-my-zsh/oh-my-zsh.sh ]]; then
    export ZSH="$HOME/.oh-my-zsh"
    ZSH_THEME="${ZSH_THEME:-robbyrussell}"
    (( ${+plugins} )) || plugins=(git)
    # No update check at startup: it runs git and curl in every new shell
    # (~80ms), and in older oh-my-zsh never records that it ran. Update with
    # `omz update`; set the zstyle before sourcing this file to bring it back.
    zstyle -s ':omz:update' mode _dotfiles_omz_mode ||
        zstyle ':omz:update' mode disabled
    unset _dotfiles_omz_mode
    source "$ZSH/oh-my-zsh.sh"
fi

# Homebrew-installed zsh plugins (see Brewfile).
_dotfiles_brew_share="${HOMEBREW_PREFIX:-/opt/homebrew}/share"

# Grey suggestions from history as you type; → or End accepts them.
if [[ -r $_dotfiles_brew_share/zsh-autosuggestions/zsh-autosuggestions.zsh ]] &&
   (( ! $+functions[_zsh_autosuggest_start] )); then
    source "$_dotfiles_brew_share/zsh-autosuggestions/zsh-autosuggestions.zsh"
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
    for topic in rust git util video search; do
        Load "$topic"
    done
    [[ $OSTYPE == darwin* ]] && Load ios
    return 0
}

# Syntax highlighting must come last: it only colours widgets defined before it.
if [[ -r $_dotfiles_brew_share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh ]] &&
   (( ! $+functions[_zsh_highlight] )); then
    source "$_dotfiles_brew_share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"
fi
unset _dotfiles_brew_share

# In each new kitty shell (not on Reload, nor in VS Code's terminal): the macchina
# banner (`Clean`), then a random shortcut from the cheat sheet. DOTFILES_TIP=0
# turns off only the tip; `Tip` shows another.
if [[ -o interactive && $TERM == xterm-kitty ]] && (( ! ${+_dotfiles_tip_shown} )); then
    typeset -g _dotfiles_tip_shown=1
    (( $+functions[Clean] )) && Clean
    if [[ ${DOTFILES_TIP:-1} != 0 ]] && (( $+functions[Tip] )); then
        Tip 2>/dev/null
    fi
fi

# Every $DOTFILES_HINT_PERIOD seconds (default 300), kitty shells show one random
# command from Help before a prompt, favouring ones you have not used lately. The
# first comes one period after the shell starts. DOTFILES_HINT=0 turns it off;
# `Hint` shows another.
if [[ -o interactive && $TERM == xterm-kitty ]] && (( $+functions[Hint] )); then
    zmodload -F zsh/datetime p:EPOCHSECONDS
    (( ${+_dotfiles_hint_last} )) || typeset -gi _dotfiles_hint_last=$EPOCHSECONDS
    function _dotfiles_hint_precmd {
        [[ ${DOTFILES_HINT:-1} != 0 ]] || return 0
        (( EPOCHSECONDS - _dotfiles_hint_last >= ${DOTFILES_HINT_PERIOD:-300} )) || return 0
        _dotfiles_hint_last=$EPOCHSECONDS
        Hint 2>/dev/null
    }
    autoload -Uz add-zsh-hook
    add-zsh-hook precmd _dotfiles_hint_precmd
fi
