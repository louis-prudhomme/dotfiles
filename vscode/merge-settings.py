#!/usr/bin/env python3
"""Print VS Code settings adapted to this Mac, for setup.sh.

    merge-settings.py <settings.json>                    VS Code
    merge-settings.py <settings.json> <overrides.json>   VSCodium

Each top-level key of <overrides.json> replaces the same key of <settings.json>.
Both files may use the comments and trailing commas VS Code allows.

VS Code and the Claude extension take these paths literally (no ~ or $HOME), so the
files hold those of one Mac. Here its home folder becomes this Mac's, and a
CLAUDE_CONFIG_DIR whose folder does not exist is left out: Claude then uses ~/.claude.

Without <overrides.json>, prints nothing when the settings suit this Mac as they are.
"""

import json
import re
import sys
from pathlib import Path

# The home folder written in the settings files
WRITTEN_HOME = "/Users/louisprudhomme"


def read_jsonc(path):
    text = Path(path).read_text(encoding="utf-8")
    # Strings are matched first and kept, so a // or a comma inside one is left alone.
    string = r'("(?:\\.|[^"\\])*")'
    text = re.sub(string + r"|//[^\n]*|/\*.*?\*/", lambda m: m[1] or "", text, flags=re.DOTALL)  # comments
    text = re.sub(string + r"|,(?=\s*[}\]])", lambda m: m[1] or "", text)  # trailing commas
    return json.loads(text)


def with_home(value, home):
    if isinstance(value, dict):
        return {key: with_home(item, home) for key, item in value.items()}
    if isinstance(value, list):
        return [with_home(item, home) for item in value]
    if isinstance(value, str):
        return re.sub(re.escape(WRITTEN_HOME) + r"(?=/|$)", lambda _: home, value)
    return value


def adapt(settings):
    settings = with_home(settings, str(Path.home()))

    def missing(name, value):
        return name == "CLAUDE_CONFIG_DIR" and not Path(value).is_dir()

    extension, terminal = "claudeCode.environmentVariables", "terminal.integrated.env.osx"
    if extension in settings:
        settings[extension] = [v for v in settings[extension] if not missing(v["name"], v["value"])]
    if terminal in settings:
        settings[terminal] = {k: v for k, v in settings[terminal].items() if not missing(k, v)}
    return settings


def main():
    if len(sys.argv) not in (2, 3):
        sys.exit(__doc__.strip())
    settings = read_jsonc(sys.argv[1])
    sources = "vscode/settings.json"
    if len(sys.argv) == 3:
        settings.update(read_jsonc(sys.argv[2]))
        sources += " and vscode/vscodium-settings.json"
    adapted = adapt(settings)
    if len(sys.argv) == 2 and adapted == settings:
        return
    print(f"// Written by setup.sh from {sources} in the")
    print("// dotfiles: change those, then run ./setup.sh links. Changes made here are overwritten.")
    print(json.dumps(adapted, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
