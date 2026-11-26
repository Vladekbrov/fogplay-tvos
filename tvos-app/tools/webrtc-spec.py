#!/usr/bin/env python3
"""Генерирует `project.webrtc.yml` — вариант `project.yml` с реальным
GoogleWebRTC.xcframework.

Базовая `project.yml` намеренно не ссылается на фреймворк: без него приложение
компилируется с заглушкой `StubRTCClient` (так работает CI по умолчанию и
локальная разработка без xcframework). Этот скрипт добавляет зависимость от
фреймворка, чтобы можно было проверить компиляцию настоящего адаптера
`WebRTCClient.swift`.

Использование:
    python3 tools/webrtc-spec.py            # пишет project.webrtc.yml
    xcodegen generate --spec project.webrtc.yml
"""

import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SOURCE = ROOT / "project.yml"
TARGET = ROOT / "project.webrtc.yml"

# Точка вставки: сразу после зависимости от пакета FogPlayNet.
ANCHOR = """      - package: FogPlay
        product: FogPlayNet
"""

FRAMEWORK_DEP = """      - framework: Frameworks/WebRTC.xcframework
        embed: true
        codeSignOnCopy: false
"""


def main() -> int:
    if not SOURCE.is_file():
        print(f"webrtc-spec: {SOURCE} not found", file=sys.stderr)
        return 1

    text = SOURCE.read_text(encoding="utf-8")
    if ANCHOR not in text:
        print("webrtc-spec: anchor (FogPlayNet package dependency) not found in project.yml",
              file=sys.stderr)
        return 1
    if text.count(ANCHOR) != 1:
        print("webrtc-spec: anchor is not unique in project.yml", file=sys.stderr)
        return 1

    text = text.replace(ANCHOR, ANCHOR + FRAMEWORK_DEP)
    TARGET.write_text(text, encoding="utf-8")
    print(f"webrtc-spec: wrote {TARGET.name} with the WebRTC.xcframework dependency")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())