#!/usr/bin/env python3
"""Prove that specific endpoint code is compiled into the IPA.

Why this exists: `verify_ipa.py` checks the bundle is structurally sound,
but it cannot tell whether a source fix actually landed in the binary you
are about to install. After a protocol fix (a missing required query
parameter, a renamed field) you want proof before spending an install cycle
on the device.

Short string literals cannot be grepped: Swift stores strings up to 15
bytes inline in the pointer (small-string optimisation), so `game_id` or
`no_cache` never appear in __cstring. Swift *mangled symbols* do survive in
the Mach-O and encode the full argument labels:

    computers3app7version6gameId6turnIp4page
        == computers(app:version:gameId:turnIp:page:)

The old argument-less computers() would appear as a bare `computersAC...`,
so its absence is just as informative as the new symbol's presence.

Usage:
    python3 tvos-app/tools/check_endpoint_code.py FogPlayTV-unsigned.ipa

Edit REQUIRED_SYMBOLS / REMOVED_SYMBOLS below to check whatever the current
fix is; the demangler and the report stay as they are.
"""
import plistlib
import re
import sys
import zipfile

# (label, mangled substring) - the code that MUST be in the binary.
REQUIRED_SYMBOLS = [
    ("computers(app:version:gameId:turnIp:page:)", "computers3app7version"),
    ("computerAuto(app:version:gameId:noCache:turnIp:)", "computerAuto3app7version"),
    ("config(app:)", "config3app"),
    ("APIClient.applyIdentity (adds app/version to every request)", "applyIdentity"),
    ("APIClientIdentity", "APIClientIdentity"),
]

# Mangled substrings that MUST be gone (the buggy variant).
REMOVED_SYMBOLS = [
    ("computers() with no arguments", r"computersAC"),
]

# Endpoint paths that must be present.
REQUIRED_PATHS = [
    "api/content/computer/",
    "api/content/computer-auto/",
    "api/order/create/",
    "api/content/games/",
]


def demangle(label: str) -> str:
    """Decode the `3app7version6gameId` length-prefixed argument-label list."""
    out, i = [], 0
    while i < len(label):
        m = re.match(r"(\d+)", label[i:])
        if not m:
            break
        n = int(m.group(1))
        i += len(m.group(1))
        out.append(label[i:i + n])
        i += n
    return ":".join(out)


def main() -> int:
    ipa = sys.argv[1] if len(sys.argv) > 1 else "FogPlayTV-unsigned.ipa"
    print(f"IPA: {ipa}")

    z = zipfile.ZipFile(ipa)
    app = next(n for n in z.namelist() if n.startswith("Payload/") and n.endswith(".app/"))
    appdir = app.rstrip("/")
    plist = plistlib.loads(z.read(appdir + "/Info.plist"))
    data = z.read(appdir + "/" + plist["CFBundleExecutable"])

    chunks = re.findall(rb"[\x20-\x7e]{6,}", data)
    strings = [c.decode("ascii", "replace") for c in chunks]

    print("\n=== Swift symbols found for these endpoints ===")
    for s in sorted({s for s in strings if re.search(r"(computers|computerAuto|config)\d", s)}):
        m = re.search(r"(computers|computerAuto|config)((?:\d[a-zA-Z]+)+)", s)
        print(f"   {m.group(1)}({demangle(m.group(2))})" if m else f"   {s}")

    fails = []

    def check(cond, ok, detail=""):
        print(("  [OK]   " if ok else "  [FAIL] ") + cond + (" - " + detail if detail else ""))
        if not ok:
            fails.append(cond)

    print("\n=== Required code present ===")
    for label, needle in REQUIRED_SYMBOLS:
        check(label, any(needle in s for s in strings))

    print("\n=== Buggy variant removed ===")
    for label, pattern in REMOVED_SYMBOLS:
        hit = next((s for s in strings if re.search(pattern, s)), None)
        check(f"{label} gone", hit is None, hit or "not found")

    print("\n=== Endpoint paths present ===")
    for p in REQUIRED_PATHS:
        check(p, any(p in s for s in strings))

    print()
    if fails:
        print("FAILED:", fails)
        return 1
    print("ENDPOINT CODE CONFIRMED: the rebuilt IPA contains the fixed endpoint code")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())