#!/usr/bin/env zsh
#
# commands.zsh: load init.zsh in a bare shell, then test the commands that once lost or
# misreported work. Run with: zsh -f tests/commands.zsh
# Everything happens in a temporary folder, with its own HOME.

emulate -L zsh
repo=${0:A:h:h}
tmp=$(mktemp -d "${TMPDIR:-/tmp}/dotfiles-tests.XXXXXX") || exit 1
trap 'command rm -rf -- "$tmp"' EXIT
mkdir "$tmp/home" "$tmp/bin" "$tmp/files" "$tmp/repo" || exit 1

export HOME=$tmp/home DOTFILES=$repo GIT_PATCHES_DIR=$tmp/patches
export GIT_CONFIG_GLOBAL=$HOME/.gitconfig GIT_CONFIG_NOSYSTEM=1 GIT_EDITOR=true
path=(${path:#*/mise/*}) # shims fail without the config that is in the real HOME
integer failed=0

# check <description> <command…>: run the command and report whether it succeeded
function check {
    local description=$1
    shift
    if "$@"; then
        print "  ✓ $description"
    else
        print -u2 "  ✗ $description"
        failed=1
    fi
}
function refuses { ! "$@" >/dev/null 2>&1; }
function has { [[ $(<"$1") == "$2" ]]; }

# --- init.zsh
cd "$tmp/files" || exit 1 # away from any mise.toml that this shell would load
errors=$( { source "$repo/init.zsh" } 2>&1 >/dev/null )
check "init.zsh loads without a message" [ -z "$errors" ]
[[ -z $errors ]] || print -u2 -r -- "$errors"
source "$repo/init.zsh" 2>/dev/null
Help git >/dev/null
check "Help shows a topic" [ $? -eq 0 ]

# --- swap
print one >a; print two >b; mkdir folder
swap a b
check "swap swaps two files" eval 'has a two && has b one'
check "swap refuses a folder" refuses swap a folder/
check "swap refuses a missing file" refuses swap a missing
check "a refused swap moves nothing" eval 'has a two && [[ -d folder && -z $(print .swap.*(N)) ]]'

# --- NukePM
kept=$HOME/Library/org.swift.swiftpm/security/fingerprints
mkdir -p "$kept" "$HOME/Library/Caches/org.swift.swiftpm"
source "$repo/aliases/ios.zsh" # init.zsh loads it on macOS only
NukePM
check "NukePM deletes the caches and keeps the fingerprints" \
    eval '[[ ! -e $HOME/Library/Caches/org.swift.swiftpm && -d $kept ]]'
check "NukePM refuses an unknown option" refuses NukePM --all
NukePM --fingerprints
check "NukePM --fingerprints deletes them" [ ! -e "$kept" ]

# --- git
# GIT_DIR rather than a .git folder: Claude Code's sandbox blocks writes to .git/config.
print -r -- "[include]
path = $repo/git/config
[core]
pager = cat
[user]
name = test
email = test@example.invalid" >"$GIT_CONFIG_GLOBAL"
git init --quiet --bare "$tmp/git" && git --git-dir="$tmp/git" config core.bare false || exit 1
export GIT_DIR=$tmp/git GIT_WORK_TREE=$tmp/repo
cd "$tmp/repo" || exit 1

function commit { print "$1" >"$1" && git add "$1" && git commit --quiet -m "$1"; }
mkdir sub
commit base
commit target
git switch --quiet -c side && commit side
git switch --quiet - && commit main && git merge --quiet --no-edit side

print changed >base
Gptd change >/dev/null && git checkout --quiet -- base
(cd sub && Gpta change >/dev/null)
check "Gpta applies the whole patch from a subfolder" has base changed
git checkout --quiet -- base

print -r -- '#!/bin/sh
grep " target "' >"$tmp/bin/fzf" # picks the commit named target
chmod +x "$tmp/bin/fzf"
print fixed >target && git add target
PATH=$tmp/bin:$PATH git autofixup >/dev/null 2>&1
check "git autofixup changes the chosen commit" [ "$(git show "$(git log -1 --format=%h --grep='^target$'):target")" = fixed ]
check "git autofixup keeps merge commits" [ "$(git rev-list --merges --count HEAD)" = 1 ]

git config --file "$GIT_CONFIG_GLOBAL" --unset user.email
check "git refuses to commit without an email" refuses git commit --allow-empty -m x

exit $failed
