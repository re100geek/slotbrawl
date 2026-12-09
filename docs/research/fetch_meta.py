#!/usr/bin/env python3
"""Step 2b: metadata + description from the watch-page HTML (fallback when innertube
`next` returns 403). The watch page still embeds ytInitialData with the description panel,
view count, date and chapter markers.

Output: meta_html.jsonl (resumable)
"""
import json, pathlib, re, sys, time, gzip, io, threading, queue
import urllib.request, urllib.error
from enrich import find_key, deep_get, text_of

HERE = pathlib.Path(__file__).parent
OUT = HERE / "meta_html.jsonl"
UA = ("Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 "
      "(KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36")


def get(url, timeout=30):
    req = urllib.request.Request(url, headers={
        "User-Agent": UA, "Accept-Language": "en-US,en;q=0.9",
        "Accept-Encoding": "gzip, deflate", "Accept": "text/html,*/*"})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        raw = r.read()
        if r.headers.get("Content-Encoding") == "gzip":
            raw = gzip.decompress(raw)
        return raw.decode("utf-8", "ignore")


def parse_html(vid, html):
    out = {"id": vid}
    key = "var ytInitialData = "
    i = html.find(key)
    data = None
    if i >= 0:
        dec = json.JSONDecoder()
        try:
            data, _ = dec.raw_decode(html[i + len(key):])
        except Exception:
            data = None
    m = re.search(r'"title":\s*"([^"]{1,300})","lengthSeconds"', html)
    if m:
        out["title"] = m.group(1)
    if data:
        prim = deep_get(data, "videoPrimaryInfoRenderer") or {}
        out["title"] = text_of(prim.get("title")) or out.get("title")
        out["date_text"] = text_of(prim.get("dateText"))
        vc = (prim.get("viewCount") or {}).get("videoViewCountRenderer") or {}
        out["views_text"] = text_of(vc.get("viewCount"))
        ad = [a for a in find_key(data, "attributedDescription", [])
              if isinstance(a, dict) and a.get("content")]
        out["description"] = ad[0]["content"] if ad else None
        owner = deep_get(data, "videoOwnerRenderer") or {}
        out["channel"] = text_of(owner.get("title"))
        out["channel_subs"] = text_of(owner.get("subscriberCountText"))
        markers = find_key(data, "macroMarkersListItemRenderer", [])
        out["chapters"] = [{"t": text_of(mk.get("title")), "at": text_of(mk.get("timeDescription"))}
                           for mk in markers if text_of(mk.get("title"))][:60]
    if not out.get("description"):
        i = html.find('"attributedDescription":{"content":"')
        if i > 0:
            seg = html[i + len('"attributedDescription":{"content":"'):i + 20000]
            end = seg.find('","commandRuns"')
            if end < 0:
                end = seg.find('"}')
            out["description"] = seg[:end].encode().decode("unicode_escape", "ignore") if end > 0 else None
    return out


def worker(q, fh, lock, stats):
    while True:
        try:
            item = q.get_nowait()
        except queue.Empty:
            return
        vid = item["id"]
        try:
            html = get(f"https://www.youtube.com/watch?v={vid}&hl=en")
            rec = parse_html(vid, html)
            rec["bytes"] = len(html)
            rec["has_description"] = bool(rec.get("description"))
            with lock:
                fh.write(json.dumps(rec, ensure_ascii=False) + "\n")
                stats["ok"] += 1
                if rec["has_description"]:
                    stats["desc"] += 1
        except Exception as e:
            with lock:
                stats["err"] += 1
                fh.write(json.dumps({"id": vid, "error": f"{type(e).__name__}: {str(e)[:80]}"}, ensure_ascii=False) + "\n")
        time.sleep(float(sys.argv[2]) if len(sys.argv) > 2 else 0.2)


def main():
    src = HERE / (sys.argv[1] if len(sys.argv) > 1 else "selected.json")
    items = json.loads(src.read_text())
    done = set()
    if OUT.exists():
        for line in OUT.read_text().splitlines():
            try:
                r = json.loads(line)
                if "error" not in r and r.get("has_description"):
                    done.add(r["id"])
            except Exception:
                pass
    todo = [i for i in items if i["id"] not in done]
    print(f"{len(items)} items, {len(done)} with description, {len(todo)} to fetch", flush=True)
    q = queue.Queue()
    for i in todo:
        q.put(i)
    stats = {"ok": 0, "err": 0, "desc": 0}
    lock = threading.Lock()
    t0 = time.time()
    with OUT.open("a") as fh:
        ths = [threading.Thread(target=worker, args=(q, fh, lock, stats), daemon=True) for _ in range(3)]
        for t in ths:
            t.start()
        while any(t.is_alive() for t in ths):
            time.sleep(5)
            fh.flush()
            print(f"ok={stats['ok']} desc={stats['desc']} err={stats['err']} {time.time()-t0:.0f}s", flush=True)
    print(f"DONE ok={stats['ok']} desc={stats['desc']} err={stats['err']} in {time.time()-t0:.0f}s")


if __name__ == "__main__":
    main()
