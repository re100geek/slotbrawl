#!/usr/bin/env python3
"""Step 5: Gemini (OpenRouter) batch analysis of the collected corpus.

Each batch of videos is sent with title + channel + views + duration + publish date +
description excerpt, and Gemini returns per-video structured findings as JSON.
Output: gemini/batch_XX.json  (resumable)
"""
import json, pathlib, os, sys, time, threading, queue
import urllib.request, urllib.error

HERE = pathlib.Path(__file__).parent
OUTDIR = HERE / "gemini"
OUTDIR.mkdir(exist_ok=True)
MODEL = os.environ.get("GEMINI_MODEL", "google/gemini-3.1-flash-lite")
BATCH = int(os.environ.get("BATCH_SIZE", "5"))

KEY = ""
for line in (HERE.parents[2] / ".env.openrouter").read_text().splitlines():
    if line.startswith("OPENROUTER_API_KEY="):
        KEY = line.split("=", 1)[1].strip()

SYSTEM = """너는 로블록스 게임 개발·성공 전략 리서치 분석가다. 유튜브 영상 메타데이터(제목, 설명문, 조회수, 길이, 업로드일)를 읽고 각 영상이 전달하는 '게임 개발/성공' 정보를 구조화한다.
설명문이 짧거나 정보가 없으면 추측하지 말고 confidence를 low로 두고 근거 있는 범위만 적는다. 없는 내용을 지어내지 마라.
반드시 JSON만 출력한다."""

USER_TMPL = """다음 {n}개 로블록스 관련 유튜브 영상 메타데이터를 각각 분석해 JSON 배열로 답하라.

각 항목 스키마:
{{
 "id": "영상 ID",
 "genre": "게임 장르/유형 (예: pvp arena, rng/luck, tycoon, simulator, horror, obby, party, tutorial-general 등)",
 "video_type": "영상 유형 (devlog / success-story / failure-postmortem / tutorial / analysis-opinion / earnings-report / tool-review / gameplay-promo 중 하나)",
 "core_loop": "영상이 설명하거나 보여주는 게임 코어 루프 한 문장 (정보 없으면 빈 문자열)",
 "hook": "첫 30초~1분 훅 장치 (예: 시간 제한 챌린지, 금액 공개, 반전 선언, 결과 선공개, 실패 예고)",
 "retention": ["영상이 말하는 플레이어 리텐션 장치 (최대 3개, 정보 없으면 빈 배열)"],
 "monetization": ["수익화 장치: game pass, dev product, premium payout, ads, cosmetics, battle pass 등 (최대 3개)"],
 "growth_tactic": ["유입/성장 전략: 썸네일, 쇼츠/틱톡, 스폰서 광고, 디스코드 커뮤니티, 업데이트 주기, 알고리즘 활용 등 (최대 3개)"],
 "key_claim": "영상이 주장하는 핵심 성공 요인 한 문장",
 "numbers": ["영상/설명에 나온 구체적 수치 (조회수 제외, 예: '3일 만에 2.3M 로벅스', 'D1 22%')"],
 "confidence": "high|medium|low"
}}

주의: 모든 필드는 한국어로 쓴다(고유명사·게임명은 원문 유지). 근거가 약하면 해당 필드는 빈 값.

영상 목록:
{videos}"""


def call(messages, model=MODEL, max_tokens=4000, temperature=0.2):
    body = {"model": model, "messages": messages, "max_tokens": max_tokens,
            "temperature": temperature, "response_format": {"type": "json_object"}}
    req = urllib.request.Request(
        "https://openrouter.ai/api/v1/chat/completions",
        data=json.dumps(body).encode(),
        headers={"Authorization": f"Bearer {KEY}", "Content-Type": "application/json",
                 "HTTP-Referer": "https://pickle.local", "X-Title": "slotbrawl-research"})
    with urllib.request.urlopen(req, timeout=300) as r:
        d = json.load(r)
    return d["choices"][0]["message"]["content"], d.get("usage")


def build_block(batch):
    lines = []
    for r in batch:
        desc = (r["description"] or "").strip().replace("\n", " ")[:900]
        lines.append(json.dumps({
            "id": r["id"], "title": r["title"], "channel": r["channel"],
            "views": r["views"], "duration_s": r["duration_s"],
            "published": r["publish_date"], "description": desc,
            "chapters": [c["t"] for c in (r["chapters"] or [])][:12],
        }, ensure_ascii=False))
    return "\n".join(lines)


def run_batch(ix, batch):
    fp = OUTDIR / f"batch_{ix:02d}.json"
    if fp.exists():
        return "skip"
    prompt = USER_TMPL.format(n=len(batch), videos=build_block(batch))
    mt = 1100
    err = "?"
    for attempt in range(6):
        try:
            txt, usage = call([{"role": "system", "content": SYSTEM},
                               {"role": "user", "content": prompt}], max_tokens=mt)
            data = json.loads(txt)
            items = data if isinstance(data, list) else data.get("videos") or data.get("results") or []
            if len(items) < len(batch) * 0.6:
                raise ValueError(f"short output {len(items)}/{len(batch)}")
            fp.write_text(json.dumps({"batch": ix, "model": MODEL, "usage": usage,
                                      "items": items}, ensure_ascii=False, indent=1))
            return f"ok {len(items)}"
        except urllib.error.HTTPError as e:
            err = f"HTTP {e.code}"
            if e.code == 402:
                mt = max(700, int(mt * 0.8))
            else:
                time.sleep(3 + attempt * 4)
        except Exception as e:
            err = f"{type(e).__name__}: {str(e)[:90]}"
            mt = max(700, int(mt * 0.9))
            time.sleep(2)
    return f"FAIL {err}"


def main():
    corpus = [json.loads(l) for l in (HERE / "corpus.jsonl").read_text().splitlines()]
    corpus.sort(key=lambda r: r["rank"])
    batches = [corpus[i:i + BATCH] for i in range(0, len(corpus), BATCH)]
    print(f"{len(corpus)} videos in {len(batches)} batches of {BATCH}", flush=True)
    q = queue.Queue()
    for i, b in enumerate(batches):
        q.put((i, b))
    lock = threading.Lock()
    res = {}

    def w():
        while True:
            try:
                i, b = q.get_nowait()
            except queue.Empty:
                return
            r = run_batch(i, b)
            time.sleep(1.0)
            with lock:
                res[i] = r
                print(f"batch {i}: {r}", flush=True)

    ths = [threading.Thread(target=w, daemon=True) for _ in range(int(os.environ.get("WORKERS","2")))]
    for t in ths:
        t.start()
    for t in ths:
        t.join()
    print("done", sum(1 for v in res.values() if v.startswith("ok")), "ok /", len(batches))


if __name__ == "__main__":
    main()
