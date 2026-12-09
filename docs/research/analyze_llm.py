#!/usr/bin/env python3
"""Step Solver: LLM batch analysis of the corpus via OpenRouter.

Model chain (first that works wins per batch):
  - google/gemini-3.1-flash-lite  : the requested Gemini tier; the key's credit
    balance only allows a couple of requests, so in practice the run falls through
    to the free models below and this is reported as such.
  - nvidia/nemotron-3-ultra-550b-a55b:free
  - google/gemma-4-31b-it:free
Output: llm/batch_XX.json (resumable, model recorded per batch)
"""
import json, pathlib, os, time, threading, queue
import urllib.request, urllib.error

HERE = pathlib.Path(__file__).parent
OUTDIR = HERE / "llm"
OUTDIR.mkdir(exist_ok=True)

MODELS = os.environ.get(
    "LLM_CHAIN",
    "google/gemini-3.1-flash-lite,nvidia/nemotron-3-ultra-550b-a55b:free,google/gemma-4-31b-it:free",
).split(",")
BATCH = int(os.environ.get("BATCH_SIZE", "8"))
MAXTOK = int(os.environ.get("MAX_TOKENS", "3000"))

KEY = ""
for line in (HERE.parents[2] / ".env.openrouter").read_text().splitlines():
    if line.startswith("OPENROUTER_API_KEY="):
        KEY = line.split("=", 1)[1].strip()

SYSTEM = """너는 로블록스 게임 개발·성공 전략 리서치 분석가다. 유튜브 영상 메타데이터(제목, 설명문, 조회수, 길이, 업로드일)를 읽고 각 영상이 전달하는 게임 개발/성공 정보를 구조화한다.
설명문이 짧거나 정보가 없으면 추측하지 말고 confidence를 low로 두고 근거 있는 범위만 적는다. 없는 내용을 지어내지 마라.
출력은 다른 텍스트 없이 JSON 객체 하나: {"videos": [ ... ]} 형태. 각 항목은 서술을 짧게(한 문장, 40자 내외) 유지해 토큰을 아낀다."""

USER_TMPL = """다음 {n}개 영상 메타데이터를 각각 분석해 {{"videos": [...]}} JSON으로만 답하라. 항목은 정확히 {n}개, 입력 순서대로.

각 항목 스키마:
{{"id":"영상 ID","genre":"게임 장르/유형","video_type":"devlog|success-story|failure-postmortem|tutorial|analysis-opinion|earnings-report|tool-review|gameplay-promo","core_loop":"설명된 코어 루프 한 문장","hook":"영상 훅 장치","retention":["리텐션 장치 최대3"],"monetization":["수익화 장치 최대3"],"growth_tactic":["유입/성장 전략 최대3"],"key_claim":"핵심 성공 요인 한 문장","numbers":["설명에 나온 구체 수치"],"confidence":"high|medium|low"}}

모든 값은 한국어(고유명사 유지). 근거 없으면 빈 문자열/빈 배열.

영상 목록:
{videos}"""


def call(messages, model, max_tokens=MAXTOK, temperature=0.2):
    body = {"model": model, "messages": messages, "max_tokens": max_tokens,
            "temperature": temperature, "response_format": {"type": "json_object"}}
    req = urllib.request.Request(
        "https://openrouter.ai/api/v1/chat/completions",
        data=json.dumps(body).encode(),
        headers={"Authorization": f"Bearer {KEY}", "Content-Type": "application/json",
                 "HTTP-Referer": "https://pickle.local", "X-Title": "slotbrawl-research"})
    with urllib.request.urlopen(req, timeout=300) as r:
        d = json.load(r)
    if d.get("error"):
        raise RuntimeError(str(d["error"])[:200])
    return d["choices"][0]["message"]["content"], d.get("usage")


def build_block(batch):
    lines = []
    for r in batch:
        desc = (r["description"] or "").strip().replace("\n", " ")[:800]
        lines.append(json.dumps({
            "id": r["id"], "title": r["title"], "channel": r["channel"],
            "views": r["views"], "duration_s": r["duration_s"],
            "published": r["publish_date"], "description": desc,
            "chapters": [c["t"] for c in (r["chapters"] or [])][:10],
        }, ensure_ascii=False))
    return "\n".join(lines)


def extract_items(txt):
    data = json.loads(txt)
    if isinstance(data, list):
        return data
    for k in ("videos", "items", "results", "data", "분석", "영상"):
        if isinstance(data.get(k), list):
            return data[k]
    if "id" in data:
        return [data]
    for v in data.values():
        if isinstance(v, list) and v and isinstance(v[0], dict) and "id" in v[0]:
            return v
    return []


def run_batch(ix, batch):
    fp = OUTDIR / f"batch_{ix:03d}.json"
    if fp.exists():
        return "skip"
    prompt = USER_TMPL.format(n=len(batch), videos=build_block(batch))
    last = "?"
    for model in MODELS:
        mt = MAXTOK
        for attempt in range(3):
            try:
                txt, usage = call([{"role": "system", "content": SYSTEM},
                                   {"role": "user", "content": prompt}], model, max_tokens=mt)
                items = extract_items(txt)
                if len(items) < max(1, len(batch) * 0.5):
                    raise ValueError(f"short output {len(items)}/{len(batch)}")
                fp.write_text(json.dumps({"batch": ix, "model": model, "usage": usage,
                                          "items": items}, ensure_ascii=False, indent=1))
                return f"ok {len(items)} [{model.split('/')[-1]}]"
            except urllib.error.HTTPError as e:
                last = f"HTTP {e.code} {model.split('/')[-1]}"
                if e.code == 429:
                    time.sleep(8 + attempt * 8)
                elif e.code == 402:
                    break
                else:
                    time.sleep(2 + attempt * 3)
            except Exception as e:
                last = f"{type(e).__name__}: {str(e)[:70]}"
                mt = max(1200, int(mt * 0.85))
                time.sleep(2)
    return f"FAIL {last}"


def main():
    corpus = [json.loads(l) for l in (HERE / "corpus.jsonl").read_text().splitlines()]
    corpus.sort(key=lambda r: r["rank"])
    batches = [corpus[i:i + BATCH] for i in range(0, len(corpus), BATCH)]
    print(f"{len(corpus)} videos in {len(batches)} batches of {BATCH}; chain={MODELS}", flush=True)
    q = queue.Queue()
    for i, b in enumerate(batches):
        q.put((i, b))
    lock = threading.Lock()
    res = {}
    t0 = time.time()

    def w():
        while True:
            try:
                i, b = q.get_nowait()
            except queue.Empty:
                return
            r = run_batch(i, b)
            with lock:
                res[i] = r
                if not r.startswith("skip"):
                    print(f"batch {i:03d}: {r} ({time.time()-t0:.0f}s)", flush=True)

    ths = [threading.Thread(target=w, daemon=True) for _ in range(int(os.environ.get("WORKERS", "2")))]
    for t in ths:
        t.start()
    for t in ths:
        t.join()
    ok = sum(1 for v in res.values() if v.startswith("ok"))
    print(f"done {ok} ok / {len(batches)}")


if __name__ == "__main__":
    main()
