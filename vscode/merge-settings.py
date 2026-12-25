#!/usr/bin/env python3
"""Print VS Code settings with overrides on top, for VSCodium.

    merge-settings.py <settings.json> <overrides.json>

Each top-level key of <overrides.json> replaces the same key of <settings.json>.
Both files may use the comments and trailing commas VS Code allows.
"""

import json
import re
import sys
from pathlib import Path


def read_jsonc(path):
    text = Path(path).read_text(encoding="utf-8")
    text = re.sub(r"^\s*//.*$", "", text, flags=re.MULTILINE)  # whole-line comments
    text = re.sub(r",(\s*[}\]])", r"\1", text)  # trailing commas
    return json.loads(text)


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__.strip())
    settings = read_jsonc(sys.argv[1])
    settings.update(read_jsonc(sys.argv[2]))
    print("// Written by setup.sh from vscode/settings.json and vscode/vscodium-settings.json in the")
    print("// dotfiles: change those, then run ./setup.sh links. Changes made here are overwritten.")
    print(json.dumps(settings, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
