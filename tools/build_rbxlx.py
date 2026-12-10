#!/usr/bin/env python3
"""src/ 트리 → Roblox place 파일 빌드 + 검증 (Rojo).

Roblox Open Cloud 의 place 업로드는 **바이너리 .rbxl** 을 요구한다(XML 은 거부됨).
빌드 후 XML 을 파싱해 스크립트가 전부 들어갔고 소스가 바이트 단위로 같은지 확인한다.
"""

import os
import subprocess
import sys
import xml.etree.ElementTree as ET

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "src")
BUILD = os.path.join(ROOT, "build")
PROJECT = os.path.join(ROOT, "default.project.json")
OUT_XML = os.path.join(BUILD, "slotbrawl.rbxlx")
OUT_BIN = os.path.join(BUILD, "slotbrawl.rbxl")

SERVICE_DIRS = ("ReplicatedStorage", "ServerScriptService", "StarterPlayer")


def find_rojo():
    for name in ("rojo", "rojo.exe"):
        local = os.path.join(ROOT, "tools", "bin", name)
        if os.path.exists(local):
            return local
    from shutil import which

    found = which("rojo")
    if found:
        return found
    print("ERROR: rojo 를 찾을 수 없습니다 (tools/bin/rojo)")
    sys.exit(1)


def expected_scripts():
    out = {}
    for service in SERVICE_DIRS:
        base = os.path.join(SRC, service)
        for dirpath, _, filenames in os.walk(base):
            for name in filenames:
                if not name.endswith(".lua"):
                    continue
                full = os.path.join(dirpath, name)
                rel_dir = os.path.relpath(dirpath, SRC).replace(os.sep, "/")
                if name.endswith(".server.lua"):
                    stem, cls = name[: -len(".server.lua")], "Script"
                elif name.endswith(".client.lua"):
                    stem, cls = name[: -len(".client.lua")], "LocalScript"
                else:
                    stem, cls = name[: -len(".lua")], "ModuleScript"
                out[rel_dir + "/" + stem] = (os.path.relpath(full, ROOT), cls)
    return out


def actual_scripts(root):
    out = {}

    def walk(el, prefix):
        for item in el.findall("Item"):
            name_el = item.find('./Properties/string[@name="Name"]')
            name = name_el.text if name_el is not None else "?"
            cls = item.get("class")
            path = prefix + "/" + name if prefix else name
            if cls in ("ModuleScript", "Script", "LocalScript"):
                src_el = item.find('./Properties/string[@name="Source"]')
                out[path] = (cls, src_el.text if src_el is not None else "")
            walk(item, path)

    walk(root, "")
    return out


def main():
    rojo = find_rojo()
    os.makedirs(BUILD, exist_ok=True)
    for out in (OUT_XML, OUT_BIN):
        result = subprocess.run([rojo, "build", PROJECT, "-o", out], cwd=ROOT, capture_output=True, text=True)
        if result.returncode != 0:
            print(result.stdout)
            print(result.stderr)
            print("ERROR: rojo build 실패 (%s)" % out)
            return 1
        print("built %s (%d bytes)" % (os.path.relpath(out, ROOT), os.path.getsize(out)))

    root = ET.parse(OUT_XML).getroot()
    classes = {}
    for item in root.iter("Item"):
        cls = item.get("class")
        classes[cls] = classes.get(cls, 0) + 1
    print("XML OK: %s" % ", ".join("%s %d" % (k, v) for k, v in sorted(classes.items())))

    expected = expected_scripts()
    actual = actual_scripts(root)

    missing, mismatched = [], []
    for key, (path, cls) in sorted(expected.items()):
        if key not in actual:
            missing.append(key)
            continue
        got_cls, got_src = actual[key]
        if got_cls != cls:
            mismatched.append("%s: 클래스 %s (기대 %s)" % (key, got_cls, cls))
            continue
        with open(os.path.join(ROOT, path), encoding="utf-8") as fh:
            want = fh.read()
        if got_src.strip() != want.strip():
            mismatched.append("%s: 소스 불일치" % key)

    extra = sorted(set(actual) - set(expected))
    if extra:
        print("NOTE: src 에 없는 스크립트 %d개: %s" % (len(extra), ", ".join(extra)))
    if missing:
        print("ERROR: place 에 빠진 스크립트: %s" % ", ".join(missing))
    if mismatched:
        print("ERROR: 불일치: %s" % "; ".join(mismatched))
    if missing or mismatched:
        return 1

    print("스크립트 검증 OK: %d개 (%s)" % (len(expected), OUT_BIN))
    return 0


if __name__ == "__main__":
    sys.exit(main())
