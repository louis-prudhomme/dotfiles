# dotfiles

Shell commands, tools and app settings for a Mac (zsh only).

## Set up a Mac

The repository is private, so a fresh Mac needs an SSH key on GitHub before it can clone:

```sh
xcode-select --install                    # provides git; wait for the installer to finish
ssh-keygen -t ed25519 -f ~/.ssh/perso     # then add ~/.ssh/perso.pub at https://github.com/settings/keys
ssh-add --apple-use-keychain ~/.ssh/perso
git clone git@github.com:louis-prudhomme/dotfiles.git ~/Documents/dotfiles
~/Documents/dotfiles/setup.sh
```

`setup.sh` is safe to run again at any time: each step skips what is already in place.

- `./setup.sh --dry-run` shows what would change.
- `./setup.sh mise links` runs only those steps.
- `./setup.sh --help` lists the steps.

| Step | What it does |
|---|---|
| `prerequisites` | Installs the Xcode Command Line Tools and Homebrew. |
| `brew` | Installs the [`Brewfile`](Brewfile): git, zsh, ffmpeg, mise, kitty, VS Code and Fira Code. Apps installed by hand are taken over by Homebrew. |
| `ohmyzsh` | Installs oh-my-zsh and the spaceship prompt. |
| `mise` | Installs the command-line tools in [`mise.toml`](mise.toml): bat, delta, dust, eza, fzf, macchina, shellcheck, shfmt and yt-dlp. |
| `links` | Connects the configs below to your home folder. |
| `shell` | Makes zsh the login shell. |

The `links` step never overwrites a file. It saves the existing one as `<file>.backup-<date>` first.

| Home file | Becomes |
|---|---|
| `~/.zshrc` | Keeps your machine-specific settings, and gets `source …/init.zsh` added |
| `~/.zprofile` | Gets Homebrew and mise shims added, so apps such as VS Code also find the tools |
| `~/.gitconfig` | Keeps identity, signing and work hosts, and gets an `[include]` of [`git/config`](git/config) added at the top |
| `~/.config/git/ignore` | Symlink to [`git/ignore`](git/ignore) |
| `~/.config/kitty/kitty.conf` | Symlink to [`kitty/kitty.conf`](kitty/kitty.conf) |
| `~/.config/mise/conf.d/dotfiles.toml` | Symlink to [`mise.toml`](mise.toml). Machine-specific tools stay in `~/.config/mise/config.toml`. |

Settings in `~/.gitconfig` that come after the include override the shared ones, and `setup.sh` warns about each duplicate.

## Layout

| Path | Purpose |
|---|---|
| `setup.sh` | Installs and links everything (see above). |
| `Brewfile` | Homebrew formulae, apps and fonts. |
| `mise.toml` | Command-line tools, at their latest versions. `mise upgrade` updates them. |
| `init.zsh` | Shell entry point. In order, it activates mise, loads oh-my-zsh with spaceship, sets up fzf key bindings (ctrl-r, ctrl-t, alt-c) and loads the alias files. |
| `aliases/git.zsh` | Git shortcuts, all starting with `G` (`Gbr`, `Gyeet`, `Gsr`, `Gix`…). |
| `aliases/util.zsh` | Shell housekeeping (`Help`, `Clean`, `Reload`, `Dot`), shell-script tooling (`Shf`, `Shc`) and file utilities (`swap`, `Rseq`, `rand`). |
| `aliases/video.zsh` | ffmpeg helpers (`Vidzip`, `Vidextr`, `Vidmute`, `Vidaudio`, `Vidconv`). |
| `aliases/rust.zsh` | Replaces `ls`, `cat` and `du` with `eza`, `bat` and `dust` when they are installed. |
| `aliases/ios.zsh` | Swift format/lint on changed files and an Xcode cache cleanup. |
| `git/config` | Shared git settings: delta as pager, `zdiff3` conflicts, rebase on pull, and the `git autofixup` alias. |
| `git/ignore` | Global gitignore. |
| `kitty/kitty.conf` | kitty settings that differ from the defaults. |
| `chrome/userChrome.css` | Firefox UI tweaks (install steps are at the top of the file; not handled by `setup.sh`). |
| `jetbrainskeymap.zip` | JetBrains settings export (see [Known gaps](#known-gaps)). |

## Using the commands

- `Help` lists all documented commands.
- `Help git` shows one topic.
- `Help patch` searches usages and descriptions.

The commands check their arguments, print a usage line on misuse, and fail cleanly when a tool is missing.
Commands that destroy work say so in their `Help` description (`Grs`, `Gnuk`, `Gshc`, `NukePM`).

**git autofixup.** Stage a change, run `git autofixup` (or `Gix [path]` to stage and run it in one go), then pick the commit the change belongs to.
The change is folded into that commit and history is rewritten up to it. Unstaged work is set aside and restored.
It comes from [this article](https://www.theodo.com/blog/how-to-become-a-master-of-git-amends-on-any-past-commit), made safe to cancel and able to target the first commit.

**Shell scripts.** `Shf [path…]` formats sh/bash files with shfmt, and `Shc [path…]` lints them with shellcheck. Both default to the current folder.
`Shf` follows the project's `.editorconfig`. Without one, it uses 4-space indent and indented `case` branches.
Both skip zsh files: shellcheck cannot read zsh, and shfmt's zsh mode rewrites some zsh syntax incorrectly.

## Configuration

Set these variables in `~/.zshrc` **before** the line that sources `init.zsh`:

| Variable | Default | Used by |
|---|---|---|
| `DOTFILES` | directory containing `init.zsh` | everything |
| `EDITOR` / `VISUAL` | `nano` | `Edit`, git |
| `ZSH_THEME` / `plugins` | `spaceship` / `(git)` | oh-my-zsh |
| `GIT_PATCHES_DIR` | `~/Documents/git-patches` | `Gptd`, `Gptl`, `Gpta` |
| `IOS_BASE_BRANCH` | `develop` | `Swf`, `Swl` |

## Changing things

**A command.**
1. Put it in the matching `aliases/<topic>.zsh`. A new topic needs a new file and a `Load <topic>` line in `init.zsh`.
2. Write the line above it as `#: Usage <args> — description`. That line is what `Help` shows.
3. Prefer `function Name { … }` over an alias as soon as there are arguments, and:
   - use `local` for every variable,
   - use `return`, never `exit`, because `exit` would close the terminal,
   - check arguments and optional tools (`(( $+commands[tool] ))`),
   - send errors to stderr with `print -u2`.
4. Run `Reload`, then check that `Help <name>` shows the new command.

**A tool.** Command-line tools go in `mise.toml` (search the registry with `mise registry <name>`). Apps, fonts and anything else tied to macOS go in `Brewfile`. Then run `./setup.sh brew mise`.

**setup.sh.** It has to run on the bash 3.2 that ships with macOS. Check it with `Shc setup.sh && Shf setup.sh`.

Files use the `.zsh` extension so editors treat them as zsh. This also stops ShellCheck from flagging zsh syntax it doesn't support.

## Known gaps

- `jetbrainskeymap.zip` only sets the active keymap to *macOS copy*. The keymap file itself is not in the export, so importing it on a new machine has no effect.
