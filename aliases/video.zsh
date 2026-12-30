# video.zsh: ffmpeg helpers. Each writes a new file next to the input and never overwrites.
# Vidclip cuts clips out of YouTube videos instead (github.com/louis-prudhomme/vidclip).

# _vid_run <input> <output> <ffmpeg args...>
# Checks ffmpeg and the files, runs ffmpeg showing only errors, then reports the result.
# The ffmpeg args must include "-i <input>"; the output path is appended at the end.
function _vid_run {
    local input=$1 output=$2
    shift 2
    if (( ! $+commands[ffmpeg] )); then
        print -u2 "ffmpeg is not installed"
        return 1
    fi
    if [[ ! -f $input ]]; then
        print -u2 "$input: no such file"
        return 1
    fi
    if [[ -e $output ]]; then
        print -u2 "$output already exists; not overwriting"
        return 1
    fi
    if ffmpeg -hide_banner -loglevel error -nostdin -n "$@" "$output"; then
        print "Saved $output"
    else
        rm -f -- "$output"
        print -u2 "ffmpeg failed; nothing saved"
        return 1
    fi
}

# Vidzip <video> — Re-encode smaller (H.264 CRF 28 + AAC 128k) to <name>-compressed.<ext>
function Vidzip {
    if (( $# != 1 )); then
        print -u2 "usage: Vidzip <video>"
        return 1
    fi
    # H.264/AAC do not fit in every container (e.g. webm): fall back to mp4.
    local ext=${1:e:l}
    [[ $ext == (mp4|m4v|mov|mkv) ]] || ext=mp4
    _vid_run "$1" "${1:r}-compressed.$ext" \
        -i "$1" -c:v libx264 -crf 28 -preset fast -c:a aac -b:a 128k
}

# Vidextr <video> <start> <end> — Cut a clip (times: HH:MM:SS or seconds), without re-encoding
# The cut snaps to keyframes, so the edges can be off by a second or two.
function Vidextr {
    if (( $# != 3 )); then
        print -u2 "usage: Vidextr <video> <start> <end>   (times as HH:MM:SS or seconds)"
        return 1
    fi
    _vid_run "$1" "${1:r}-extract.${1:e}" \
        -ss "$2" -to "$3" -i "$1" -c copy -avoid_negative_ts make_zero
}

# Vidmute <video> — Remove the audio track, to <name>-muted.<ext>
function Vidmute {
    if (( $# != 1 )); then
        print -u2 "usage: Vidmute <video>"
        return 1
    fi
    _vid_run "$1" "${1:r}-muted.${1:e}" -i "$1" -c:v copy -an
}

# Vidaudio <video> — Extract the audio as MP3, to <name>-audio.mp3
function Vidaudio {
    if (( $# != 1 )); then
        print -u2 "usage: Vidaudio <video>"
        return 1
    fi
    _vid_run "$1" "${1:r}-audio.mp3" -i "$1" -vn -c:a libmp3lame -q:a 2
}

# Vidconv <video> <format> — Convert to another container/format, e.g. Vidconv clip.mov mp4
function Vidconv {
    if (( $# != 2 )); then
        print -u2 "usage: Vidconv <video> <format>"
        return 1
    fi
    _vid_run "$1" "${1:r}-converted.${2#.}" -i "$1"
}

# Vidclip <url> "<first words>" ["<last words>"] — Cut a clip out of a YouTube video by what is said in it
# Saved in ~/Movies/reactions, which has to exist. Options (--lang, --name, --max, --dir, --clear-cache): Vidclip --help
function Vidclip {
    vidclip "$@"
}
