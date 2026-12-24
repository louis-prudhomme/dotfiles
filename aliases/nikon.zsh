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
function Nikwipe {
    local dir
    for dir in "${NIKON_DIRS[@]}"; do
        _nikon_present "$dir" || continue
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
