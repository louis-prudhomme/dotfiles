# dotfiles

Personal zsh aliases and functions, plus a few app configs. They target macOS first and also work on Linux.
They require **zsh** and do not support bash.

## Install

```sh
git clone git@github.com:louis-prudhomme/dotfiles.git ~/Documents/dotfiles
echo 'source "$HOME/Documents/dotfiles/init.zsh"' >> ~/.zshrc
exec zsh
```

Then run `Help` to list every command.

## Layout

| Path | Purpose |
|---|---|
| `init.zsh` | Entry point, sourced from `~/.zshrc`. Sets `$DOTFILES`, `$EDITOR` and `$VISUAL`, then loads the alias files. |
| `aliases/git.zsh` | Git shortcuts, all starting with `G` (`Gbr`, `Gyeet`, `Gsr`…). |
| `aliases/util.zsh` | Shell housekeeping (`Help`, `Clean`, `Reload`, `Dot`) and file utilities (`swap`, `Rseq`, `rand`). |
| `aliases/video.zsh` | ffmpeg helpers (`Vidzip`, `Vidextr`, `Vidmute`, `Vidaudio`, `Vidconv`). |
| `aliases/rust.zsh` | Replaces `ls`, `cat` and `du` with `eza`, `bat` and `dust` when they are installed. |
| `aliases/ios.zsh` | Swift format/lint on changed files and an Xcode cache cleanup (macOS only). |
| `chrome/userChrome.css` | Firefox UI tweaks (install steps are at the top of the file). |
| `jetbrainskeymap.zip` | JetBrains settings export (see [Known gaps](#known-gaps)). |

## Using the commands

- `Help` lists all documented commands.
- `Help git` shows one topic.
- `Help patch` searches usages and descriptions.

The commands check their arguments, print a usage line on misuse, and fail cleanly when an optional tool is missing.
Commands that destroy work say so in their `Help` description (`Grs`, `Gnuk`, `Gshc`, `NukePM`).

## Configuration

Set these variables in `~/.zshrc` **before** sourcing `init.zsh`:

| Variable | Default | Used by |
|---|---|---|
| `DOTFILES` | directory containing `init.zsh` | everything |
| `EDITOR` / `VISUAL` | `nano` | `Edit`, git |
| `GIT_PATCHES_DIR` | `~/Documents/git-patches` | `Gptd`, `Gptl`, `Gpta` |
| `IOS_BASE_BRANCH` | `develop` | `Swf`, `Swl` |

## Dependencies

Only `zsh` and `git` are required. Everything else is optional; only the commands listed next to a tool need it.

| Tool | Needed by | macOS | Debian/Ubuntu |
|---|---|---|---|
| `fzf` | `Gsrz` | `brew install fzf` | `apt install fzf` |
| `ffmpeg` | `Vid*` | `brew install ffmpeg` | `apt install ffmpeg` |
| `eza`, `bat`, `dust` | `ls`, `cat`, `du` aliases | `brew install eza bat dust` | `apt install eza bat` (`dust` via cargo) |
| `macchina` | `Clean` (otherwise it only clears the screen) | `brew install macchina` | cargo |
| commitizen (`git cz`) | `Gaz` | `npm i -g commitizen` | same |
| `git-autofixup` | `Gix` | `cpan App::Git::Autofixup` | same |
| `swiftformat`, `swiftlint` | `Swf`, `Swl` | brew or mise | n/a |

## Adding a command

1. Put it in the matching `aliases/<topic>.zsh`. A new topic needs a new file and a `Load <topic>` line in `init.zsh`.
2. Write the line above it as `#: Usage <args> — description`. That line is what `Help` shows.
3. Prefer `function Name { … }` over an alias as soon as there are arguments, and:
   - use `local` for every variable,
   - use `return`, never `exit`, because `exit` would close the terminal,
   - check arguments and optional tools (`(( $+commands[tool] ))`),
   - send errors to stderr with `print -u2`.
4. Run `Reload`, then check that `Help <name>` shows the new command.

Files use the `.zsh` extension so editors treat them as zsh. This also stops ShellCheck from flagging zsh syntax it doesn't support.

## Known gaps

- `jetbrainskeymap.zip` only sets the active keymap to *macOS copy*. The keymap file itself is not in the export, so importing it on a new machine has no effect.
