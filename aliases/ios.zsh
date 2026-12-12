# ios.zsh: Swift / Xcode helpers (loaded on macOS only).

# Branch that Swf / Swl compare against. Set it before loading to override.
typeset -g IOS_BASE_BRANCH="${IOS_BASE_BRANCH:-develop}"

# Run "<tool> [args...] <files>" from the repo root on the Swift files added,
# modified or renamed compared to $IOS_BASE_BRANCH.
function _ios_on_changed_swift {
    local top changed
    top=$(git rev-parse --show-toplevel) || return
    changed=$(git -C "$top" diff -z --name-only --diff-filter=AMR "$IOS_BASE_BRANCH" -- '*.swift') || return
    local -a files=( ${(0)changed} )
    if (( ! $#files )); then
        print "No Swift files changed compared to $IOS_BASE_BRANCH"
        return 0
    fi
    (cd "$top" && "$@" "${files[@]}")
}

#: Swf — swiftformat the Swift files changed compared to $IOS_BASE_BRANCH (default develop)
function Swf {
    _ios_on_changed_swift swiftformat --quiet
}

#: Swl — swiftlint the Swift files changed compared to $IOS_BASE_BRANCH (default develop)
function Swl {
    _ios_on_changed_swift swiftlint --quiet
}

#: NukePM — Delete Xcode DerivedData, SwiftPM caches and ./Package.resolved
alias NukePM="rm -rf ~/Library/Developer/Xcode/DerivedData/ ~/Library/Caches/org.swift.swiftpm ~/Library/org.swift.swiftpm Package.resolved"
