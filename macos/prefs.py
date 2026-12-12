#!/usr/bin/env python3
"""Save and restore an app's settings (its `defaults` domain) without machine noise.

    prefs.py save  <domain> <file.plist>   write the app's settings to <file.plist>
    prefs.py check <domain> <file.plist>   exit 0 if already applied, 3 if not
    prefs.py apply <domain> <file.plist>   merge <file.plist> into the app's settings

`save` drops what is specific to one machine or one moment: window positions, update
check dates, crash-reporting IDs, cached window state. `apply` only sets the keys found
in the file and leaves every other key alone. Quit the app before `apply`, otherwise it
may overwrite the change when it quits.
"""

import plistlib
import subprocess
import sys
import tempfile

# Keys (or key prefixes) never saved.
NOISE = (
    "NSWindow Frame",
    "NSNavPanel",
    "NSOSPLastRootDirectory",
    "NSStatusItem",
    "MSAppCenter",
    "SUHasLaunchedBefore",
    "SULastCheckTime",
    "SUUpdateGroupIdentifier",
    "SUUpdateRelaunchingMarker",
    "SUFeedURL",
    "SUSendProfileInfo",
    "EncodedWindowManager",
    "searchDiscovery.",
)


def read_domain(domain):
    out = subprocess.run(
        ["defaults", "export", domain, "-"], check=True, capture_output=True
    ).stdout
    return plistlib.loads(out)


def main(argv):
    if len(argv) != 4 or argv[1] not in ("save", "check", "apply"):
        sys.stderr.write(__doc__)
        return 2
    action, domain, path = argv[1:]
    current = read_domain(domain)

    if action == "save":
        if not current:
            sys.stderr.write(f"{domain}: no settings found (is the app sandboxed?)\n")
            return 1
        kept = {k: v for k, v in current.items() if not k.startswith(NOISE)}
        with open(path, "wb") as f:
            plistlib.dump(kept, f, sort_keys=True)
        print(f"{domain}: saved {len(kept)} settings to {path} ({len(current) - len(kept)} skipped)")
        return 0

    with open(path, "rb") as f:
        wanted = plistlib.load(f)
    changed = sorted(k for k, v in wanted.items() if current.get(k) != v)
    if not changed:
        return 0
    if action == "check":
        print(f"{domain}: {len(changed)} settings differ")
        return 3

    current.update(wanted)
    with tempfile.NamedTemporaryFile(suffix=".plist") as tmp:
        plistlib.dump(current, tmp)
        tmp.flush()
        subprocess.run(["defaults", "import", domain, tmp.name], check=True)
    print(f"{domain}: applied {len(changed)} settings")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
