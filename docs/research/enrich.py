#!/usr/bin/env python3
"""Step 2: enrich video ids with metadata + description via YouTube innertube `next`.

The shell IP cannot call /player (bot check) but /next (watch-page data) works, so we
pull title, view count, publish date, channel, like count, description and chapter
titles from there.

Input : candidates.json
Output: meta.jsonl  (one JSON object per video, resumable)
"""
import json, pathlib, time, sys, threading, queue

import urllib.request, urllib.error

API = "AIzaSyAO_FJ2SlqU8Q4STEHLGCilw_Y9_11qcW8"
CV = "2.20261206.00.00"
HERE = pathlib.Path(__file__).parent
IN = HERE / "candidates.json"
OUT = HERE / "meta.jsonl"
INF = HERE / (sys.argv[1] if len(sys.argv) > 1 else "candidates.json")


def find_key(obj, key, out):
    if isinstance(obj, dict):
        for k, v in obj.items():
            if k == key:
                out.append(v)
            else:
                find_key(v, key, out)
    elif isinstance(obj, list):
        for v in obj:
            find_key(v, key, out)
    return out


def deep_get(obj, key):
    r = find_key(obj, key, [])
    return r[0] if r else None


VISITOR = {"v": None}


def post_next(vid):
    client = {"clientName": "WEB", "clientVersion": CV, "hl": "en", "gl": "US"}
    if VISITOR["v"]:
        client["visitorData"] = VISITOR["v"]
    body = {"context": {"client": client}, "videoId": vid}
    req = urllib.request.Request(
        f"https://www.youtube.com/youtubei/v1/next?key={API}&prettyPrint=false",
        data=json.dumps(body).encode(),
        headers={"Content-Type": "application/json", "User-Agent": "Mozilla/5.0",
                 "X-Youtube-Client-Name": "1", "X-Youtube-Client-Version": CV})
    with urllib.request.urlopen(req, timeout=30) as r:
        data = json.load(r)
    vd = (data.get("responseContext") or {}).get("visitorData")
    if vd and not VISITOR["v"]:
        VISITOR["v"] = vd
    return data


def text_of(node):
    if not node:
        return None
    if isinstance(node, str):
        return node
    if isinstance(node, dict):
        if "simpleText" in node:
            return node["simpleText"]
        if "runs" in node:
            return "".join(r.get("text", "") for r in node["runs"])
        if "content" in node:
            return node["content"]
    return None


def parse(vid, n):
    out = {"id": vid}
    prim = deep_get(n, "videoPrimaryInfoRenderer") or {}
    title = text_of(prim.get("title"))
    vc = prim.get("viewCount") or {}
    vcr = vc.get("videoViewCountRenderer") or {}
    out["title"] = title
    out["views_text"] = text_of(vcr.get("viewCount")) or text_of(vcr.get("originalViewCount"))
    out["date_text"] = text_of(prim.get("dateText"))
    # relative date
    rd = deep_get(prim, "dateText") or {}
    out["publish_date"] = text_of(rd)
    # likes
    likes = None
    for lk in find_key(n, "likeCountIfLiked", []):
        pass
    m = find_key(prim, "likeButtonViewModel", [])
    if m:
        lc = find_key(m[0], "likeCountEntity", [])
        if lc:
            likes = lc[0].get("likeCountIfLikedNumber")
    out["likes"] = likes
    sec = deep_get(n, "videoSecondaryInfoRenderer") or {}
    owner = ((sec.get("owner") or {}).get("videoOwnerRenderer") or {})
    out["channel"] = text_of(owner.get("title"))
    out["channel_subs"] = text_of(owner.get("subscriberCountText"))
    desc = None
    ad = find_key(n, "attributedDescription", [])
    for a in ad:
        if isinstance(a, dict) and a.get("content"):
            desc = a["content"]
            break
    out["description"] = desc
    # chapters / macro markers
    markers = find_key(n, "macroMarkersListItemRenderer", [])
    chapters = []
    for mk in markers:
        t = text_of(mk.get("title"))
        ts = text_of(mk.get("timeDescription"))
        if t:
            chapters.append({"t": t, "at": ts})
    out["chapters"] = chapters[:60]
    # keywords/tags
    tags = find_key(n, "videoDetails", [])
    return out


def worker(q, fh, lock, stats):
    while True:
        try:
            item = q.get_nowait()
        except queue.Empty:
            return
        vid = item["id"]
        try:
            n = post_next(vid)
            rec = parse(vid, n)
            rec["duration"] = item.get("duration")
            rec["search_view_count"] = item.get("view_count")
            rec["query"] = item.get("query")
            with lock:
                fh.write(json.dumps(rec, ensure_ascii=False) + "\n")
                stats["ok"] += 1
        except Exception as e:
            with lock:
                stats["err"] += 1
                fh.write(json.dumps({"id": vid, "error": f"{type(e).__name__}: {str(e)[:100]}",
                                     "title": item.get("title"), "query": item.get("query"),
                                     "duration": item.get("duration")}, ensure_ascii=False) + "\n")
        time.sleep(0.9)


def main():
    cands = json.loads(INF.read_text())
    done = set()
    if OUT.exists():
        for line in OUT.read_text().splitlines():
            try:
                rec = json.loads(line)
                if "error" not in rec:
                    done.add(rec["id"])
            except Exception:
                pass
    todo = [c for c in cands if c["id"] not in done]
    print(f"{len(cands)} candidates, {len(done)} done, {len(todo)} to do", flush=True)
    q = queue.Queue()
    for c in todo:
        q.put(c)
    stats = {"ok": 0, "err": 0}
    lock = threading.Lock()
    with OUT.open("a") as fh:
        threads = [threading.Thread(target=worker, args=(q, fh, lock, stats), daemon=True) for _ in range(2)]
        for t in threads:
            t.start()
        last = 0
        while any(t.is_alive() for t in threads):
            time.sleep(5)
            fh.flush()
            if stats["ok"] + stats["err"] - last >= 50:
                last = stats["ok"] + stats["err"]
                print(f"progress ok={stats['ok']} err={stats['err']}", flush=True)
    print(f"DONE ok={stats['ok']} err={stats['err']}")


if __name__ == "__main__":
    main()
