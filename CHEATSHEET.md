# dotfiles

> Every command of this setup, and shortcuts for the apps it installs. In a terminal: `Help` lists the topics. Each command line shows the arguments as `{{placeholders}}`.

- List the topics, show one (or `all`), or search every entry for some text:

`Help`, `Help {{git}}`, `Help {{patch}}`

- Show a random command of this setup, or an entry of some topics (kitty shows one every 5 minutes; `DOTFILES_TIP_PERIOD` sets the seconds, `DOTFILES_TIP=0` turns it off, `DOTFILES_TIP_TOPICS` picks topics, `DOTFILES_TIP_IGNORE` leaves commands out):

`Tip`, `Tip {{git|vscode|keys}}`

- Reload the shell configuration, or edit `~/.zshrc`:

`Reload`, `Edit`

- Clear the screen and show system info (macchina):

`Clean`

- Start Claude Code with the account of the editor whose terminal this is (the default one elsewhere), or with a given account (`./setup.sh claude-fin` creates the fin one):

`claude`, `claude-default`, `claude-fin`

- Start Claude Code in a repository you did not write, without its `.claude/` settings and hooks:

`Untrusted`, `Untrusted {{-p "explain this repo"}}`

- Go to the dotfiles repository:

`Dot`

- Move the pinned mise tools to their latest versions in the repository (asks first; then commit the diff):

`Dot upgrade`, `Dot upgrade {{fzf}}`

- Lint the repository and check that this cheat sheet covers every command (the pre-commit hook runs it on staged files):

`Dot check`

- Show what differs between this Mac and the repository (`./setup.sh --dry-run`):

`Dot status`, `Dot status {{links}}`

- Preview what the setup would change, then run it (optional steps by name):

`./setup.sh --dry-run`, `./setup.sh`, `./setup.sh {{claude-fin macos ios work}}`

- Update all tools:

`brew upgrade && Dot upgrade`

- Save Amethyst or AltTab settings back into the repository after changing them:

`macos/prefs.py save {{com.amethyst.Amethyst}} macos/prefs/{{com.amethyst.Amethyst}}.plist`

# files

> ls, cat and du are eza, bat and dust. `command ls` (or `\ls`) reaches the originals.

- List with details, hidden files and git status:

`ls -la --git`

- Show a tree, 2 levels deep:

`ls --tree --level {{2}}`

- Print a file with syntax highlighting, or plain (no line numbers or decorations):

`cat {{file}}`, `cat -p {{file}}`

- Show what takes space, 2 levels deep:

`du -d {{2}}`

- Swap the names of two files:

`swap {{a}} {{b}}`

- Rename every file here to 01.jpg, 02.png… (alphabetical order; never overwrites):

`Rseq`

- Pick one of the arguments at random:

`rand {{pizza}} {{sushi}} {{burger}}`

# search

> fd replaces find. Typing a simple `find …` still works and also shows the fd equivalent in grey (`FIND_TIPS=0` hides it). fd skips hidden and git-ignored files unless given `-HI`.

- Find files and folders whose name contains some text:

`fd {{text}}`

- Find files by extension, only in some folders:

`fd -e {{swift}} . {{Sources}} {{Tests}}`

- Find by glob, ignoring case, folders only (`-t f` files, `-t l` links), at most 2 levels deep:

`fd -g '{{Pod*.lock}}'`, `fd -i {{readme}}`, `fd -t d {{build}}`, `fd -d {{2}} {{text}}`

- Include hidden and git-ignored files:

`fd -HI {{text}}`

- Run a command on every result:

`fd -e {{log}} -x {{rm}}`

- The real find, with the fd equivalent of simple searches shown in grey:

`find {{.}} -name '{{*.swift}}'`

# keys

> Shell shortcuts. kitty sends ⌥ as a character, so for Alt shortcuts press Esc, then the key.

- Search history with fzf, then insert the chosen command:

`Ctrl R`

- Insert file paths chosen with fzf (Tab selects several):

`Ctrl T`

- cd into a folder chosen with fzf:

`Esc C`

- Complete anything with fzf: files, folders, processes, ssh hosts:

`vim **<Tab>`, `cd **<Tab>`, `kill -9 **<Tab>`, `ssh **<Tab>`

- Accept the grey suggestion from history, or only its next word:

`→` (or `End`), `Esc F`

- Inside fzf: exact match, starts with, ends with, exclude:

`'{{exact}}`, `^{{start}}`, `{{end}}$`, `!{{exclude}}`

# git

> G-prefixed shortcuts. Diffs are shown by delta: `n` / `N` jump between files, `q` quits.

- Status, add, commit with a message, pull, push:

`Gst`, `Gad {{path}}`, `Gco "{{message}}"`, `Gpl`, `Gps`

- Diff, show a commit, merge, unstage files:

`Gff`, `Gsw {{commit}}`, `Gmr {{branch}}`, `Guns {{path}}`

- Stage everything and commit (no message: opens the editor):

`Gac "{{message}}"`

- Stage everything, commit (default message: "yeet: <timestamp>") and push:

`Gyeet`, `Gyeet "{{message}}"`

- Switch to a branch (local or remote), creating it if needed; no argument: previous branch:

`Gbr {{branch}}`, `Gbr`

- Create a branch named "feat/#123-my-feature":

`Gbrf {{feat}} {{123}} {{my feature}}`

- List branches, check out, check out the last commit before a date (detached):

`Gbrl`, `Gck {{ref}}`, `Gckd {{2026-01-31}}`

- Fold changes into a past commit picked with fzf (Esc cancels):

`git add -p && git autofixup`, or in one go: `Gix {{path}}`

- Find the commits that added or removed some text (fzf version: Enter shows the commit):

`Gsr {{text}}`, `Gsrz {{text}}`

- Undo the last n commits, keeping their changes in the working tree:

`Ghea {{1}}`

- ⚠️ Delete the last n commits AND all uncommitted work:

`Gnuk {{1}}`

- ⚠️ Discard all uncommitted changes and delete untracked files:

`Grs`

- Stash, pop, list:

`Gsh`, `Gshp`, `Gshl`

- ⚠️ Drop every stash:

`Gshc`

- Rebase, interactively, continue, abort:

`Grb {{branch}}`, `Grbi {{commit}}`, `Grbc`, `Grba`

- Cherry-pick, abort, continue:

`Gcp {{commit}}`, `Gcpa`, `Gcpc`

- Save unstaged changes as a named patch (in `$GIT_PATCHES_DIR`), list patches, apply one:

`Gptd {{name}}`, `Gptl`, `Gpta {{name}}`

- Force-push safely (refuses if the remote has commits you have not fetched):

`Gpsf`

- Pretty graph of this branch / of all branches:

`Glol`, `Glo`

- Commits per author / current lines per author (slow on big repos):

`Glos`, `Gsl`

# video

> ffmpeg helpers write a new file next to the input and never overwrite. yt-dlp downloads from YouTube and most video sites.

- Compress a video / cut a clip / remove the sound:

`Vidzip {{video}}`, `Vidextr {{video}} {{00:01:30}} {{00:02:00}}`, `Vidmute {{video}}`

- Extract the audio as MP3 / convert to another format:

`Vidaudio {{video}}`, `Vidconv {{video.mov}} {{mp4}}`

- Download a video in the best quality, or only its audio as MP3:

`yt-dlp {{url}}`, `yt-dlp -x --audio-format mp3 {{url}}`

- Download as MP4, naming the file after the title:

`yt-dlp -t mp4 -o "%(title)s.%(ext)s" {{url}}`

- List the available formats, then download one:

`yt-dlp -F {{url}}`, `yt-dlp -f {{format_id}} {{url}}`

- Cut a clip out of a YouTube video by what is said in it, from the first words to the last (one line without them), into `~/Movies/vidclip`. mpv loops it first: ←/→ move the start, ↓/↑ the end (with Shift: half as far), `i`/`o` set them here, Enter saves, `q` cancels. The video is kept for 30 days, so its next clip starts at once:

`Vidclip "{{url}}" "{{first words}}" "{{last words}}"`, `Vidclip --lang {{en}} "{{url}}" "{{words}}"`

- The same without any question nor mpv, taking the best match / with a wider clip than 480 px:

`Vidclip --yes "{{url}}" "{{words}}"`, `Vidclip --width {{720}} "{{url}}" "{{words}}"`

- Delete the videos `Vidclip` keeps in its cache (not the clips):

`Vidclip --clear-cache`

# nikon

> The camera's SD card. A folder that is not there is highlighted and skipped.

- Copy the JPGs of the card to `~/Downloads/à upload` (never overwrites: check the output for "not overwritten"):

`Nikcopy`

- ⚠️ Permanently delete every file of the card's photo folders, not just JPGs, including locked photos. Lists the files that are not in `~/Downloads/à upload`, then rings the bell and asks; anything but `y` deletes nothing:

`Nikwipe`

- Eject the card, so it can be pulled out safely:

`Nikeject`

- ⚠️ All three in a row: copy, wipe, eject. Asks before the wipe, as `Nikwipe` does; anything but `y` leaves the card as is:

`Nikflow`

- ⚠️ Permanently delete everything in `~/Downloads/à upload`, once the photos are uploaded. Asks first; anything but `y` deletes nothing:

`Nikclear`

# scripts

> Shell-script tooling. Both skip zsh files.

- Create executable bash scripts (env shebang, `set -euo pipefail`):

`Shn {{script.sh}}`

- Format sh/bash files in place (default: current folder; follows .editorconfig):

`Shf {{path}}`

- Lint sh/bash files:

`Shc {{path}}`

# mise

> Installs command-line tools. Global ones are pinned in the repo's mise.toml (`Dot upgrade` bumps them); projects pin theirs in their own mise.toml.

- List installed tools and where each version comes from:

`mise ls`

- Use a tool in this project (writes ./mise.toml) / on this machine only:

`mise use {{tool}}@{{version}}`, `mise use -g {{tool}}@{{version}}`

- Run a command with a specific version, without installing it for good:

`mise x {{node}}@{{20}} -- {{node --version}}`

- See what is outdated, find a tool's name and latest version:

`mise outdated`, `mise registry {{name}}`, `mise latest {{name}}`

# ios

> Swift and Xcode helpers (the `ios` step installs them).

- Format / lint the Swift files changed since develop (other branch: `IOS_BASE_BRANCH=main`):

`Swf`, `Swl`

- ⚠️ Delete DerivedData, SwiftPM caches and ./Package.resolved; also the package fingerprints, when SwiftPM refuses a re-tagged package:

`NukePM`, `NukePM --fingerprints`

- List, install and switch Xcode versions:

`xcodes list`, `xcodes install {{16.2}} --select`, `xcodes select {{16.2}}`, `xcodes installed`

- List and install simulator runtimes:

`xcodes runtimes`, `xcodes runtimes install "iOS {{18.2}}"`

- Make xcodebuild output readable:

`set -o pipefail && xcodebuild {{args}} | xcbeautify`

# kitty

> kitty's default macOS shortcuts.

- New tab / new window in this tab / new OS window / close:

`⌘T`, `⌘↩`, `⌘N`, `⌘W`

- Next and previous tab:

`⌃⇥`, `⌃⇧⇥`

- Bigger / smaller / default font size:

`⌘+`, `⌘-`, `⌘0`

- Open the scrollback in a pager (search with /):

`⌃⇧H`

- Edit / reload the config:

`⌘,`, `⌃⌘,`

# vscode

> VS Code and VSCodium use the JetBrains keymap saved from the IDE (jetbrains/keymaps/, update with jetbrains/import-keymap.py), built on the old "Mac OS X" keymap. Digit keys are the ones printed on the French-PC (AZERTY) keyboard.

- Search everywhere / recent files / find action:

`⇧ ⇧` (press Shift twice), `⌘E`, `⇧⌘A`

- Go to file / class / symbol / line:

`⇧⌘N`, `⌘N`, `⌥⇧⌘N`, `⌘G`

- Find / replace / find in files / replace in files:

`⌘F`, `⌘R`, `⇧⌘F`, `⌃⇧R`

- Go to declaration / implementation / type; find usages:

`⌘B` or `⌘↩`, `⌥⌘B`, `⌃⇧B`; `⌥F7`

- Quick definition / documentation / next / previous error:

`⇧⌘I`, `⌃J`, `F1`, `⇧F1`

- Quick fix / refactor menu / rename / format (swift-format):

`⌥↩`, `⌥⇧⌘T`, `⇧F6`, `⌥⌘L`

- Extract method / variable / inline; optimize imports; generate:

`⌥⌘M`, `⌥⌘V`, `⌥⌘N`; `⌥⌘O`; `⌃N`

- Grow / shrink the selection:

`⌃W`, `⌃⇧W`

- Select next occurrence / undo it / select all occurrences:

`⌘D`, `⇧⌘D`, `⌃⇧D`

- Add a cursor above / below:

`⌥⌘↑`, `⌥⌘↓`

- Move the line up / down; delete it; delete to line start; join lines:

`⌥↑`, `⌥↓`; `⌘Y`; `⌘⌫`; `⌃⇧J`

- Comment the line / block:

`⌘/` or `⌃:` (the key right of `;`), `⇧⌘/`

- Fold / fold all; jump to matching bracket:

`⌃F`, `⌃⇧F`; `⇧⌘M`

- Pin / close tab (or the window, when no tab is open); close others / all unpinned; reopen closed:

`⌘P`, `⌘W`; `⇧⌘W`, `⌃⌥W`; `⌃⇧T`

- New window / close the window, tabs included (JetBrains: close the project):

`⌃⌘N`, `⌃⌘W`

- Next / previous tab; move it to the other split; hide side panels:

`⌥⌘→`, `⌥⌘←`; `⌃⌥↑`; `⇧Esc`

- Explorer / Source Control / Output / Debug / Problems / Outline / Terminal:

`⌘1`, `⌘2` (or `⌘5`, `⌘9`), `⌘3`, `⌘4`, `⌘6`, `⌘7`, `⌥F12`

- Git: update (sync) / push / revert the change under the cursor / last edit location:

`⌘T`, `⇧⌘K`, `⌥⌘Z`, `⇧⌘⌫`

- In a diff: stage / unstage the selected lines:

`⌥⌘A`, `⌥⌘E`

- Run / debug / stop; breakpoint; step over / into / out; resume:

`⌘F11`, `⌘F10`, `⌘F12`; `⌃B`; `F8`, `F7`, `⇧F8`; `F9`

# apps

> Amethyst tiles windows. mod1 = ⌥⇧ and mod2 = ⌃⌥⇧. Keys are given as printed on the French-PC (AZERTY) keyboard.

- Amethyst: next / previous layout (fullscreen, two-pane, bsp):

`mod1 Space`, `mod2 Space`

- Amethyst: focus next / previous / main window; swap with next / previous / main:

`mod1 K`, `mod1 J`, `mod1 M`; `mod2 K`, `mod2 J`, `mod1 ↩`

- Amethyst: grow / shrink the main area:

`mod1 L`, `mod1 H`

- Amethyst: focus screen 1-5 / send the window to screen 1-5:

`mod1 W E R Q G`, `mod2 W E R Q G`

- Amethyst: send the window to the previous / next space:

`mod2 ←`, `mod2 →`

- Amethyst: float this window / tiling on and off / re-tile everything:

`mod1 T`, `mod2 T`, `mod1 Z`

- AltTab: switch between windows (keep ⌘ held; ⇧ goes back; W closes, M minimizes, Q quits the app):

`⌘⇥`

- Maccy: clipboard history (type to filter, ↩ copies, ⌥P pins, ⌥⌫ deletes):

`⇧⌘C`

- Obsidian: search notes / command palette / find in all notes; replace in the note:

`⇧ ⇧` (press Shift twice) or `⇧⌘N`, `⇧⌘A`, `⇧⌘F`; `⌘R`

- Obsidian: rename the note / show it in the explorer / in Finder:

`⇧F6`, `⌥F1`, `⌥⌘F12`

- Obsidian: move the line up / down; delete it; add a cursor above / below; comment; fold / fold all:

`⌥↑`, `⌥↓`; `⌘Y`; `⌥⌘↑`, `⌥⌘↓`; `⌃:`; `⌃F`, `⌃⇧F`

- Obsidian: previous / next tab; back / forward; pin; close others; reopen closed:

`⌥⌘←`, `⌥⌘→`; `⌃⌘←`, `⌃⌘→`; `⌘P`; `⇧⌘W`; `⌃⇧T`

- Obsidian: file explorer / outline; new window / close the window:

`⌘1`, `⌘7`; `⌃⌘N`, `⌃⌘W`
