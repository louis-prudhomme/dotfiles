# util.zsh: shell housekeeping and small file utilities.

# Help [topic|text|all]: the cheat sheet (CHEATSHEET.md). No argument: list the
# topics. A topic name, or `all`, shows that topic; any other text shows the entries
# whose description or command contains it. Same look as tldr: titles in bold, notes
# dimmed, descriptions in green, commands indented in cyan with {{placeholders}}
# underlined.
function Help {
    emulate -L zsh
    local sheet="$DOTFILES/CHEATSHEET.md"
    if [[ ! -r $sheet ]]; then
        print -u2 "Help: $sheet not found"
        return 1
    fi
    local -a topics=( ${(f)"$(sed -n 's/^# //p' "$sheet")"} )
    if (( $# == 0 )); then
        print "Topics: ${(j:, :)topics}"
        print "Usage:  Help <topic>  |  Help <text to search for>  |  Help all"
        return 0
    fi
    local want="${(L)*}" mode=search
    if [[ $want == all ]] || (( ${topics[(Ie)$want]} )); then
        mode=topic
    fi
    local out
    out=$(awk -v want="$want" -v mode="$mode" '
        function inline(text, on, off,    out, i) {
            out = ""
            while ((i = index(text, "`")) > 0) {
                out = out substr(text, 1, i - 1) on
                text = substr(text, i + 1)
                i = index(text, "`")
                if (i == 0) { out = out text off; text = ""; break }
                out = out substr(text, 1, i - 1) off
                text = substr(text, i + 1)
            }
            return out text
        }
        function placeholders(text) {
            gsub(/\{\{/, "\033[4m", text)
            gsub(/\}\}/, "\033[24m", text)
            return text
        }
        function title(name) { printf "%s\033[1;34m%s\033[0m\n", (found++ ? "\n" : ""), name }
        function description(line) { return "\033[32m" inline(line, "\033[1m", "\033[22m") "\033[0m" }
        function command(line) { return "    \033[36m" placeholders(inline(line, "", "")) "\033[0m" }
        /^# / {
            topic = substr($0, 3)
            titled = 0
            show = (mode == "topic" && (want == "all" || tolower(topic) == want))
            if (show) title(topic)
            next
        }
        mode == "search" {
            if (/^- /) desc = $0
            else if (/^`/ && desc != "" && index(tolower(desc " " $0), want)) {
                if (!titled++) title(topic)
                print "\n" description(desc) "\n\n" command($0)
            }
            next
        }
        !show { next }
        /^> / { print "\033[2m" inline(substr($0, 3), "\033[22;1m", "\033[22;2m") "\033[0m"; next }
        /^- / { print description($0); next }
        /^`/  { print command($0); next }
        { print }
        END { if (!found) exit 1 }
    ' "$sheet")
    if [[ -z $out ]]; then
        print -u2 "Help: nothing matches '$*' (Help lists the topics)"
        return 1
    fi
    if [[ -t 1 ]]; then
        print -r -- "$out" | less -FRX
    else
        print -r -- "$out"
    fi
}

# Tip [topic…]: one random entry of the cheat sheet, from these topics (default:
# $DOTFILES_TIP_TOPICS). Without any, only the entries that use an alias or function of
# aliases/*.zsh, except those named in $DOTFILES_TIP_IGNORE (default: ls cat du find).
# Kitty shells show one every $DOTFILES_TIP_PERIOD seconds (see the end of init.zsh);
# DOTFILES_TIP=0 turns that off.
function Tip {
    emulate -L zsh
    local sheet="$DOTFILES/CHEATSHEET.md"
    [[ -r $sheet ]] || { print -u2 "Tip: $sheet not found"; return 1; }
    local topics="${(L)*:-${DOTFILES_TIP_TOPICS-}}"
    local -a mine ignored
    if [[ -z $topics ]]; then
        # Same definitions as bin/check: `alias name=` and `function name {`.
        mine=( ${(f)"$(sed -nE 's/^[[:space:]]*(alias|function)[[:space:]]+([A-Za-z][A-Za-z0-9_-]*)(=|[[:space:]]*(\(\))?[[:space:]]*\{).*/\2/p' "$DOTFILES"/aliases/*.zsh)"} )
        ignored=( ${=DOTFILES_TIP_IGNORE-ls cat du find} )
        mine=( ${mine:|ignored} )
    fi
    # Entries are "- description:", a blank line, then "`keys`". Amethyst's
    # mod1 / mod2 are spelled out from the topic's note, so the tip stands alone.
    awk -v topics="$topics" -v mine=" $mine " -v seed="$RANDOM" '
        # Whether a command between backticks (or a part of its pipeline) is one of mine
        function is_mine(line,    spans, parts, words, i, j, n, m) {
            n = split(line, spans, "`")
            for (i = 2; i <= n; i += 2) {
                m = split(spans[i], parts, /&&|[|;]/)
                for (j = 1; j <= m; j++)
                    if (split(parts[j], words, " ") && index(mine, " " words[1] " ")) return 1
            }
            return 0
        }
        function placeholders(text) {
            gsub(/\{\{/, "\033[4m", text)
            gsub(/\}\}/, "\033[24m", text)
            return text
        }
        function modifier(note, name,    i, rest) {
            if (!(i = index(note, name " = "))) return ""
            rest = substr(note, i + length(name) + 3)
            sub(/[ .,].*/, "", rest)
            return rest
        }
        /^# / { topic = substr($0, 3); show = topics == "" || index(" " topics " ", " " topic " "); mod1 = mod2 = ""; next }
        !show { next }
        /^> / { mod1 = modifier($0, "mod1"); mod2 = modifier($0, "mod2"); next }
        /^- / { desc = substr($0, 3); sub(/:$/, "", desc); next }
        /^`/ && desc != "" && (topics != "" || is_mine($0)) {
            keys = $0
            gsub(/`/, "", keys)
            if (mod1 != "") gsub(/mod1 /, mod1, keys)
            if (mod2 != "") gsub(/mod2 /, mod2, keys)
            n++; tip_topic[n] = topic; tip_desc[n] = desc; tip_keys[n] = keys
            desc = ""
        }
        END {
            if (!n) exit 1
            srand(seed); i = int(rand() * n) + 1
            printf "\033[2m💡 %s · %s:\033[22m \033[1;36m%s\033[0m\n", tip_topic[i], tip_desc[i], placeholders(tip_keys[i])
        }
    ' "$sheet" || { print -u2 "Tip: nothing in '${topics:-aliases/}' (Help lists the topics)"; return 1; }
}

# Clean — Clear the screen and show system info (macchina, if installed)
function Clean {
    clear
    if (( $+commands[macchina] )); then
        macchina
    fi
    return 0
}

alias Reload='source "$HOME/.zshrc"'
alias Edit='"${EDITOR:-nano}" "$HOME/.zshrc"'
# Dot [upgrade [tool…] | check | status]: cd into the dotfiles repository, or run
# one of its tools: bin/upgrade, bin/check, or setup.sh --dry-run.
unalias Dot 2>/dev/null # was an alias: Reload in an older shell would keep it
function Dot {
    case ${1-} in
        '') cd "$DOTFILES" ;;
        upgrade) "$DOTFILES/bin/upgrade" "${@:2}" ;;
        check) "$DOTFILES/bin/check" "${@:2}" ;;
        status) "$DOTFILES/setup.sh" --dry-run "${@:2}" ;;
        *)
            print -u2 "usage: Dot [upgrade [tool…] | check | status [step…]]"
            return 1
            ;;
    esac
}

# _sh_files [path...]: print the sh/bash files under the paths (default: current
# directory), one per line. zsh files (by extension or shebang) are left out:
# shellcheck cannot read them and shfmt's zsh support rewrites some of them wrongly.
function _sh_files {
    local f
    for f in ${(f)"$(shfmt --find "${@:-.}")"}; do
        [[ $f == *.zsh || $(head -n 1 -- "$f" 2>/dev/null) == '#!'*zsh* ]] || print -r -- "$f"
    done
}

# Shf [path...] — Format sh/bash files in place with shfmt (default: current directory; zsh files skipped)
# Uses the project's .editorconfig when there is one; otherwise 4-space indent
# and indented `case` branches (the style of this repository).
function Shf {
    if (( ! $+commands[shfmt] )); then
        print -u2 "Shf: shfmt is not installed"
        return 1
    fi
    local -a files=( ${(f)"$(_sh_files "$@")"} )
    if (( ! $#files )); then
        print "Shf: no sh/bash files found"
        return 0
    fi
    local dir=$PWD
    while [[ $dir != / && ! -e $dir/.editorconfig ]]; do
        dir=${dir:h}
    done
    if [[ -e $dir/.editorconfig ]]; then
        shfmt --list --write -- "${files[@]}"
    else
        shfmt --list --write --indent 4 --case-indent -- "${files[@]}"
    fi
}

# Shn <file>... — Create executable bash scripts: env shebang and strict mode (set -euo pipefail)
function Shn {
    if (( $# == 0 )); then
        print -u2 "usage: Shn <file>..."
        return 1
    fi
    local file
    for file in "$@"; do
        # macOS chmod has no `--`: protect names starting with a dash instead.
        [[ $file == -* ]] && file="./$file"
        if [[ -e $file ]]; then
            print -u2 "Shn: $file already exists; not overwriting"
            return 1
        fi
        mkdir -p "${file:h}" || return
        # -e: stop on errors, -u: on unset variables, -o pipefail: on failures inside pipes.
        print -r -- "#!/usr/bin/env bash
#
# ${file:t}:

set -euo pipefail
" >"$file" && chmod +x "$file" || return
        print "Created $file"
    done
}

# Shc [path...] — Lint sh/bash files with shellcheck (default: current directory; zsh files skipped)
function Shc {
    local tool
    for tool in shellcheck shfmt; do
        if (( ! $+commands[$tool] )); then
            print -u2 "Shc: $tool is not installed"
            return 1
        fi
    done
    local -a files=( ${(f)"$(_sh_files "$@")"} )
    if (( ! $#files )); then
        print "Shc: no sh/bash files found"
        return 0
    fi
    shellcheck -- "${files[@]}"
}

# rand <choice>... — Print one of the arguments at random
function rand {
    if (( $# == 0 )); then
        print -u2 "usage: rand <choice>..."
        return 1
    fi
    print -r -- "${@[RANDOM % $# + 1]}"
}

# swap <a> <b> — Swap the names of two files (folders are refused)
function swap {
    if (( $# != 2 )); then
        print -u2 "usage: swap <a> <b>"
        return 1
    fi
    local f
    for f in "$1" "$2"; do
        if [[ -d $f ]]; then
            print -u2 "swap: $f is a folder; only files can be swapped"
            return 1
        elif [[ ! -f $f ]]; then
            print -u2 "swap: $f: no such file"
            return 1
        fi
    done
    # Temporary name next to $1, so the moves stay on the same filesystem.
    local tmp="${1:A:h}/.swap.$$.$RANDOM"
    mv -- "$1" "$tmp" || return
    if ! mv -- "$2" "$1"; then
        mv -- "$tmp" "$1"
        return 1
    fi
    if ! mv -- "$tmp" "$2"; then
        # Undo the second move, then the first.
        mv -- "$1" "$2" && mv -- "$tmp" "$1" ||
            print -u2 "swap: could not undo; the original $1 is now $tmp"
        return 1
    fi
}

# Rseq — Rename the files in the current directory to 1.ext, 2.ext… (zero-padded, alphabetical order)
# Directories and hidden files are left alone. It never overwrites a file: it stops
# if a new name is already used by something outside the batch.
function Rseq {
    emulate -L zsh
    local -a files=( *(N.) )
    local count=$#files
    if (( ! count )); then
        print "Rseq: no files here"
        return 0
    fi

    local width=${#count} i ext new
    local -a targets
    for (( i = 1; i <= count; i++ )); do
        ext=${files[i]:e}
        targets+=( "${(l:width::0:)i}${ext:+.$ext}" )
    done
    for new in "${targets[@]}"; do
        if [[ -e $new && ${files[(Ie)$new]} -eq 0 ]]; then
            print -u2 "Rseq: '$new' already exists and is not part of the batch; nothing renamed"
            return 1
        fi
    done

    # Two passes through temporary names, so 1.jpg -> 2.jpg and 2.jpg -> 1.jpg do not collide.
    # Ctrl-C and closed pipes are ignored meanwhile, and nothing is printed until the end,
    # so files can never be left stranded under their temporary names.
    setopt local_traps
    trap '' INT TERM HUP PIPE
    local tmp=".rseq.$$." failed=0
    for (( i = 1; i <= count; i++ )); do
        if ! mv -- "${files[i]}" "$tmp$i"; then
            failed=$i
            break
        fi
    done
    if (( failed )); then
        # Put back what was already moved.
        for (( i = 1; i < failed; i++ )); do
            mv -- "$tmp$i" "${files[i]}"
        done
        print -u2 "Rseq: could not rename '${files[failed]}'; nothing renamed"
        return 1
    fi
    for (( i = 1; i <= count; i++ )); do
        mv -- "$tmp$i" "${targets[i]}" || failed=1
    done
    trap - INT TERM HUP PIPE

    for (( i = 1; i <= count; i++ )); do
        print -r -- "'${files[i]}' => ${targets[i]}"
    done
    if (( failed )); then
        print -u2 "Rseq: some renames failed; look for files named $tmp*"
        return 1
    fi
}

# Untrusted [args]: Claude Code in a repository you did not write. Only your user
# settings load: the repository's .claude/settings.json (and its hooks, which run
# whether or not the folder is trusted) is ignored.
function Untrusted {
    claude --setting-sources user "$@"
}
