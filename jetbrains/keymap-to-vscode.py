#!/usr/bin/env python3
"""Turn the JetBrains keymap in keymaps/ into VS Code keybindings.

    keymap-to-vscode.py [--verbose] [output.json]   default output: ../vscode/keybindings.json

keymaps/ holds a custom keymap as a JetBrains IDE saves it (import-keymap.py copies it
there), plus any custom keymap it is based on. VS Code gets IntelliJ IDEA's stock
"macOS" keymap from the IntelliJ IDEA Keybindings extension
(k--kato.intellij-idea-keybindings); this script writes the difference:

  1. extension bindings that the keymap moves or removes are unbound;
  2. keymap shortcuts the extension lacks are bound (to the extension's VS Code command
     for that action, or to one from EXTRA below);
  3. other extensions' bindings on those keys are unbound, so the JetBrains keymap wins;
  4. PERSONAL bindings, on keys the JetBrains keymap leaves free, are added.

The full keymap is the custom one on top of its parents (built-in keymaps such as
"Mac OS X", then the IntelliJ defaults) and of the shortcuts plugins add; those are read
from an installed JetBrains IDE. Needs that IDE and VS Code (or VSCodium) with the
extension. Actions with no VS Code equivalent are skipped (--verbose lists them).
"""

import json
import re
import sys
import xml.etree.ElementTree as ET
import zipfile
from collections import defaultdict
from pathlib import Path

HERE = Path(__file__).resolve().parent
KEYMAPS = HERE / "keymaps"
OUTPUT = HERE.parent / "vscode" / "keybindings.json"
APP_DIRS = [Path("/Applications"), Path.home() / "Applications"]
EXTENSIONS = [Path.home() / ".vscode/extensions", Path.home() / ".vscode-oss/extensions"]
EXTENSION_ID = "k--kato.intellij-idea-keybindings"

# Commands for JetBrains actions, replacing the extension's: action -> [(command, when, args)].
# An empty list leaves the key to VS Code's own binding.
EDIT = "editorTextFocus && !editorReadonly"
SCM_TOGGLE = [("workbench.view.scm", "activeViewlet != 'workbench.view.scm'", None),
              ("workbench.action.toggleSidebarVisibility", "activeViewlet == 'workbench.view.scm'", None)]
EXTRA = {
    "PinActiveTab": [("workbench.action.pinEditor", "!activeEditorIsPinned", None),
                     ("workbench.action.unpinEditor", "activeEditorIsPinned", None)],
    "ActivateProjectToolWindow": [("workbench.view.explorer", "!explorerViewletFocus", None),
                                  ("workbench.action.toggleSidebarVisibility", "explorerViewletFocus", None)],
    # Like the extension's tool windows: opens Source Control, or hides the sidebar when it shows it.
    "ActivateCommitToolWindow": SCM_TOGGLE,
    "ActivateVersionControlToolWindow": SCM_TOGGLE,
    "ActivateMessagesToolWindow": [("workbench.action.output.toggleOutput", "", None)],
    "ActivateProblemsViewToolWindow": [("workbench.actions.view.problems", "", None)],
    "ActivateStructureToolWindow": [("outline.focus", "", None)],
    "ActivateTerminalToolWindow": [("workbench.action.terminal.toggleTerminal", "", None)],
    "EditorCloneCaretAbove": [("editor.action.insertCursorAbove", "editorTextFocus", None)],
    "EditorCloneCaretBelow": [("editor.action.insertCursorBelow", "editorTextFocus", None)],
    "EditorDeleteToLineStart": [("deleteAllLeft", "textInputFocus && !editorReadonly", None)],
    # Personal choice over the JetBrains keymap: keep VS Code's ⌘↑ / ⌘↓ (top / bottom of the file).
    "EditorScrollUp": [],
    "EditorScrollDown": [],
    "EditorCodeBlockStart": [("editor.action.jumpToBracket", "editorTextFocus", None)],
    "EditorCodeBlockEnd": [("editor.action.jumpToBracket", "editorTextFocus", None)],
    "EditorMatchBrace": [("editor.action.jumpToBracket", "editorTextFocus", None)],
    "EditorTextStartWithSelection": [("cursorTopSelect", "textInputFocus", None)],
    "EditorTextEndWithSelection": [("cursorBottomSelect", "textInputFocus", None)],
    "MoveStatementUp": [("editor.action.moveLinesUpAction", EDIT, None)],
    "MoveStatementDown": [("editor.action.moveLinesDownAction", EDIT, None)],
    "CloseAllEditorsButActive": [("workbench.action.closeOtherEditors", "", None)],
    "CloseAllUnpinnedEditors": [("workbench.action.closeAllEditors", "", None)],  # keeps pinned tabs
    "ReopenClosedTab": [("workbench.action.reopenClosedEditor", "", None)],
    "MoveEditorToOppositeTabGroup": [("workbench.action.moveEditorToNextGroup", "", None)],
    "Unsplit": [("workbench.action.joinTwoGroups", "", None)],
    "UnsplitAll": [("workbench.action.joinAllGroups", "", None)],
    "HideSideWindows": [("runCommands", "", {"commands": ["workbench.action.closeSidebar",
                                                          "workbench.action.closeAuxiliaryBar",
                                                          "workbench.action.closePanel"]})],
    "Stop": [("workbench.action.debug.stop", "inDebugMode", None)],
    "Terminal.ClearBuffer": [("workbench.action.terminal.clear", "terminalFocus", None)],
    "Terminal.NewTab": [("workbench.action.terminal.new", "terminalFocus", None)],
    "InsertLiveTemplate": [("editor.action.insertSnippet", EDIT, None)],
    "SurroundWith": [("editor.action.surroundWithSnippet", EDIT, None)],
    "Inline": [("editor.action.codeAction", EDIT, {"kind": "refactor.inline"})],
    "IntroduceConstant": [("editor.action.codeAction", EDIT, {"kind": "refactor.extract.constant"})],
    "Move": [("editor.action.codeAction", EDIT, {"kind": "refactor.move"})],
    "HighlightUsagesInFile": [("editor.action.wordHighlight.trigger", "editorTextFocus", None)],
    "FindWordAtCaret": [("editor.action.nextSelectionMatchFindAction", "editorFocus", None)],
    "FindPrevWordAtCaret": [("editor.action.previousSelectionMatchFindAction", "editorFocus", None)],
    "CopyReference": [("copyRelativeFilePath", "", None)],
    "AutoIndentLines": [("editor.action.reindentselectedlines", EDIT, None)],
    "SelectIn": [("workbench.files.action.showActiveFileInExplorer", "", None)],
    "ShowFilePath": [("revealFileInOS", "", None)],
    "ShowPopupMenu": [("editor.action.showContextMenu", "editorTextFocus", None)],
    "Vcs.Push": [("git.push", "", None)],
    "NewElement": [("explorer.newFile", "explorerViewletFocus", None)],
    "Diff.FocusOppositePane": [("workbench.action.compareEditor.focusOtherSide", "isInDiffEditor", None)],
    "Switcher": [],  # VS Code's ⌃⇥ / ⌃⇧⇥ already switch between recent editors
    "Tool_External Tools_swift-format": [
        ("editor.action.formatDocument", "editorHasDocumentFormattingProvider && " + EDIT, None)],
}

# Bindings on keys the JetBrains keymap leaves free (or uses only outside the editor).
PERSONAL = [
    # ⌘W closes the window when no tab is open, as in plain VS Code (the JetBrains ⌘W only closes tabs)
    {"key": "cmd+w", "command": "workbench.action.closeWindow", "when": "!editorIsOpen && !multipleEditorGroups"},
    # ⌃⌘W closes the window even with tabs open (in the JetBrains IDEs: Close Project)
    {"key": "ctrl+cmd+w", "command": "workbench.action.closeWindow"},
    # ⌃⌘N opens a new window (VS Code's ⇧⌘N is the JetBrains Go to file)
    {"key": "ctrl+cmd+n", "command": "workbench.action.newWindow"},
    # Comment the line with ⌃: on AZERTY (the JetBrains ⌘/ also works)
    {"key": "ctrl+[Period]", "command": "editor.action.addCommentLine", "when": EDIT + " && !suggestWidgetVisible"},
    {"key": "cmd+k cmd+c", "command": "-editor.action.addCommentLine"},
    # In a diff: stage / unstage the selected lines (revert is the JetBrains ⌥⌘Z)
    {"key": "alt+cmd+a", "command": "git.stageSelectedRanges", "when": "isInDiffEditor && !operationInProgress"},
    {"key": "cmd+k alt+cmd+s", "command": "-git.stageSelectedRanges"},
    {"key": "alt+cmd+e", "command": "git.unstageSelectedRanges", "when": "isInDiffEditor && !operationInProgress"},
    {"key": "cmd+k cmd+n", "command": "-git.unstageSelectedRanges"},
    {"key": "alt+cmd+z", "command": "git.revertSelectedRanges", "when": "isInDiffEditor && !operationInProgress"},
    {"key": "cmd+k cmd+r", "command": "-git.revertSelectedRanges"},
]

# Other extensions' commands kept on JetBrains keys, because the JetBrains keymap does the same.
KEEP_OTHER = {"markdown.extension.editing.toggleItalic"}  # ⌘I: JetBrains' Markdown plugin makes italic too

# Extension bindings whose JetBrains action cannot be told apart by key alone.
# (key, command) -> action; None marks VS Code-only extras (notebooks, lists...).
EXT_ACTION = {
    ("shift+cmd+enter", "runCommands"): "EditorCompleteStatement",
    ("shift+cmd+enter", "editor.action.insertLineAfter"): "EditorCompleteStatement",
    ("cmd+n", "editor.action.sourceAction"): "Generate",
    ("ctrl+o", "editor.action.codeAction"): "OverrideMethods",
    ("ctrl+i", "editor.action.codeAction"): "ImplementMethods",
    ("cmd+d", "editor.action.duplicateSelection"): "EditorDuplicate",
    ("cmd+d", "workbench.files.action.compareFileWith"): "CompareTwoFiles",
    ("cmd+d", "compareSelected"): "CompareTwoFiles",
    ("cmd+.", "editor.toggleFold"): "CollapseSelection",
    ("ctrl+alt+down", "editor.action.wordHighlight.next"): "GotoNextElementUnderCaretUsage",
    ("ctrl+alt+up", "editor.action.wordHighlight.prev"): "GotoPrevElementUnderCaretUsage",
    ("shift+cmd+f8", "workbench.debug.action.focusBreakpointsView"): "ViewBreakpoints",
    ("shift+cmd+4", "workbench.action.toggleMaximizedPanel"): "MaximizeToolWindow",
    ("cmd+e", "workbench.action.quickOpen"): "RecentFiles",
    ("cmd+e", "workbench.action.quickOpenNavigateNextInRecentFilesPicker"): "RecentFiles",
    ("cmd+b", "editor.action.goToDeclaration"): "GotoDeclaration",
    ("cmd+u", "java.action.navigateToSuperImplementation"): "GotoSuperMethod",
    ("cmd+u", "dart.goToSuper"): "GotoSuperMethod",
    ("cmd+up", "breadcrumbs.focusAndSelect"): "ShowNavBar",
    ("ctrl+m", "editor.action.jumpToBracket"): "EditorMatchBrace",
    ("shift+cmd+t", "java.test.goToTest"): "GotoTest",
    ("ctrl+t", "editor.action.refactor"): "Refactorings.QuickListPopupAction",
    ("shift+f6", "editor.action.changeAll"): "RenameElement",
    ("shift+f6", "renameFile"): "RenameElement",
    ("cmd+1", "workbench.view.explorer"): "ActivateProjectToolWindow",
    ("cmd+1", "workbench.action.toggleSidebarVisibility"): "ActivateProjectToolWindow",
    ("cmd+3", "workbench.action.toggleSidebarVisibility"): "ActivateFindToolWindow",
    ("cmd+numpad_separator", "workbench.action.openGlobalSettings"): "ShowSettings",
    ("f7", "merge-conflict.next"): "NextDiff",
    ("shift+f7", "merge-conflict.previous"): "PreviousDiff",
    ("ctrl+r", "go.test.previous"): "Run",
    ("ctrl ctrl", "workbench.action.tasks.runTask"): "RunAnything",
}

MODS = ("ctrl", "shift", "alt", "cmd")
KEYS = {
    "back_quote": "`", "minus": "-", "equals": "=", "open_bracket": "[", "close_bracket": "]",
    "back_slash": "\\", "semicolon": ";", "comma": ",", "period": ".", "slash": "/",
    "right_parenthesis": ")", "page_up": "pageup", "page_down": "pagedown", "back_space": "backspace",
    "caps_lock": "capslock", "multiply": "numpad_multiply", "add": "numpad_add",
    "subtract": "numpad_subtract", "decimal": "numpad_decimal", "divide": "numpad_divide",
    "help": "insert",
    # French-PC (AZERTY) digit row: JetBrains records the character, VS Code the key.
    "ampersand": "[Digit1]", "#10000e9": "[Digit2]", "quotedbl": "[Digit3]", "quote": "[Digit4]",
    "left_parenthesis": "[Digit5]",
}


# JetBrains keymaps

def stroke(text, swap):
    out = set()
    for t in text.split():
        t = t if t.startswith("#") else t.lower()
        t = {"control": "ctrl", "meta": "cmd"}.get(t, t)
        if swap and t in ("ctrl", "cmd"):  # macOS keymaps read the defaults with ⌃ and ⌘ swapped
            t = "cmd" if t == "ctrl" else "ctrl"
        out.add(t)
    return frozenset(out)


def shortcut(first, second, swap):
    return (stroke(first, swap),) + ((stroke(second, swap),) if second else ())


def read_keymap(xml_text, swap=False):
    actions = {}
    for a in ET.fromstring(xml_text).findall("action"):
        scs = []
        for k in a.findall("keyboard-shortcut"):
            sc = shortcut(k.get("first-keystroke"), k.get("second-keystroke"), swap)
            if sc not in scs:
                scs.append(sc)
        actions[a.get("id")] = scs
    return actions


def find_ide():
    """The most recent JetBrains IDE app (the one whose lib/ has the built-in keymaps)."""
    apps = []
    for d in APP_DIRS:
        for app in [*d.glob("*.app"), *d.glob("*/*.app")]:  # ~/Applications/JetBrains Toolbox/…
            jar = app / "Contents/lib/intellij.platform.ide.impl.jar"
            if jar.exists():
                apps.append((jar.stat().st_mtime, app / "Contents"))
    if not apps:
        sys.exit("No JetBrains IDE found in /Applications or ~/Applications")
    return max(apps)[1]


def bundled_keymaps(ide):
    """Built-in keymaps: {name: xml bytes}."""
    out = {}
    for jar in sorted(ide.glob("lib/*.jar")):
        try:
            z = zipfile.ZipFile(jar)
        except zipfile.BadZipFile:
            continue
        for name in z.namelist():
            if name.startswith("keymaps/") and name.endswith(".xml"):
                data = z.read(name)
                out[ET.fromstring(data).get("name") or Path(name).stem] = data
    return out


def custom_keymaps():
    """Keymaps in keymaps/: ({name: xml bytes}, name of the one no other is based on)."""
    found = {}
    for f in sorted(KEYMAPS.glob("*.xml")):
        data = f.read_bytes()
        found[ET.fromstring(data).get("name")] = data
    parents = {ET.fromstring(d).get("parent") for d in found.values()}
    tops = [n for n in found if n not in parents]
    if len(tops) != 1:
        sys.exit(f"{KEYMAPS} should hold one keymap (and the custom keymaps it is based on); "
                 f"found {', '.join(tops) or 'none'}: run import-keymap.py")
    return found, tops[0]


def chain(name, sources, plugins):
    """Layers of a keymap, from $default up to `name`, each with its plugin shortcuts."""
    names = []
    while name:
        if name not in sources:
            sys.exit(f'Keymap "{name}" is neither in {KEYMAPS} nor built into the IDE')
        names.insert(0, name)
        name = ET.fromstring(sources[name]).get("parent")
    # macOS keymaps read the IntelliJ defaults with ⌃ and ⌘ swapped.
    swap = len(names) > 1 and names[0] == "$default" and "mac" in names[1].lower()
    layers = []
    for i, n in enumerate(names):
        s = swap and i == 0
        layers.append(with_plugins(read_keymap(sources[n], swap=s), plugins.get(n, []), swap=s))
    return names, layers


def plugin_shortcuts(ide):
    """Shortcuts declared in plugin.xml files: {keymap: [(action, element)]}."""
    out = defaultdict(list)
    for jar in sorted([*ide.glob("lib/*.jar"), *ide.glob("plugins/**/*.jar")]):
        try:
            z = zipfile.ZipFile(jar)
        except zipfile.BadZipFile:
            continue
        for name in z.namelist():
            if not name.endswith(".xml") or name.startswith("keymaps/"):
                continue
            data = z.read(name)
            if b"keyboard-shortcut" not in data:
                continue
            try:
                root = ET.fromstring(re.sub(rb"<\?xml[^>]*\?>", b"", data))
            except ET.ParseError:
                continue
            for el in [*root.iter("action"), *root.iter("reference")]:
                action = el.get("id") if el.tag == "action" else (el.get("ref") or el.get("id"))
                if not action:
                    continue
                for k in el.findall("keyboard-shortcut"):
                    if k.get("first-keystroke"):
                        out[k.get("keymap")].append((action, k))
    return out


def with_plugins(actions, plugins, swap=False):
    out = {a: list(v) for a, v in actions.items()}
    for action, k in plugins:
        lst = out.setdefault(action, [])
        sc = shortcut(k.get("first-keystroke"), k.get("second-keystroke"), swap)
        if k.get("replace-all") == "true":
            lst.clear()
        if k.get("remove") == "true":
            if sc in lst:
                lst.remove(sc)
        elif sc not in lst:
            lst.append(sc)
    return out


def resolve(*layers):
    out = {}
    for layer in layers:
        out.update({a: list(v) for a, v in layer.items()})
    out.setdefault("SearchEverywhere", []).append((frozenset({"shift"}), frozenset({"shift"})))
    return out


# Keys

def vs_stroke(s):
    mods = [m for m in MODS if m in s]
    rest = [t for t in s if t not in MODS]
    if len(rest) != 1:
        return None
    key = KEYS.get(rest[0], rest[0])
    return "+".join(mods + [key])


def vs_key(sc):
    parts = [vs_stroke(s) for s in sc]
    if len(sc) == 2 and sc[0] == sc[1] and len(sc[0]) == 1 and set(sc[0]) <= set(MODS):
        return " ".join([next(iter(sc[0]))] * 2)  # double tap of a modifier
    return None if None in parts else " ".join(parts)


def canon(key):
    """Comparable form of a VS Code key: sorted modifiers, AZERTY digit keys as digits."""
    out = []
    for chord in key.lower().split(" "):
        parts = chord[:-2].split("+") + ["+"] if chord.endswith("++") else chord.split("+")
        k = parts[-1]
        k = {"'": "4"}.get(k, k)
        m = re.fullmatch(r"\[digit(\d)\]", k)
        k = m.group(1) if m else k
        out.append("+".join(sorted(parts[:-1], key=MODS.index) + [k]))
    return " ".join(out)


def by_key(km):
    d = defaultdict(set)
    for action, scs in km.items():
        for sc in scs:
            k = vs_key(sc)
            if k and "insert" not in k:
                d[canon(k)].add(action)
    return d


def keys_of(km, action):
    out = {}
    for sc in km.get(action, []):
        k = vs_key(sc)
        if k and "insert" not in k:
            out.setdefault(canon(k), k)
    return out


# VS Code

def extension_dir(ext_id):
    for base in EXTENSIONS:
        found = sorted(base.glob(ext_id + "-*"))
        if found:
            return found[-1]
    sys.exit(f"{ext_id} is not installed in VS Code")


def other_extension_bindings():
    seen, out = set(), []
    for base in EXTENSIONS:
        for pkg in sorted(base.glob("*/package.json")):
            ext = re.sub(r"-\d.*$", "", pkg.parent.name)  # drop the version
            if ext == EXTENSION_ID or ext in seen:
                continue
            seen.add(ext)
            try:
                kbs = json.loads(pkg.read_text()).get("contributes", {}).get("keybindings", [])
            except (json.JSONDecodeError, UnicodeDecodeError):
                continue
            for b in kbs if isinstance(kbs, list) else [kbs]:
                key = b.get("mac") or b.get("key")
                if key and not b["command"].startswith("-"):
                    out.append((ext, key, b["command"], b.get("when", "")))
    return out


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("-")]
    verbose = "--verbose" in sys.argv[1:]
    output = Path(args[0]) if args else OUTPUT
    ext_dir = extension_dir(EXTENSION_ID)
    ide = find_ide()
    plugins = plugin_shortcuts(ide)
    custom, top = custom_keymaps()
    ext_macos = (ext_dir / "resource/default/Mac/IntelliJ.xml").read_bytes()  # the extension's "macOS"
    sources = {"macOS": ext_macos, **bundled_keymaps(ide), **custom}

    _, stock_layers = chain("Mac OS X 10.5+", sources, plugins)
    stock = resolve(*stock_layers, read_keymap(ext_macos))  # what the extension follows
    names, my_layers = chain(top, sources, plugins)
    mine = resolve(*my_layers)
    print(f"Keymap: {' > '.join(reversed(names))} (built-in keymaps from {ide.parent.name})", file=sys.stderr)
    stock_keys, my_keys = by_key(stock), by_key(mine)

    mapping = defaultdict(set)
    for m in json.loads((ext_dir / "resource/ActionIdCommandMapping.json").read_text()):
        mapping[m["intellij"]].add(m["vscode"])

    # 1. Which JetBrains action each extension binding stands for; unbind the moved ones.
    removed, kept, commands = [], [], defaultdict(list)
    for b in json.loads((ext_dir / "package.json").read_text())["contributes"]["keybindings"]:
        key, cmd, when = b.get("mac") or b.get("key"), b["command"], b.get("when", "")
        if not key or cmd.startswith("-"):
            continue
        ck = canon(key)
        numpad = re.fullmatch(r"(.*)numpad(\d)", ck)
        lookup = numpad.group(1) + numpad.group(2) if numpad else ck
        cands = stock_keys.get(lookup, set())
        action = EXT_ACTION.get((lookup, cmd), "?")
        if action == "?":
            hits = [a for a in cands if cmd in mapping.get(a, ())]
            action = hits[0] if len(hits) == 1 else (next(iter(cands)) if len(cands) == 1 else None)
        if action is None:  # VS Code-only extra: keep it if the keymap leaves that key alone
            keep = my_keys.get(lookup, set()) == stock_keys.get(lookup, set())
        else:
            keep = lookup in keys_of(mine, action) or action == "RunAnything"
            if (cmd, when, b.get("args")) not in commands[action]:
                commands[action].append((cmd, when, b.get("args")))
        (kept if keep else removed).append((key, cmd, action, when))

    # 2. Keymap shortcuts the extension does not give.
    commands.update(EXTRA)
    have = {(canon(k), c) for k, c, *_ in kept}
    added, skipped = [], []
    for action in sorted(mine):
        keys = keys_of(mine, action)
        if not keys:
            continue
        if not commands.get(action):
            skipped.append((action, sorted(keys.values())))
            continue
        for ck, key in sorted(keys.items()):
            for cmd, when, args in commands[action]:
                if (ck, cmd) in have:
                    continue
                if ck == "cmd+enter" and when:
                    when += " && !scmRepository"  # keep ⌘↩ for committing
                added.append((key, cmd, when, args, action))
                have.add((ck, cmd))

    # 3. Other extensions on keys that now run a JetBrains action. Bare keys such as Enter are
    # left alone, and so are bindings that only work outside the editor when the JetBrains
    # ones only work in it.
    taken = defaultdict(list)
    for k, _, w, *_ in added:
        taken[canon(k)].append(w)
    for k, _, _, w in kept:
        taken[canon(k)].append(w)

    def editor_only(w):
        return bool(re.search(r"(^|[^!])editor(Text)?Focus", w or ""))

    others = [(e, k, c) for e, k, c, w in other_extension_bindings()
              if canon(k) in taken and ("+" in k or re.fullmatch(r"f\d+", k.lower()))
              and (canon(k), c) not in have and c not in KEEP_OTHER
              and not ("!editorFocus" in (w or "") and all(editor_only(x) for x in taken[canon(k)]))]

    write(output, removed, added, others)
    print(f"{output}: {len(removed)} extension bindings unbound, {len(added)} added, "
          f"{len(others)} from other extensions unbound, {len(PERSONAL)} personal", file=sys.stderr)
    print(f"{len(skipped)} JetBrains actions have no VS Code command or keep VS Code's own key"
          + (": " + ", ".join(a for a, _ in skipped) if verbose else " (--verbose lists them)"), file=sys.stderr)


def entry(key, command, when="", args=None, note=""):
    d = {"key": key, "command": command}
    if when:
        d["when"] = when
    if args is not None:
        d["args"] = args
    line = "    " + json.dumps(d, ensure_ascii=False) + ","
    return line + (f" // {note}" if note else "")


def write(path, removed, added, others):
    lines = [
        "// Generated by jetbrains/keymap-to-vscode.py from the keymap in jetbrains/keymaps/: do not edit,",
        "// change the keymap in the IDE and run jetbrains/import-keymap.py (or edit PERSONAL in the script).",
        "// The IntelliJ IDEA Keybindings extension gives the stock JetBrains macOS keymap; this file turns it",
        "// into that keymap.",
        "[",
        "    // 1. Extension bindings that the keymap moves or removes",
    ]
    lines += [entry(k, "-" + c, note=a or "") for k, c, a, _ in sorted(removed, key=lambda r: (r[2] or "~", r[0]))]
    lines += ["", "    // 2. Keymap shortcuts"]
    lines += [entry(k, c, w, args, a) for k, c, w, args, a in sorted(added, key=lambda r: (r[4], r[0]))]
    lines += ["", "    // 3. Other extensions on keymap keys"]
    lines += [entry(k, "-" + c, note=e) for e, k, c in sorted(others)]
    lines += ["", "    // 4. Personal additions on keys the keymap leaves free"]
    lines += [entry(p["key"], p["command"], p.get("when", "")) for p in PERSONAL]
    lines[-1] = lines[-1].rstrip(",")
    lines.append("]")
    path.write_text("\n".join(lines) + "\n")


if __name__ == "__main__":
    main()
