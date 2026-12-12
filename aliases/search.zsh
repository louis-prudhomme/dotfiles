# search.zsh: fd, the faster `find`, and help moving over to it.
#
# `find` keeps working as before. Typed at the prompt, a simple search also shows
# its fd equivalent (set FIND_TIPS=0 to hide the tips). The entries below are a
# cheat sheet: `Help search` lists them.

#: fd <text> — Files and folders whose name contains <text>       (find . -name '*text*')
#: fd -e swift — Files ending in .swift                            (find . -name '*.swift')
#: fd -g 'Pod*.lock' — Names matching a glob                       (find . -name 'Pod*.lock')
#: fd -i readme — Case-insensitive                                  (find . -iname '*readme*')
#: fd -t d build — Folders only (-t f: files, -t l: links)          (find . -type d -name '*build*')
#: fd -d 2 … — At most 2 levels deep                                (find . -maxdepth 2 …)
#: fd … Sources Tests — Search in these folders                    (find Sources Tests …)
#: fd -HI … — Include hidden and git-ignored files (fd skips them by default; find does not)
#: fd -e log -x rm — Run a command on each result                  (find . -name '*.log' -exec rm {} \;)

# fzf finds files with fd: faster, and it skips .git and ignored files.
if (( $+commands[fd] )); then
    export FZF_DEFAULT_COMMAND='fd --type f --hidden --exclude .git'
    export FZF_CTRL_T_COMMAND=$FZF_DEFAULT_COMMAND
    export FZF_ALT_C_COMMAND='fd --type d --hidden --exclude .git'
fi

# _find_to_fd <find arguments...>: print the fd command doing the same as a simple
# find (paths, -name/-iname, -type f|d|l, -maxdepth). Fails for anything else.
function _find_to_fd {
    emulate -L zsh
    setopt extended_glob
    local -a paths flags
    local pattern=""
    while (( $# )) && [[ $1 != -* && $1 != '(' && $1 != '!' ]]; do
        [[ $1 == (.|./) ]] || paths+=("$1")
        shift
    done
    while (( $# )); do
        case $1 in
            -name | -iname)
                (( $# >= 2 )) && [[ -z $pattern && ${flags[(I)-e]} == 0 ]] || return 1
                [[ $1 == -iname ]] && flags+=(-i)
                if [[ $2 == '*.'[^*?\[]## ]]; then
                    flags+=(-e "${2#\*.}")
                elif [[ $2 == '*'[[:alnum:]_-]##'*' ]]; then
                    pattern=${${2#\*}%\*}
                else
                    flags+=(-g)
                    pattern=$2
                fi
                shift 2
                ;;
            -type)
                [[ ${2-} == [fdl] ]] || return 1
                flags+=(-t "$2")
                shift 2
                ;;
            -maxdepth)
                [[ ${2-} == <-> ]] || return 1
                flags+=(-d "$2")
                shift 2
                ;;
            *)
                return 1
                ;;
        esac
    done
    local -a cmd=(fd "${flags[@]}")
    if [[ -n $pattern ]]; then
        cmd+=("$pattern")
    elif (( $#paths )); then
        cmd+=(.)
    fi
    cmd+=("${paths[@]}")
    print -r -- "${(j: :)${(q-)cmd[@]}}"
}

#: find … — The real find; typed at the prompt, simple searches also show the fd equivalent
function find {
    if [[ ${FIND_TIPS:-1} != 0 && -t 2 ]] && (( ${#funcstack} == 1 && $+commands[fd] )); then
        local tip
        if tip=$(_find_to_fd "$@"); then
            print -u2 -r -- $'\e[2m'"fd: $tip   (skips hidden and git-ignored files; add -HI to include them)"$'\e[0m'
        fi
    fi
    command find "$@"
}
