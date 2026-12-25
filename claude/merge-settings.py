#!/usr/bin/env python3
"""Print a Claude Code settings.json with the shared settings merged in.

    merge-settings.py <settings.json> <shared.json>

Objects are merged key by key, and any other value of <shared.json> replaces the
one in <settings.json>: {"hooks": {"Stop": [...]}} replaces the Stop hooks and
keeps every other hook and setting. <settings.json> may be missing.

The lists of UNION are the exception: the shared entries are added to the
account's own, so rules an account added stay. A rule removed from <shared.json>
stays in the accounts until removed by hand, which for a deny rule fails safe.
"""

import json
import os
import sys

UNION = {
    ("permissions", "deny"),
    ("permissions", "ask"),
    ("sandbox", "filesystem", "denyRead"),
    ("sandbox", "filesystem", "denyWrite"),
    ("sandbox", "network", "allowedDomains"),
}


def merge(base, shared, path=()):
    for key, value in shared.items():
        here = path + (key,)
        if isinstance(value, dict) and isinstance(base.get(key), dict):
            merge(base[key], value, here)
        elif here in UNION and isinstance(value, list) and isinstance(base.get(key), list):
            base[key] = base[key] + [item for item in value if item not in base[key]]
        else:
            base[key] = value
    return base


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__.strip())
    settings = {}
    if os.path.exists(sys.argv[1]):
        with open(sys.argv[1], encoding="utf-8") as f:
            settings = json.load(f)
    with open(sys.argv[2], encoding="utf-8") as f:
        shared = json.load(f)
    print(json.dumps(merge(settings, shared), indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
