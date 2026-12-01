#!/usr/bin/env python3
"""Design-rules checker for the new tvOS app (tvos-app-v2).

Encodes the greppable subset of the tvOS design guidelines installed as
skills in this environment (tvos-design / liquid-glass):

  DS-01 (DISTANCE-01)  no caption2/footnote typography in UI files - too
                       small for a 10-foot screen
  DS-02 (DISTANCE-01)  no hardcoded font size below 20pt in UI files
  DS-03 (liquid-glass) every `glassEffect(` use must live in a file that
                       has a `#available(tvOS 26` guard (compile-safe
                       fallback)
  DS-04 (DISTANCE-06)  catalog grids use the design-system spacing token
                       instead of magic numbers
  DS-05 (layout)       no ZStack of full-screen background views - it
                       inflates the layout and pushes content off screen
                       (the bug the user reported as "menu in a frame")

Exit code 0 = clean, 1 = violations (prints each with file:line).
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]          # repo root
APP = ROOT / "tvos-app-v2" / "FogPlayTV"
UI_DIRS = [APP / "Screens", APP / "App", APP / "Design", APP / "Input"]

SMALL_FONTS = (".font(.caption2)", ".font(.footnote)")
MIN_PT = 20

violations = []


def check_files():
    files = []
    for d in UI_DIRS:
        if d.exists():
            files.extend(sorted(d.rglob("*.swift")))
    for path in files:
        rel = path.relative_to(ROOT).as_posix()
        text = path.read_text(encoding="utf-8")
        lines = text.splitlines()
        has_guard = "#available(tvOS 26" in text or "#available(iOS 26" in text
        in_design = str(path.parent).endswith("Design")

        for i, line in enumerate(lines, 1):
            stripped = line.strip()

            # DS-01: typography too small for 10-foot viewing
            for token in SMALL_FONTS:
                if token in stripped:
                    violations.append(
                        f"DS-01 {rel}:{i}: {token} - too small for 10-foot UI "
                        f"(use Theme.cardSubtitle/.secondary)")

            # DS-02: hardcoded point size below the minimum
            m = re.search(r"\.font\(\.system\(size:\s*([0-9.]+)", stripped)
            if m:
                size = float(m.group(1))
                if size < MIN_PT:
                    violations.append(
                        f"DS-02 {rel}:{i}: hardcoded font size {size}pt < "
                        f"{MIN_PT}pt - use Theme.* typography")

            # DS-03: glassEffect must be compile-guarded
            if "glassEffect(" in stripped and not has_guard and not in_design:
                violations.append(
                    f"DS-03 {rel}:{i}: glassEffect without a "
                    f"#available(tvOS 26, *) guard in this file")

            # DS-04: magic grid spacing instead of the design token
            if "GridItem(.flexible(), spacing:" in stripped:
                m2 = re.search(r"spacing:\s*([0-9.]+)", stripped)
                if m2 and float(m2.group(1)) != 28:
                    violations.append(
                        f"DS-04 {rel}:{i}: grid spacing {m2.group(1)} != "
                        f"Theme.gridSpacing (28)")

            # DS-05: a ZStack of full-screen background views inflates the
            # layout and pushes content off the top of the screen.
            if stripped.startswith("ZStack {") and i + 1 < len(lines):
                nxt = lines[i].strip()
                if nxt.startswith("AppBackground()") and "ignoresSafeArea" in "\n".join(lines[i:i + 6]):
                    violations.append(
                        f"DS-05 {rel}:{i}: ZStack around a full-screen "
                        f"AppBackground inflates the layout - apply the "
                        f"background with .background { AppBackground() }")


def main() -> int:
    if not APP.exists():
        print(f"app sources not found at {APP}")
        return 1
    check_files()
    if violations:
        print(f"DESIGN RULES: {len(violations)} violation(s)\n")
        for v in violations:
            print("  " + v)
        return 1
    print("DESIGN RULES: OK (tvOS HIG checks passed)")
    return 0


if __name__ == "__main__":
    sys.exit(main())