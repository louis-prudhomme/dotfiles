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
  step        Run only the given steps (default: all of them, in this order).

Steps:
  prerequisites  Xcode Command Line Tools and Homebrew
  brew           Brewfile: git, zsh, ffmpeg, mise, kitty, VS Code, Fira Code
  ohmyzsh        oh-my-zsh and the spaceship prompt
  mise           Command-line tools from mise.toml (delta, fzf, eza, bat…)
  links          ~/.zshrc, ~/.zprofile, git, kitty and mise configuration
  shell          Make zsh the login shell

Files that would be replaced are first saved as <file>.backup-<date>.
EOF
}

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
ALL_STEPS="prerequisites brew ohmyzsh mise links shell"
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

# ensure_line <file> <text to look for> <line> <comment>: append <line>, preceded
# by "# <comment>", unless <file> already contains <text to look for>.
ensure_line() {
    local file=$1 marker=$2 line=$3 comment=$4
    if [[ -f $file ]] && grep -qF -- "$marker" "$file"; then
        ok "$(pretty "$file") already has: $line"
        return 0
    fi
    if is_dry_run; then
        printf '  %s[dry-run] append to %s: %s%s\n' "$DIM" "$(pretty "$file")" "$line" "$RESET"
        return 0
    fi
    {
        if [[ -s $file ]]; then
            printf '\n'
        fi
        printf '# %s\n%s\n' "$comment" "$line"
    } >>"$file"
    ok "added to $(pretty "$file"): $line"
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

step_brew() {
    require brew || return 0
    local cask installed_casks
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
    done < <(sed -n 's/^cask "\([^"]*\)".*/\1/p' "$DOTFILES/Brewfile")

    run brew bundle --file "$DOTFILES/Brewfile" --no-upgrade
}

step_ohmyzsh() {
    require git || return 0
    local omz="$HOME/.oh-my-zsh"
    local themes="$omz/custom/themes"

    if [[ -d $omz ]]; then
        ok "oh-my-zsh"
    else
        # Cloning rather than using the official installer, which rewrites ~/.zshrc.
        run git clone --quiet --depth 1 https://github.com/ohmyzsh/ohmyzsh.git "$omz"
    fi

    if [[ -d $themes/spaceship-prompt ]]; then
        ok "spaceship prompt"
    else
        run git clone --quiet --depth 1 https://github.com/spaceship-prompt/spaceship-prompt.git "$themes/spaceship-prompt"
    fi
    link_file "$themes/spaceship-prompt/spaceship.zsh-theme" "$themes/spaceship.zsh-theme"
}

step_mise() {
    require mise || return 0
    # conf.d files load on top of ~/.config/mise/config.toml, which stays free
    # for machine-specific tools.
    link_file "$DOTFILES/mise.toml" "$HOME/.config/mise/conf.d/dotfiles.toml"

    # Name the tools: a bare `mise install` would also install those of every
    # other mise config in scope (machine-specific, or projects above this
    # directory), and fail on any broken one. Run from / to keep projects out.
    local tools=()
    while read -r tool; do
        tools+=("$tool")
    done < <(sed -n 's/^"\{0,1\}\([A-Za-z0-9:\/._-]*\)"\{0,1\} *=.*/\1/p' "$DOTFILES/mise.toml")
    if [[ ${#tools[@]} -eq 0 ]]; then
        die "no tools found in mise.toml"
    fi
    (cd / && run mise install --yes "${tools[@]}")
}

step_links() {
    # zsh: interactive shells load init.zsh; login shells (and the apps that read
    # their environment, like VS Code) get Homebrew and mise's tools on PATH.
    local home_dotfiles="${DOTFILES/#$HOME/\$HOME}"
    ensure_line "$HOME/.zshrc" "init.zsh" \
        "source \"$home_dotfiles/init.zsh\"" \
        "Shared shell configuration: $home_dotfiles (machine-specific settings stay in this file)"
    local brew_bin="/opt/homebrew/bin/brew"
    if [[ ! -x $brew_bin ]]; then
        brew_bin="/usr/local/bin/brew"
    fi
    ensure_line "$HOME/.zprofile" "brew shellenv" \
        "eval \"\$($brew_bin shellenv)\"" "Homebrew"
    ensure_line "$HOME/.zprofile" "mise activate" \
        "eval \"\$(mise activate zsh --shims)\"" "mise tools for non-interactive shells and apps"

    link_git_config
    link_file "$DOTFILES/git/ignore" "$HOME/.config/git/ignore"
    link_file "$DOTFILES/kitty/kitty.conf" "$HOME/.config/kitty/kitty.conf"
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

step_shell() {
    local shell
    shell=$(dscl . -read "/Users/$USER" UserShell 2>/dev/null | awk '{print $2}')
    if [[ $shell == */zsh ]]; then
        ok "login shell is $shell"
    else
        run chsh -s /bin/zsh
    fi
}

# Tools that mise.toml provides but that are also installed with Homebrew.
report_brew_duplicates() {
    if ! command -v brew >/dev/null 2>&1; then
        return 0
    fi
    local formulae formula duplicates=""
    formulae=$(brew list --formula -1 2>/dev/null || true)
    for formula in bat dust eza fzf git-delta macchina shellcheck shfmt yt-dlp; do
        if grep -qxF "$formula" <<<"$formulae"; then
            duplicates="$duplicates $formula"
        fi
    done
    if [[ -n $duplicates ]]; then
        title "Duplicates"
        info "Also installed with Homebrew, although mise now provides them:$duplicates"
        info "mise's copies come first on PATH. To remove Homebrew's: brew uninstall$duplicates"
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
                if [[ " $ALL_STEPS " != *" $arg "* ]]; then
                    die "unknown step: $arg (steps: $ALL_STEPS)"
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

    local step
    for step in $steps; do
        title "$step"
        "step_$step"
    done

    report_brew_duplicates
    printf '\n%sDone.%s Open a new terminal (or run: exec zsh) to use the changes.\n' "$BOLD" "$RESET"
}

main "$@"
