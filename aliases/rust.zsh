# rust.zsh: replace classic tools with their Rust versions, only when installed.
# The originals stay reachable with `command ls`, `\cat`, etc. Scripts are unaffected.

#: ls — eza (if installed)
if (( $+commands[eza] )); then
    alias ls="eza"
fi

#: cat — bat (if installed; "batcat" on Debian/Ubuntu)
if (( $+commands[bat] )); then
    alias cat="bat"
elif (( $+commands[batcat] )); then
    alias cat="batcat"
fi

#: du — dust (if installed)
if (( $+commands[dust] )); then
    alias du="dust"
fi

return 0
