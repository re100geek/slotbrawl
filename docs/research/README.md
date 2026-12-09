# research/ — 로블록스 개발·성공 영상 520편 데이터셋

이 폴더는 `docs/youtube-500-success-analysis.md` 보고서의 원자료와 스크립트다.
모든 수치는 이 폴더의 파일에서 다시 계산할 수 있다.

> **저장소에 올리는 범위**: 파이프라인 스크립트, 집계 결과(`stats.*`, `patterns.*`), 표본 목록(`selected.csv`), LLM 분류 출력(`gemini/`, `llm/`)만 커밋한다.
> 원자료 덤프(`corpus.jsonl`, `candidates.json`, `selected.json`, `meta.jsonl`, `meta_html.jsonl`, `analysis_set.json`, `digest_top200.md`)는 5MB 규모의 수집 텍스트라 `.gitignore`로 제외했다. `collect_search.py`부터 순서대로 다시 돌리면 재생성된다.

## 파이프라인

| 단계 | 스크립트 | 입력 → 출력 |
| --- | --- | --- |
| 1. 검색 수집 | `collect_search.py` | 69개 쿼리 → `candidates.json` (1,426편, 재개 가능) |
| 2. 메타데이터 | `fetch_meta.py` | `selected.json` → `meta_html.jsonl` (설명문·업로드일·챕터) |
| 2-b. 백업 경로 | `enrich.py` | innertube `next` API (차단 시 403) → `meta.jsonl` |
| 3. 표본 선별 | `pick_sample.py` | `candidates.json` → `selected.json/.csv` (520편, 채널당 6편 제한) |
| 4. 코퍼스·통계 | `analyze_quant.py` | `selected.json` + meta → `corpus.jsonl`, `stats.json`, `stats.md` |
| 5. 개념 빈도 | `pattern_counts.py` | `corpus.jsonl` → `patterns.json/.md` |
| 6. LLM 분류 | `analyze_llm.py` / `gemini_batch.py` | `corpus.jsonl` → `gemini/*.json`, `llm/*.json` |
| 7. 읽기용 요약 | (인라인 스크립트) | `digest_top200.md` |

## 2026-12-09 실행 결과

- 후보 1,426 → 표본 520편 / 322채널 (개발·전략 부분집합 434편)
- 설명문 **517/520** (409,428자), 챕터 **345/520**, 업로드일 515/520
- 자막 0편: YouTube가 이 환경의 IP에 `Sign in to confirm you're not a bot` / `RequestBlocked`를 반환. `timedtext` 직접 호출은 200·0바이트, `get_transcript`는 FAILED_PRECONDITION.
- LLM: Gemini(`google/gemini-3.1-flash-lite`) 4배치 **20편** 성공 후 OpenRouter 계정 크레딧 0으로 402 → 무료 모델(`nvidia/nemotron-3-ultra-550b-a55b:free`) 1배치 **8편**. 합계 28편 구조화 분류.

## 재실행 시 주의

- `fetch_meta.py`는 3스레드에서 429가 잦다. `delay` 인자를 0.8~1.2로 주고 30분 간격으로 재실행하면 이어서 채워진다(이미 설명문이 있는 영상은 건너뜀).
- `analyze_llm.py`는 `LLM_CHAIN` 환경변수로 모델 목록을 바꿀 수 있다. OpenRouter 무료 모델은 추론 토큰을 많이 써서 `MAX_TOKENS`를 3000~4000으로 두고 `BATCH_SIZE` 8~10을 권장.
- Gemini를 대량으로 돌리려면 OpenRouter 크레딧이 필요하다(배치당 약 $0.002, 104배치면 $1~2).
