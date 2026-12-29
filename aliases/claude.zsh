# claude.zsh: Claude Code accounts. Each has its own folder (login, history, settings):
# ~/.claude-default, and ~/.claude-fin on the Macs that want it (./setup.sh claude-fin).

# claude [args]: the account of the editor whose terminal this is (it sets
# CLAUDE_CONFIG_DIR), else the default one.
function claude {
    if [[ -z ${CLAUDE_CONFIG_DIR-} && -d $HOME/.claude-default ]]; then
        local -x CLAUDE_CONFIG_DIR="$HOME/.claude-default"
    fi
    command claude "$@"
}

function _claude_account {
    local account=$1 step=$2
    shift 2
    if [[ ! -d $HOME/.claude-$account ]]; then
        print -u2 "claude-$account: no ~/.claude-$account on this Mac; create it with: ${(D)DOTFILES}/setup.sh $step"
        return 1
    fi
    CLAUDE_CONFIG_DIR="$HOME/.claude-$account" command claude "$@"
}

# claude-default [args]: the default account, wherever you are
function claude-default {
    _claude_account default claude "$@"
}

# claude-fin [args]: the fin account, wherever you are
function claude-fin {
    _claude_account fin claude-fin "$@"
}
