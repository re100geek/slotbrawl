#!/usr/bin/env python3
"""SLOTBRAWL 서버 코드를 Roblox 없이(모형 런타임) 실행해 실제 흐름을 검증한다.

사용법: python3 tools/sim/run.py
"""

import os
import sys

from lupa import LuaRuntime

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SIM = os.path.join(ROOT, "tools", "sim")
SRC = os.path.join(ROOT, "src")

SERVICES = ("ReplicatedStorage", "ServerScriptService")


def collect_files():
    entries = []
    for service in SERVICES:
        base = os.path.join(SRC, service)
        for dirpath, _, filenames in os.walk(base):
            for name in sorted(filenames):
                if not name.endswith(".lua"):
                    continue
                full = os.path.join(dirpath, name)
                rel = os.path.relpath(full, SRC).replace(os.sep, "/")
                entries.append({"rel": rel})
    entries.sort(key=lambda e: e["rel"])
    return entries


def main():
    os.chdir(ROOT)
    lua = LuaRuntime(unpack_returned_tuples=True)
    with open(os.path.join(SIM, "mock_roblox.lua"), encoding="utf-8") as fh:
        lua.execute(fh.read())

    lua.globals().FILE_LIST = "\n".join(e["rel"] for e in collect_files())
    with open(os.path.join(SIM, "build_tree.lua"), encoding="utf-8") as fh:
        lua.execute(fh.read())

    with open(os.path.join(SIM, "scenario.lua"), encoding="utf-8") as fh:
        scenario = fh.read()
    try:
        lua.execute(scenario)
    except Exception as exc:  # noqa: BLE001
        print("\nSIMULATION ERROR:", exc)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
