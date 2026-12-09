#!/usr/bin/env python3
"""Step 1: collect Roblox game-dev / success-analysis video candidates from YouTube search.

Uses yt-dlp search (flat extraction) across many queries, dedupes by video id.
Output: candidates.json  (list of {id,title,channel,channel_id,duration,view_count,query})
"""
import json, sys, time, random, pathlib
import yt_dlp

OUT = pathlib.Path(__file__).with_name("candidates.json")
PER_QUERY = 30

QUERIES = [
    # english: making games
    "roblox game development devlog",
    "i made a roblox game devlog",
    "how to make a roblox game",
    "roblox studio tutorial beginner",
    "roblox studio scripting tutorial",
    "making my first roblox game",
    "i made a roblox game in 24 hours",
    "i made a roblox game in 7 days",
    "solo roblox developer devlog",
    "roblox game devlog 1",
    # english: success / analysis
    "how much money my roblox game made",
    "how i made millions of robux roblox game",
    "roblox game earnings breakdown",
    "why my roblox game failed",
    "roblox game success story",
    "how to make a successful roblox game",
    "roblox game marketing strategy",
    "roblox algorithm explained",
    "how roblox discovery algorithm works",
    "roblox game retention tips",
    "roblox game first 60 seconds",
    "roblox game thumbnail ctr",
    "roblox game monetization tips",
    "roblox gamepass strategy",
    "roblox premium payouts explained",
    "roblox engagement based payouts",
    "roblox concurrent users growth",
    "how to get players on roblox game",
    "roblox game went viral analysis",
    "roblox front page game breakdown",
    "roblox game design mistakes",
    "roblox game loop design",
    "roblox onboarding tutorial design",
    "roblox mobile game design",
    # english: genre specific (pvp / arena / luck / rng / casino-ish)
    "roblox pvp game development",
    "roblox arena game devlog",
    "roblox rng game development",
    "roblox luck based game design",
    "roblox battlegrounds game devlog",
    "roblox fighting game development",
    "roblox party game development",
    "roblox minigame game devlog",
    "roblox gambling game design",
    "roblox gacha game design",
    "roblox spin wheel game",
    "roblox slot machine game",
    # english: business / platform
    "roblox dev ex explained",
    "roblox game publishing guide",
    "roblox ugc game business",
    "roblox developer tips 2026",
    "roblox studio performance optimization",
    "roblox data store tutorial",
    "roblox remote events tutorial",
    # korean
    "로블록스 게임 개발",
    "로블록스 게임 만들기",
    "로블록스 스튜디오 강의",
    "로블록스 스튜디오 초보",
    "로블록스 게임 개발 일지",
    "로블록스 수익",
    "로블록스 로벅스 수익",
    "로블록스 게임 떡상",
    "로블록스 알고리즘",
    "로블록스 게임 출시",
    "로블록스 게임 추천 분석",
    "로블록스 인기 게임 분석",
    "로블록스 개발자 되기",
    "로블록스 게임 기획",
    "로블록스 PVP 게임",
    "로블록스 랭커 게임",
]


def main():
    ydl_opts = {
        "quiet": True,
        "no_warnings": True,
        "extract_flat": True,
        "skip_download": True,
        "socket_timeout": 30,
    }
    seen = {}
    if OUT.exists():
        for v in json.loads(OUT.read_text()):
            seen[v["id"]] = v
        print(f"resume: {len(seen)} already collected", flush=True)
    done_queries = set()
    if OUT.exists():
        for v in seen.values():
            done_queries.update(v.get("query", []) if isinstance(v.get("query"), list) else [])
    with yt_dlp.YoutubeDL(ydl_opts) as ydl:
        for qi, q in enumerate(QUERIES):
            if q in done_queries:
                continue
            try:
                info = ydl.extract_info(f"ytsearch{PER_QUERY}:{q}", download=False)
                entries = info.get("entries") or []
            except Exception as e:
                print(f"[{qi}] {q}: ERROR {type(e).__name__} {str(e)[:120]}", flush=True)
                time.sleep(3)
                continue
            new = 0
            for e in entries:
                if not e or not e.get("id"):
                    continue
                vid = e["id"]
                if vid in seen:
                    qs = seen[vid].setdefault("query", [])
                    if q not in qs:
                        qs.append(q)
                    continue
                seen[vid] = {
                    "id": vid,
                    "title": e.get("title"),
                    "channel": e.get("channel") or e.get("uploader"),
                    "channel_id": e.get("channel_id") or e.get("uploader_id"),
                    "duration": e.get("duration"),
                    "view_count": e.get("view_count"),
                    "query": [q],
                }
                new += 1
            print(f"[{qi}] {q}: {len(entries)} results, {new} new, total {len(seen)}", flush=True)
            OUT.write_text(json.dumps(list(seen.values()), ensure_ascii=False, indent=1))
            time.sleep(random.uniform(0.8, 1.8))
    print(f"DONE total {len(seen)}")


if __name__ == "__main__":
    main()
