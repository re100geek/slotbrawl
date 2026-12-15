#!/usr/bin/env python3
"""문서 검사 — 문서가 코드와 어긋나는지 세 가지로 본다.

  P  문서가 가리키는 저장소 안 상대 경로가 실제로 있는가
  C  문서에 적힌 검사 개수가 지금 실행 결과와 같은가 (낡은 하드코딩 숫자)
  S  채점 척도가 100점 하나인가 (10점제가 남아 있으면 같은 작업이 문서마다 GO/NO-GO로 갈린다)
  L  진입 문서의 길이 상한과 lessons 활성 줄 수
  G  "검사 N종"의 N이 AGENTS.md의 검사 명령 수와 같은가
  T  이 검사 규칙 자체가 낡은 숫자·10점제·없는 경로를 실제로 잡는가(자체 점검)

C는 다른 검사 도구를 실제로 실행해 현재 개수를 읽는다(약 10초). 도구가 깨져 출력을 못 읽으면 그것도 실패다.

숫자를 아예 안 적는 문서는 C를 그냥 통과한다. 그것이 권장 사항이다(명령만 적고 결과는 출력에서 읽는다).
숫자를 적었다면 맞아야 한다.

고치지 않는 문서:
  docs/handoff/   그날 넘긴 지시서 — 그 시점의 사실을 적은 기록이라 숫자를 현행화하지 않는다
  docs/research/  조사 원자료 — 외부 데이터 인용이지 저장소 안내가 아니다
  SPEC-P2.md, docs/tsb-vfx-sfx-cutscene-plan.md  보류 트랙·미래 계획 — 없는 경로가 정상(정보로만 출력)

사용: python3 tools/check_docs.py   (macOS/Linux),  python tools/check_docs.py  (Windows)
"""

import glob
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

HISTORY_DIRS = ("docs/handoff/", "docs/research/")
PLAN_DOCS = ("SPEC-P2.md", "docs/tsb-vfx-sfx-cutscene-plan.md")
# 저장소 밖 경로(워크스페이스 폴더·다른 저장소). 저장소 안에서 찾을 수 없는 것이 정상이다.
EXTERNAL_PREFIXES = ("roblox-game/", "downloads/", "attachments/", "work_tsb/", "work/")

EXTENSIONS = (".md", ".py", ".lua", ".json", ".jsonl", ".csv", ".rbxl", ".rbxlx", ".png", ".jpg", ".txt")
SKIP_CHARS = ("*", "?", "=", "%", "→", "(", "[", "]", "|", '"', "'", " ", ":", "\\")

failures = []
infos = []


def rel(path):
    return os.path.relpath(path, ROOT)


def documented_files():
    """검사 대상 문서: 저장소 안 모든 .md (기록·원자료 제외)."""
    files = glob.glob(os.path.join(ROOT, "*.md"))
    files += glob.glob(os.path.join(ROOT, "docs", "**", "*.md"), recursive=True)
    out = []
    for path in sorted(files):
        r = rel(path)
        if any(r.startswith(d) for d in HISTORY_DIRS):
            continue
        if r.startswith(".claude/") or "/.claude/" in r:
            continue
        out.append(r)
    return out


def is_plan_doc(r):
    return r in PLAN_DOCS


def is_history_line(line):
    """PUBLISH.md 이력 표처럼 날짜로 시작하는 기록 행은 그 시점의 사실이다."""
    return bool(re.match(r"^\|\s*\d{4}-\d{2}-\d{2}", line.strip()))


# ---------------------------------------------------------------- P: 경로
SPAN = re.compile(r"`([^`\n]+)`")


def resolve(target, doc):
    """문서가 가리키는 경로를 찾는다. 순서: 저장소 루트 → 문서 위치 → 이름 끝부분 일치."""
    target = target.rstrip("/")
    for base in (ROOT, os.path.join(ROOT, os.path.dirname(doc))):
        cand = os.path.normpath(os.path.join(base, target))
        if os.path.exists(cand):
            return True
        if target.startswith("slotbrawl/"):  # 다른 저장소 루트에서 적은 경로
            cand = os.path.normpath(os.path.join(base, target[len("slotbrawl/"):]))
            if os.path.exists(cand):
                return True
    # `Controllers/Fx.lua` 처럼 앞부분을 생략한 축약 경로
    suffix = "/" + target
    for base in (ROOT,):
        for dirpath, _, filenames in os.walk(base):
            for name in filenames:
                full = os.path.join(dirpath, name)
                if full.endswith(suffix) and "/.git/" not in full:
                    return True
            if dirpath.endswith(target) and "/.git/" not in dirpath:
                return True
    return False


def path_candidates(doc_text):
    for span in SPAN.findall(doc_text):
        c = span.strip()
        if not c or "/" not in c:
            continue
        if "://" in c or c.startswith("/") or c.startswith("~"):
            continue
        if any(ch in c for ch in SKIP_CHARS):
            continue
        if not (c.endswith(EXTENSIONS) or c.endswith("/")):
            continue
        yield c


def check_paths(docs):
    checked = 0
    broken = 0
    for doc in docs:
        text = open(os.path.join(ROOT, doc), encoding="utf-8").read()
        for cand in path_candidates(text):
            if any(cand.startswith(p) for p in EXTERNAL_PREFIXES):
                continue
            # 자리표시자(`<날짜>-<카드>.md`)는 폴더만 확인한다
            if "<" in cand:
                prefix = cand.split("<")[0]
                directory = prefix.rsplit("/", 1)[0] + "/" if "/" in prefix.rstrip("/") else prefix
                checked += 1
                if not resolve(directory, doc):
                    if is_plan_doc(doc):
                        infos.append("예정 폴더: %s (%s)" % (directory, doc))
                    else:
                        broken += 1
                        failures.append("없는 폴더: %s (%s)" % (directory, doc))
                continue
            checked += 1
            if not resolve(cand, doc):
                if is_plan_doc(doc):
                    infos.append("예정 파일: %s (%s)" % (cand, doc))
                else:
                    broken += 1
                    failures.append("없는 경로: %s (%s)" % (cand, doc))
    return checked, broken


# ---------------------------------------------------------------- C: 검사 개수
TOOL_PATTERNS = [
    ("lua", re.compile(r"check_lua")),
    ("client", re.compile(r"run_client")),
    ("sim", re.compile(r"(?<!run_client)(?<!run_)\brun\.py|sim/run\b")),
    ("build", re.compile(r"build_rbxlx")),
]
CLAIM_PATTERNS = [
    re.compile(r"(\d+)\s*(?:개\s*)?(?:checks?|검사)"),
    re.compile(r"(\d+)\s*passed"),
    re.compile(r"(\d+)\s*(?:files|파일)"),
    re.compile(r"OK\((\d+)\)"),
]
SCALE_HINTS = ("점수", "채점", "리뷰", "머지", "GO", "판정", "score")


def run_tool(path):
    proc = subprocess.run(
        [sys.executable, path], cwd=ROOT, capture_output=True, text=True, timeout=600
    )
    return proc.stdout + proc.stderr


TOOL_COMMANDS = {
    "lua": ("tools/check_lua.py", r"(\d+) files, \d+ lines"),
    "sim": ("tools/sim/run.py", r"(\d+) passed, \d+ failed"),
    "client": ("tools/sim/run_client.py", r"(\d+) passed, \d+ failed"),
    "build": ("tools/build_rbxlx.py", r"스크립트 검증 OK: (\d+)개"),
}


def actual_counts(names):
    """문서가 개수를 주장한 도구만 실행한다. 주장이 없으면 도구를 돌리지 않는다(빌드 부작용 방지)."""
    counts = {}
    for name in names:
        if name not in TOOL_COMMANDS:
            continue
        path, pattern = TOOL_COMMANDS[name]
        m = re.search(pattern, run_tool(path))
        if m:
            counts[name] = int(m.group(1))
    return counts


def segments(line):
    """줄을 도구 이름 기준으로 나눈다. (도구, 그 도구 뒤에 적힌 숫자 주장) 목록."""
    marks = []
    for name, pattern in TOOL_PATTERNS:
        for m in pattern.finditer(line):
            marks.append((m.start(), name))
    marks.sort()
    out = []
    for i, (pos, name) in enumerate(marks):
        end = marks[i + 1][0] if i + 1 < len(marks) else len(line)
        out.append((name, line[pos:end]))
    return out


def claimed_numbers(segment):
    numbers = []
    for pattern in CLAIM_PATTERNS:
        for m in pattern.finditer(segment):
            value = int(m.group(1))
            if value:  # "겹침 0 검사" 처럼 0은 개수 주장이 아니다
                numbers.append(value)
    # `N/N` 은 양쪽이 같을 때만 개수 주장으로 본다(8/12 같은 가중치, 390×844 목록은 제외)
    for m in re.finditer(r"(?<![×\d])(\d+)\s*/\s*(\d+)(?![×\d])", segment):
        if m.group(1) == m.group(2) and int(m.group(1)):
            numbers.append(int(m.group(1)))
    return numbers


def collect_claims(docs):
    """문서에 적힌 (도구, 숫자) 주장을 먼저 모은다. 어떤 도구를 실행해야 하는지 알기 위해서다."""
    claims = []
    for doc in docs:
        for lineno, line in enumerate(open(os.path.join(ROOT, doc), encoding="utf-8").read().splitlines(), 1):
            if is_history_line(line):
                continue
            for name, segment in segments(line):
                for number in claimed_numbers(segment):
                    claims.append((doc, lineno, name, number))
    return claims


def check_counts(claims, counts):
    for doc, lineno, name, number in claims:
        if name not in counts:
            failures.append(
                "검사 개수 %d을 %s 에서 읽지 못함 (%s:%d)" % (number, name, doc, lineno)
            )
            continue
        if number != counts[name]:
            msg = "낡은 개수: %d (%s 는 지금 %d) — %s:%d" % (
                number,
                name,
                counts[name],
                doc,
                lineno,
            )
            (infos if is_plan_doc(doc) else failures).append(msg)
    return len(claims)


# ---------------------------------------------------------------- S: 채점 척도
def scale_violation(line):
    if "유사도" in line:  # 0.90 유사도는 다른 척도다
        return False
    if not any(hint in line for hint in SCALE_HINTS):
        return False
    if re.search(r"/\s*10(?!\d)", line):
        return True
    # "8점 미만" 처럼 10점제 판정 문장만 본다. "0~1 점수"·"0.90 이상" 같은 다른 척도는 잡지 않는다.
    for m in re.finditer(r"(?<![\d.])(\d{1,2}(?:\.\d)?)\s*점\s*(?:이상|미만|미달)", line):
        try:
            if float(m.group(1)) <= 10:
                return True
        except ValueError:
            continue
    return False


def check_scale(docs):
    checked = 0
    for doc in docs:
        for lineno, line in enumerate(open(os.path.join(ROOT, doc), encoding="utf-8").read().splitlines(), 1):
            if is_history_line(line):
                continue
            if scale_violation(line):
                checked += 1
                msg = "10점제 흔적: %s:%d — %s" % (doc, lineno, line.strip()[:80])
                (infos if is_plan_doc(doc) else failures).append(msg)
    return checked


# ---------------------------------------------------------------- L: 길이 상한 / 필수 문서
LIMITS = {"PROJECT.md": 60, "AGENTS.md": 80}
REQUIRED = ("PROJECT.md", "lessons.md", "decisions.md", "glossary.md", "AGENTS.md")
LESSONS_ACTIVE_LIMIT = 15


def gate_commands():
    """AGENTS.md §2의 코드 불록에 적힌 검사 명령과 스크립트 경로."""
    text = open(os.path.join(ROOT, "AGENTS.md"), encoding="utf-8").read()
    blocks = re.findall(r"```bash\n(.*?)```", text, re.S)
    commands = []
    for block in blocks:
        for line in block.splitlines():
            m = re.match(r"\s*python3?\s+(tools/\S+\.py)", line)
            if m:
                commands.append(m.group(1))
    return commands


def check_gate_count(docs):
    """문서에 적힌 '검사 N종'의 N이 AGENTS.md의 검사 명령 수와 같은가."""
    commands = gate_commands()
    for path in [c for c in commands if not os.path.exists(os.path.join(ROOT, c))]:
        failures.append("AGENTS.md의 검사 명령이 없는 파일을 가리킨다: %s" % path)
    if not commands:
        failures.append("AGENTS.md §2에 검사 명령 불록이 없다")
        return 0
    claims = 0
    pattern = re.compile(r"(?:검사|검증)\s*(\d+)\s*종")
    for doc in docs:
        for lineno, line in enumerate(open(os.path.join(ROOT, doc), encoding="utf-8").read().splitlines(), 1):
            for m in pattern.finditer(line):
                claims += 1
                if int(m.group(1)) != len(commands):
                    failures.append(
                        "검사 종수 불일치: %s:%d 는 %s종, AGENTS.md는 %d종"
                        % (doc, lineno, m.group(1), len(commands))
                    )
    return claims


def check_limits():
    problems = 0
    for doc, limit in LIMITS.items():
        path = os.path.join(ROOT, doc)
        if not os.path.exists(path):
            failures.append("필수 문서 없음: %s" % doc)
            problems += 1
            continue
        lines = len(open(path, encoding="utf-8").read().splitlines())
        if lines > limit:
            failures.append("%s 이 상한을 넘음: %d줄 (상한 %d)" % (doc, lines, limit))
            problems += 1
    for doc in REQUIRED:
        if not os.path.exists(os.path.join(ROOT, doc)):
            failures.append("필수 문서 없음: %s" % doc)
            problems += 1
    lessons = os.path.join(ROOT, "lessons.md")
    if os.path.exists(lessons):
        rows = [
            l for l in open(lessons, encoding="utf-8").read().splitlines()
            if l.startswith("| ") and not l.startswith("| ---") and not l.startswith("| 증상")
        ]
        if len(rows) > LESSONS_ACTIVE_LIMIT:
            failures.append("lessons.md 활성 줄 초과: %d개 (상한 %d)" % (len(rows), LESSONS_ACTIVE_LIMIT))
            problems += 1
    return problems


# ---------------------------------------------------------------- T: 검사 규칙 자체 점검
SELFTEST_CASES = [
    ("낡은 개수(31 checks)를 잡는다", True, lambda c: 31 in claimed_numbers("run_client.py: 31 checks")),
    ("현재 개수(정확)는 통과시킨다", True,
     lambda c: 111 in claimed_numbers("run_client.py: 111 checks")),
    ("10점제(7 / 10 · 8점 미만)를 잡는다", True,
     lambda c: scale_violation("점수: 7 / 10 · 8점 미만이면 머지 금지")),
    ("100점제(95 / 100 · 80점 이상)는 통과시킨다", True,
     lambda c: not scale_violation("점수: 95 / 100, 80점 이상 GO")),
    ("없는 경로를 잡는다", True, lambda c: not resolve("docs/없는폴더/", "AGENTS.md")),
    ("기록 행(날짜 이력)은 건너뛴다", True, lambda c: is_history_line("| 2026-12-05 | 3 | 옛 검사 |")),
]


def selftest(counts):
    run = 0
    for name, expected, fn in SELFTEST_CASES:
        run += 1
        try:
            got = bool(fn(counts))
        except Exception as exc:  # 규칙 코드가 깨지면 여기서 드러난다
            failures.append("자체 점검 실패: %s (%s)" % (name, exc))
            continue
        if got != expected:
            failures.append("자체 점검 실패: %s" % name)
    return run


def main():
    docs = documented_files()
    claims = collect_claims(docs)
    counts = actual_counts(sorted({name for _, _, name, _ in claims}))

    passed = 0

    paths_checked, broken = check_paths(docs)
    if broken:
        print("FAIL P  깨진 경로 %d건 / 확인 %d개" % (broken, paths_checked))
    else:
        passed += 1
        print("ok   P  %d개 문서, %d개 경로 확인 — 깨진 경로 0" % (len(docs), paths_checked))

    before = len(failures)
    claim_count = check_counts(claims, counts)
    if len(failures) == before:
        passed += 1
        if claim_count:
            detail = ", ".join("%s=%d" % (k, counts[k]) for k in sorted(counts))
            print("ok   C  검사 개수 %d문장을 출력과 대조 (%s)" % (claim_count, detail))
        else:
            print("ok   C  문서에 검사 개수를 적은 곳 0 — 숫자 대신 명령만 쓰는 상태(권장)")

    before = len(failures)
    check_scale(docs)
    if len(failures) == before:
        passed += 1
        print("ok   S  채점 척도 /100 하나 — 10점제 흔적 0")

    before = len(failures)
    check_limits()
    if len(failures) == before:
        passed += 1
        print("ok   L  진입 문서 길이·필수 문서·lessons 활성 줄 확인")

    before = len(failures)
    gate_claims = check_gate_count(docs)
    if len(failures) == before:
        passed += 1
        print("ok   G  \"검사 N종\" %d문장이 AGENTS.md 명령 %d개와 일치" % (gate_claims, len(gate_commands())))

    before = len(failures)
    self_test = selftest(counts)
    if len(failures) == before:
        passed += 1
        print("ok   T  검사 규칙 자체 점검 %d건 — 낡은 숫자·10점제·없는 경로를 실제로 잡는지" % self_test)

    for line in infos:
        print("info %s" % line)
    for line in failures:
        print("FAIL %s" % line)

    print("-" * 72)
    failed = 1 if failures else 0
    print("check_docs: %d passed, %d failed" % (passed, failed))
    if failures:
        sys.exit(1)


if __name__ == "__main__":
    main()
