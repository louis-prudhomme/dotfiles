# git.zsh: git shortcuts, all starting with a capital G (documented in CHEATSHEET.md).

# Directory used by Gptd / Gptl / Gpta. Set it before loading to override.
typeset -g GIT_PATCHES_DIR="${GIT_PATCHES_DIR:-$HOME/Documents/git-patches}"

# --- basics
alias Gad="git add"
alias Gco="git commit -m"
alias Gpl="git pull"
alias Gps="git push"
alias Gpsf="git push --force-with-lease"
alias Gff="git diff"
alias Gsw="git show"
alias Gst="git status"
alias Gmr="git merge"

# Gac [message] — Stage everything and commit (opens the editor without a message)
function Gac {
    git add --all || return
    if (( $# )); then
        git commit -m "$*"
    else
        git commit
    fi
}

# Gyeet [message] — Stage everything, commit (default "yeet: <timestamp>") and push
function Gyeet {
    local message="${*:-yeet: $(date +%Y%m%d_%H%M%S)}"
    git add --all && git commit -m "$message" && git push origin HEAD
}

# --- stash
alias Gsh="git stash"
alias Gshp="git stash pop"
alias Gshc="git stash clear"
alias Gshl="git stash list"

# --- rebase
alias Grb="git rebase"
alias Grbi="git rebase -i"
alias Grbc="git rebase --continue"
alias Grba="git rebase --abort"

# --- branches
alias Gck="git checkout"
alias Gbrl="git branch --list"

# Gbr [branch] — Switch to <branch> (local or remote), creating it if needed; no argument: previous branch
function Gbr {
    if (( $# == 0 )); then
        git switch -
        return
    fi
    if git show-ref --verify --quiet "refs/heads/$1" ||
       [[ -n $(git for-each-ref --count=1 "refs/remotes/*/$1") ]]; then
        git switch "$1"
    else
        git switch -c "$1"
    fi
}

# Gbrf <type> <ticket> <name words...> — Create branch "<type>/#<ticket>-<name-words>"
function Gbrf {
    if (( $# < 3 )); then
        print -u2 "usage: Gbrf <type> <ticket number> <branch name...>"
        return 1
    fi
    local name="${${(j: :)@[3,-1]}// /-}"
    git switch -c "$1/#$2-$name"
}

# Gckd <YYYY-MM-DD> — Check out (detached) the last commit of the current branch before that date
function Gckd {
    if (( $# != 1 )); then
        print -u2 "usage: Gckd <YYYY-MM-DD>"
        return 1
    fi
    local commit
    commit=$(git rev-list --max-count=1 --before="$1" HEAD) || return
    if [[ -z $commit ]]; then
        print -u2 "Gckd: no commit before $1"
        return 1
    fi
    git checkout "$commit"
}

# --- patches
# Gptd [name] — Save unstaged changes as a patch in $GIT_PATCHES_DIR (default name: timestamp)
function Gptd {
    git rev-parse --git-dir >/dev/null || return
    local file="$GIT_PATCHES_DIR/${1:-patch_$(date +%Y%m%d_%H%M%S)}.patch"
    if git diff --quiet; then
        print -u2 "Gptd: no unstaged changes to save"
        return 1
    fi
    if [[ -e $file ]]; then
        print -u2 "Gptd: $file already exists"
        return 1
    fi
    mkdir -p "$GIT_PATCHES_DIR" && git diff --binary > "$file" && print "Patch saved to $file"
}

# Gptl — List saved patches
function Gptl {
    mkdir -p "$GIT_PATCHES_DIR" && command ls -lh "$GIT_PATCHES_DIR"
}

# Gpta <name|path> — Apply a patch by name from $GIT_PATCHES_DIR (".patch" optional) or by path
function Gpta {
    if (( $# != 1 )); then
        print -u2 "usage: Gpta <name|path>"
        return 1
    fi
    local candidate file
    for candidate in "$1" "$GIT_PATCHES_DIR/$1" "$GIT_PATCHES_DIR/$1.patch"; do
        if [[ -f $candidate ]]; then
            file=$candidate
            break
        fi
    done
    if [[ -z $file ]]; then
        print -u2 "Gpta: patch '$1' not found (see Gptl)"
        return 1
    fi
    # From the root: git apply silently skips the files outside the current directory.
    local top
    top=$(git rev-parse --show-toplevel) || return
    git -C "$top" apply "${file:A}" && print "Applied $file"
}

# --- cherry-pick
alias Gcp="git cherry-pick"
alias Gcpa="git cherry-pick --abort"
alias Gcpc="git cherry-pick --continue"

# --- search
# Gsr <string> [git log args] — Commits that added or removed <string> (git log -S)
function Gsr {
    if (( $# == 0 )); then
        print -u2 "usage: Gsr <string> [git log args]"
        return 1
    fi
    local needle=$1
    shift
    git log -S"$needle" --color=always "$@"
}

# Gsrz <string> [git log args] — Like Gsr, browsed in fzf (enter shows the commit; needs fzf)
function Gsrz {
    if (( $# == 0 )); then
        print -u2 "usage: Gsrz <string> [git log args]"
        return 1
    fi
    if (( ! $+commands[fzf] )); then
        print -u2 "Gsrz: fzf is not installed"
        return 1
    fi
    local needle=$1
    shift
    git log -S"$needle" --color=always --format='%C(auto)%h%d %s %C(dim)%cr' "$@" |
        fzf --ansi --reverse --tiebreak=index \
            --bind 'enter:execute(git show --color=always {1} | less -R)'
}

# --- undo (destructive: these discard work)
# Grs takes no path: `Grs a` still resets the whole repository, and only the clean is
# limited to a. oh-my-zsh's `grs a` (git restore) is the one that restores a single file;
# it is one Shift key away, but never used here, so the names can stay this close.
alias Grs="git reset --hard && git clean -df"
alias Guns="git restore --staged"

# Ghea [n] — Undo the last n commits (default 1), keeping their changes in the working tree
function Ghea {
    local n=${1:-1}
    if [[ $n != <1-> ]]; then
        print -u2 "usage: Ghea [number of commits]"
        return 1
    fi
    git reset "HEAD~$n"
}

# Gnuk [n] — Delete the last n commits (default 1) AND all uncommitted work
function Gnuk {
    local n=${1:-1}
    if [[ $n != <1-> ]]; then
        print -u2 "usage: Gnuk [number of commits]"
        return 1
    fi
    git reset --hard "HEAD~$n" && git clean -df
}

# --- misc
alias Glol="git log --graph --abbrev-commit --decorate --format=format:'%C(bold blue)%h%C(reset) - %C(bold green)(%ar)%C(reset) %C(white)%s%C(reset) %C(dim white)- %an%C(reset)%C(bold yellow)%d%C(reset)'"
alias Glo="git log --graph --abbrev-commit --decorate --format=format:'%C(bold blue)%h%C(reset) - %C(bold green)(%ar)%C(reset) %C(white)%s%C(reset) %C(dim white)- %an%C(reset)%C(bold yellow)%d%C(reset)' --all"
alias Glos="git shortlog -s -n"

# Gsl — Number of current lines per author (git blame on every tracked file; slow on big repos)
function Gsl {
    git ls-files -z |
        xargs -0 -n1 git blame --line-porcelain -- 2>/dev/null |
        sed -n 's/^author //p' | sort -f | uniq -ic | sort -nr
}

# Gix [path] — Stage <path> (default .) and fold it into a past commit picked with fzf (git autofixup)
function Gix {
    if ! git config --get alias.autofixup >/dev/null && (( ! $+commands[git-autofixup] )); then
        print -u2 "Gix: no 'git autofixup' (git alias or git-autofixup program) is configured"
        return 1
    fi
    git add "${1:-.}" && git autofixup
}
