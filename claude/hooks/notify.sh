#!/usr/bin/env bash
#
# notify.sh: macOS notification for Claude Code's Notification and Stop hooks,
# titled with the project's emoji and name.
#
#   notify.sh notification|stop    (hook payload as JSON on stdin)
#
# setup.sh copies it to ~/.claude-shared/hooks/notify.sh, and claude/settings.json
# points both hooks at it. It always exits 0: a hook must never get in the way.

# --- project emoji: edit here ------------------------------------------------
# Matched against the project folder's name, first match wins; glob patterns work.
project_emoji() {
    case $1 in
        CentralDispatch) echo "🍇" ;;
        durendal-orchestrator) echo "🗡️" ;;
        le-terrier) echo "👾" ;;
        paradox-storyteller) echo "📚" ;;
        fin-card*) echo "🪪" ;; # before fin-*, which would catch it
        fin-*) echo "🇫🇷" ;;
        dotfiles) echo "🧰" ;;
        le-risque) echo "🫑" ;;
        design-kit) echo "🎨" ;;
        Ray) echo "🧾" ;;
        SwiftFormat) echo "💎" ;;
        muse) echo "🎻" ;;
        Hringvegur) echo "🌋" ;;
        vidclip) echo "🎬" ;;
        Enigma) echo "🔐" ;;
        aces) echo "♠️" ;;
        basalt) echo "🗾" ;;
        *) echo "🤖" ;;
    esac
}
# -----------------------------------------------------------------------------

# Claude Code may run hooks without the shell's PATH. Homebrew's terminal-notifier
# comes first: an old RubyGems one may sit in /usr/local/bin.
PATH="/opt/homebrew/bin:$PATH:/usr/local/bin:$HOME/.local/share/mise/shims"

event=${1:-notification}
payload=""
if [[ ! -t 0 ]]; then
    payload=$(cat 2>/dev/null)
fi
# Debugging: keep each payload, to see which fields this Claude Code version sends.
# printf '%s\n' "$payload" >>/tmp/claude-hook.json

# field <key>: the payload's <key> as one line (markdown headings, bullets and
# emphasis removed, whitespace collapsed, cut to about 140 characters), or nothing
# if it is missing or the payload is not JSON.
field() {
    # shellcheck disable=SC2016 # $key is jq's, not the shell's
    printf '%s' "$payload" | jq -r --arg key "$1" '.[$key]? // empty | strings
        | gsub("(?m)^[ \t]*(#+|[-*+]|[0-9]+\\.)[ \t]+"; "") | gsub("[`*]"; "")
        | gsub("\\s+"; " ") | sub("^ "; "") | sub(" $"; "")
        | if length > 140 then .[:139] + "…" else . end' 2>/dev/null || true
}

cwd=$(field cwd)
cwd=${cwd:-${CLAUDE_PROJECT_DIR:-$PWD}}
project=$(basename "$cwd")
emoji=$(project_emoji "$project")

case $event in
    stop)
        # Stop also fires when the main agent ends its turn only to wait for agents it
        # launched in the background: it is waiting for them, not for you. The payload's
        # background_tasks lists what is still in flight (empty when nothing is). Only
        # agent-like tasks count: a background shell such as a dev server would
        # otherwise silence every "done" until it stops.
        pending=$(printf '%s' "$payload" | jq -r '[.background_tasks[]?
            | select((.type // "") | test("agent|workflow|teammate"; "i"))] | length' 2>/dev/null)
        if [[ ${pending:-0} -gt 0 ]]; then
            exit 0
        fi
        title="$emoji $project is done"
        message=$(field last_assistant_message)
        message=${message:-"Claude has finished: it's your turn"}
        ;;
    *)
        title="$emoji $project needs you"
        message=$(field message)
        message=${message:-"Claude needs your attention"}
        ;;
esac

# A project can keep content off the screen: set CLAUDE_NOTIFY_GENERIC=1 under "env"
# in its .claude/settings.json.
if [[ -n ${CLAUDE_NOTIFY_GENERIC:-} ]]; then
    message="Open the session for details"
fi

# terminal-notifier reads a value starting with "-", "[", "(", "{" or a quote as an
# option or a list: a leading backslash keeps it plain text.
escaped=$message
case $message in
    [-\[\(\{\"\']*) escaped="\\$message" ;;
esac

# Clicking the notification brings back the app Claude runs in (VS Code,
# VSCodium, kitty…); macOS gives that app's id to everything it launches.
app=${__CFBundleIdentifier:-net.kovidgoyal.kitty}

# Without terminal-notifier, or with its notifications turned off in System
# Settings, fall back to a plain notification (no grouping, no click action).
terminal-notifier -title "$title" -message "$escaped" -group "claude-$project" \
    -sound default -activate "$app" >/dev/null 2>&1 ||
    osascript -e 'on run {t, m}' -e 'display notification m with title t sound name "default"' -e 'end run' \
        "$title" "$message" >/dev/null 2>&1
exit 0
