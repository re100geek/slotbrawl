#!/usr/bin/env python3
"""Step 5: keyword/pattern counts across the collected corpus (title + description).

Reports, per concept, how many of the 520 videos mention it, and the same for the
high-view subset (>=1M views) vs the low-view subset (<300k), so the report can say
whether a practice actually shows up more in videos about bigger games.
"""
import json, pathlib, re
from collections import Counter

HERE = pathlib.Path(__file__).parent
corpus = [json.loads(l) for l in (HERE / "corpus.jsonl").read_text().splitlines()]

CONCEPTS = {
    "리텐션/재방문": ["retention", "리텐션", "come back", "daily reward", "데일리", "streak", "출석", "revisit"],
    "첫 경험/온보딩": ["onboard", "tutorial", "튜토리얼", "first minute", "첫 ", "new player", "신규", "beginner friendly", "튜토"],
    "코어 루프": ["core loop", "gameplay loop", "코어 루프", "loop", "grind", "반복"],
    "업데이트/콘텐츠 주기": ["update", "업데이트", "patch", "new content", "content drop", "weekly"],
    "수익화-게임패스": ["game pass", "gamepass", "게임패스"],
    "수익화-개발자상품": ["dev product", "developer product", "개발자 제품", "robux purchase", "현질"],
    "수익화-코스메틱": ["cosmetic", "skin", "스킨", "코스메틱", "bundle"],
    "수익화-프리미엄/지급": ["premium payout", "프리미엄", "engagement-based", "engagement based payout", "참여 기반"],
    "알고리즘/발견": ["algorithm", "알고리즘", "discovery", "노출", "impressions", "sorting", "추천 알고리즘"],
    "썸네일/CTR": ["thumbnail", "썸네일", "ctr", "click-through", "icon"],
    "쇼츠/틱톡": ["shorts", "쇼츠", "tiktok", "틱톡", "reels", "바이럴 영상"],
    "스폰서 광고": ["sponsor", "스폰서", "advertise", "advertisement", "광고 집행", "ads manager", "promoted"],
    "디스코드 커뮤니티": ["discord", "디스코드", "community", "커뮤니티"],
    "플레이 테스트/피드백": ["playtest", "플레이테스트", "play test", "feedback", "피드백", "testers"],
    "운/확률 요소": ["luck", "운", "rng", "확률", "random", "gacha", "가챠", "spin", "돌림"],
    "경쟁/PvP": ["pvp", "arena", "아레나", "compete", "경쟁", "leaderboard", "리더보드", "rank"],
    "성장/리버스": ["rebirth", "prestige", "환생", "rebirth", "tier", "upgrade", "강화"],
    "AI 활용": ["ai ", "chatgpt", "claude", "gemini", "copilot", "ai로", "ai로", "ai tool"],
    "모바일 최적화": ["mobile", "모바일", "phone", "폰", "touch", "터치", "ui scale"],
    "첫 60초/훅": ["first 60", "첫 60", "hook", "훅", "intro", "인트로"],
    "실패/교훈": ["fail", "실패", "mistake", "실수", "교훈", "lesson"],
    "수익 공개": ["made $", "made me", "수익", "revenue", "earnings", "로벅스 벌", "robux made", "$"],
    "개발 기간": ["days", "일 만에", "in 7 days", "week", "한 달", "month", "hours", "시간 만에"],
}


def hits(text, words):
    t = text.lower()
    return any(w in t for w in words)


rows = []
for c in corpus:
    blob = f"{c['title']}\n{c['description']}"
    rows.append((c, {k: hits(blob, v) for k, v in CONCEPTS.items()}))

high = [r for r in rows if (r[0]["views"] or 0) >= 1_000_000]
low = [r for r in rows if (r[0]["views"] or 0) < 300_000]
mid = [r for r in rows if 300_000 <= (r[0]["views"] or 0) < 1_000_000]

out = ["# 개념별 언급 빈도 (제목+설명문 기준)", "",
       f"전체 {len(rows)}편 / 100만뷰 이상 {len(high)}편 / 30만~100만 {len(mid)}편 / 30만 미만 {len(low)}편", "",
       "| 개념 | 전체 언급 | 100만+ | 30만~100만 | 30만 미만 | 100만+ 비율 | 30만 미만 비율 |",
       "| --- | --- | --- | --- | --- | --- | --- |"]
data = {}
for k in CONCEPTS:
    a = sum(1 for _, f in rows if f[k])
    h = sum(1 for _, f in high if f[k])
    m = sum(1 for _, f in mid if f[k])
    l = sum(1 for _, f in low if f[k])
    data[k] = {"all": a, "high": h, "mid": m, "low": l,
               "high_rate": round(100 * h / max(1, len(high)), 1),
               "low_rate": round(100 * l / max(1, len(low)), 1)}
    out.append(f"| {k} | {a} | {h} | {m} | {l} | {data[k]['high_rate']}% | {data[k]['low_rate']}% |")

(HERE / "patterns.md").write_text("\n".join(out) + "\n")
(HERE / "patterns.json").write_text(json.dumps(data, ensure_ascii=False, indent=1))

# description length stats
dl = [len(c["description"] or "") for c in corpus]
print(f"desc chars: total {sum(dl):,} mean {sum(dl)//len(dl)} max {max(dl)}")
print("\n".join(out[4:]))
