#!/usr/bin/env python3
"""Install the Obsidian hotkeys and the Double Shift plugin into every vault.

    install.py [--dry-run]

Obsidian keeps its settings in each vault, so this goes through the vaults Obsidian knows:

  - hotkeys.json: its entries are merged into the vault's; the vault's other hotkeys stay.
    When that changes a hotkey set in the vault, the old file is saved as a backup first;
  - double-shift/: copied into the vault's plugins, and listed as an enabled plugin.

Copies, not links: a vault may be a git repository, or synced to other machines.
"""

import json
import shutil
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
PLUGIN = HERE / "double-shift"
VAULT_LIST = Path.home() / "Library/Application Support/obsidian/obsidian.json"
DRY_RUN = "--dry-run" in sys.argv[1:]


def pretty(path):
    return str(path).replace(str(Path.home()), "~", 1)


def ok(message):
    print(f"  ✓ {message}")


def change(message):
    print(f"  [dry-run] {message}" if DRY_RUN else f"  ✓ {message}")


def write_json(path, data):
    if not DRY_RUN:
        path.write_text(json.dumps(data, indent=2, ensure_ascii=False), encoding="utf-8")


def read_json(path, kind):
    """The file's content (empty if it is missing); an error if it is not a JSON `kind`."""
    if not path.exists():
        return kind()
    data = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(data, kind):
        raise TypeError(f"expected a JSON {kind.__name__}")
    return data


def install_hotkeys(config):
    path = config / "hotkeys.json"
    ours, theirs = read_json(HERE / "hotkeys.json", dict), read_json(path, dict)
    merged = {**theirs, **ours}
    if merged == theirs:
        ok(f"{pretty(path)} has the hotkeys")
        return False
    replaced = [command for command in ours if command in theirs and theirs[command] != ours[command]]
    if replaced:
        backup = path.with_name(f"{path.name}.backup-{time.strftime('%Y%m%d-%H%M%S')}")
        if not DRY_RUN:
            shutil.copy2(path, backup)
        change(f"save {pretty(path)} as {backup.name}: replacing {', '.join(replaced)}")
    write_json(path, merged)
    change(f"add the hotkeys to {pretty(path)}")
    return True


def install_plugin(config):
    plugin_id = read_json(PLUGIN / "manifest.json", dict)["id"]
    dest, enabled_path = config / "plugins" / plugin_id, config / "community-plugins.json"
    enabled = read_json(enabled_path, list)
    stale = [f for f in sorted(PLUGIN.iterdir())
             if not (dest / f.name).exists() or (dest / f.name).read_bytes() != f.read_bytes()]
    if not stale and plugin_id in enabled:
        ok(f"{pretty(dest)} is up to date")
        return False
    if stale:
        if not DRY_RUN:
            dest.mkdir(parents=True, exist_ok=True)
            for f in stale:
                shutil.copyfile(f, dest / f.name)
        change(f"copy the plugin to {pretty(dest)}")
    if plugin_id not in enabled:
        write_json(enabled_path, [*enabled, plugin_id])
        change(f"enable it in {pretty(enabled_path)}")
    return True


def main():
    vaults = read_json(VAULT_LIST, dict).get("vaults", {}).values()
    configs = [c for c in sorted(Path(v["path"]) / ".obsidian" for v in vaults) if c.is_dir()]
    if not configs:
        print("  • skipped: no Obsidian vault (open one, then run ./setup.sh obsidian)")
        return 0
    changed = False
    for config in configs:
        for install in (install_hotkeys, install_plugin):
            try:
                changed = install(config) or changed
            except (OSError, TypeError, ValueError) as error:
                print(f"  ! {pretty(config)}: {error}; left as is", file=sys.stderr)
    if changed:
        print("  • reopen the vaults to load the plugin. If a vault is in Restricted mode, turn on")
        print("    community plugins in its Settings → Community plugins")
    return 0


if __name__ == "__main__":
    sys.exit(main())
