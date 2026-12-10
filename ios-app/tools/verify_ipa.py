#!/usr/bin/env python3
"""Verify an unsigned tvOS IPA: structure, Mach-O arch/platform, Info.plist,
embedded WebRTC framework and its rpath. Stdlib only (zipfile, plistlib,
struct) - runs on Windows, macOS and Linux, no tools to install.

Usage:
    python3 tvos-app/tools/verify_ipa.py path/to/FogPlayTV-unsigned.ipa

Why this exists: an IPA is a zip, so "it built" is not evidence that the
bundle is installable. This checks the things that actually matter before
you sign it on a Mac: the app is arm64/tvOS, the deployment target, the
rpath that lets it find the embedded WebRTC, and that the real adapter is
linked in (RTCPeerConnection symbols) rather than the stub.
"""

import plistlib
import struct
import sys
import zipfile

MH_MAGIC_64 = 0xFEEDFACF
CPU_TYPE_ARM64 = 0x0100000C
PLATFORM_NAMES = {1: "macOS", 2: "iOS", 3: "tvOS", 4: "watchOS", 5: "bridgeOS", 6: "MacCatalyst"}
LC_BUILD_VERSION = 0x32
LC_RPATH = 0x1C | 0x80000000
LC_VERSION_MIN_TVOS = 0x2F

fails = []


def check(cond, ok, detail=""):
    print(("  [OK]   " if ok else "  [FAIL] ") + cond + (" - " + detail if detail else ""))
    if not ok:
        fails.append(cond)


def version_str(v):
    return f"{v >> 16}.{(v >> 8) & 0xff}.{v & 0xff}"


def parse_load_commands(data, on_command):
    ncmds, = struct.unpack_from("<I", data, 16)
    off = 32
    for _ in range(ncmds):
        cmd, cmdsize = struct.unpack_from("<II", data, off)
        on_command(cmd, cmdsize, off)
        off += cmdsize


def main():
    ipa = sys.argv[1] if len(sys.argv) > 1 else "FogPlayTV-unsigned.ipa"
    print(f"IPA: {ipa}")

    print("\n=== 1. ZIP / IPA structure ===")
    z = zipfile.ZipFile(ipa)
    names = z.namelist()
    print(f"  entries: {len(names)}")
    app = next((n for n in names if n.startswith("Payload/") and n.endswith(".app/")), None)
    check("Payload/<App>.app present", app is not None, app or "")
    appdir = app.rstrip("/")

    info = next((n for n in names if n == appdir + "/Info.plist"), None)
    check("Info.plist present", info is not None, info or "")
    plist = plistlib.loads(z.read(info))

    exe_path = f"{appdir}/{plist['CFBundleExecutable']}"
    check("CFBundleExecutable file present", exe_path in names, exe_path)
    wbin = next((n for n in names if n == appdir + "/Frameworks/WebRTC.framework/WebRTC"), None)
    check("WebRTC.framework embedded", wbin is not None, wbin or "missing")

    print("\n=== 2. Info.plist keys ===")
    for key in ("CFBundleIdentifier", "CFBundleName", "CFBundleDisplayName",
                "CFBundleShortVersionString", "CFBundleVersion",
                "CFBundleExecutable", "MinimumOSVersion", "UIDeviceFamily"):
        print(f"  {key} = {plist.get(key)!r}")
    check("CFBundleIdentifier", bool(plist.get("CFBundleIdentifier")), plist.get("CFBundleIdentifier"))
    check("CFBundleShortVersionString present", bool(plist.get("CFBundleShortVersionString")))
    check("CFBundleVersion present", bool(plist.get("CFBundleVersion")))
    check("MinimumOSVersion == 17.0", plist.get("MinimumOSVersion") == "17.0",
          str(plist.get("MinimumOSVersion")))
    fam = plist.get("UIDeviceFamily")
    check("UIDeviceFamily includes 3 (Apple TV)", isinstance(fam, list) and 3 in fam, str(fam))

    print("\n=== 3. Mach-O header of the app executable ===")
    data = z.read(exe_path)
    magic, cputype, cpusubtype, filetype = struct.unpack_from("<IIII", data, 0)
    check("MH_MAGIC_64", magic == MH_MAGIC_64, hex(magic))
    check("CPU_TYPE_ARM64", cputype == CPU_TYPE_ARM64, hex(cputype))
    check("MH_EXECUTE (filetype 2)", filetype == 2, str(filetype))
    print(f"  cputype={hex(cputype)} filetype={filetype} size={len(data)}")

    platform = minos = sdk = None
    rpaths = []

    def scan(cmd, cmdsize, off):
        nonlocal platform, minos, sdk
        if cmd == LC_BUILD_VERSION:
            # build_version_command { cmd, cmdsize, platform, minos, sdk, ntools }
            platform, minos, sdk = struct.unpack_from("<III", data, off + 8)
        elif cmd == LC_VERSION_MIN_TVOS:
            _, m, s = struct.unpack_from("<III", data, off + 8)
            platform, minos, sdk = 3, m, s
        elif cmd == LC_RPATH:
            path_off, = struct.unpack_from("<I", data, off + 8)
            end = data.index(b"\0", off + path_off)
            rpaths.append(data[off + path_off:end].decode())

    parse_load_commands(data, scan)
    check("LC_BUILD_VERSION platform == tvOS", platform == 3,
          PLATFORM_NAMES.get(platform, str(platform)))
    if minos is not None:
        print(f"  platform={PLATFORM_NAMES.get(platform, platform)} "
              f"minos={version_str(minos)} sdk={version_str(sdk)}")
    check("rpath @executable_path/Frameworks", "@executable_path/Frameworks" in rpaths,
          str(rpaths))

    print("\n=== 3b. Binary really links WebRTC (not the stub) ===")
    needle = b"@rpath/WebRTC.framework/WebRTC"
    check("LC_LOAD_DYLIB @rpath/WebRTC.framework", needle in data,
          "load command present" if needle in data else "no WebRTC dylib load command")
    sym = b"_OBJC_CLASS_$_RTCPeerConnection"
    check("references RTCPeerConnection symbols", sym in data,
          "symbol table entry present" if sym in data else "no RTCPeerConnection symbol")

    print("\n=== 4. Embedded WebRTC.framework ===")
    if wbin:
        wdata = z.read(wbin)
        wmagic, wcpu = struct.unpack_from("<II", wdata, 0)
        print(f"  WebRTC binary: magic={hex(wmagic)} cputype={hex(wcpu)} size={len(wdata)}")
        check("WebRTC binary is arm64 Mach-O", wmagic == MH_MAGIC_64 and wcpu == CPU_TYPE_ARM64)
        wplatform = []

        def wscan(cmd, cmdsize, off):
            if cmd == LC_BUILD_VERSION:
                wplatform.append(struct.unpack_from("<I", wdata, off + 8)[0])

        parse_load_commands(wdata, wscan)
        check("WebRTC slice is tvOS", wplatform[:1] == [3],
              PLATFORM_NAMES.get(wplatform[0], str(wplatform[0])) if wplatform else "no LC_BUILD_VERSION")
    else:
        check("WebRTC.framework/WebRTC binary", False, "not found")

    print("\n=== 5. Code signature state ===")
    cs = [n for n in names if n.endswith("_CodeSignature/CodeResources")]
    print(f"  CodeSignature entries: {cs if cs else 'none (unsigned, as intended)'}")
    check("no code signature (unsigned by design)", not cs)

    print("\n" + ("ALL CHECKS PASSED" if not fails else f"FAILED: {fails}"))
    return 1 if fails else 0


if __name__ == "__main__":
    raise SystemExit(main())