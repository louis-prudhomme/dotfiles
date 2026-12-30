#!/usr/bin/env bash
#
# setup.bash: test the parts of setup.sh that once reported success wrongly.
# Run with: bash tests/setup.bash (on a Mac, /bin/bash is the version that matters)
# Everything happens in a temporary folder, with its own HOME and stubbed commands.
#
# The stubs are called by setup.sh, which shellcheck does not follow when it checks this
# file alone (the pre-commit hook):
# shellcheck disable=SC1091,SC2329

cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
source ./setup.sh
set +e # setup.sh turns it on

TMP=$(mktemp -d "${TMPDIR:-/tmp}/dotfiles-tests.XXXXXX") || exit 1
trap 'rm -rf -- "$TMP"' EXIT
HOME="$TMP/home"
mkdir "$HOME"
FAILED=0

check() {
    if [[ $2 == "$3" ]]; then
        printf '  ✓ %s\n' "$1"
    else
        printf '  ✗ %s\n    expected: %s\n    got:      %s\n' "$1" "$2" "$3" >&2
        FAILED=1
    fi
}

# --- ~/.zshrc
# loads <.zshrc content>: whether setup.sh finds that it loads these dotfiles
loads() {
    printf '%s\n' "$1" >"$HOME/.zshrc"
    if zshrc_loads_dotfiles; then echo yes; else echo no; fi
}
# shellcheck disable=SC2016 # .zshrc has the variables, not their values
{
    check "a full path counts" yes "$(loads "source \"$DOTFILES/init.zsh\"")"
    check "a path through DOTFILES counts" yes "$(loads "export DOTFILES=\"$DOTFILES\"
source \"\$DOTFILES/init.zsh\"")"
    check "a comment does not count" no "$(loads "# source \"$DOTFILES/init.zsh\"")"
    check "zinit does not count" no "$(loads 'source "${ZINIT_HOME}/zinit.zsh"')"
    check "another copy does not count" no "$(loads 'source "$HOME/old/dotfiles/init.zsh"')"
    check "a DOTFILES set elsewhere does not count" no "$(loads 'DOTFILES="$HOME/old"
source "$DOTFILES/init.zsh"')"
}

printf '# mise activate\n' >"$HOME/.zprofile"
ensure_line "$HOME/.zprofile" "mise activate" "mise activate zsh" "mise" >/dev/null
ensure_line "$HOME/.zprofile" "mise activate" "mise activate zsh" "mise" >/dev/null
check "ensure_line ignores comments, and adds the line once" 1 "$(grep -c '^mise activate zsh$' "$HOME/.zprofile")"

# --- launch agent
sleep() { :; }
launchctl() { [[ $1 != bootstrap ]]; }
install_launch_agent macos/icons/local.reapply-icons.plist /applet /log >"$TMP/out" 2>&1
check "a launch agent that does not load is a failure" 1 $?
check "and is not reported as installed" 0 "$(grep -c 'is installed' "$TMP/out")"

# --- steps
uname() { echo Darwin; }
load_brew() { return 1; }
step_brew() {
    false
    echo "went on after an error"
}
step_mise() { echo "mise ran"; }
output=$( (main brew mise) 2>&1)
check "a failed step makes setup.sh fail" 1 $?
check "a step stops at its first error" 0 "$(grep -c 'went on' <<<"$output")"
check "the next steps still run" 1 "$(grep -c 'mise ran' <<<"$output")"
check "the failed steps are listed" 1 "$(grep -c 'these steps failed.*: brew\.' <<<"$output")"

exit $FAILED
