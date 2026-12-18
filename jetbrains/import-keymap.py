#!/usr/bin/env python3
"""Copy the JetBrains keymap in use on this Mac into keymaps/, then regenerate VS Code's.

    import-keymap.py           import, then run keymap-to-vscode.py
    import-keymap.py --list    show each IDE's active keymap, change nothing

Looks at every JetBrains IDE configuration (IntelliJ IDEA, PyCharm… in
~/Library/Application Support/JetBrains, Android Studio in ~/Library/Application
Support/Google) and takes the active keymap of the one changed most recently. A custom
keymap is copied with the custom keymaps it is based on, replacing what keymaps/ held.
A built-in keymap (such as "macOS") has no file to copy: the script says so and stops.
"""

import shutil
import subprocess
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

HERE = Path(__file__).resolve().parent
KEYMAPS = HERE / "keymaps"
SUPPORT = Path.home() / "Library/Application Support"
CONFIG_GLOBS = ["JetBrains/*", "Google/AndroidStudio*"]


def active_keymap(config):
    """Name of the active keymap in an IDE configuration folder, or None."""
    for f in (config / "options/mac/keymap.xml", config / "options/keymap.xml"):
        if f.exists():
            el = ET.parse(f).getroot().find(".//active_keymap")
            if el is not None:
                return el.get("name"), f
    return None, None


def custom_files(config):
    """Custom keymaps of an IDE configuration: {name: path}."""
    out = {}
    for f in sorted((config / "keymaps").glob("*.xml")):
        try:
            out[ET.parse(f).getroot().get("name")] = f
        except ET.ParseError:
            continue
    return out


def scan():
    found = []
    for pattern in CONFIG_GLOBS:
        for config in sorted(SUPPORT.glob(pattern)):
            name, option = active_keymap(config)
            if not name:
                continue
            customs = custom_files(config)
            # Newest of: the keymap file, or the choice of keymap.
            stamp = max(p.stat().st_mtime for p in [option, *([customs[name]] if name in customs else [])])
            found.append({"config": config, "name": name, "customs": customs, "stamp": stamp})
    return found


def with_parents(name, customs):
    """The keymap and the custom keymaps it is based on: [path, ...]."""
    paths = []
    while name in customs:
        paths.append(customs[name])
        name = ET.parse(customs[name]).getroot().get("parent")
    return paths


def main():
    listing = "--list" in sys.argv[1:]
    found = scan()
    if not found:
        sys.exit(f"No JetBrains IDE configuration with a keymap in {SUPPORT}/JetBrains or {SUPPORT}/Google")
    found.sort(key=lambda f: f["stamp"], reverse=True)
    for f in found:
        kind = "custom" if f["name"] in f["customs"] else "built-in"
        print(f"{f['config'].name}: {f['name']} ({kind})", file=sys.stderr)
    if listing:
        return

    newest = found[0]
    paths = with_parents(newest["name"], newest["customs"])
    if not paths:
        sys.exit(f'{newest["config"].name} uses the built-in keymap "{newest["name"]}": there is no file to '
                 "import. VS Code's IntelliJ IDEA Keybindings extension already follows the built-in macOS "
                 "keymap; to import changes, make a copy of it in the IDE (Settings › Keymap › Duplicate).")

    KEYMAPS.mkdir(exist_ok=True)
    wanted = {p.name for p in paths}
    for old in KEYMAPS.glob("*.xml"):
        if old.name not in wanted:
            print(f"Removing {old.relative_to(HERE.parent)}", file=sys.stderr)
            old.unlink()
    for p in paths:
        dest = KEYMAPS / p.name
        same = dest.exists() and dest.read_bytes() == p.read_bytes()
        shutil.copyfile(p, dest)
        print(f"{'Unchanged' if same else 'Imported'} {dest.relative_to(HERE.parent)} "
              f"from {newest['config'].name}", file=sys.stderr)

    subprocess.run([sys.executable, str(HERE / "keymap-to-vscode.py")], check=True)


if __name__ == "__main__":
    main()
