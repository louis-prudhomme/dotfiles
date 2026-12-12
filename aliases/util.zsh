# util.zsh: shell housekeeping and small file utilities.

#: Help [topic|text] — List documented commands; filter by topic (git, util…) or by any text
function Help {
    emulate -L zsh
    local -a files=( ${^DOTFILES_LOADED}(N) )
    awk -v filter="${1:-}" '
        FNR == 1 {
            topic = FILENAME
            sub(/.*\//, "", topic)
            sub(/\.zsh$/, "", topic)
            header = 0
        }
        /^#: / {
            entry = substr($0, 4)
            if (filter != "" && filter != topic && index(tolower(entry), tolower(filter)) == 0)
                next
            sep = index(entry, " — ")
            usage = sep ? substr(entry, 1, sep - 1) : entry
            desc = sep ? substr(entry, sep + length(" — ")) : ""
            if (!header) {
                printf "%s\033[1;34m%s\033[0m\n", (found ? "\n" : ""), topic
                header = 1
            }
            printf "  \033[1m%-34s\033[0m %s\n", usage, desc
            found = 1
        }
        END {
            if (!found) {
                print "Help: nothing matches \"" filter "\"" > "/dev/stderr"
                exit 1
            }
        }
    ' "${files[@]}"
}

#: Clean — Clear the screen and show system info (macchina, if installed)
function Clean {
    clear
    if (( $+commands[macchina] )); then
        macchina
    fi
    return 0
}

#: Reload — Re-source ~/.zshrc
alias Reload='source "$HOME/.zshrc"'
#: Edit — Open ~/.zshrc in $EDITOR
alias Edit='"${EDITOR:-nano}" "$HOME/.zshrc"'
#: Dot — cd into the dotfiles repository
alias Dot='cd "$DOTFILES"'

#: rand <choice>... — Print one of the arguments at random
function rand {
    if (( $# == 0 )); then
        print -u2 "usage: rand <choice>..."
        return 1
    fi
    print -r -- "${@[RANDOM % $# + 1]}"
}

#: swap <a> <b> — Swap the names of two files or directories
function swap {
    if (( $# != 2 )); then
        print -u2 "usage: swap <a> <b>"
        return 1
    fi
    local f
    for f in "$1" "$2"; do
        if [[ ! -e $f ]]; then
            print -u2 "swap: $f: no such file or directory"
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
    mv -- "$tmp" "$2"
}

#: Rseq — Rename the files in the current directory to 1.ext, 2.ext… (zero-padded, alphabetical order)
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
