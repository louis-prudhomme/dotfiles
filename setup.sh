#!/usr/bin/env bash
#
# setup.sh: install and configure a Mac from these dotfiles.
# Safe to re-run: every step only does what is missing.
# Written for the bash 3.2 that ships with macOS, so it works on a fresh machine.

set -euo pipefail

usage() {
    cat <<'EOF'
Usage: ./setup.sh [--dry-run] [step...]

  --dry-run   Show what would change without changing anything.
  step        Run only the given steps. Default: every core step, in this order.

Core steps:
  prerequisites  Xcode Command Line Tools and Homebrew
  claude         Claude Code's default account in ~/.claude-default (moves ~/.claude
                 there), used by VS Code and the terminal
  links          ~/.zshrc, ~/.zprofile, git, ssh, kitty, VS Code, Claude Code and
                 mise configuration, your git name and email if they are not set, and
                 this repository's pre-commit hook
  brew           Brewfile: git, zsh plugins, ffmpeg, mise, mpv, terminal-notifier, kitty,
                 VS Code with its extensions, Fira Code
  ohmyzsh        oh-my-zsh
  mise           Command-line tools from mise.toml (delta, fd, fzf, eza, bat, jq…)
  firefox        userChrome.css in every Firefox profile (skipped without Firefox)
  jetbrains      The keymap in every JetBrains IDE (skipped without one)
  obsidian       The same shortcuts, and ⇧⇧, in every Obsidian vault (skipped without one)
  ssh            Create an SSH key if there is none (asks for a passphrase)

Optional steps (only when named, e.g. ./setup.sh macos ios):
  claude-fin     A second Claude Code account in ~/.claude-fin, and VSCodium, which
                 uses it, with VS Code's extensions, settings and shortcuts
  macos          System preferences (keyboard, Finder, Dock, screenshots), the
                 Maccy, Amethyst and AltTab apps with their settings, and the
                 custom app icons (the icons step)
  icons          Custom app icons from macos/icons, kept after app updates; run it
                 again after changing an icon
  ios            xcodes, Xcode, swiftformat, swiftlint, xcbeautify
  work           Work Mac tools: smimesign (X.509 commit signing), glab

A step that fails does not stop the next ones (except prerequisites, which they all
need); the failed steps are listed at the end.

Files that would be replaced are first saved as <file>.backup-<date>.
EOF
}

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
# claude and links come before the downloads, so that one that fails cannot keep the
# configuration from being installed.
ALL_STEPS="prerequisites claude links brew ohmyzsh mise firefox jetbrains obsidian ssh"
OPTIONAL_STEPS="claude-fin macos icons ios work"
BACKUP_SUFFIX=".backup-$(date +%Y%m%d-%H%M%S)"
DRY_RUN=0

# --- output ------------------------------------------------------------------

if [[ -t 1 ]]; then
    BOLD=$'\033[1m' DIM=$'\033[2m' GREEN=$'\033[32m' YELLOW=$'\033[33m' RED=$'\033[31m' RESET=$'\033[0m'
else
    BOLD="" DIM="" GREEN="" YELLOW="" RED="" RESET=""
fi

title() { printf '\n%s==> %s%s\n' "$BOLD" "$1" "$RESET"; }
ok() { printf '  %s✓%s %s\n' "$GREEN" "$RESET" "$*"; }
info() { printf '  • %s\n' "$*"; }
warn() { printf '  %s! %s%s\n' "$YELLOW" "$*" "$RESET" >&2; }
die() {
    printf '%serror:%s %s\n' "$RED" "$RESET" "$*" >&2
    exit 1
}

# Show a path with ~ instead of $HOME.
pretty() {
    if [[ $1 == "$HOME"/* ]]; then
        printf '~%s' "${1#"$HOME"}"
    else
        printf '%s' "$1"
    fi
}

is_dry_run() { [[ $DRY_RUN == 1 ]]; }

# run <command...>: print and run it; with --dry-run, only print it.
run() {
    local shown
    shown=$(printf '%q ' "$@")
    if is_dry_run; then
        printf '  %s[dry-run] %s%s\n' "$DIM" "$shown" "$RESET"
    else
        printf '  %s$ %s%s\n' "$DIM" "$shown" "$RESET"
        "$@"
    fi
}

# --- helpers -----------------------------------------------------------------

# Put Homebrew on PATH for this script. Fails if it is not installed.
load_brew() {
    local brew
    for brew in /opt/homebrew/bin/brew /usr/local/bin/brew; do
        if [[ -x $brew ]]; then
            eval "$("$brew" shellenv)"
            return 0
        fi
    done
    return 1
}

# require <command>: true if available; in a dry run on a fresh machine, explain
# why the step is skipped; otherwise stop.
require() {
    if command -v "$1" >/dev/null 2>&1; then
        return 0
    fi
    if is_dry_run; then
        info "skipped: $1 is not installed yet (an earlier step installs it)"
        return 1
    fi
    die "$1 is not installed; run the earlier steps first (./setup.sh)"
}

# link_file <source> <link>: make <link> a symlink to <source>, saving any
# existing file first.
link_file() {
    local src=$1 dest=$2
    if [[ -L $dest && $(readlink "$dest") == "$src" ]]; then
        ok "$(pretty "$dest") is linked"
        return 0
    fi
    run mkdir -p "$(dirname "$dest")"
    if [[ -e $dest || -L $dest ]]; then
        run mv "$dest" "$dest$BACKUP_SUFFIX"
        if ! is_dry_run; then
            info "previous $(pretty "$dest") saved as $(pretty "$dest$BACKUP_SUFFIX")"
        fi
    fi
    run ln -s "$src" "$dest"
}

# find_line <file> <text> [<comment prefix>]: print the first line of <file> that
# contains <text> and is not a comment, or nothing.
find_line() {
    [[ -f $1 ]] || return 0
    TEXT=$2 PREFIX=${3:-#} awk '
        { code = $0; sub(/^[ \t]+/, "", code) }
        index(code, ENVIRON["PREFIX"]) != 1 && index(code, ENVIRON["TEXT"]) { print; exit }
    ' "$1"
}

# ensure_line <file> <text to look for> <line> <comment> [<comment prefix>]:
# append <line> (or several lines), preceded by "# <comment>" (or another
# prefix), unless a line of <file> that is not a comment contains <text to look for>.
ensure_line() {
    local file=$1 marker=$2 line=$3 comment=$4 prefix=${5:-#} present
    # Messages show only the first line of a multi-line block.
    local shown=${line%%$'\n'*}
    [[ $shown == "$line" ]] || shown+=" …"
    present=$(find_line "$file" "$marker" "$prefix")
    if [[ -n $present ]]; then
        ok "$(pretty "$file") already has: $present"
        return 0
    fi
    if is_dry_run; then
        printf '  %s[dry-run] append to %s: %s%s\n' "$DIM" "$(pretty "$file")" "$shown" "$RESET"
        return 0
    fi
    {
        if [[ -s $file ]]; then
            printf '\n'
        fi
        printf '%s %s\n%s\n' "$prefix" "$comment" "$line"
    } >>"$file"
    ok "added to $(pretty "$file"): $shown"
}

# --- steps -------------------------------------------------------------------

step_prerequisites() {
    if xcode-select -p >/dev/null 2>&1; then
        ok "Xcode Command Line Tools"
    else
        run xcode-select --install || true
        if ! is_dry_run; then
            die "Finish installing the Command Line Tools in the dialog that opened, then run ./setup.sh again"
        fi
    fi

    if load_brew; then
        ok "Homebrew"
        return 0
    fi
    if is_dry_run; then
        info "[dry-run] would install Homebrew (asks for your password)"
        return 0
    fi
    info "Installing Homebrew; it asks for your password"
    # The unattended installer needs sudo credentials to be cached already.
    sudo -v
    NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    load_brew || die "Homebrew was installed but brew cannot be found"
}

# brew_bundle <Brewfile>: install everything it lists that is missing.
brew_bundle() {
    local brewfile=$1 cask installed_casks
    installed_casks=$(brew list --cask -1 2>/dev/null || true)

    # Apps or fonts installed by hand make `brew install --cask` fail, so take
    # them over first: --adopt keeps an identical copy, --force replaces it.
    while read -r cask; do
        if grep -qxF "$cask" <<<"$installed_casks"; then
            continue
        fi
        if ! run brew install --cask --adopt "$cask" </dev/null; then
            warn "$cask: the existing copy differs from Homebrew's; replacing it"
            run brew install --cask --force "$cask" </dev/null
        fi
    done < <(sed -n 's/^cask "\([^"]*\)".*/\1/p' "$brewfile")

    if brew bundle check --file "$brewfile" --no-upgrade >/dev/null 2>&1; then
        ok "everything in $(pretty "$brewfile") is installed"
    else
        run brew bundle --file "$brewfile" --no-upgrade
    fi
}

step_brew() {
    require brew || return 0
    brew_bundle "$DOTFILES/Brewfile"
    if [[ -d $HOME/.claude-fin ]]; then
        vscodium_extensions
    fi
}

# brew bundle installs the Brewfile's extensions into VS Code only. VSCodium installs
# from Open VSX, which lacks a few of them (Live Share only runs in VS Code).
vscodium_extensions() {
    if ! command -v codium >/dev/null 2>&1; then
        info "skipped VSCodium extensions: VSCodium is not installed yet"
        return 0
    fi
    local installed ext missing=0
    installed=$(codium --list-extensions 2>/dev/null | tr '[:upper:]' '[:lower:]')
    while read -r ext; do
        if grep -qxF "$(printf '%s' "$ext" | tr '[:upper:]' '[:lower:]')" <<<"$installed"; then
            continue
        fi
        missing=1
        if ! run codium --install-extension "$ext" </dev/null; then
            warn "$ext is not on Open VSX: VSCodium goes without it, or install its .vsix by hand"
        fi
    done < <(sed -n 's/^vscode "\([^"]*\)".*/\1/p' "$DOTFILES/Brewfile")
    if [[ $missing -eq 0 ]]; then
        ok "VSCodium has the Brewfile's extensions"
    fi
}

step_ohmyzsh() {
    require git || return 0
    local omz="$HOME/.oh-my-zsh"
    if [[ -d $omz ]]; then
        ok "oh-my-zsh"
    else
        # Cloning rather than using the official installer, which rewrites ~/.zshrc.
        run git clone --quiet --depth 1 https://github.com/ohmyzsh/ohmyzsh.git "$omz"
    fi
}

# mise_tool_names <mise.toml>: the tools it lists, one per line.
mise_tool_names() {
    sed -n 's/^"\{0,1\}\([A-Za-z0-9:\/._-]*\)"\{0,1\} *=.*/\1/p' "$1"
}

# mise_tools <mise.toml> <name>: link the file as ~/.config/mise/conf.d/<name>.toml
# and install its tools. conf.d files load on top of ~/.config/mise/config.toml,
# which stays free for machine-specific tools.
mise_tools() {
    local file=$1 name=$2 tool
    link_file "$file" "$HOME/.config/mise/conf.d/$name.toml"

    # Name the tools: a bare `mise install` would also install those of every
    # other mise config in scope (machine-specific, or projects above this
    # directory), and fail on any broken one. Run from / to keep projects out.
    local tools=()
    while read -r tool; do
        tools+=("$tool")
    done < <(mise_tool_names "$file")
    if [[ ${#tools[@]} -eq 0 ]]; then
        die "no tools found in $(pretty "$file")"
    fi
    (cd / && run mise install --yes "${tools[@]}")
}

step_mise() {
    require mise || return 0
    mise_tools "$DOTFILES/mise.toml" dotfiles
}

# --- Claude Code accounts ----------------------------------------------------
#
# Each account is a folder that CLAUDE_CONFIG_DIR points to, with its own login,
# history and settings: ~/.claude-default (VS Code, and `claude` in a terminal) and,
# on the Macs that want it, ~/.claude-fin (VSCodium, and `claude-fin`). What they have
# in common lives in ~/.claude-shared and is linked into both.

CLAUDE_ACCOUNTS="default fin"
# plugins/ and settings.json stay per account: Claude Code rewrites them.
CLAUDE_SHARED_ITEMS="agents commands output-styles CLAUDE.md keybindings.json"

exists() { [[ -e $1 || -L $1 ]]; } # true for a broken link too

step_claude() {
    adopt_claude_folder
    if [[ -d $HOME/.claude-default ]]; then
        share_claude_items
    fi
    connect_claude
}

step_claude-fin() {
    if [[ ! -d $HOME/.claude-default ]]; then
        adopt_claude_folder
        if [[ ! -d $HOME/.claude-default ]] && ! is_dry_run; then
            return 0 # adopt_claude_folder said why
        fi
    fi
    if [[ -d $HOME/.claude-fin ]]; then
        ok "$(pretty "$HOME/.claude-fin")"
    else
        run mkdir -m 700 "$HOME/.claude-fin"
        info "sign in to the fin account in VSCodium, or with: claude-fin"
    fi
    share_claude_items
    if require brew; then
        brew_bundle "$DOTFILES/claude/Brewfile"
        vscodium_extensions
    fi
    connect_claude
    if [[ ! -d $HOME/.claude-fin ]]; then
        connect_vscodium # a dry run: connect_claude found no fin account
    fi
}

# Create ~/.claude-default: from ~/.claude (and ~/.claude.json), where Claude Code
# keeps everything without CLAUDE_CONFIG_DIR, or empty on a new Mac.
adopt_claude_folder() {
    local old="$HOME/.claude" new="$HOME/.claude-default"
    if [[ -d $new ]]; then
        ok "$(pretty "$new")"
        if [[ -f $HOME/.claude.json ]]; then
            warn "Claude Code ran without CLAUDE_CONFIG_DIR: what it saved in ~/.claude and ~/.claude.json is not in ~/.claude-default"
        fi
        return 0
    fi
    if [[ -L $old || -L $HOME/.claude.json ]]; then
        warn "found a link at ~/.claude or ~/.claude.json: move its target to ~/.claude-default by hand, then run ./setup.sh claude"
        return 0
    fi
    if [[ ! -d $old && ! -f $HOME/.claude.json ]]; then
        run mkdir -m 700 "$new"
        return 0
    fi

    # Moving the folder under a running Claude would split its files between both.
    local running=""
    if pgrep -x claude >/dev/null 2>&1; then running="$running, Claude Code"; fi
    if pgrep -f 'Claude\.app/Contents/MacOS' >/dev/null 2>&1; then running="$running, the Claude app"; fi
    if pgrep -f 'Visual Studio Code\.app/Contents/MacOS' >/dev/null 2>&1; then running="$running, VS Code"; fi
    if pgrep -f 'VSCodium\.app/Contents/MacOS' >/dev/null 2>&1; then running="$running, VSCodium"; fi
    if [[ -n $running ]]; then
        warn "to move ~/.claude to ~/.claude-default, quit ${running#, }, then run ./setup.sh claude from kitty or Terminal"
        return 0
    fi

    run mkdir -p "$old"
    if [[ -f $HOME/.claude.json ]]; then
        if exists "$old/.claude.json"; then
            warn "both ~/.claude.json and ~/.claude/.claude.json exist: remove one, then run ./setup.sh claude"
            return 0
        fi
        run mv "$HOME/.claude.json" "$old/.claude.json"
    fi
    run mv "$old" "$new"
    if ! is_dry_run; then
        rewrite_claude_paths "$new"
    fi
    info "sign in to Claude Code again: it keeps one login per folder"
}

# rewrite_claude_paths <folder>: what was in ~/.claude is now in <folder>, but its
# settings, MCP servers and plugins may still name files by their old path.
rewrite_claude_paths() {
    local dir=$1 file
    local expr="s#(~|\\\$HOME|\\\$\\{HOME\\}|$HOME)/\\.claude/#\\1/${dir##*/}/#g"
    for file in "$dir"/{settings.json,settings.local.json,.claude.json,plugins/installed_plugins.json,plugins/known_marketplaces.json}; do
        if [[ ! -f $file ]] || sed -E "$expr" "$file" | cmp -s - "$file"; then
            continue
        fi
        cp -p "$file" "$file$BACKUP_SUFFIX"
        sed -E "$expr" "$file$BACKUP_SUFFIX" >"$file"
        ok "$(pretty "$file"): paths into ~/.claude now point to $(pretty "$dir")"
    done
}

# link_claude_skills: put this repository's skills in ~/.claude-shared, from where
# share_claude_items links them into every account. No backup of another skill with the
# same name: Claude Code would load the backup as a skill too.
link_claude_skills() {
    local src dest
    for src in "$DOTFILES/claude/skills"/*; do
        dest="$HOME/.claude-shared/skills/${src##*/}"
        if exists "$dest" && [[ $(readlink "$dest") != "$src" ]]; then
            warn "$(pretty "$dest") is not the skill of claude/skills: remove it, then run ./setup.sh claude"
        else
            link_file "$src" "$dest"
        fi
    done
}

share_claude_items() {
    local name account entry
    link_claude_skills
    for name in $CLAUDE_SHARED_ITEMS; do
        share_claude_item "$name"
    done
    # Skills are shared one by one: skills/synced belongs to the account.
    for account in default fin shared; do
        for entry in "$HOME/.claude-$account/skills"/*; do
            name=${entry##*/}
            if exists "$entry" && [[ $name != synced ]]; then
                share_claude_item "skills/$name"
            fi
        done
    done
    ok "the accounts share what is in ~/.claude-shared"
}

# share_claude_item <name>: move it from the account that has it to ~/.claude-shared,
# and link it into every account.
share_claude_item() {
    local name=$1 shared="$HOME/.claude-shared/$1" account item
    for account in $CLAUDE_ACCOUNTS; do
        item="$HOME/.claude-$account/$name"
        if ! exists "$item" || [[ -L $item && $(readlink "$item") == "$shared" ]]; then
            continue
        fi
        if exists "$shared"; then
            warn "$(pretty "$item") and $(pretty "$shared") both exist: keep one, then run ./setup.sh claude"
        elif [[ -L $item && $(readlink "$item") != /* ]]; then
            warn "$(pretty "$item") is a relative link, which moving would break: not shared"
        else
            run mkdir -p "$(dirname "$shared")"
            run mv "$item" "$shared"
        fi
    done
    exists "$shared" || return 0
    for account in $CLAUDE_ACCOUNTS; do
        item="$HOME/.claude-$account/$name"
        if [[ -d $HOME/.claude-$account ]] && ! exists "$item"; then
            run mkdir -p "$(dirname "$item")"
            run ln -s "$shared" "$item"
        fi
    done
}

# Give the accounts the shared settings and hook, and each editor its account.
# VSCodium is only set up on the Macs that have the fin account.
connect_claude() {
    copy_claude_hook "$DOTFILES/claude/hooks/notify.sh" "$HOME/.claude-shared/hooks/notify.sh"
    merge_claude_settings
    set_vscode_settings "$HOME/Library/Application Support/Code/User/settings.json"
    if [[ -d $HOME/.claude-fin ]]; then
        connect_vscodium
    fi
}

connect_vscodium() {
    local vscodium="$HOME/Library/Application Support/VSCodium/User"
    link_file "$DOTFILES/vscode/keybindings.json" "$vscodium/keybindings.json"
    write_vscodium_settings "$vscodium/settings.json"
}

step_links() {
    # zsh: interactive shells load init.zsh; login shells (and the apps that read
    # their environment, like VS Code) get Homebrew and mise's tools on PATH.
    local home_dotfiles="${DOTFILES/#$HOME/\$HOME}"
    if zshrc_loads_dotfiles; then
        ok "$(pretty "$HOME/.zshrc") loads $(pretty "$DOTFILES/init.zsh")"
    else
        local other
        other=$(find_line "$HOME/.zshrc" "/init.zsh")
        if [[ -n $other ]]; then
            warn "$(pretty "$HOME/.zshrc") also loads another init.zsh; remove this line if it is an old copy of these dotfiles: $other"
        fi
        ensure_line "$HOME/.zshrc" "$home_dotfiles/init.zsh" \
            "source \"$home_dotfiles/init.zsh\"" \
            "Shared shell configuration: $home_dotfiles (machine-specific settings stay in this file)"
    fi
    local brew_bin="/opt/homebrew/bin/brew"
    if [[ ! -x $brew_bin ]]; then
        brew_bin="/usr/local/bin/brew"
    fi
    local brew_env="eval \"\$($brew_bin shellenv)\""
    ensure_line "$HOME/.zprofile" "brew shellenv" "$brew_env" "Homebrew"
    ensure_line "$HOME/.zprofile" "mise activate" \
        "[[ -o interactive ]] || eval \"\$(mise activate zsh --shims)\"" "mise tools for non-interactive shells and apps (interactive shells get full activation from init.zsh)"

    link_git_config
    set_git_identity
    enable_git_hooks
    link_file "$DOTFILES/git/ignore" "$HOME/.config/git/ignore"
    link_ssh_config
    link_file "$DOTFILES/kitty/kitty.conf" "$HOME/.config/kitty/kitty.conf"

    local vscode="$HOME/Library/Application Support/Code/User"
    link_file "$DOTFILES/vscode/keybindings.json" "$vscode/keybindings.json"
    connect_claude
}

# zshrc_loads_dotfiles: whether ~/.zshrc sources this repository's init.zsh, however the
# line writes its path: in full, or with ~, $HOME or a DOTFILES set earlier in the file.
zshrc_loads_dotfiles() {
    local line dotfiles=""
    [[ -f $HOME/.zshrc ]] || return 1
    while IFS= read -r line || [[ -n $line ]]; do
        line=${line#"${line%%[![:space:]]*}"}
        line=${line//\"/}
        line=${line//\$\{HOME\}/$HOME}
        line=${line//\$HOME/$HOME}
        line=${line//\~\//$HOME/}
        line=${line//\$\{DOTFILES\}/$dotfiles}
        line=${line//\$DOTFILES/$dotfiles}
        case $line in
            DOTFILES=* | "export DOTFILES="*) dotfiles=${line#*DOTFILES=} ;;
            "source $DOTFILES/init.zsh"* | ". $DOTFILES/init.zsh"*) return 0 ;;
        esac
    done <"$HOME/.zshrc"
    return 1
}

# copy_claude_hook <src> <dest>: a copy, not a link. Claude Code runs hooks outside
# its sandbox and without asking, so a link would let a session that edits this
# repository run code in every later session. Run `./setup.sh links` again after
# changing a hook.
copy_claude_hook() {
    local src=$1 dest=$2
    if [[ -f $dest && ! -L $dest ]] && cmp -s "$src" "$dest"; then
        ok "$(pretty "$dest") is up to date"
        return 0
    fi
    run mkdir -p "$(dirname "$dest")"
    if [[ -L $dest ]]; then
        run rm "$dest"
    elif [[ -e $dest ]]; then
        run mv "$dest" "$dest$BACKUP_SUFFIX"
        if ! is_dry_run; then
            info "previous $(pretty "$dest") saved as $(pretty "$dest$BACKUP_SUFFIX")"
        fi
    fi
    run cp "$src" "$dest"
    run chmod 755 "$dest"
}

# Claude Code rewrites its settings.json (permissions, model…), which a link would
# not survive: merge claude/settings.json into each account's copy instead, or into
# ~/.claude's before the claude step has run.
merge_claude_settings() {
    local shared="$DOTFILES/claude/settings.json" account file merged files=()
    for account in $CLAUDE_ACCOUNTS; do
        if [[ -d $HOME/.claude-$account ]]; then
            files+=("$HOME/.claude-$account/settings.json")
        fi
    done
    if [[ ${#files[@]} -eq 0 ]]; then
        files=("$HOME/.claude/settings.json")
    fi
    for file in "${files[@]}"; do
        if ! merged=$(python3 "$DOTFILES/claude/merge-settings.py" "$file" "$shared"); then
            warn "$(pretty "$file") is not valid JSON: left as is"
            continue
        fi
        if [[ -f $file && $(cat "$file") == "$merged" ]]; then
            ok "$(pretty "$file") has the settings of claude/settings.json"
            continue
        fi
        if is_dry_run; then
            printf '  %s[dry-run] merge claude/settings.json into %s%s\n' "$DIM" "$(pretty "$file")" "$RESET"
            continue
        fi
        mkdir -p "$(dirname "$file")"
        if [[ -f $file ]]; then
            cp "$file" "$file$BACKUP_SUFFIX"
            info "previous $(pretty "$file") saved as $(pretty "$file$BACKUP_SUFFIX")"
        fi
        printf '%s\n' "$merged" >"$file"
        ok "$(pretty "$file") now has the settings of claude/settings.json (restart Claude Code to apply)"
    done
}

# VS Code's settings hold absolute paths (home folder, Claude account). Link them where
# those paths are right; elsewhere write a copy with this Mac's: run `./setup.sh links`
# again after changing them.
set_vscode_settings() {
    local dest=$1 adapted
    adapted=$(python3 "$DOTFILES/vscode/merge-settings.py" "$DOTFILES/vscode/settings.json")
    if [[ -z $adapted ]]; then
        link_file "$DOTFILES/vscode/settings.json" "$dest"
    else
        write_settings_copy "$dest" "$adapted"
    fi
}

# VSCodium gets VS Code's settings with vscode/vscodium-settings.json on top (its own
# Claude account and colours). A link cannot hold both, so this writes a copy: run
# `./setup.sh links` again after changing either file.
write_vscodium_settings() {
    local dest=$1 merged
    merged=$(python3 "$DOTFILES/vscode/merge-settings.py" \
        "$DOTFILES/vscode/settings.json" "$DOTFILES/vscode/vscodium-settings.json")
    write_settings_copy "$dest" "$merged"
}

# write_settings_copy <dest> <content>: write the file, saving any existing one first.
write_settings_copy() {
    local dest=$1 merged=$2
    if [[ -f $dest && ! -L $dest && $(cat "$dest") == "$merged" ]]; then
        ok "$(pretty "$dest") is up to date"
        return 0
    fi
    run mkdir -p "$(dirname "$dest")"
    if [[ -e $dest || -L $dest ]]; then
        run mv "$dest" "$dest$BACKUP_SUFFIX"
        if ! is_dry_run; then
            info "previous $(pretty "$dest") saved as $(pretty "$dest$BACKUP_SUFFIX")"
        fi
    fi
    if is_dry_run; then
        printf '  %s[dry-run] write %s%s\n' "$DIM" "$(pretty "$dest")" "$RESET"
    else
        printf '%s\n' "$merged" >"$dest"
        ok "$(pretty "$dest") written"
    fi
}

# Include ssh/config at the top of ~/.ssh/config: an Include placed after a Host
# line would only apply to that host.
link_ssh_config() {
    local config="$HOME/.ssh/config" line="Include \"$DOTFILES/ssh/config\""
    if [[ -f $config ]] && grep -qxF "$line" "$config"; then
        ok "$(pretty "$config") includes $(pretty "$DOTFILES/ssh/config")"
        return 0
    fi
    if is_dry_run; then
        printf '  %s[dry-run] add %s at the top of %s%s\n' "$DIM" "$line" "$(pretty "$config")" "$RESET"
        return 0
    fi
    mkdir -p "$HOME/.ssh"
    chmod 700 "$HOME/.ssh"
    local tmp
    tmp=$(mktemp)
    {
        printf '%s\n\n' "$line"
        if [[ -f $config ]]; then
            cat "$config"
        fi
    } >"$tmp"
    if [[ -f $config ]]; then
        cp "$config" "$config$BACKUP_SUFFIX"
        info "previous $(pretty "$config") saved as $(pretty "$config$BACKUP_SUFFIX")"
    fi
    cat "$tmp" >"$config"
    rm -f "$tmp"
    chmod 600 "$config"
    ok "$(pretty "$config") now includes $(pretty "$DOTFILES/ssh/config")"
    info "keys with non-default names need IdentityFile lines in $(pretty "$config") (see README)"
}

# Include git/config at the top of ~/.gitconfig, so the settings that follow
# (identity, signing, work hosts) take precedence over the shared ones.
link_git_config() {
    require git || return 0
    local gitconfig="$HOME/.gitconfig" shared="$DOTFILES/git/config" includes
    includes=$(git config --global --get-all include.path 2>/dev/null || true)

    if grep -qxF "$shared" <<<"$includes"; then
        ok "$(pretty "$gitconfig") includes $(pretty "$shared")"
    elif is_dry_run; then
        printf '  %s[dry-run] add [include] path = %s at the top of ~/.gitconfig%s\n' "$DIM" "$shared" "$RESET"
    else
        local tmp
        tmp=$(mktemp)
        {
            printf '[include]\n\tpath = %s\n' "$shared"
            if [[ -f $gitconfig ]]; then
                cat "$gitconfig"
            fi
        } >"$tmp"
        if [[ -f $gitconfig ]]; then
            cp "$gitconfig" "$gitconfig$BACKUP_SUFFIX"
            info "previous ~/.gitconfig saved as $(pretty "$gitconfig$BACKUP_SUFFIX")"
        fi
        cat "$tmp" >"$gitconfig"
        rm -f "$tmp"
        ok "$(pretty "$gitconfig") now includes $(pretty "$shared")"
    fi

    # Shared settings that ~/.gitconfig also sets: its value wins.
    if [[ -f $gitconfig ]]; then
        local key
        for key in $(git config --file "$shared" --list --name-only | sort -u); do
            if git config --file "$gitconfig" --get-all "$key" >/dev/null 2>&1; then
                warn "$(pretty "$gitconfig") also sets $key, which overrides git/config"
            fi
        done
        local excludes
        excludes=$(git config --file "$gitconfig" --get core.excludesFile || true)
        if [[ -n $excludes ]]; then
            warn "$(pretty "$gitconfig") sets core.excludesFile = $excludes, so $(pretty "$HOME/.config/git/ignore") is not used"
        fi
    fi
}

# git/config makes git refuse to commit without a name and an email: ask for the
# missing ones, and save them in ~/.gitconfig.
set_git_identity() {
    require git || return 0
    local key label answer
    for key in user.name user.email; do
        if [[ -n $(git config --global --includes --get "$key" || true) ]]; then
            ok "git $key is set"
            continue
        fi
        label=${key#user.}
        if is_dry_run; then
            printf '  %s[dry-run] ask for your git %s%s\n' "$DIM" "$label" "$RESET"
            continue
        fi
        answer=""
        if [[ -t 0 ]]; then
            read -r -p "  Your $label for git commits (Enter to skip): " answer || true
        fi
        if [[ -n $answer ]]; then
            run git config --global "$key" "$answer"
        else
            warn "git has no $label and will refuse to commit; set it with: git config --global $key \"…\""
        fi
    done
}

# The repository's pre-commit hook (.githooks: bin/check on the staged files).
enable_git_hooks() {
    require git || return 0
    if [[ $(git -C "$DOTFILES" config --get core.hooksPath 2>/dev/null) == .githooks ]]; then
        ok "the repository's pre-commit hook is on"
    else
        run git -C "$DOTFILES" config core.hooksPath .githooks
    fi
}

# Firefox (any edition) reads chrome/userChrome.css from each profile, once the
# legacy stylesheet preference is on. user.js sets it at every start.
step_firefox() {
    local root="$HOME/Library/Application Support/Firefox" app installed=0
    for app in /Applications/Firefox*.app "$HOME"/Applications/Firefox*.app; do
        if [[ -d $app ]]; then
            installed=1
        fi
    done
    if [[ ! -e $root/profiles.ini ]]; then
        if [[ $installed == 1 ]]; then
            warn "Firefox has no profile yet: open it once, then run ./setup.sh firefox"
        else
            info "skipped: Firefox is not installed"
        fi
        return 0
    fi

    # macOS may keep other apps' data from the terminal until it is allowed.
    local ini
    if ! ini=$(cat "$root/profiles.ini" 2>/dev/null); then
        warn "macOS blocks access to Firefox's profiles: allow your terminal when asked, or in"
        warn "System Settings > Privacy & Security > Full Disk Access, then run ./setup.sh firefox"
        return 0
    fi

    local pref='user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);'
    local css="$DOTFILES/chrome/userChrome.css" path profile changed=0 found=0
    while read -r path; do
        # Relative paths (the usual case) start from the Firefox folder.
        if [[ $path == /* ]]; then
            profile=$path
        else
            profile="$root/$path"
        fi
        if [[ ! -d $profile ]]; then
            warn "profile $(pretty "$profile") is listed in profiles.ini but missing"
            continue
        fi
        found=1
        if [[ ! -L $profile/chrome/userChrome.css || $(readlink "$profile/chrome/userChrome.css") != "$css" ]] ||
            ! grep -qxF "$pref" "$profile/user.js" 2>/dev/null; then
            changed=1
        fi
        link_file "$css" "$profile/chrome/userChrome.css"
        ensure_line "$profile/user.js" "$pref" "$pref" "Load chrome/userChrome.css (dotfiles setup.sh)" //
    done < <(sed -n 's/^Path=//p' <<<"$ini" | tr -d '\r')

    if [[ $found == 0 ]]; then
        warn "Firefox has no profile yet: open it once, then run ./setup.sh firefox"
    elif [[ $changed == 1 ]] && ! is_dry_run && pgrep -xq firefox; then
        info "restart Firefox to apply userChrome.css"
    fi
}

# Copy jetbrains/keymaps into every JetBrains IDE's settings. Not a link: the IDE
# rewrites the file, and jetbrains/import-keymap.py copies it the other way.
step_jetbrains() {
    local support="$HOME/Library/Application Support" config file dest found=0 copied=0
    for config in "$support"/JetBrains/*[0-9].[0-9]* "$support"/Google/AndroidStudio*[0-9].[0-9]*; do
        if [[ ! -d $config ]]; then
            continue
        fi
        found=1
        for file in "$DOTFILES"/jetbrains/keymaps/*.xml; do
            dest="$config/keymaps/$(basename "$file")"
            if cmp -s "$file" "$dest"; then
                ok "$(pretty "$dest") is up to date"
            elif [[ -e $dest ]] && ! was_committed "$file" "$dest"; then
                warn "$(pretty "$dest") has changes that are not in the repository: left as is"
                warn "save them with jetbrains/import-keymap.py, or delete the file and run ./setup.sh jetbrains"
            else
                run mkdir -p "$config/keymaps"
                run cp "$file" "$dest"
                copied=1
            fi
        done
    done

    if [[ $found == 0 ]]; then
        info "skipped: no JetBrains IDE settings (open the IDE once, then run ./setup.sh jetbrains)"
    elif [[ $copied == 1 ]]; then
        info "restart the IDE, then choose the keymap in Settings > Keymap if it is not already"
    fi
}

# The hotkeys and the Double Shift plugin, in every vault that Obsidian knows.
step_obsidian() {
    if is_dry_run; then
        python3 "$DOTFILES/obsidian/install.py" --dry-run
    else
        python3 "$DOTFILES/obsidian/install.py"
    fi
}

# was_committed <file> <copy>: whether the copy is some committed version of the
# repository's file, so replacing it loses nothing.
was_committed() {
    local hash history
    hash=$(git -C "$DOTFILES" hash-object --no-filters "$2") || return 1
    history=$(git -C "$DOTFILES" log --format= --raw --no-abbrev -- "$1") || return 1
    [[ $history == *" $hash "* ]]
}

# Create an SSH key when the machine has none, so it can reach GitHub and others.
step_ssh() {
    local pub
    for pub in "$HOME"/.ssh/*.pub; do
        if [[ -f $pub && -f ${pub%.pub} ]]; then
            ok "SSH key: $(pretty "${pub%.pub}")"
            return 0
        fi
    done

    # The default name: ssh uses it without any IdentityFile line.
    local key="$HOME/.ssh/id_ed25519"
    if [[ -e $key ]]; then
        warn "$(pretty "$key") exists without its .pub; recreate it with: ssh-keygen -y -f $(pretty "$key") > $(pretty "$key").pub"
        return 0
    fi
    if is_dry_run; then
        printf '  %s[dry-run] create %s (asks for a passphrase)%s\n' "$DIM" "$(pretty "$key")" "$RESET"
        return 0
    fi
    if [[ ! -t 0 ]]; then
        warn "No SSH key found. Run ./setup.sh ssh in a terminal to create one: it asks for a passphrase."
        return 0
    fi

    info "No SSH key found; creating $(pretty "$key")."
    info "Choose a passphrase: the Keychain remembers it, so you type it only once."
    run mkdir -p "$HOME/.ssh"
    run chmod 700 "$HOME/.ssh"
    run ssh-keygen -t ed25519 -C "$USER@$(hostname -s)" -f "$key"
    run ssh-add --apple-use-keychain "$key"
    pbcopy <"$key.pub"
    ok "public key copied to the clipboard"
    info "Add it on GitHub (https://github.com/settings/ssh/new), then check with: ssh -T git@github.com"
}

# --- optional steps ----------------------------------------------------------

# set_default <domain> <key> <type> <value>: `defaults write`, only if different.
# Prints the domain when it changed, so the caller knows what to restart.
set_default() {
    local domain=$1 key=$2 type=$3 value=$4 current
    current=$(defaults read "$domain" "$key" 2>/dev/null || true)
    if [[ $type == -bool ]]; then
        case $current in
            1 | true | TRUE | YES) current=true ;;
            0 | false | FALSE | NO) current=false ;;
        esac
    fi
    # A bool once saved as a string reads back the same; also check the type.
    if [[ $current == "$value" ]] &&
        { [[ $type != -bool ]] || [[ $(defaults read-type "$domain" "$key" 2>/dev/null) == *boolean ]]; }; then
        return 0
    fi
    run defaults write "$domain" "$key" "$type" "$value" >&2
    printf '%s\n' "$domain"
}

step_macos() {
    require brew || return 0
    brew_bundle "$DOTFILES/macos/Brewfile"

    # System preferences. Values are this setup's choice; edit them here.
    local changed=""
    local screenshots="$HOME/Pictures/Screenshots"
    if [[ ! -d $screenshots ]]; then
        run mkdir -p "$screenshots"
    fi
    changed+=$(set_default NSGlobalDomain KeyRepeat -int 2)                    # fastest key repeat in the UI
    changed+=$(set_default NSGlobalDomain InitialKeyRepeat -int 15)            # shortest delay before repeating
    changed+=$(set_default NSGlobalDomain AppleShowAllExtensions -bool true)   # Finder: show file extensions
    changed+=$(set_default com.apple.finder AppleShowAllFiles -bool true)      # Finder: show hidden files
    changed+=$(set_default com.apple.finder FXPreferredViewStyle -string Nlsv) # Finder: list view
    changed+=$(set_default com.apple.dock autohide -bool true)                 # Dock: hide automatically
    changed+=$(set_default com.apple.dock show-recents -bool false)            # Dock: no recent apps
    changed+=$(set_default com.apple.dock tilesize -int 62)                    # Dock: icon size
    changed+=$(set_default com.apple.screencapture location -string "$screenshots")
    if [[ -z $changed ]]; then
        ok "system preferences are set"
    else
        # Restart what reads them; key repeat applies after logging out.
        local process
        for process in Finder Dock SystemUIServer; do
            run killall "$process" || true
        done
        info "key repeat changes apply after logging out and back in"
    fi

    # App settings saved in macos/prefs (refresh with: macos/prefs.py save <domain> <file>).
    # Maccy is sandboxed: macOS does not let scripts read or write its settings.
    configure_app Amethyst com.amethyst.Amethyst
    configure_app AltTab com.lwouis.alt-tab-macos

    # Not AltTab: it starts itself at login (its own launch agent, set up when it is first
    # opened) and deletes any login item it finds for itself.
    local app
    for app in Maccy Amethyst; do
        add_login_item "$app"
    done
    if [[ ! -e $HOME/Library/LaunchAgents/com.lwouis.alt-tab-macos.plist ]]; then
        info "open AltTab once: from then on it starts at login by itself"
    fi
    info "Amethyst and AltTab need Accessibility access, and AltTab Screen Recording for previews:"
    info "System Settings > Privacy & Security (each app asks on first launch)"

    step_icons
}

# Custom app icons from macos/icons, set again after each app update by a
# launch agent. Two macOS protections shape this:
# - launch agents cannot read ~/Documents, so the agent runs a copy of
#   macos/icons kept in ~/Library/Application Support/dotfiles/icons (run this
#   step again after changing an icon);
# - changing another app needs the App Management permission, so the agent
#   starts "Reapply Icons.app", a small applet that runs the script, and only
#   that applet is given the permission (once, by hand, in System Settings).
step_icons() {
    local src="$DOTFILES/macos/icons" label=local.reapply-icons
    local icons_dir="$HOME/Library/Application Support/dotfiles/icons"
    local applet="$HOME/Library/Application Support/dotfiles/icons/Reapply Icons.app"
    if ! command -v fileicon >/dev/null 2>&1; then
        require brew || return 0
        run brew install fileicon
    fi

    # Copy the script, the applet's source and the icons, and drop icons
    # removed from the repository.
    local file name copied=0 build=0
    if [[ ! -d $icons_dir ]]; then
        run mkdir -p "$icons_dir"
    fi
    for file in "$src/reapply-icons.bash" "$src/reapply-icons.applescript" "$src"/*.icns; do
        name=$(basename "$file")
        if ! cmp -s "$file" "$icons_dir/$name"; then
            run cp -p "$file" "$icons_dir/"
            copied=1
            if [[ $name == *.applescript ]]; then
                build=1
            fi
        fi
    done
    for file in "$icons_dir"/*.icns; do
        name=$(basename "$file")
        if [[ -f $file && ! -f $src/$name ]]; then
            run rm "$file"
            copied=1
        fi
    done
    if [[ $copied == 0 ]]; then
        ok "icons in $(pretty "$icons_dir") are up to date"
    fi

    # Rebuilding the applet changes its signature, which drops its permission:
    # only rebuild it when its source changes.
    if [[ ! -x $applet/Contents/MacOS/applet ]]; then
        build=1
    fi
    if [[ $build == 1 ]]; then
        if [[ -e $applet ]]; then
            run rm -rf "$applet"
        fi
        run osacompile -o "$applet" "$src/reapply-icons.applescript"
        run plutil -replace CFBundleIdentifier -string "$label" "$applet/Contents/Info.plist"
        run plutil -replace LSUIElement -bool YES "$applet/Contents/Info.plist" # no Dock icon
        run codesign --force --sign - "$applet"
    else
        ok "$(pretty "$applet") is built"
    fi

    local loaded=1
    install_launch_agent "$src/$label.plist" "$applet/Contents/MacOS/applet" \
        "$HOME/Library/Logs/reapply-icons.log" || loaded=0
    if [[ $loaded == 1 ]] && [[ $copied == 1 || $build == 1 ]]; then
        # Apply changed icons now rather than at the next app update.
        run launchctl kickstart "gui/$(id -u)/$label"
    fi

    if [[ $build == 1 ]]; then
        warn "allow Reapply Icons in System Settings > Privacy & Security > App Management"
        info "(+ button, or drag it in from the Finder window this opens); icons apply within the hour"
        if ! is_dry_run; then
            open -R "$applet"
            open "x-apple.systempreferences:com.apple.preference.security?Privacy_AppBundles" || true
        fi
    fi
    [[ $loaded == 1 ]]
}

# install_launch_agent <template> <program> <log>: install the template as
# ~/Library/LaunchAgents/<its name>, running <program> and writing to <log>, and
# load it. The agent's file belongs to this step: it is replaced, not backed up
# (a backup in LaunchAgents would load as a second agent with the same label).
# Callers test the result, which turns `set -e` off in here: check each command.
install_launch_agent() {
    local template=$1 program=$2 log=$3
    local name label dest content
    name=$(basename "$template")
    label=${name%.plist}
    dest="$HOME/Library/LaunchAgents/$name"
    content=$(<"$template")
    content=${content//__PROGRAM__/$program}
    content=${content//__LOG__/$log}

    if [[ -f $dest && $(<"$dest") == "$content" ]] &&
        launchctl print "gui/$(id -u)/$label" >/dev/null 2>&1; then
        ok "launch agent $label is installed"
        return 0
    fi
    if is_dry_run; then
        printf '  %s[dry-run] install and load %s%s\n' "$DIM" "$(pretty "$dest")" "$RESET"
        return 0
    fi
    run mkdir -p "$(dirname "$dest")" || return 1
    printf '%s\n' "$content" >"$dest" || return 1
    # Unload any earlier version first; bootstrap fails on a loaded label.
    launchctl bootout "gui/$(id -u)/$label" >/dev/null 2>&1 || true
    # The earlier version may take a moment to stop, and loading fails until it has.
    local try
    for try in 1 2 3; do
        if run launchctl bootstrap "gui/$(id -u)" "$dest"; then
            break
        elif [[ $try == 3 ]]; then
            warn "could not load the launch agent $label; try again with: ./setup.sh icons"
            return 1
        fi
        sleep 1
    done
    ok "launch agent $label is installed (log: $(pretty "$log"))"
}

# configure_app <app name> <defaults domain>: apply macos/prefs/<domain>.plist,
# quitting the app meanwhile so it does not overwrite the change.
configure_app() {
    local app=$1 domain=$2 file="$DOTFILES/macos/prefs/$2.plist"
    if python3 "$DOTFILES/macos/prefs.py" check "$domain" "$file" >/dev/null; then
        ok "$app settings are applied"
        return 0
    fi
    if is_dry_run; then
        printf '  %s[dry-run] apply %s to %s%s\n' "$DIM" "$(pretty "$file")" "$app" "$RESET"
        return 0
    fi
    local was_running=0
    if pgrep -xq "$app"; then
        was_running=1
        osascript -e "quit app \"$app\"" >/dev/null 2>&1 || true
        sleep 1
    fi
    python3 "$DOTFILES/macos/prefs.py" apply "$domain" "$file" | sed 's/^/  ✓ /'
    if [[ $was_running == 1 ]]; then
        open -a "$app"
    fi
}

# add_login_item <app name>: open the app at login (macOS asks once to let the
# terminal control System Events).
add_login_item() {
    local app=$1 items
    if [[ ! -d /Applications/$app.app ]]; then
        is_dry_run || warn "$app is not installed; not adding it to login items"
        return 0
    fi
    if ! items=$(osascript -e 'tell application "System Events" to get the name of every login item' 2>/dev/null); then
        warn "could not read login items; add $app in System Settings > General > Login Items"
        return 0
    fi
    if [[ ", $items, " == *", $app, "* ]]; then
        ok "$app opens at login"
        return 0
    fi
    if is_dry_run; then
        printf '  %s[dry-run] add %s to login items%s\n' "$DIM" "$app" "$RESET"
        return 0
    fi
    osascript -e "tell application \"System Events\" to make login item at end with properties {path:\"/Applications/$app.app\", hidden:false}" >/dev/null &&
        ok "$app opens at login"
}

step_ios() {
    require brew || return 0
    brew_bundle "$DOTFILES/ios/Brewfile"
    if require mise; then
        mise_tools "$DOTFILES/ios/mise.toml" ios
    fi

    local xcode
    xcode=$(find /Applications -maxdepth 1 -name 'Xcode*.app' 2>/dev/null | sort | tail -n 1)
    if [[ -z $xcode ]]; then
        if is_dry_run || [[ ! -t 0 ]]; then
            info "No Xcode found. Install it with: xcodes install --latest --select (asks for your Apple ID)"
            return 0
        fi
        local answer
        read -r -p "  No Xcode found. Install the latest one now (about 10 GB, asks for your Apple ID)? [y/N] " answer
        if [[ $answer != [yY]* ]]; then
            info "Later: xcodes install --latest --select"
            return 0
        fi
        run xcodes install --latest --select --experimental-unxip
        xcode=$(find /Applications -maxdepth 1 -name 'Xcode*.app' | sort | tail -n 1)
        [[ -n $xcode ]] || die "xcodes finished but no Xcode is in /Applications"
    fi
    ok "Xcode: $(pretty "$xcode")"

    # The command-line tools must point to Xcode, not to the standalone Command Line Tools.
    if [[ $(xcode-select -p) != "$xcode"/* ]]; then
        run sudo xcode-select --switch "$xcode"
    fi
    if xcodebuild -license check >/dev/null 2>&1; then
        ok "Xcode license accepted"
    else
        run sudo xcodebuild -license accept
    fi
    if xcodebuild -checkFirstLaunchStatus >/dev/null 2>&1; then
        ok "Xcode components installed"
    else
        run sudo xcodebuild -runFirstLaunch
    fi
    info "Simulators: xcodes runtimes (list) / xcodes runtimes install \"iOS <version>\""
}

step_work() {
    require brew || return 0
    brew_bundle "$DOTFILES/work/Brewfile"
    if require mise; then
        mise_tools "$DOTFILES/work/mise.toml" work
    fi
}

# --- main --------------------------------------------------------------------

main() {
    local steps="" arg
    for arg in "$@"; do
        case $arg in
            --dry-run) DRY_RUN=1 ;;
            -h | --help)
                usage
                return 0
                ;;
            -*) die "unknown option: $arg (see --help)" ;;
            *)
                if [[ " $ALL_STEPS $OPTIONAL_STEPS " != *" $arg "* ]]; then
                    die "unknown step: $arg (steps: $ALL_STEPS; optional: $OPTIONAL_STEPS)"
                fi
                steps="$steps $arg"
                ;;
        esac
    done
    steps=${steps:-$ALL_STEPS}

    [[ $(uname -s) == Darwin ]] || die "only macOS is supported for now"
    [[ $EUID -ne 0 ]] || die "run this as your user, not as root"

    printf '%sdotfiles setup%s from %s%s\n' "$BOLD" "$RESET" "$(pretty "$DOTFILES")" \
        "$(is_dry_run && printf ' (dry run: nothing will change)')"

    # Homebrew may already be installed without being on this script's PATH.
    load_brew || true

    local step status failed=""
    trap 'exit 130' INT # Ctrl-C stops everything, not just the current step
    for step in $steps; do
        title "$step"
        # In a subshell, so that a failure ends this step only. The status is read
        # afterwards because bash ignores `set -e` in anything followed by || or &&.
        set +e
        (
            set -e
            "step_$step"
        )
        status=$?
        set -e
        if [[ $status -ne 0 ]]; then
            [[ $step != prerequisites ]] || exit "$status"
            warn "the $step step failed"
            failed="$failed $step"
        fi
        # PATH changes stay in the subshell: find the Homebrew that prerequisites installed.
        load_brew || true
    done

    if [[ -n $failed ]]; then
        printf '\n'
        die "these steps failed (see above):$failed. Run them again with: ./setup.sh$failed"
    fi
    printf '\n%sDone.%s Open a new terminal (or run: exec zsh) to use the changes.\n' "$BOLD" "$RESET"
}

# Only when run, not when sourced (tests/setup.bash tests the functions).
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    main "$@"
fi
