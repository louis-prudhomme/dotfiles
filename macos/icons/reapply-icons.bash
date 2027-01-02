#!/usr/bin/env bash
#
# reapply-icons.bash: give apps in /Applications the custom icons stored next to
# this script. App updates restore the original icon, so a launch agent
# (installed by `./setup.sh icons`) runs this whenever /Applications changes,
# and every hour, through the applet built from reapply-icons.applescript. It
# runs a copy of this folder, in ~/Library/Application Support/dotfiles/icons:
# macOS does not let launch agents read ~/Documents.
#
# An icon is set again when the app lost it, or when its .icns file changed
# since it was last set (checksums are kept in ~/Library/Caches/reapply-icons).
# Runs under launchd, so it must work with the bash 3.2 that ships with macOS.

set -euo pipefail

# "<app in /Applications, without .app>|<icon file in this folder>"
APPS=(
    "VSCodium|vscodium.icns"
    "Visual Studio Code|vscode.icns"
    "Firefox Developer Edition|firefox.icns"
    "kitty|kitty.icns"
)

ICONS="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
STATE="$HOME/Library/Caches/reapply-icons"
# launchd starts jobs with a minimal PATH, without Homebrew.
PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"

if ! command -v fileicon >/dev/null 2>&1; then
    echo "reapply-icons: fileicon is not installed (brew install fileicon)" >&2
    exit 1
fi
mkdir -p "$STATE"

changed=0 denied=0
for entry in "${APPS[@]}"; do
    app="/Applications/${entry%%|*}.app"
    icon="$ICONS/${entry#*|}"
    [[ -d $app ]] || continue
    if [[ ! -f $icon ]]; then
        echo "reapply-icons: missing $icon" >&2
        continue
    fi
    stamp="$STATE/${entry%%|*}.sha"
    sum=$(shasum -a 256 "$icon" | cut -d' ' -f1)
    # Skip only if the app still has a custom icon and it comes from the same file.
    if fileicon test "$app" >/dev/null 2>&1 && [[ $(cat "$stamp" 2>/dev/null) == "$sum" ]]; then
        continue
    fi
    if fileicon set "$app" "$icon" >/dev/null; then
        echo "$sum" >"$stamp"
        echo "reapply-icons: set $(basename "$icon") on $app"
        changed=1
    else
        denied=1
    fi
done

if [[ $denied == 1 ]]; then
    echo "reapply-icons: if fileicon lacks write permission, allow Reapply Icons in" \
        "System Settings > Privacy & Security > App Management" >&2
fi
# The Dock caches icons.
if [[ $changed == 1 ]]; then
    killall Dock
fi
