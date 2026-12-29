# nikon.zsh: empty the Nikon camera's SD card. A folder that is not there (card not
# inserted) is highlighted and skipped, not an error.

typeset -g NIKON_VOLUME="/Volumes/NIKON D3100"
typeset -ga NIKON_DIRS=("$NIKON_VOLUME/DCIM/"{100D3100,100D3500})
typeset -g NIKON_DEST="$HOME/Downloads/à upload"

# _nikon_present <dir> — Whether the folder exists; prints a yellow warning when it does not
function _nikon_present {
    [[ -d $1 ]] && return
    print -P "%F{yellow}⚠ Not found, skipped: $1%f"
    return 1
}

# Nikcopy — Copy the .JPG files of the card to "~/Downloads/à upload" (never overwrites)
function Nikcopy {
    local dir
    local -a files
    mkdir -p "$NIKON_DEST" || return
    for dir in "${NIKON_DIRS[@]}"; do
        _nikon_present "$dir" || continue
        files=("$dir"/*.JPG(N))
        if (( $#files )); then
            cp -nv "${files[@]}" "$NIKON_DEST/"
        else
            print -P "%F{yellow}⚠ No JPGs in: $dir%f"
        fi
    done
}

# Nikwipe — Permanently delete every file of the card's folders (not just JPGs, locked ones too), keeping the folders
# Lists the files that are not in $NIKON_DEST, then rings the bell and asks. Fails when declined.
function Nikwipe {
    local dir file answer
    local -a dirs files unsaved src dst
    zmodload -F zsh/stat b:zstat || return
    for dir in "${NIKON_DIRS[@]}"; do
        _nikon_present "$dir" && dirs+=("$dir")
    done
    (( $#dirs )) || return 0
    files=("${^dirs[@]}"/**/*(.DN))
    if (( ! $#files )); then
        print "No files on the card."
        return 0
    fi

    # Nikcopy skips non-JPGs and names already taken.
    for file in "${files[@]}"; do
        src=() dst=()
        zstat -A src +size -- "$file" 2>/dev/null
        zstat -A dst +size -- "$NIKON_DEST/${file:t}" 2>/dev/null
        [[ -n $src && $src == $dst ]] || unsaved+=("$file")
    done
    if (( $#unsaved )); then
        print -P "%F{yellow}⚠ $#unsaved not in $NIKON_DEST (not a JPG, name already taken, or not copied):%f"
        print -l -- "${unsaved[@]}"
    fi

    print -n "\aPermanently delete the $#files files of the card? [y/N] "
    read -r answer
    if [[ $answer != [yY] ]]; then
        print "Nothing deleted."
        return 1
    fi
    for dir in "${dirs[@]}"; do
        # Photos locked on the camera carry the uchg flag, which blocks deletion.
        find "$dir" -type f -flags +uchg -exec chflags nouchg {} +
        find "$dir" -type f -print -delete
    done
    return 0
}

# Nikeject — Eject the card, so it can be pulled out safely
function Nikeject {
    _nikon_present "$NIKON_VOLUME" || return 0
    diskutil eject "$NIKON_VOLUME"
}

# Nikclear — Permanently delete everything in "~/Downloads/à upload" once confirmed, keeping the folder
function Nikclear {
    local answer
    local -a entries files
    _nikon_present "$NIKON_DEST" || return 0
    entries=("${NIKON_DEST:?}"/*(DN))
    files=("${NIKON_DEST:?}"/**/*(.DN))
    if (( ! $#entries )); then
        print "Already empty: $NIKON_DEST"
        return 0
    fi
    print -n "Permanently delete the $#files files of $NIKON_DEST? [y/N] "
    read -r answer
    if [[ $answer != [yY] ]]; then
        print "Nothing deleted."
        return 0
    fi
    command rm -rf -- "${entries[@]}" && print "Emptied: $NIKON_DEST"
}

# Nikflow — Nikcopy, then Nikwipe (which asks first), then Nikeject. Declining leaves the card as is
function Nikflow {
    _nikon_present "$NIKON_VOLUME" || return 0
    Nikcopy
    if ! Nikwipe; then
        print "Card still mounted."
        return 0
    fi
    Nikeject
}
