#!/usr/bin/env python3
"""src/ 아래 모든 .lua 파일을 Lua 런타임(lupa)으로 파싱해 문법 오류를 찾는다.

Roblox Luau 는 Lua 5.1 상위집합이므로, Lua 파서를 통과하면 최소한
"토큰/블록 구조가 깨진 파일"은 아니다. Roblox 전용 API 존재 여부는 검사하지 않는다.
"""

import glob
import os
import sys

from lupa import LuaRuntime

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

lua = LuaRuntime(unpack_returned_tuples=True)
CHECK = lua.eval(
    """
    function(src, name)
        local f, err = load(src, name)
        if f then
            return true, ""
        end
        return false, tostring(err)
    end
    """
)

files = sorted(glob.glob(os.path.join(ROOT, "src", "**", "*.lua"), recursive=True))
if not files:
    print("no lua files found")
    sys.exit(1)

failures = []
total_lines = 0
for path in files:
    with open(path, "r", encoding="utf-8") as fh:
        source = fh.read()
    total_lines += len(source.splitlines())
    rel = os.path.relpath(path, ROOT)
    ok, err = CHECK(source, "@" + rel)
    if not ok:
        failures.append((rel, err))
        print("FAIL %s\n     %s" % (rel, err))
    else:
        print("ok   %-58s %4d lines" % (rel, len(source.splitlines())))

print("-" * 72)
print("%d files, %d lines" % (len(files), total_lines))
if failures:
    print("SYNTAX ERRORS: %d" % len(failures))
    sys.exit(1)
print("ALL LUA FILES PARSE OK")
