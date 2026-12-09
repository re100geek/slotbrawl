#!/usr/bin/env python3
"""Step 3: choose the ~520-video analysis sample from the 1426 candidates.

Score = topical relevance (title keywords, which query surfaced it) + popularity tier,
with a per-channel cap so no single creator dominates the sample.
Output: selected.json, and a readable selected.csv
"""
import json, pathlib, re, csv
from collections import Counter, defaultdict

HERE = pathlib.Path(__file__).parent
cands = json.loads((HERE / "candidates.json").read_text())
meta = {}
for line in (HERE / "meta.jsonl").read_text().splitlines():
    try:
        r = json.loads(line)
        if "error" not in r:
            meta[r["id"]] = r
    except Exception:
        pass

CORE = ["roblox", "로블록스", "로벅스", "robux", "studio", "스튜디오", "robloxian"]
DEV = ["devlog", "dev log", "개발", "만들", "making", "i made", "made a", "develop", "script", "코딩", "scripting",
       "studio", "스튜디오", "build", "제작", "game dev", "개발자", "creator", "gamedev"]
BIZ = ["money", "수익", "earn", "revenue", "robux", "로벅스", "million", "돈", "수익화", "monetiz", "gamepass",
       "pass", "payout", "dev ex", "devex", "sponsor", "advertise", "광고", "마케팅", "marketing", "growth", "성장",
       "viral", "바이럴", "떡상", "ccu", "concurrent", "players", "플레이어", "retention", "리텐션", "알고리즘",
       "algorithm", "discovery", "추천", "front page", "success", "성공", "fail", "실패", "why", "how"]
GENRE = ["pvp", "arena", "아레나", "rng", "luck", "럭", "gacha", "가챠", "spin", "슬롯", "slot", "party", "파티",
         "battleground", "battle", "battles", "대전", "fight", "전투", "tycoon", "simulator", "시뮬", "obby",
         "tower", "defense", "horror", "공포", "mmo", "rpg", "clicker", "idle", "survival", "생존", "case", "loot"]
NOISE = ["free robux", "robux generator", "robux hack", "free robux generator", "로벅스 무료", "핵", "치트",
         "exploit", "executor", "script hub", "bypass", "password", "가사", "lyrics", "asmr", "meme compilation"]


def has(text, words):
    t = text.lower()
    return any(w in t for w in words)


def score(c):
    m = meta.get(c["id"], {})
    title = (m.get("title") or c.get("title") or "")
    desc = (m.get("description") or "")[:600]
    queries = " ".join(c.get("query") or [])
    blob = f"{title} {queries}"
    s = 0.0
    if has(title, CORE):
        s += 3
    if has(blob, CORE):
        s += 1
    if has(blob, DEV):
        s += 2
    if has(blob, BIZ):
        s += 2
    if has(blob, GENRE):
        s += 1.5
    if has(desc, ["roblox.com/games", "create.roblox", "devforum"]):
        s += 1
    if has(title, NOISE):
        s -= 8
    qs = c.get("query") or []
    dev_q = [q for q in qs if has(q, DEV + BIZ)]
    s += min(len(dev_q), 3) * 0.6
    views = m.get("views_text") or ""
    v = c.get("view_count") or 0
    if v >= 10_000_000:
        s += 3
    elif v >= 1_000_000:
        s += 2.2
    elif v >= 100_000:
        s += 1.4
    elif v >= 10_000:
        s += 0.6
    elif v and v < 300:
        s -= 1.5
    dur = c.get("duration") or 0
    if dur and dur < 90:
        s -= 2.5  # shorts give little design detail
    elif dur and dur > 3600:
        s -= 0.5
    return s


scored = []
for c in cands:
    s = score(c)
    if s > 0:
        scored.append((s, c))
scored.sort(key=lambda x: -x[0])

TARGET = 520
MAX_PER_CHANNEL = 6
ch = Counter()
selected = []
for s, c in scored:
    chname = c.get("channel") or ""
    if ch[chname] >= MAX_PER_CHANNEL:
        continue
    ch[chname] += 1
    m = meta.get(c["id"], {})
    selected.append({
        "rank": len(selected) + 1,
        "id": c["id"],
        "url": f"https://www.youtube.com/watch?v={c['id']}",
        "title": m.get("title") or c.get("title"),
        "channel": m.get("channel") or c.get("channel"),
        "channel_subs": m.get("channel_subs"),
        "duration_s": c.get("duration"),
        "views": c.get("view_count"),
        "views_text": m.get("views_text"),
        "publish_date": m.get("publish_date"),
        "score": round(s, 2),
        "queries": c.get("query"),
        "description": m.get("description"),
        "chapters": m.get("chapters") or [],
        "has_meta": c["id"] in meta,
    })
    if len(selected) >= TARGET:
        break

(HERE / "selected.json").write_text(json.dumps(selected, ensure_ascii=False, indent=1))
with (HERE / "selected.csv").open("w", newline="") as f:
    w = csv.writer(f)
    w.writerow(["rank", "title", "channel", "views", "publish_date", "duration_s", "url", "score"])
    for r in selected:
        w.writerow([r["rank"], r["title"], r["channel"], r["views"], r["publish_date"],
                    r["duration_s"], r["url"], r["score"]])

print(f"scored>0: {len(scored)}  selected: {len(selected)}  with_meta: {sum(1 for r in selected if r['has_meta'])}")
print(f"unique channels: {len({r['channel'] for r in selected})}")
print("top15:")
for r in selected[:15]:
    print(f" {r['rank']:>3} {r['views'] or 0:>10} {r['title'][:70]} | {r['channel']}")
