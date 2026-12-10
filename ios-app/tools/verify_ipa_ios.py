#!/usr/bin/env python3
"""Verify an unsigned FogPlay iOS IPA.

The tvOS checker (tools/verify_ipa.py) expects UIDeviceFamily 3 and an
LC_BUILD_VERSION platform of tvOS - this one checks the iOS equivalents:
iPhone/iPad device family, the iOS platform, the embedded WebRTC framework
and the absence of a code signature.
"""
import io
import plistlib
import struct
import subprocess
import sys
import tempfile
import zipfile

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8", errors="replace")

MAGIC_64 = 0xFEEDFACF
PLATFORM_NAMES = {1: "macOS", 2: "iOS", 3: "tvOS", 4: "watchOS", 5: "bridgeOS", 6: "macCatalyst"}


def macho_info(path):
    """Return (cputype, platform_name) from the first Mach-O slice."""
    data = open(path, "rb").read()
    magic = struct.unpack(">I", data[:4])[0]
    if magic in (0xCAFEBABE, 0xBEBAFECA):  # fat
        n = struct.unpack(">I", data[4:8])[0]
        off = 8
        for _ in range(n):
            cpu, _, offset, _, _ = struct.unpack(">iiIII", data[off:off + 20])
            if cpu == 0x0100000C:  # arm64
                return parse_slice(data, offset)
            off += 20
        return parse_slice(data, struct.unpack(">I", data[8 + 4:8 + 8])[0])
    return parse_slice(data, 0)


def parse_slice(data, offset):
    magic = struct.unpack("<I", data[offset:offset + 4])[0]
    cputype = struct.unpack("<i", data[offset + 4:offset + 8])[0]
    ncmds = struct.unpack("<I", data[offset + 16:offset + 20])[0]
    pos = offset + 32
    for _ in range(ncmds):
        cmd, size = struct.unpack("<II", data[pos:pos + 8])
        if cmd == 0x32:  # LC_BUILD_VERSION
            platform = struct.unpack("<I", data[pos + 8:pos + 12])[0]
            return cputype, PLATFORM_NAMES.get(platform, str(platform))
        pos += size
    return cputype, "?"


def main(ipa_path):
    print("=== FogPlay iOS IPA verification:", ipa_path)
    failures = []

    def check(name, ok, detail=""):
        print("  [%s] %s%s" % ("OK" if ok else "FAIL", name, ("  " + detail) if detail else ""))
        if not ok:
            failures.append(name)

    z = zipfile.ZipFile(ipa_path)
    names = z.namelist()
    stripped = [n.rstrip("/") for n in names]
    app = [n for n, s in zip(names, stripped) if s.endswith(".app") and s.count("/") == 1]
    check("Payload/<App>.app present", bool(app), app[0] if app else "")
    if not app:
        return 1
    base = app[0].rstrip("/")

    exe = base + "/FogPlay"
    check("executable present", exe in names)

    info = plistlib.loads(z.read(base + "/Info.plist"))
    family = info.get("UIDeviceFamily", [])
    check("UIDeviceFamily includes 1 (iPhone)", 1 in family, str(family))
    check("bundle id", info.get("CFBundleIdentifier") == "ru.mts.fogplay.ios",
          str(info.get("CFBundleIdentifier")))
    check("MinimumOSVersion >= 17.0",
          tuple(int(x) for x in str(info.get("MinimumOSVersion", "0.0")).split(".")) >= (17,),
          str(info.get("MinimumOSVersion")))

    with tempfile.TemporaryDirectory() as tmp:
        exe_path = tmp + "/FogPlay"
        open(exe_path, "wb").write(z.read(exe))
        cputype, platform = macho_info(exe_path)
        check("executable is arm64", cputype == 0x0100000C, hex(cputype))
        check("LC_BUILD_VERSION platform == iOS", platform == "iOS", platform)

        webrtc = [n for n in names if n.endswith(".framework/WebRTC") or n == base + "/Frameworks/WebRTC.framework/WebRTC"]
        check("WebRTC framework embedded", bool(webrtc), webrtc[0] if webrtc else "")
        if webrtc:
            wpath = tmp + "/WebRTC"
            open(wpath, "wb").write(z.read(webrtc[0]))
            cputype2, platform2 = macho_info(wpath)
            check("WebRTC binary is arm64", cputype2 == 0x0100000C, hex(cputype2))
            check("WebRTC slice is iOS", platform2 == "iOS", platform2)

    sig = [n for n in names if n.startswith(base + "/_CodeSignature/")]
    check("no code signature (unsigned by design)", not sig, str(len(sig)))

    if failures:
        print("\nFAILED:", failures)
        return 1
    print("\nALL CHECKS PASSED")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1]))