#!/usr/bin/env python3
"""SLOTBRAWL HUD 레이아웃을 Roblox 없이 계산해 검사한다(슬롯 잠금 S31: 390px 비겹침·히트박스 >= 36px 포함).

사용법: python3 tools/sim/run_client.py
"""

import os
import sys

from lupa import LuaRuntime

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SIM = os.path.join(ROOT, "tools", "sim")


def main():
    os.chdir(ROOT)
    lua = LuaRuntime(unpack_returned_tuples=True)
    with open(os.path.join(SIM, "mock_roblox.lua"), encoding="utf-8") as fh:
        lua.execute(fh.read())

    with open(os.path.join(SIM, "client_check.lua"), encoding="utf-8") as fh:
        script = fh.read()
    try:
        lua.execute(script)
    except Exception as exc:  # noqa: BLE001
        print("\nCLIENT CHECK ERROR:", exc)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
