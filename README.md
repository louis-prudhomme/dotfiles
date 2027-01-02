# dotfiles

Shell commands, tools and app settings for a Mac (zsh only).

## Set up a Mac

```sh
xcode-select --install    # provides git; wait for the installer to finish
git clone https://github.com/louis-prudhomme/dotfiles.git ~/Documents/dotfiles
~/Documents/dotfiles/setup.sh             # core setup
~/Documents/dotfiles/setup.sh macos ios work   # optional: desktop apps and preferences, iOS development, work Mac
```

`setup.sh` is safe to run again at any time: each step skips what is already in place.

- `./setup.sh --dry-run` shows what would change.
- `./setup.sh mise links` runs only those steps.
- `./setup.sh --help` lists the steps.
- A step that fails does not stop the next ones. The failed steps are listed at the end.

| Step | What it does |
|---|---|
| `prerequisites` | Installs the Xcode Command Line Tools and Homebrew. |
| `claude` | Puts Claude Code's default account in `~/.claude-default`, for VS Code and the terminal. An existing `~/.claude` is moved there, with its history and settings, so quit Claude Code, VS Code and VSCodium first (the step is skipped while they run). Sign in again afterwards. See [Claude Code accounts](#claude-code-accounts). |
| `links` | Connects the configs below to your home folder, asks for your git name and email if they are not set (git refuses to commit without them), and turns on this repository's pre-commit hook (`bin/check`). |
| `brew` | Installs the [`Brewfile`](Brewfile): git (plus the rebase editor your `~/.gitconfig` uses), zsh autosuggestions and syntax highlighting, ffmpeg, mise, mpv, terminal-notifier, kitty, VS Code with its extensions, and Fira Code. Apps installed by hand are taken over by Homebrew. |
| `ohmyzsh` | Installs oh-my-zsh. |
| `mise` | Installs the command-line tools in [`mise.toml`](mise.toml): bat, Claude Code, delta, dust, eza, fd, fzf, jq, macchina, ruff, shellcheck, shfmt, vidclip and yt-dlp. |
| `firefox` | If Firefox (any edition) is installed, links [`chrome/userChrome.css`](chrome/userChrome.css) into every profile and turns on the preference that loads it (through each profile's `user.js`). Restart Firefox to apply. If macOS blocks access to Firefox's profiles, allow your terminal when asked (or give it Full Disk Access), then run `./setup.sh firefox`. |
| `jetbrains` | Copies the keymap in [`jetbrains/keymaps`](jetbrains/keymaps) into every JetBrains IDE and Android Studio version that has been opened once. A keymap with changes that are not in the repository is left alone, with a warning. Restart the IDE, then choose the keymap in Settings › Keymap. |
| `obsidian` | Adds the hotkeys in [`obsidian/hotkeys.json`](obsidian/hotkeys.json) and the Double Shift plugin to every vault Obsidian has opened. The vault's other hotkeys stay. Reopen the vaults to load the plugin. |
| `ssh` | Creates `~/.ssh/id_ed25519` if the machine has no SSH key. It asks for a passphrase (remembered by the Keychain) and copies the public key to the clipboard, ready to add on GitHub. |
| `claude-fin` *(optional)* | Creates a second Claude Code account in `~/.claude-fin` and installs [VSCodium](claude/Brewfile), which uses it, with VS Code's extensions, settings and shortcuts. Later runs of the core steps keep both up to date. |
| `macos` *(optional)* | Sets system preferences: key repeat, Finder (extensions, hidden files, list view), Dock (auto-hide, no recent apps, icon size) and a `~/Pictures/Screenshots` folder. Installs [Maccy, Amethyst and AltTab](macos/Brewfile), applies the saved Amethyst and AltTab settings, and opens Maccy and Amethyst at login (AltTab does so by itself once it has been opened). Then runs the `icons` step. |
| `icons` *(optional)* | Gives VS Code, VSCodium, Firefox Developer Edition and kitty the icons in [`macos/icons`](macos/icons). App updates restore the original icon, so a launch agent sets these again whenever `/Applications` changes, and every hour. The first time, it asks you to allow *Reapply Icons* under App Management (see [Known gaps](#known-gaps)). Log: `~/Library/Logs/reapply-icons.log`. |
| `ios` *(optional)* | Installs [xcodes and aria2](ios/Brewfile) and the [Swift tools](ios/mise.toml) (swiftformat, swiftlint, xcbeautify). Offers to install the latest Xcode if none is present, then points the command-line tools at it and accepts its license. |
| `work` *(optional)* | Installs the work Mac's tools: [smimesign](work/Brewfile), which signs commits with an X.509 certificate, and [glab](work/mise.toml). Identity and signing settings stay in `~/.gitconfig`. |

The `links` step never overwrites a file. It saves the existing one as `<file>.backup-<date>` first.

| Home file | Becomes |
|---|---|
| `~/.zshrc` | Keeps your machine-specific settings, and gets `source …/init.zsh` added |
| `~/.zprofile` | Gets Homebrew (`eval "$(brew shellenv)"`) and mise shims added, so apps such as VS Code also find the tools |
| `~/.gitconfig` | Keeps identity (your name and email are added if missing), signing and work hosts, and gets an `[include]` of [`git/config`](git/config) added at the top |
| `~/.config/git/ignore` | Symlink to [`git/ignore`](git/ignore) |
| `~/.ssh/config` | Keeps your hosts and keys, and gets an `Include` of [`ssh/config`](ssh/config) added at the top. Keys are then added to the agent on first use, with passphrases from the Keychain. |
| `~/.config/kitty/kitty.conf` | Symlink to [`kitty/kitty.conf`](kitty/kitty.conf) |
| `~/Library/Application Support/Code/User/settings.json`, `keybindings.json` | Symlinks to [`vscode/`](vscode). Where the absolute paths in `settings.json` do not suit the Mac (another user name, or no `~/.claude-default`), it is a copy with that Mac's paths instead, and Claude uses `~/.claude` if there is no `~/.claude-default`. |
| `~/Library/Application Support/VSCodium/User/keybindings.json` | With the fin account only: symlink to [`vscode/keybindings.json`](vscode/keybindings.json) |
| `~/Library/Application Support/VSCodium/User/settings.json` | With the fin account only: a copy of [`vscode/settings.json`](vscode/settings.json) with [`vscode/vscodium-settings.json`](vscode/vscodium-settings.json) on top (VSCodium's own Claude account and colours, and mise by its full path) |
| `~/.claude-shared/hooks/notify.sh` | A copy of [`claude/hooks/notify.sh`](claude/hooks/notify.sh) |
| `~/.claude-default/settings.json`, `~/.claude-fin/settings.json` (`~/.claude/settings.json` before the `claude` step) | Keeps its other settings, and gets those of [`claude/settings.json`](claude/settings.json) merged in: permissions, sandbox, no Claude attribution in commits and pull requests, and the Notification and Stop hooks. Restart Claude Code to apply. |
| `~/.config/mise/conf.d/dotfiles.toml` | Symlink to [`mise.toml`](mise.toml). Machine-specific tools stay in `~/.config/mise/config.toml`. |

Settings in `~/.gitconfig` that come after the include override the shared ones. `setup.sh` warns about each duplicate.

**SSH keys.** ssh only finds keys with non-default names (anything other than `id_rsa`, `id_ed25519`…) through `IdentityFile` lines. These stay in `~/.ssh/config`, since key names differ from one machine to another:

```
Host *
  IdentityFile ~/.ssh/perso
  IdentityFile ~/.ssh/work
```

## Layout

| Path | Purpose |
|---|---|
| `setup.sh` | Installs and links everything (see above). |
| `bin/upgrade` | `Dot upgrade`: lists the tools with a newer version and asks before going on, then writes each version into `mise.toml` (and `ios/`, `work/` when linked), installs it, and leaves the diff to commit. Tools that this Mac's own `~/.config/mise/config.toml` also sets are reported, since that file takes precedence. |
| `bin/check` | `Dot check`: shellcheck and shfmt on sh/bash files, `zsh -n`, ruff on Python files (rules in `ruff.toml`), Python and JSON syntax, and a check that `CHEATSHEET.md` covers every alias and function in `aliases/` (and names no command that is gone). `.githooks/pre-commit` runs it on the staged files, unless you commit with `git commit --no-verify`. |
| `.github/workflows/` | GitHub Actions. `check.yml` runs `bin/check` and `tests/` on Linux, on every push. `setup.yml` does a dry run of every `setup.sh` step on a clean Mac, then installs the core ones for real (except `ssh`, which asks for a passphrase), only when a file that the script or a new shell reads changes, because macOS minutes are expensive. You can also start it by hand from the Actions tab. |
| `.github/dependabot.yml` | Asks for a monthly pull request that updates the actions. |
| `tests/` | `zsh -f tests/commands.zsh` loads `init.zsh` in a bare shell and tests the commands that once lost or misreported work. `/bin/bash tests/setup.bash` tests the parts of `setup.sh` that once reported success wrongly. |
| `CHEATSHEET.md` | tl;dr-style cheat sheet: every command of this setup and the shortcuts of its apps. They are documented only here. `Help` and `Tip` read this file. |
| `Brewfile` | Homebrew formulae, apps and fonts. |
| `mise.toml` | Command-line tools, at exact versions. `Dot upgrade` moves them to the latest and leaves the diff to commit. |
| `init.zsh` | Shell entry point. In order, it activates mise, loads oh-my-zsh with the robbyrussell theme, sets up fzf key bindings (ctrl-r, ctrl-t, alt-c) and loads the alias files. New kitty shells open with the macchina banner (`Clean`). |
| `aliases/git.zsh` | Git shortcuts, all starting with `G` (`Gbr`, `Gyeet`, `Gsr`, `Gix`…). |
| `aliases/util.zsh` | Shell housekeeping (`Help`, `Tip`, `Clean`, `Reload`, `Dot`, `Dot upgrade`, `Dot check`, `Dot status`), shell-script tooling (`Shf`, `Shc`) and file utilities (`swap`, `Rseq`, `rand`). |
| `aliases/video.zsh` | ffmpeg helpers (`Vidzip`, `Vidextr`, `Vidmute`, `Vidaudio`, `Vidconv`), and `Vidclip`, which cuts clips out of YouTube videos with [vidclip](https://github.com/louis-prudhomme/vidclip). |
| `aliases/nikon.zsh` | Copies the JPGs off the Nikon's SD card (`Nikcopy`), empties it (`Nikwipe`) and ejects it (`Nikeject`), or all three in a row (`Nikflow`). `Nikclear` empties the folder they were copied to. |
| `aliases/search.zsh` | fd setup for fzf, and a `find` that also shows the fd equivalent. |
| `aliases/rust.zsh` | Replaces `ls`, `cat` and `du` with `eza`, `bat` and `dust` when they are installed. |
| `aliases/ios.zsh` | Swift format/lint on changed files and an Xcode cache cleanup. |
| `git/config` | Shared git settings: delta as pager, `zdiff3` conflicts, rebase on pull, and the `git autofixup` alias. |
| `git/ignore` | Global gitignore. |
| `ssh/config` | Shared ssh settings: Keychain passphrases, keys added to the agent on first use. |
| `kitty/kitty.conf` | kitty settings that differ from the defaults. |
| `vscode/` | VS Code and VSCodium settings and keybindings. Extensions are listed in the `Brewfile`. `keybindings.json` is generated from the JetBrains keymap (see `jetbrains/`). `vscodium-settings.json` holds the settings VSCodium does not share, and `merge-settings.py` combines both files for it and adapts the paths in them to the Mac. |
| `.claude/settings.json` | For Claude Code sessions in this repository: their sandboxed commands cannot write the files that your shell, git, the editors or `setup.sh` run, since a planted line would later run outside the sandbox. Claude's Edit tool still can, under the usual permissions. `git switch`, `pull` or `stash` on these files need a terminal of yours. |
| `claude/` | Claude Code: `settings.json` holds the shared settings (`merge-settings.py` merges them into each account's), `skills/` has the skills both accounts get, and `hooks/notify.sh` shows a notification titled with the project's emoji and name when Claude needs you or has finished. Edit the emoji list at the top of `notify.sh`. |
| `macos/` | The optional `macos` step: its Brewfile, saved app settings (`prefs/`) and `prefs.py`, which saves and applies them. |
| `macos/icons/` | The optional `icons` step: the `.icns` files, `reapply-icons.bash` (the app list is at its top), the source of the *Reapply Icons* applet that runs it, and the launch agent's template. |
| `ios/` | The optional `ios` step: its Brewfile and mise tools. |
| `work/` | The optional `work` step: its Brewfile and mise tools. |
| `chrome/userChrome.css` | Firefox UI tweaks: hides the horizontal tabs and title bar (for vertical tabs) and some image menu entries. Installed by the `firefox` step. |
| `jetbrains/keymaps/` | The JetBrains keymap (now *Controls*, based on IntelliJ's old "Mac OS X" keymap), as the IDE saves it. Installed by the `jetbrains` step. |
| `jetbrains/import-keymap.py` | Copies the active keymap of the most recently used JetBrains IDE on this Mac (IntelliJ IDEA, Android Studio…) into `jetbrains/keymaps/`, then runs `keymap-to-vscode.py`. `--list` shows each IDE's keymap without changing anything. |
| `jetbrains/keymap-to-vscode.py` | Writes `vscode/keybindings.json` from that keymap, on top of the IntelliJ IDEA Keybindings extension (which gives the stock JetBrains macOS keymap). Needs a JetBrains IDE and the extension installed. |
| `obsidian/` | Obsidian: `hotkeys.json` has the JetBrains shortcuts that Obsidian has a command for, `double-shift/` is a small plugin that opens the quick switcher on ⇧⇧ (hotkeys cannot use a modifier alone), and `install.py` puts both in the vaults (the `obsidian` step). |

## Claude Code accounts

Claude Code keeps everything (login, history, settings) in the folder `CLAUDE_CONFIG_DIR` names, so each account has its own:

| Account | Folder | Used by |
|---|---|---|
| default | `~/.claude-default` | VS Code, `claude` in a terminal, `claude-default` |
| fin *(optional)* | `~/.claude-fin` | VSCodium and its terminal, `claude-fin` |

`./setup.sh claude` sets up the first, `./setup.sh claude-fin` the second. Sign in once to each.

- Skills, agents, commands, output styles, `CLAUDE.md` and `keybindings.json` are shared: they live in `~/.claude-shared` and are linked into each account. After adding one to an account, run `./setup.sh claude` to share it.
- The skills in [`claude/skills`](claude/skills) are shared the same way, through links: add a folder with a `SKILL.md` there, then run `./setup.sh claude`.
- Plugins, MCP servers and settings are per account. The settings of [`claude/settings.json`](claude/settings.json) are merged into both.
- Scripts that call `claude` do not go through the shell function, so they use `~/.claude` unless they set `CLAUDE_CONFIG_DIR`.

## Using the commands

Everything is documented in the tl;dr-style [cheat sheet](CHEATSHEET.md): the commands of this setup, and the shortcuts of the shell, kitty, VS Code and the macOS apps.

- `Help` lists its topics. `Help git` shows one (`Help all` shows everything).
- `Help patch` searches every entry's description and command.
- `Tip` shows one random entry about the aliases and functions of `aliases/`, while `Tip vscode` picks from that topic. Every 5 minutes, kitty shows one before a prompt: `DOTFILES_TIP_PERIOD` sets the seconds, `DOTFILES_TIP_TOPICS` picks topics (`"git keys"`), `DOTFILES_TIP_IGNORE` lists the commands never to show when no topic is picked, and `DOTFILES_TIP=0` turns it off.

The commands check their arguments, print a usage line on misuse, and fail cleanly when a tool is missing.
Commands that destroy work have their own cheat sheet entry, starting with ⚠️ (`Grs`, `Gnuk`, `Gshc`, `NukePM`).

**git autofixup.** Stage a change, run `git autofixup` (or `Gix [path]` to stage and run it in one go), then pick the commit the change belongs to. Merge commits are kept.
The change is folded into that commit and history is rewritten up to it. Unstaged work is set aside and restored.
It comes from [this article](https://www.theodo.com/blog/how-to-become-a-master-of-git-amends-on-any-past-commit), made safe to cancel and able to target the first commit.

**Moving from find to fd.** `find` works as before. When you type a simple search at the prompt, it also shows the fd command that does the same, in grey. Set `FIND_TIPS=0` to hide the tips. `Help search` is an fd cheat sheet. Unlike find, fd skips hidden and git-ignored files unless given `-HI`.

**zsh plugins.** As you type, a grey suggestion from your history appears. Press → to accept it. Commands turn red when they don't exist.

**Shell scripts.** `Shf [path…]` formats sh/bash files with shfmt, and `Shc [path…]` lints them with shellcheck. Both default to the current folder.
`Shf` follows the project's `.editorconfig`. Without one, it uses 4-space indent and indented `case` branches.
Both skip zsh files, because shellcheck cannot read zsh and shfmt's zsh mode rewrites some zsh syntax incorrectly.

## Configuration

Set these variables in `~/.zshrc` **before** the line that sources `init.zsh`:

| Variable | Default | Used by |
|---|---|---|
| `DOTFILES` | directory containing `init.zsh` | everything |
| `EDITOR` / `VISUAL` | `nano` | `Edit`, git |
| `ZSH_THEME` / `plugins` | `robbyrussell` / `(git)` | oh-my-zsh |
| `zstyle ':omz:update' mode …` | `disabled` (update with `omz update`) | oh-my-zsh |
| `DOTFILES_TIP` / `DOTFILES_TIP_PERIOD` / `DOTFILES_TIP_TOPICS` | `1` / `300` / none (only the commands of `aliases/`) | the automatic `Tip` in kitty |
| `DOTFILES_TIP_IGNORE` | `ls cat du find` | `Tip` without a topic |
| `GIT_PATCHES_DIR` | `~/Documents/git-patches` | `Gptd`, `Gptl`, `Gpta` |
| `IOS_BASE_BRANCH` | `develop` | `Swf`, `Swl` |

## Changing things

**The cheat sheet.** `CHEATSHEET.md` follows the [tldr](https://tldr.sh) format: one `# topic` per section, a `> note`, then pairs of a `- description:` line and a `` `command` `` line, with `{{placeholders}}`. Topics follow tasks, not alias files. Related commands can share an entry, but a command that destroys work gets its own, starting with ⚠️.

**A command.**
1. Put it in the matching `aliases/<topic>.zsh`. A new topic needs a new file and a `Load <topic>` line in `init.zsh`.
2. Add it to `CHEATSHEET.md`, in the topic where you would look for it. That entry is what `Help` shows.
3. Prefer `function Name { … }` over an alias as soon as there are arguments, and:
   - use `local` for every variable,
   - use `return`, never `exit`, because `exit` would close the terminal,
   - check arguments and optional tools (`(( $+commands[tool] ))`),
   - send errors to stderr with `print -u2`.
4. Run `Reload`, then check that `Help <name>` shows the new command. `Dot check` (and the pre-commit hook) fails while a command is missing from the cheat sheet.

**A tool.** Command-line tools go in `mise.toml`, at an exact version (`mise registry <name>` finds the name, `mise latest <name>` the version). Apps, fonts and anything else tied to macOS go in `Brewfile`. Then run `./setup.sh brew mise`.

**A VS Code extension.** Add a `vscode "<id>"` line to `Brewfile`. `./setup.sh brew` then installs it in VS Code and, from Open VSX, in VSCodium if this Mac has the fin account. VS Code's settings are symlinked, so changes made in VS Code are already in the repository, ready to commit. VSCodium's settings are a copy, so put its own differences in `vscode/vscodium-settings.json`, then run `./setup.sh links`.

**A shortcut.** Change it in the JetBrains IDE (Settings › Keymap), then run `jetbrains/import-keymap.py`, which saves the keymap in the repository and updates VS Code's. `./setup.sh jetbrains` then copies it to the other IDEs. If the IDE uses a built-in keymap, duplicate it there first. Shortcuts for keys the JetBrains keymap leaves free go in `PERSONAL` in that script. Editing `vscode/keybindings.json` directly works until the next run overwrites it.

**An Obsidian shortcut.** Edit `obsidian/hotkeys.json` by hand (it is not generated from the JetBrains keymap), then run `./setup.sh obsidian`. An empty list removes a default hotkey. For the format, set the hotkey in Obsidian and look at the vault's `.obsidian/hotkeys.json`.

**A system preference.** Add a `set_default` line to `step_macos` in `setup.sh`. Find the key by comparing `defaults read <domain>` before and after changing the setting in System Settings.

**An app icon.** Put the `.icns` file in `macos/icons` (replacing one keeps its name), add a line for a new app to `APPS` at the top of `reapply-icons.bash`, then run `./setup.sh icons`. The launch agent runs a copy of that folder, so changes apply only after this step. [macOSicons](https://macosicons.com) has icons for most apps.

**Amethyst or AltTab settings.** After changing them in the app, save them back to the repository:

```sh
macos/prefs.py save com.amethyst.Amethyst macos/prefs/com.amethyst.Amethyst.plist
macos/prefs.py save com.lwouis.alt-tab-macos macos/prefs/com.lwouis.alt-tab-macos.plist
```

Window positions, update dates and similar per-machine values are left out.

**setup.sh.** It has to run on the bash 3.2 that ships with macOS. `Dot check` lints it, and `Dot status` shows what it would change on this Mac.

Files use the `.zsh` extension so editors treat them as zsh. This also stops ShellCheck from flagging zsh syntax it doesn't support.

## Known gaps

- Changing another app's icon needs macOS's App Management permission, which no script can grant. The `icons` step opens System Settings › Privacy & Security › App Management and a Finder window showing *Reapply Icons*. Add it to the list with + (or drag it in). The applet is rebuilt, and must be allowed again, only when `reapply-icons.applescript` changes. Launch agents also cannot read `~/Documents`, so the agent runs a copy in `~/Library/Application Support/dotfiles/icons`.
- Maccy's settings are not saved. The app is sandboxed, so macOS does not let scripts read or write its settings.
- Amethyst and AltTab cannot be granted Accessibility (or, for AltTab, Screen Recording) access by a script. Each app asks on first launch.
- The `jetbrains` step installs the keymap but does not select it, so choose it once in the IDE's Settings › Keymap.
- Obsidian loads the Double Shift plugin only in vaults where community plugins are on, which each vault asks once (Settings › Community plugins).
- About 390 JetBrains shortcuts have no VS Code equivalent and are left out (Android deploy and emulator, Studio Bot, the database console, bookmarks, the tuist external tools…). `jetbrains/keymap-to-vscode.py --verbose` lists them. Back and Forward only have the mouse's side buttons, as in the JetBrains keymap.
- Open VSX, where VSCodium gets extensions, does not have Live Share or `devneonix.open-gitlens`: `./setup.sh brew` warns about them.

## Licence

[MIT](LICENSE), except the icons in [`macos/icons`](macos/icons). They belong to their authors, who shared them on [macOSicons](https://macosicons.com) for [personal use](https://macosicons.com/terms):

| File | Icon | Author |
|---|---|---|
| `firefox.icns` | [Firefox](https://macosicons.com/icon/tkGkjRC6oi) | [jumpmanfr](https://macosicons.com/u/jumpmanfr) |
| `kitty.icns` | [Kitty](https://macosicons.com/icon/W5DzSU5Q5H) | [idfkwhyy](https://macosicons.com/u/idfkwhyy) |
| `vscode.icns` | [VS Code 27](https://macosicons.com/icon/nqDABbHNFy) | [zamany!](https://macosicons.com/u/zamany!) |
| `vscodium.icns` | [VSCodium (Liquid Glass)](https://macosicons.com/icon/aJKPBYkfPr) | [koi](https://macosicons.com/u/koi) |

The names and logos of these apps are trademarks of their owners, who do not endorse this repository. If one of these icons is yours and you want it removed, open an issue.

The skills in [`claude/skills`](claude/skills) come from [Julien Calixte's dotfiles](https://github.com/jcalixte/dotfiles), with his permission.
