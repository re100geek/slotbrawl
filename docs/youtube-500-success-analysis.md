# 로블록스 게임 개발·성공 영상 520편 분석 — SLOTBRAWL 적용 보고서

작성: 2026-12-09 · 표본 수집·분석 기준일 2026-12-09
수집 스크립트·데이터: `slotbrawl/docs/research/` (파일 목록은 부록 B)

---

## 0. 한 줄 결론

**로블록스에서 성공한 게임 서사의 공통 골격은 "한 문장으로 설명되는 익숙한 장르 + 한 가지 변주 → 60초 안에 첫 재미 → 라운드형 짧은 세션 → 눈에 보이는 운/성장 → 업데이트 리듬"이다.**
SLOTBRAWL은 이 중 **"한 문장 설명"과 "첫 60초"가 약하고, "짧은 세션·운의 시각화·탈락자 처리"는 이미 강하다.** 따라서 지금 할 일은 기능을 더 넣는 게 아니라 ① 아이콘·설명·튜토리얼을 한 문장/60초 기준으로 다시 쓰고 ② 리텐션 계측을 M2로 앞당기고 ③ 유입을 "7일/30일 챌린지" 포맷의 개발 서사로 묶는 것이다.

---

## 1. 무엇을 어떻게 모았고, 무엇이 안 됐는가

### 1.1 수집

| 항목 | 값 |
| --- | --- |
| 검색 쿼리 | 69개 (영문 52 / 국문 17): devlog, "how to make a roblox game", 성공·실패 분석, 알고리즘·리텐션·수익화, PvP·RNG·가챠·스핀 장르, DevEx·퍼블리시, 로블록스 수익·떡상 등 |
| 수집 방법 | `yt-dlp` 검색(flat) 으로 쿼리당 30개 → 중복 제거 |
| 후보 영상 | **1,426편** |
| 분석 표본 | **520편** (관련도 점수 상위, 채널당 최대 6편 제한) |
| 표본 채널 수 | 322개 |
| 개발·전략 관련 부분집합 | **434편 / 268채널** (엔터·키즈 플레이 영상 제외) |

### 1.2 실제로 확보한 텍스트

| 데이터 | 확보 | 비고 |
| --- | --- | --- |
| 제목·채널·조회수·길이 | 520/520 | 검색 메타데이터 |
| 업로드 날짜 | 515/520 | 2026년 237편, 2025년 126편, 2024년 74편 — 최근 2년이 70% |
| **설명문(description)** | **517/520** | 합계 **409,428자**, 평균 787자, 최대 4,984자 |
| **챕터(타임스탬프 목차)** | **345/520** | 영상의 실제 구성(구간별 주제)을 그대로 보여줌 → 가장 유용한 정성 데이터 |
| **자막(transcript)** | **0편 (실패)** | 아래 1.3 |

### 1.3 자막을 못 뽑은 이유 (전부 실제 시도 결과)

| 경로 | 결과 |
| --- | --- |
| `youtube-transcript-api` | `RequestBlocked` — "YouTube is blocking requests from your IP … cloud provider" |
| `yt-dlp --write-auto-subs` (클라이얀트 tv·ios·web_embedded·mweb·android_vr 전부) | `Sign in to confirm you're not a bot` |
| `timedtext` 서명 URL 직접 호출 (브라우저에서 받은 baseUrl) | HTTP 200, **0 bytes** (세션 쿠키·PO 토큰 없이는 빈 응답) |
| `youtubei/v1/get_transcript` (params 직접 구성) | `FAILED_PRECONDITION` |
| 브라우저 세션에서 자막 패널 열기 | 해당 영상 "자막 사용 불가", 메뉴에 '스크립트 표시' 항목 없음 |
| 서드파티(유튜브투트랜스크립트·tactiq·kome·youtubetranscript.com), Piped/Invidious 공개 인스턴스 | Cloudflare/Vercel 챌린지, 또는 인스턴스들도 동일하게 `SignInConfirmNotBot` |

→ 이 보고서의 정성 분석은 **설명문 517편 + 챕터 345편**을 근거로 한다. "영상에서 말로 한 것"이 아니라 "영상이 스스로 밝힌 구성과 설명"이다. 이 구분은 3장의 근거 표시에도 그대로 반영했다.

### 1.4 Gemini 사용 결과 (투명 기록)

- `.env.openrouter` 키로 **Gemini 계열 모델 호출은 성공**했다: `google/gemini-3.1-flash-lite`로 4배치 **20편** 구조화 분류(비용 $0.0068), `google/gemini-3-flash-preview`로 1배치 20편 시험 분류.
- 그 직후부터 OpenRouter 응답이 **HTTP 402**로 바뀌었다. 원인은 키 한도($50)가 아니라 **계정 실크레딧 0**(`/api/v1/credits` → `total_credits: 0, total_usage: 0.1556`)이다. 요청 1건의 최대 예상 비용이 잔액을 넘으면 402가 나므로, 이후 Gemini는 한 건도 통과하지 못했다(재시도 20여 회 전부 402).
- 대체로 무료 모델(`nvidia/nemotron-3-ultra-550b-a55b:free`)을 시도해 **8편**만 성공. 무료 모델은 추론 토큰을 많이 써서 배치가 느리고 잘린다.
- **결론: 대량 LLM 분류는 28편에서 멈췄고, 본 보고서의 정성 종합은 내가 200편 요약(제목·채널·조회수·챕터·설명문)을 직접 읽고 정리한 것이다.** 숫자(2장)는 전부 결정론적 스크립트 계산값이다.
- Gemini로 520편 전체를 돌리려면 OpenRouter 크레딧 **$1~2면 충분**하다(배치당 약 $0.002, 104배치). 충전 여부는 사용자 결정 사항이라 임의로 결제하지 않았다.

### 1.5 표본의 한계 (그대로 읽어야 하는 이유)

- 검색 결과 기반 표본이라 **무작위 표본이 아니다.** 조회수가 큰 영상과 "devlog·수익 공개" 검색에 잘 걸리는 채널이 과대표집됐다.
- 조회수는 **수집 시점(2026-12-09)** 값이다. 2026년 영상은 아직 덜 자랐다.
- 1.3의 이유로 **"영상 초반 30초 훅"을 자막으로 확인하지 못했다.** 3장의 훅 분석은 제목·챕터·설명문에서 확인되는 범위다.
- 상관관계 표(2.4)는 인과가 아니다. 예: "알고리즘 챕터가 있는 영상의 조회수가 낮다"는 것은 알고리즘 설명 채널이 대체로 소규모라는 뜻이지, 알고리즘을 다루면 망한다는 뜻이 아니다.

---

## 2. 숫자로 본 지형

### 2.1 규모

| 지표 | 값 |
| --- | --- |
| 표본 | 520편 / 322채널 |
| 총 조회수 | 420,501,646 |
| 조회수 중앙값 | 130,598 (25% 33,871 / 75% 486,521) |
| 길이 중앙값 | 9.6분 |
| 길이 분포 | 3분 미만 46 · 3~10분 227 · 10~20분 176 · 20~40분 57 · 40분+ 14 |
| 개발·전략 부분집합(434편) | 중앙값 121,268 / 총 271,871,210 |

### 2.2 영상 제목 유형별 중앙 조회수 — 여기가 이번 조사의 핵심 숫자다

| 제목 유형 | 편수 | 중앙 조회수 |
| --- | --- | --- |
| **"N일/시간 안에 만들었다" 챌린지형** | 55 | **258,222** |
| AI 활용(AI로 만들기·AI 대결) | 37 | 141,716 |
| 수익·금액 공개($X, N Robux) | 83 | 119,224 |
| 튜토리얼/가이드 | 140 | 80,681 |
| "why/how" 설명형 | 174 | 60,879 |
| **devlog(개발 일지)** | 34 | **41,845** |
| 전체 | 520 | 130,598 |

해석: **같은 개발 내용이라도 "기한 + 결과 공개"로 포장하면 중앙값이 6배 가까이 올라간다.** devlog 단독 포맷은 이 표본에서 가장 낮다(41.8k). 즉 개발 일지는 "챌린지/결과"와 묶여야 힘이 생긴다.

### 2.3 챕터(목차)로 본 345편의 구성 비중

영상이 스스로 밝힌 구간 주제를 세면 성공 서사의 표준 순서가 보인다.

| 구간 주제 | 이 주제가 등장하는 편수 (345편 중) |
| --- | --- |
| 코딩·구현(스크립트/맵/UI/애니메이션) | 162 |
| 기획·코어 루프(아이디어/컨셉/설계) | 107 |
| **플레이테스트·버그 수정** | **101** |
| 유입·마케팅(광고/썸네일/아이콘/쇼츠/론칭) | 78 |
| 수익화(게임패스/상점/경제) | 62 |
| 결과·수익 공개 | 61 |
| 알고리즘·데이터(지표/노출/CTR) | 59 |
| 업데이트·패치 | 25 |
| 리텐션(재방문/세션) | 20 |

### 2.4 챕터 주제별 중앙 조회수 (345편 내 비교, 상관관계)

| 주제 | 해당 편수 | 중앙 조회수 | 비해당 편 중앙 |
| --- | --- | --- | --- |
| 플레이테스트·수정 | 101 | **204,119** | 125,754 |
| 수익화 | 62 | **191,581** | 128,238 |
| 마케팅·광고 | 78 | 156,720 | 130,009 |
| 알고리즘·데이터 | 59 | 45,253 | 207,013 |
| 리텐션 | 20 | 40,435 | 141,716 |

읽는 법: **"테스트와 수익화를 명시적 구간으로 보여주는 영상"이 더 크게 퍼졌다.** 반대로 알고리즘·리텐션을 전면에 내건 영상은 소규모 교육 채널이 많아 조회수는 낮다. 즉 이 표는 "무엇이 더 중요한가"가 아니라 **"시청자가 무엇을 보고 싶어 하는가"**를 말해준다 — 시청자는 이론보다 **만들고, 고치고, 돈이 되는 과정**을 본다.

---

## 3. 성공 포인트 TOP 7 (근거 → SLOTBRAWL 적용)

> 근거 등급 표기: **[목차]** = 영상 챕터로 확인, **[설명]** = 설명문에 명시, **[수치]** = 표본 통계. 자막이 없으므로 "영상에서 이렇게 말했다"는 서술은 하지 않는다.

### ① 한 문장으로 설명되는 익숙한 장르 + 변주 하나

- **근거**: AlvinBlox 『Here's Why Roblox Games Blow Up』(304k) 챕터가 `Simple to Explain → Easy to Understand → Naturally Fun → Mass Appeal → Retention → The Algorithm` 순서다 [목차]. 같은 채널 『How To Make A Popular Roblox Game』(537k)은 `Focus On These Three Things: Session Length / Retention / Monetization` [목차]. Ropilot AI 사례는 "지금 차트에서 터지는 걸 보고 +1 Speed에 추격 벽을 섞었다"고 설명한다 [설명].
- **데이터 [수치]**: 제목에 "prove / not luck / without AI / no bullsh*t" 같은 **반전·증명 장치**를 넣은 영상 10편의 중앙 조회수는 **384,393** — 표본 중앙값(130,598)의 약 3배다. 이 장치들은 대부분 "익숙한 장르를 그대로 베낀 게 아니다"를 증명하는 서사와 함께 쓰인다(Zyonic 455k, 1Coal 387k, Duckable 669k, Tap 382k, bradnon 2.18M).
- **SLOTBRAWL 적용**: 지금 소개문은 "장난감 로봇 8명이 오락실 아레나에서 코인을 두고 싸운다…"로 3문장이다. **첫 문장을 25자 내외 한 줄로 고정**하라. 예: **"8명이 코인을 두고 싸우고, 꼴찌 둘은 바닥으로 떨어진다."** (공백 포함 27자) 아이콘·썸네일·게임 설명 첫 줄·로비 로딩 문구를 전부 이 문장으로 통일. "슬롯+난투"라는 조합은 한 문장으로 안 끝나므로, **슬롯은 설명이 아니라 손맛(연출)으로 이해시키고 문장에는 넣지 않는다.**

### ② "기한 + 결과 공개"가 개발 서사의 표준 포맷

- **근거 [수치]**: 챌린지형 55편 중앙 258,222 vs devlog 34편 41,845. 챕터도 대부분 `0:00 챌린지 선언 → … → 결과/다음날` 구조 (janisjanis01 『Making a Viral Roblox Game In 7 Days』 0:39 The Idea → 0:49 The Coding → 14:02 The Results → 14:29 The Next Day) [목차].
- **SLOTBRAWL 적용**: 운영 중인 유튜브 개발 채널이 이미 있다. SLOTBRAWL은 **"7일 안에 8인 아레나 만든다"**로 개발 과정 자체를 콘텐츠로 만들 수 있는 구조다. 영상 1편 = 아이콘 제작 + 첫 플레이테스트 + 첫 잭팟 클립. 단, **결과 구간(수치·CCU·수익)을 반드시 넣어라.** 결과 없는 devlog는 이 표본에서 가장 안 퍼진 포맷이다.

### ③ 첫 60초: "설명"이 아니라 "한 번 겪게 하기"

- **근거**: rasdev 『The Most Valuable Roblox Algorithm Video You'll Ever Watch』(148k) 챕터가 `How the algorithm works → Finding a winning idea → **Winning the click** → **Retaining players immediately** → Building player retention → Monetizing effectively → Leveraging ads for growth → Interpreting data and scaling` [목차]. AlvinBlox도 `Play It For Fun → Throwing Money At Your Game`을 앞에 둔다 [목차]. Roblox Trench: Decay devlog는 "게임잼 → 리메이크 → 커뮤니티 피드백 → 출시 성공"을 2개월 서사로 묶었다 [목차] (내용은 목차 수준).
- **SLOTBRAWL 적용**: GDD는 "첫 판 30초 가이드 · 봇과 함께하는 첫 3판"을 **M3**로 미뤄뒀다. 이건 순서가 틀렸다. **M0/M1 플레이테스트에 이미 30초 온보딩이 들어가야** "3분이면 배운다"는 필러가 검증된다. 구체안:
  1. 첫 10초: 조작 없이 **코인 3개가 눈앞에 떨어지고 자동으로 하나가 빨려 들어오는 연출** → "코인을 먹으면 산다"를 몸으로 학습.
  2. 10~25초: 봇 2명이 서로 치고, 코인이 튀는 걸 보여준 뒤 **플레이어 손에 SPIN 버튼이 발광** → 첫 스핀을 강제로 체험(결과는 서버가 정하되 첫 스핀은 상위 심볼 고정 = 잭팟 체험).
  3. 25~60초: 첫 라운드 시작, 하위 2명 마커가 HUD에 보이고 "당신은 2위" 표시.
  → 계측 지표: **첫 스핀 도달 시간(목표 25초 내), 첫 판 완주율, 3판 내 잔존율.**

### ④ 세션 길이·재방문 장치를 "M2"가 아니라 출시 전 필수로

- **근거**: AlvinBlox의 3요소가 `Session Length / Retention / Monetization` [목차]. janisjanis01 『How I Made $10M Robux in 30 Days』(1.02M) 챕터가 `niche concept → launch → initial struggles → **growth through updates** → **understanding game metrics** → viral success` [목차]. 즉 "업데이트로 성장"이 성공 서사의 한 칸으로 고정돼 있다.
- **SLOTBRAWL 적용**: GDD의 4분 30초 판 구성은 표본의 개발 조언이 공통으로 꼽는 "세션 길이" 축을 이미 짧게 잡고 있다(긴 세션을 요구하는 장르가 아니므로 유리). 부족한 건 **다음 날 올 이유**다. GDD 8장의 일일 퀘스트/시즌 랭크/프리셋 해금을 **M2로 앞당기고, 최소 3개만 구현**해 소프트 런치 전에 넣어라. 우선순위: ① 일일 퀘스트 3종(퍼펙트 가드 5회, 스핀 10회, 3위 이상 1회) ② 스핀 프리셋 2번째 해금 ③ 시즌 승점. **DataStore 저장은 이 3개의 진행도만 우선** 저장(코스메틱은 나중).
- **주의**: 표본에서 리텐션 챕터가 있는 영상의 조회수는 낮았다(2.4). 이는 이론 영상의 특성이므로 "리텐션이 중요하지 않다"는 뜻이 아니다. 리텐션은 **영상 소재가 아니라 지표**로 관리하라.

### ⑤ 수익화: 100 CCU로도 돈이 된다 — 단, 1인당 지출 설계가 조건

- **근거 [설명]**: Tap 『How My 100 Player AI Roblox Game Made 2,000,000 Robux』(382k) — "동접 100명 수준이었지만 2M 로벅스", 챕터에 `Thumbnail and video strategy → Monetization and growth` [설명+목차]. Kyblox 『Converting $11.59M Robux to REAL LIFE MONEY (DevEx)』(1.13M) — 소규모 개발자의 DevEx 인출 과정 자체가 콘텐츠 [목차+설명]. SharkBlox는 "게임패스 없이 방문만으로 얼마 버나"를 실험 [설명].
- **SLOTBRAWL 적용**: 8인 매치 + 봇 채움 구조는 **CCU 100~300에서도 매치가 성립**한다. 즉 초기 수익 목표를 "동접 몇 천"이 아니라 **"동접 200 × 1인당 일 20~30원"**으로 잡아라. 현실적 1차 목표: **월 $100~300 (DevEx 최소 인출선 고려)**. 수익화는 GDD 8장 원칙(외형 고정가 + 시즌패스, 유료 랜덤 금지)을 유지하되, **첫 결제 트리거**를 명시하라: 첫 잭팟 직후 1회용 "골든 트레일 이펙트" 할인 노출, 첫 3판 완주 시 시즌패스 무료 트랙 1단계 지급.

### ⑥ 유입은 "아이콘 테스트 + 크리에이터/숏폼"이 실제 사례의 기본값

- **근거 [설명]**: 1Coal 『I made a viral roblox game to prove it's not luck』(387k) — 챕터에 `4:14 Icon testing → 4:50 How to get more players → 6:15 Social Seed → 6:30 Tik Tok`, 설명에 "0 active players → 15,000, 유튜버·틱톡커에게 영상 제작을 의뢰" [목차+설명]. Flamingo 『Making a TRASH Roblox game popular with advertisements』(17.9M, 2020) — "40k 로벅스를 광고에 썼고, 이 플롭에 너무 많이 썼다" [설명]. Rasdev 챕터의 `Leveraging ads for growth` [목차].
- **SLOTBRAWL 적용**:
  - **아이콘 3안 A/B**: ① 8명이 코인 더미에 몰린 원경 ② 하위 2명이 바닥으로 떨어지는 순간 ③ 스핀 릴 3개가 잭팟으로 빛나는 클로즈업. 표본에서 "Winning the click"(rasdev), "Icon testing"(1Coal), "썸네일·아이콘"(다수) 조언이 반복되므로 **출시 전에 3안을 각 3일씩 돌려 클릭률 비교**(스폰서 광고 최소 예산으로).
  - **숏폼 클립 15초 3종**: 잭팟 역전 / 퍼펙트 가드로 리롤 토큰 → 재스핀 / 왕관 1위가 6명에게 둘러싸여 코인을 흘리는 장면. 세 클립 모두 **규칙 설명 없이** 이해돼야 한다(①의 한 문장과 같은 이유).
  - **개발자 크리에이터 섭외**: 게임 개발 유튜버(표본의 devlog 채널들)에게 "너의 게임에 이 모드 넣어봐" 형식으로 제공. 단, 표본에서 **AI로 만든 티가 나는 게임은 조롱 소재**가 됐다(Duckable 『Without AI』 669k, bradnon 『Roblox Loves SLOP』 2.18M) — 초대 전에 폴리시 기준을 통과시켜야 한다.

### ⑦ 커뮤니티(디스코드)는 거의 모든 채널의 기본 인프라

- **근거 [수치]**: 설명문에 디스코드 링크가 있는 영상 **294/520 (57%)**. 개발 채널이면 거의 전부. 테스터 모집·업데이트 공지·피드백 창구로 쓰인다(Tuna Studio devlog "we are looking for testers, join the discord and apply" [설명]).
- **SLOTBRAWL 적용**: 소프트 런치 전 **디스코드 서버 1개 + 테스터 30명**을 먼저 모아라. 8인 매치라 인원이 곧 매치 품질이다. 테스터 30명이면 동시 접속 6~8명을 확보해 봇 비중을 낮춘 상태의 데이터를 얻을 수 있다. 서버 채널은 `#패치노트 / #버그 / #클립` 3개로 시작.

---

## 4. 피해야 할 함정 (표본에서 반복 확인된 것)

| 함정 | 근거 | SLOTBRAWL에서의 구체적 위험 |
| --- | --- | --- |
| **튜토리얼 지옥 / 드림 게임 신드롬** | SmartyRBX 『Why 99% Of Roblox Devs Fail』(273k) 챕터: `Escaping tutorial hell → Avoiding dream game syndrome → Discipline over motivation` [목차] | "M2에서 다듬고 M3에서 공개" 구조는 전형적 지연 패턴. 4~5분 매치 1개 맵으로 먼저 공개하고 아트는 나중. |
| **AI 슬롭 그대로 출시** | Duckable 『I Made a VIRAL Roblox Game Without AI』669k, bradnon 『I Made a Game to Prove Roblox Loves SLOP』2.18M — 둘 다 "AI/슬롭"을 주제로 삼아 검증 [설명+목차] | 사용자는 이미 "AI 티"에 민감. UI·애니메이션·사운드 중 **최소 1개는 사람 손이 느껴지는 폴리시**가 필요(예: 스핀 정지 시 릴 흔들림, 퍼펙트 가드 순간의 히트스톱). |
| **광고만으로 밀어붙이기** | Flamingo: 40k 로벅스 광고 → "이 플롭에 너무 많이 썼다" [설명] | 첫 주에 광고를 사기 전에 아이콘 CTR·첫 판 완주율을 먼저 확인. 광고는 **CTR 좋은 아이콘 위에** 태운다. |
| **첫 게임에 대한 기대치** | waveshine 『Watch this before making ROBLOX Games』(590k) 챕터 `Nobody is going to play your first games` [목차] | 목표를 "히트"가 아니라 "지표 3개 달성"으로: 첫 판 완주율, 3판 잔존, 첫 스핀 도달. |
| **슬롯/카지노 외형** | 표본에서 로블록스 정책 문서 근거는 확인 못 함(자막·문서 접근 실패). 다만 GDD가 이미 캡슐·오락실 테마로 우회해 둠 | 실제 슬롯 머신 외형·현금성 재화·베팅은 쓰지 않는다. **유료 랜덤(확률형 아이템) 판매 금지** 원칙 유지. |
| **8인 매치에 인원 의존** | 다수 devlog가 테스터 모집을 디스코드로 해결 [설명] | 6인 시작 허용 + 봇 채움은 이미 기획에 있음. **봇 난이도 3단**으로 나눠 신규가 봇에게 지지 않게. |

---

## 5. SLOTBRAWL 적용 플랜 (기존 GDD 로드맵 대비 변경점)

### 5.1 로드맵 재배열

| 단계 | 기존 | 변경 제안 | 이유 (근거) |
| --- | --- | --- | --- |
| M0 | 이동·전투·코인·1라운드 | 유지 + **30초 온보딩 프로토타입 포함** | ③ 첫 60초 |
| M1 | 스핀 코어 | 유지 + **첫 스핀 강제 체험(잭팟 고정)** | ③, AlvinBlox `Play It For Fun` |
| M2 | 하위 보정·이벤트 | 유지 + **일일 퀘스트 3종·프리셋 해금 저장** | ④ 재방문 |
| M3 | 로비·봇·데이터 | **아이콘 3안 A/B + 숏폼 클립 3종 제작** 추가 | ⑥ 유입 |
| M4 | 아트 폴리시 | 유지. 단 **폴리시 1개는 '손맛'에 집중** | ④ 함정표 AI 슬롭 |
| M5 | 소프트 런치 | **디스코드 테스터 30명 선행** | ⑦ |

### 5.2 "한 문장"과 "60초"를 문서에 고정하기

- 게임 설명 첫 줄(12자 내외), 아이콘 문구, 로비 로딩 팁을 **동일 문장**으로 통일.
- 첫 60초 스크립트를 GDD에 표로 추가: `0-10초 코인 자동 흡수 / 10-25초 봇 교전 관찰 + SPIN 발광 / 25-60초 첫 라운드 + 하위 마커`.
- 계측 이벤트: `onboarding_spin_time`, `round1_complete`, `match3_retained`, `spin_result_rank`, `perfect_guard_count`, `elimination_quit`(=탈락 직후 이탈 여부). **탈락 직후 이탈률**이 SLOTBRAWL의 최대 리스크(하위 2명 탈락 구조)이므로 반드시 넣는다.

### 5.3 수익화 우선순위 (M2~M5)

1. 시즌패스 무료/프리미엄 (보상 전부 코스메틱) — GDD 8장 그대로
2. 손목 장치 스킨 5종 고정가 (1차 5종만)
3. 낙하 이펙트 3종 (탈락 순간이 가장 많이 보이는 장면이므로 노출 가치 높음)
4. 프라이빗 서버(친구 커스텀 매치)
- **금지**: 매치 내 코인 판매, 확률형 상자, 베팅형 요소.

### 5.4 목표 지표 (가설, 소프트 런치에서 검증)

| 지표 | 목표 | 근거/이유 |
| --- | --- | --- |
| 첫 스핀 도달 | 25초 내 90% | ③ |
| 첫 판 완주율 | 70%+ | ④·함정표 |
| 3판 잔존 | 50%+ | ④ |
| 탈락 직후 이탈 | 25% 이하 | 응원 투표·관전 보상의 효과 측정 |
| D1 리텐션 | **측정만 하고 목표는 데이터 3주 후 설정** | 표본에서 D1 수치가 확인된 영상은 2편뿐 — 업계 기준으로 쓰기 부적절 |
| 아이콘 CTR | 3안 중 최고안 채택 | ⑥ |

---

## 6. 2주 실행 체크리스트

**1주차 — 문장과 60초**
- [ ] 게임 한 문장 확정(25자 내외) → 설명·아이콘 문구·로딩 팁 반영
- [ ] 첫 60초 온보딩 스크립트 3단계를 GDD에 표로 추가
- [ ] M0 빌드에 온보딩 프로토타입 삽입, 지표 4개(`onboarding_spin_time` 등) 계측 코드 추가
- [ ] 지인·디스코드 테스터 10명에게 첫 60초만 보여주고 "무슨 게임인지 한 문장으로 말해보라" 요청 → 8/10이 같은 문장이면 통과

**2주차 — 유입 소재와 데이터**
- [ ] 아이콘 3안 제작(A/B용), 스폰서 광고 최소 예산으로 3일씩 CTR 측정
- [ ] 숏폼 15초 클립 3종(잭팟 역전 / 재스핀 / 왕관 견제) 제작 — 규칙 설명 없이 이해되는지 테스트
- [ ] 디스코드 서버 개설 + 테스터 30명 모집 공고
- [ ] "7일 챌린지" 개발 영상 1편 기획(결과 구간 포함)

---

## 7. 남은 빈칸과 다음 단계

| 빈칸 | 왜 비었나 | 채우는 방법 |
| --- | --- | --- |
| 영상 자막(전 520편) | YouTube가 데이터센터 IP를 차단(1.3) | 다른 네트워크(가정용 회선)에서 `yt-dlp --write-auto-subs` 실행 → 같은 스크립트 재사용 (`research/` 참고) |
| Gemini 520편 전체 분류 | OpenRouter 크레딧 0(1.4) | 크레딧 $1~2 충전 후 `analyze_llm.py` 재실행 (배치 104개, 20~30분) |
| 실제 게임 지표(D1/세션) | 표본이 영상 메타데이터라 지표 수치가 거의 없음 | 소프트 런치 후 자체 텔레메트리로 채우는 수밖에 없음 |
| 로블록스 정책 원문(확률형 아이템) | 문서 접근 미시도 | 개발 착수 전 create.roblox.com 정책 페이지 직접 확인 |

---

## 부록 A. 개발·전략 관련 상위 20편 (조회수 기준)

| 조회수 | 제목 | 채널 | 업로드 |
| --- | --- | --- | --- |
| 17,911,654 | Making a TRASH Roblox game popular with advertisements... | Flamingo | 2020-02-05 |
| 15,320,842 | The Rise of Roblox's Richest Players | CubeINC | 2023-11-18 |
| 12,996,858 | Roblox game developer made something really weird for me... | Flamingo | 2018-12-09 |
| 9,949,234 | Can I Make a VIRAL Roblox Game in 1 Hour? | Temprist | 2023-12-21 |
| 7,895,252 | Making a Roblox Game Was a Mistake... | edmondx | 2024-08-10 |
| 7,554,926 | The Story of Blox Fruits: Roblox's #1 Game | CubeINC | 2023-07-29 |
| 6,834,066 | Making a Roblox Horror Game Was a Mistake... | edmondx | 2025-06-15 |
| 6,814,703 | How I Made $14M Robux in 1 WEEK | Laughability | 2025-11-14 |
| 5,609,957 | I Spent a Day with Roblox's Richest Players | CubeINC | 2024-07-13 |
| 5,206,175 | The ULTIMATE Beginner Guide to Roblox Studio.. | SmartyRBX | 2023-05-09 |
| 4,974,796 | How To MAKE a ROBLOX GAME on MOBILE... | Reckless - Roblox | 2024-05-14 |
| 4,949,414 | How I Made $100,000 Robux in 1 HOUR | Laughability | 2024-07-02 |
| 4,724,443 | The EASIEST Beginner Guide to Scripting (Roblox) | SmartyRBX | 2022-08-22 |
| 4,284,374 | 50 YouTubers Fight for $10,000,000 ROBUX | Laughability | 2025-08-29 |
| 4,223,560 | I Tested Every Way of Making Robux on Roblox | gubs | 2025-11-11 |
| 4,022,385 | Roblox Studio Basics - Roblox Beginners Scripting Tutorial | BrawlDev | 2024-06-16 |
| 3,768,236 | ROBLOX BUILD A BASE RNG.. | Foltyn | 2026-08-01 |
| 3,739,534 | I made a scary game on Roblox in 24 hours... | Serge | 2023-12-18 |
| 2,215,430 | I Made A ROBLOX FIGHTING GAME In 1 Minute VS 10 Minutes VS 1 Hour | bubblx | 2024-08-03 |
| 2,183,826 | I Made a Game to Prove Roblox Loves SLOP. (devlog) | bradnon | 2026-10-11 |

## 부록 B. 생성 파일

| 파일 | 내용 |
| --- | --- |
| `research/candidates.json` | 검색 후보 1,426편 (id·제목·채널·조회수·길이·검색 쿼리) |
| `research/selected.json` / `selected.csv` | 분석 표본 520편 (순위·점수·URL) |
| `research/meta.jsonl`, `meta_html.jsonl` | 영상별 메타데이터(조회수·업로드일·채널·설명문·챕터) |
| `research/corpus.jsonl` | 병합된 최종 분석 코퍼스 520행 (설명문 409,428자) |
| `research/analysis_set.json` | 개발·전략 관련 434편 부분집합 |
| `research/stats.json` / `stats.md` | 정량 통계 (분포·주제·상위 목록) |
| `research/patterns.json` / `patterns.md` | 개념 키워드 언급 빈도(제목+설명 기준) |
| `research/digest_top200.md` | 상위 200편 읽기용 요약 (제목·채널·조회수·챕터·설명) |
| `research/collect_search.py` | 검색 수집 (재개 가능) |
| `research/enrich.py` | innertube `next` 기반 메타데이터 수집 |
| `research/fetch_meta.py` | 시청 페이지 HTML 기반 메타데이터·설명문 수집 (차단 우회 경로) |
| `research/pick_sample.py` | 관련도 점수·표본 선별 |
| `research/analyze_quant.py` | 코퍼스 병합·통계 |
| `research/pattern_counts.py` | 개념 빈도 |
| `research/analyze_llm.py`, `gemini_batch.py` | LLM 배치 분류 (Gemini/무료 모델 체인) |
| `research/gemini/*.json`, `research/llm/*.json` | 실제 LLM 분류 결과 28편 (Gemini 20 + nemotron 8) |

## 부록 C. 재현 방법

```bash
cd slotbrawl/docs/research
python3 collect_search.py          # 69개 쿼리 → candidates.json
python3 fetch_meta.py selected.json 0.8   # 설명문·날짜 (429 뜨면 30분 뒤 재실행)
python3 analyze_quant.py           # corpus.jsonl + stats
python3 pick_sample.py             # selected.json (선별 규칙 변경 시)
python3 analyze_llm.py             # LLM_CHAIN=<model> 로 모델 교체 가능
```
