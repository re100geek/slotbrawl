#!/usr/bin/env python3
"""Step 4: build the analysis corpus + deterministic quantitative stats.

Input : selected.json, meta.jsonl
Output: corpus.jsonl (per-video record), stats.json, stats.md
"""
import json, re, pathlib, statistics
from collections import Counter, defaultdict

HERE = pathlib.Path(__file__).parent
sel = json.loads((HERE / "selected.json").read_text())
meta = {}
for src in ["meta.jsonl", "meta_html.jsonl"]:
    fp = HERE / src
    if not fp.exists():
        continue
    for line in fp.read_text().splitlines():
        try:
            r = json.loads(line)
            if "error" in r:
                continue
            cur = meta.setdefault(r["id"], {})
            for k, v in r.items():
                if v and not cur.get(k):
                    cur[k] = v
        except Exception:
            pass

def parse_views(v):
    if v:
        return v
    return None

TOPIC_MAP = {
    "devlog": ["devlog", "dev log", "개발일지", "개발 일지", "일지", "progress", "day 1", "day1"],
    "make_a_game": ["i made", "i'm making", "making a", "만들", "제작", "i make", "built", "building"],
    "money_earnings": ["robux", "로벅스", "money", "수익", "earn", "revenue", "made $", "made me", "dollars", "만원", "돈"],
    "success_story": ["viral", "바이럴", "떡상", "success", "성공", "won", "blew up", "hit 1", "million visits", "front page"],
    "failure_postmortem": ["fail", "실패", "died", "죽었", "why my game", "flop", "dead game", "gave up", "포기"],
    "algorithm_discovery": ["algorithm", "알고리즘", "discovery", "추천", "seo", "impressions", "exposure", "sorting", "recommend"],
    "retention_sessions": ["retention", "리텐션", "session", "d1", "d7", "revisit", "playtime", "체류"],
    "monetization": ["monetiz", "수익화", "gamepass", "패스", "payout", "개발자 환전", "dev ex", "devex", "premium payout", "robux 販", "engagement based"],
    "marketing_ads": ["market", "마케팅", "advert", "광고", "sponsor", "sponsorship", "promot", "promotion", "tiktok", "youtube shorts", "influencer", "discord"],
    "thumbnail_ctr": ["thumbnail", "썸네일", "ctr", "click through", "clickthrough", "title idea", "아이콘", "icon"],
    "tutorial_howto": ["how to", "tutorial", "강의", "강좌", "배우", "learn", "beginner", "초보", "guide", "가이드", "tips", "꿀팁"],
    "scripting": ["script", "스크립트", "lua", "luau", "코딩", "coding", "code", "remote event", "module", "datastore", "optimiz"],
    "ai_tools": ["ai ", "chatgpt", "claude", "gemini", "copilot", "ai로", "ai로", "cursor", "vibe cod"],
    "pvp_arena": ["pvp", "arena", "아레나", "battleground", "대전", "1v1", "combat", "전투", "fight", "brawl", "smash"],
    "luck_rng_gacha": ["rng", "luck", "럭", "gacha", "가챠", "spin", "슬롯", "slot", "wheel", "돌림", "random", "뽑기", "case", "crate", "loot"],
    "simulator_tycoon": ["simulator", "시뮬", "tycoon", "타이쿤", "idle", "clicker", "grow", "키우기"],
    "horror": ["horror", "공포", "scary", "fear"],
    "obby_parkour": ["obby", "parkour", "점프", "jump"],
    "money_real_biz": ["business", "사업", "studio", "스튜디오 운영", "team", "팀", "hire", "contract", "freelance"],
    "platform_news": ["update", "업데이트", "ban", "정지", "policy", "정책", "new feature", "신기능", "2026", "changed", "변경"],
}

records = []
for r in sel:
    m = meta.get(r["id"], {})
    desc = m.get("description") or r.get("description") or ""
    rec = {
        "id": r["id"],
        "url": r["url"],
        "title": m.get("title") or r.get("title"),
        "channel": m.get("channel") or r.get("channel"),
        "channel_subs": m.get("channel_subs"),
        "views": r.get("views"),
        "views_text": m.get("views_text") or r.get("views_text"),
        "duration_s": r.get("duration_s"),
        "publish_date": m.get("publish_date") or m.get("date_text") or r.get("publish_date"),
        "description": desc,
        "chapters": m.get("chapters") or [],
        "queries": r.get("queries") or [],
        "has_description": bool(desc),
        "rank": r["rank"],
    }
    if not rec["views"] and rec["views_text"]:
        digits = re.sub(r"[^\d]", "", rec["views_text"].split(" ")[0])
        rec["views"] = int(digits) if digits else None
    t = (rec["title"] or "").lower()
    rec["topics"] = sorted({k for k, kws in TOPIC_MAP.items() if any(w in t for w in kws)})
    records.append(rec)

with (HERE / "corpus.jsonl").open("w") as f:
    for rec in records:
        f.write(json.dumps(rec, ensure_ascii=False) + "\n")

# ---------- stats ----------
views = [r["views"] for r in records if r["views"]]
durs = [r["duration_s"] for r in records if r["duration_s"]]
topic_counts = Counter(t for r in records for t in r["topics"])
topic_views = defaultdict(list)
for r in records:
    if r["views"]:
        for t in r["topics"]:
            topic_views[t].append(r["views"])

def year_of(p):
    if not p:
        return None
    m = re.search(r"(20\d\d)", p)
    return m.group(1) if m else None

years = Counter(year_of(r["publish_date"]) for r in records if r["publish_date"])
months = Counter(r["publish_date"][:7] for r in records if r["publish_date"] and re.match(r"\d{4}-\d\d", r["publish_date"] or ""))

stats = {
    "sample_size": len(records),
    "with_description": sum(1 for r in records if r["has_description"]),
    "with_publish_date": sum(1 for r in records if r["publish_date"]),
    "unique_channels": len({r["channel"] for r in records}),
    "views_total": sum(views),
    "views_median": int(statistics.median(views)) if views else None,
    "views_mean": int(sum(views) / len(views)) if views else None,
    "views_p25": int(statistics.quantiles(views, n=4)[0]) if len(views) > 3 else None,
    "views_p75": int(statistics.quantiles(views, n=4)[2]) if len(views) > 3 else None,
    "duration_median_min": round(statistics.median(durs) / 60, 1) if durs else None,
    "topic_counts": topic_counts.most_common(),
    "topic_views_median": sorted(
        [(t, int(statistics.median(v)), len(v)) for t, v in topic_views.items()], key=lambda x: -x[1]),
    "years": sorted(years.items()),
    "top_channels": Counter(r["channel"] for r in records).most_common(15),
    "top_by_views": [
        {"title": r["title"], "channel": r["channel"], "views": r["views"], "url": r["url"], "date": r["publish_date"]}
        for r in sorted([r for r in records if r["views"]], key=lambda x: -x["views"])[:30]],
    "duration_bins": {
        "<3m": sum(1 for d in durs if d < 180),
        "3-10m": sum(1 for d in durs if 180 <= d < 600),
        "10-20m": sum(1 for d in durs if 600 <= d < 1200),
        "20-40m": sum(1 for d in durs if 1200 <= d < 2400),
        "40m+": sum(1 for d in durs if d >= 2400),
    },
}
(HERE / "stats.json").write_text(json.dumps(stats, ensure_ascii=False, indent=1))

lines = ["# 수집 표본 정량 통계", "",
         f"- 표본: {stats['sample_size']}편 / 채널 {stats['unique_channels']}개",
         f"- 설명문 확보: {stats['with_description']}편, 업로드 날짜 확보: {stats['with_publish_date']}편",
         f"- 총 조회수: {stats['views_total']:,} / 중앙값 {stats['views_median']:,} / 평균 {stats['views_mean']:,}",
         f"- 길이 중앙값: {stats['duration_median_min']}분", "", "## 주제 태그 빈도", ""]
for t, c in stats["topic_counts"]:
    lines.append(f"- {t}: {c}편")
lines += ["", "## 주제별 조회수 중앙값", ""]
for t, med, n in stats["topic_views_median"]:
    lines.append(f"- {t}: 중앙 {med:,}회 (n={n})")
lines += ["", "## 업로드 연도", ""]
for y, c in stats["years"]:
    lines.append(f"- {y or '미상'}: {c}편")
lines += ["", "## 길이 분포", ""]
for k, v in stats["duration_bins"].items():
    lines.append(f"- {k}: {v}편")
lines += ["", "## 상위 채널", ""]
for c, n in stats["top_channels"]:
    lines.append(f"- {c}: {n}편")
lines += ["", "## 조회수 상위 30", ""]
for r in stats["top_by_views"]:
    lines.append(f"- {r['views']:,}회 · {r['title']} ({r['channel']}, {r['date']}) {r['url']}")
(HERE / "stats.md").write_text("\n".join(lines) + "\n")
print(f"corpus {len(records)} rows, desc {stats['with_description']}, views median {stats['views_median']}")
print("topics:", stats["topic_counts"][:10])
