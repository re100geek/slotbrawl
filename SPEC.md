# SPEC.md — SLOTBRAWL 1차 개선 마일스톤 (P1: 제로섬 코인 · 1R 탈락 완화 · 첫 60초 온보딩)

- **작성일**: 2026-12-09
- **작성자**: 오케스트레이터 (Gemini 4 Neon)
- **대상 마일스톤**: M1.5 (M0+M1 프로토타입 위에 1차 개선 우선순위 1~3번 반영)
- **근거 문서**: `TEAM.md §6`, `AGENTS.md`, `docs/youtube-500-success-analysis.md §3·§5`, 1,000판 봇 시뮬레이션 결과
- **원칙**: 서버 권위 판정 · 모든 밸런스 수치는 `src/ReplicatedStorage/Shared/Config.lua` 단일 출처 · 심볼 정의는 `SpinTable.lua`

---

## 1. 목표 한 문장

> 신규 플레이어가 입장 후 **첫 60초 안에 코인 자동 흡수 → 발광 SPIN 첫 잭팟 체험 → 1R 생존(7/8)**을 말 없는 체험으로 겪고, 매치 내내 **타격 제로섬 이전 + 중앙 머신 보급**으로 후반까지 코인 1~4개 강탈의 긴장감을 유지한다.

### 이번 마일스톤 범위 밖 (하지 않는 것)
- 탈락자 응원 투표 UI·관전 보상 1코인 (우선순위 4번 — 다음 사이클)
- 심볼 이모지 → Roblox 데칼 에셋 교체 (우선순위 5번 — 아트 에셋 확정 후 별도 사이클)
- DataStore 영속 저장 · 일일 퀘스트 · 스핀 프리셋 해금 · 코스메틱 상점 (M2)
- 맵 크기 확대 또는 4~5분 매치 시간 연장 (`TEAM.md §6` 금지 사항)
- 퍼블리시 실행 (구현 후 블라인드 교차 리뷰 8/10 이상 + 사용자 승인 후 진행)

---

## 2. 카피 확정 (한 문장 통일 · 영문/국문)

근거: `docs/youtube-500-success-analysis.md §3-①·§5.2` (익숙한 장르 + 변주 하나를 25자 내외 한 줄로 고정, 슬롯 단어 노출 최소화).

| 용도 | 확정 문구 | 비고 |
| --- | --- | --- |
| 스토어 설명 첫 줄 / 문서 (KR) | `8명이 코인을 두고 싸우고, 꼴찌는 바닥으로 떨어진다.` | 공백 포함 27자 (1R 1명 탈락 포함 전 라운드와 일치) |
| 인게임 로비 배너 부제 (EN) | `8 FIGHT FOR COINS. LOWEST FALLS.` | 32자, `MatchService.startLobby()` 부제로 적용 |
| 온보딩 0~10초 큐 (EN) | `GRAB COINS` | 설명조 금지, 2단어 |
| 온보딩 10~25초 큐 (EN) | `TAP SPIN!` | `centerInfo` 표시 + 기존 `SPIN` 버튼 골드 강조 |
| 온보딩 25~60초 큐 (EN) | `OUTLAST THE DROP` | 25초 전환 시 1회 배너, 이후 HUD 위험선으로 전달 |
| 하위권 천장 발동 토스트 (EN) | `COMEBACK SPIN!` | "pity" 같은 시스템 용어 노출 금지 |

---

## 3. 시스템별 상세 스펙

### 3.1 [우선순위 1] 제로섬 코인 경제 유지

**현재 M0/M1 코드에서 발견된 인플레이션 원인 (실코드 대조)**
1. `CombatService.lua:173,180`: 타격 시 `Roster.gain(attacker, amount, "steal")`로 공격자에게 즉시 지급한 뒤, `CoinService.drop(pos, math.min(2, amount))`로 바닥에 주울 수 있는 코인을 **추가 생성**하고 있음 (타격당 +1~2코인 순생성).
2. `Roster.lua:195-196`: 골든 모드(`GoldenCoinMul = 2`)가 `reason == "steal"` / `"burn"`에도 적용되어 피해자 -2 / 공격자 +4 (+2코인 순생성).
3. `CombatService.lua:145`: 퍼펙트 가드가 공격자 보유량과 무관하게 항상 +2코인 신규 발행.
4. `CoinService.lua:79-84,159-184`: 필드 자동 스폰이 맵 전역에 2초마다 3개(분당 90개) + `beginMatch(8)`과 `startRound(1)(6)` 이중 스폰(시작 즉시 14개) + 중앙 머신 점령 시 여러 명이 동시에 +1/s 획득.

**확정 규칙**
1. **타격은 순수 이전(`Roster.transfer`)만 허용**:
   - `Roster.transfer(fromActor, toActor, amount, reason)` 신설.
   - `actual = math.min(fromActor.coin, math.max(0, math.floor(amount)))`.
   - `fromActor.coin = fromActor.coin - actual`, `toActor.coin = toActor.coin + actual`. `actual > 0`일 때 `toActor.lastGain = Roster.now()`.
   - **골든 배율(`GoldenCoinMul`)을 절대 곱하지 않는다.**
   - `CombatService.applyHit`의 일반 강탈(`steal`)과 화염 화상(`burn`) 모두 `Roster.transfer`만 호출한다.
   - `CombatService.applyHit`에서 `CoinService.drop(pos, ...)` 호출을 **제거**한다(바닥 코인 복제 금지). 시각적 코인 튐은 기존 `Fx` 이벤트(`hit` / `hit_final`)로만 클라이언트가 연출한다.
2. **골든 모드 배율 범위 제한**:
   - `Roster.gain(actor, amount, reason)`에서 `GoldenCoinMul = 2`는 `reason == "pickup" or reason == "machine" or reason == "test"`일 때만 적용한다.
3. **퍼펙트 가드 코인 이전 우선**:
   - 공격자가 코인을 보유한 경우 `Roster.transfer(attacker, victim, math.min(attacker.coin, Config.Combat.PerfectGuardCoins), "perfect_guard")`로 먼저 이전한다.
   - 공격자 코인이 `PerfectGuardCoins`(2) 미만인 예외 상황(예: 0코인 공격자 또는 기존 단위 테스트 `C11`)에만 부족분(`Config.Combat.PerfectGuardCoins - transferred`)을 `Roster.gain(victim, shortfall, "perfect_guard")`로 보전한다(골든 배율 미적용).
4. **필드 코인은 중앙 머신 드롭으로만 보급**:
   - `CoinService` 자동 스폰과 라운드 시작 보급 위치를 중앙 머신 주변 고리(`MachineDropMinRadius = 4` ~ `MachineDropMaxRadius = 14`, 단 `ArenaBuilder.radius - 3` 이하로 클램프)로 한정한다.
   - `MatchService.beginMatch()`의 중복 `CoinService.spawnField(8)`를 제거하고, `MatchService.startRound()`에서 `Config.Coin.RoundStartCoins`(4)만 보급한다(온보딩 신규 플레이어 앞 스타터 코인 3개는 해당 라운드 보급 예산 안에서 우선 배치).
   - 자동 스폰 간격·배치·상한을 축소(`SpawnInterval = 3.5`, `SpawnBatch = 2`, `MaxFieldCoins = 10`)해 분당 보급 상한을 ~34개로 제한한다.
5. **중앙 머신 단독 점령 규칙 (경합 시 발행 중단)**:
   - `Config.Coin.MachineContestedBlocks = true`.
   - `MachineRadius` 안의 생존자가 **정확히 1명**일 때만 `machineTime`을 누적해 `+1/s`를 지급한다. 2명 이상이 동시에 들어가 있으면 경합 상태(`machineTime = 0`)로 지급하지 않아 중앙 난전을 유도하고 다중 인플레이션을 차단한다.

**후반 코인 규모 검산**
- R1(60s): 시작 4 + 자동 드롭 최대 34 + 단독 점령 ~15 ≈ ~53개 (8인 평균 ~6.6, 1위 ~15~20).
- R2~R3(각 60s): 라운드당 보급 ~45 − 낙하 소각(~12) − 탈락자 보유분 퇴장 → R3/결승 1위 **25~45개**, 중앙값 **15~25개**.
- 20~40개 스택에서 10% 강탈(2~4개)은 1타당 실제 10%, 3연타 콤보 시 25% 내외 변동을 만들어 전투와 스핀의 가치를 유지한다.

---

### 3.2 [우선순위 2] 1라운드 탈락 완화 + 별 가중치 하향 + 하위권 천장(Pity)

**현재 M0/M1 문제**
- 전 라운드 `EliminatePerRound = 2` 고정 → 1R에 2명이 빠져 1,000판 기준 하위권이 잭팟을 못 보고 조기 이탈.
- `SpinTable.starWeightFor`가 `0.08 / 0.12 / 0.18`을 하드코딩(`Config.Spin.StarWeight`를 읽지 않음) → 전체 잭팟 경험률이 과다(36% 수준).

**확정 규칙**
1. **라운드별 탈락 인원 차등화 (`Config.Match.Rounds`)**:
   - **R1 (60s)**: `eliminate = 1` → 8명 중 **7명 생존 (87.5%)**, 목표(6~7/8) 충족. 1R 종료 시에도 바닥 개방 연출은 유지해 규칙을 첫 1분 안에 체감시킨다.
   - **R2 (60s)**: `eliminate = 2` → 7명 중 **5명 생존**.
   - **R3 (60s)**: `eliminate = 3` → 5명 중 **2명 생존** (상위 2명 결승 진출).
   - **FINAL (45s)**: `eliminate = 0` → 2인 서든데스.
   - 인원이 적은 방에서도 결승 인원 2명을 보장하도록 정산 대상 수는 `math.min(roundElim, math.max(0, #ranked - 2))`로 클램프한다.
   - `Roster.dangerCount`와 `snapshot.dangerCount`를 매 라운드 `roundElim` 값으로 동기화하고, `dangerLine`과 HUD `rankChip`/보드 위험 행 표시를 동적 `dangerCount` 기준으로 계산한다(`state.dangerCount`가 nil이면 기존 호환 기본값 `2`).
2. **별(와일드) 가중치 하향 + 단일 출처화**:
   - `Config.Spin.StarWeight = { top = 0.06, mid = 0.09, low = 0.14 }`.
   - `SpinTable.lua`가 `require(script.Parent:WaitForChild("Config"))`로 `Config.Spin.StarWeight`를 직접 참조하도록 수정(하드코딩 제거).
3. **하위권 전용 천장(Pity) 1회/매치**:
   - 대상: `SpinTable.tierFor(rank, aliveCount) == "low"` 구간(생존 3인 이상일 때 하위 2명).
   - 조건: `actor.pityCount < Config.Spin.LowPityMaxPerMatch` (1) AND `actor.nonJackpotSpins >= Config.Spin.LowPityThreshold` (2, 즉 2회 연속 비-잭팟 후 **3번째 스핀**에서 하위권이면 발동).
   - 결과: 서버가 `{ "star", "star", SpinTable.pickNormal(rng) }`를 확정(`SpinTable.evaluate` → `kind = "jackpot"`, 골든 10초).
   - 상태 갱신: 발동 시 `actor.pityCount = actor.pityCount + 1`, `actor.nonJackpotSpins = 0`. 자연 잭팟/메가 발생 시에도 `actor.nonJackpotSpins = 0`, 그 외 결과는 `actor.nonJackpotSpins = actor.nonJackpotSpins + 1`.
   - 알림: 천장 발동 시 해당 플레이어에게 `Fx` `{ kind = "pity_spin" }` 전송 → 클라이언트는 짧은 토스트 `"COMEBACK SPIN!"` 표시.

---

### 3.3 [우선순위 3] 첫 60초 온보딩 + 리텐션 계측 훅

**설계 원칙**
- 별도 튜토리얼 씬으로 매치를 지연시키지 않고, **신규 세션 플레이어(`sessionMatches == 1`)의 첫 번째 매치 R1(0~60초)** 안에 3단계 체험을 자연스럽게 녹인다.
- 모든 판정(코인 생성·흡수·게이지 보충·첫 스핀 결과 확정·계측 기록)은 서버가 수행한다.
- 순환 `require` 방지를 위해 `MatchService`가 `Roster.phase`, `Roster.roundIndex`, `Roster.roundStartedAt`, `Roster.dangerCount`를 갱신하고 `SpinService`/`CoinService`는 `Roster`만 참조한다.

**첫 60초 타임라인 (신규 플레이어 1판째 R1 전용)**

| 구간 | 서버 동작 | 클라이언트 연출 (`Hud`/`Fx`) | 학습 목표 |
| --- | --- | --- | --- |
| **0–10초** | R1 시작 시 온보딩 플레이어 스폰 패드 전방에 `StarterCoins`(3개) 배치(1개는 2스터드 앞, 2개는 5스터드 좌우). `AutoPickupDuration`(3초) 동안 `AutoPickupRadius = 6.5` 적용 → **무입력으로도 1.5초 내 1코인 자동 흡수**, `Fx("onboard_coin")` 전송. `me.onboardStep = "coins"`. | `centerInfo = "GRAB COINS"` (짧게), 코인 숫자 `0 → 1` 즉시 상승 + 보드 순위 상승 확인. | "코인을 먹으면 산다"를 말 없이 체감 |
| **10–25초** | R1 경과 `SpinReadyAt`(10초) 도달 시 아직 첫 스핀을 안 한 온보딩 플레이어의 게이지를 `100`으로 보충, `me.onboardStep = "spin"`. 이때 `SPIN` 요청이 오면 서버가 `FirstSpinOutcome = "jackpot"`(`star, star, <랜덤 일반심볼>`)으로 확정. `firstSpinDone = true`, `pityCount = LowPityMaxPerMatch`(1판째 이중 잭팟 방지), `onboarding_spin_time` 계측 기록. | 기존 `spinButton`이 골드 배경+두꺼운 골드 테두리(`UIStroke.Thickness = 5`, `COLORS.gold`)로 발광, `centerInfo = "TAP SPIN!"`. 신규 패널 추가 없음(390×844 레이아웃 무변경). | 25초 내 첫 스핀 실행 + 잭팟 골든 손맛 체험 |
| **25–60초** | 첫 스핀 완료 시 또는 R1 경과 `SurvivePhaseAt`(25초) 도달 시 `me.onboardStep = "survive"`. 25초 전환 시 배너 `"OUTLAST THE DROP"` 1회 전송. R1 종료 정산 완료 시 `round1_complete` 계측 기록 후 `onboardStep = nil`. | 보드 위험 구간 행(`rank > aliveCount - dangerCount`)을 빨간 텍스트 + `▼` 마커로 강조, `rankChip`에 내 순위(`2 / 8`) 실시간 표시. | "하위만 떨어진다, 나는 살아남았다" 체감 |

**계측 모듈 (`src/ServerScriptService/Server/Telemetry.lua`)**
- 메모리 링 버퍼(`Telemetry.events`, 최대 500건) + 서버 구조화 로그(`[TELEMETRY] <event> ...`) + 실서버 `AnalyticsService:LogCustomEvent` `pcall` 연동(헤드리스 하네스에서는 안전하게 무시).
- 개인정보 금지: 식별자는 `player.UserId` 정수만 사용.
- 필수 이벤트 6종:
  1. `onboarding_spin_time` — 신규 플레이어 첫 스핀 시 (`{ userId, seconds, withinTarget }`)
  2. `round1_complete` — R1 정산 직후 인간 플레이어별 (`{ userId, survived, rank, coin, aliveCount }`)
  3. `match3_retained` — 동일 세션 3번째 매치 시작 시 (`{ userId, matchesPlayed = 3 }`)
  4. `spin_result_rank` — 모든 스핀 실행 시 (`{ userId, isBot, tier, rank, kind, symbol, pity, forcedFirst }`)
  5. `perfect_guard_count` — 매치 결과(`startResults`) 시 인간 플레이어별 (`{ userId, count }`)
  6. `elimination_quit` — 탈락 상태(`not actor.alive`)로 라운드/정산 중 `PlayerRemoving` 발생 시 (`{ userId, roundIndex, secondsAfterElim }`)

---

## 4. 밸런스·확률 확정 표

### 4.1 `Config.lua` 변경 수치

| 키 (`src/ReplicatedStorage/Shared/Config.lua`) | 현재 | 목표 | 근거 | 목표 지표 |
| --- | --- | --- | --- | --- |
| `Config.Match.Rounds[1].eliminate` | (공통 `2`) | `1` | 1,000판: 1R 조기 탈락으로 잭팟 미경험 이탈 | 1R 생존 7/8 (87.5%, 목표 6~7/8) |
| `Config.Match.Rounds[2].eliminate` | (공통 `2`) | `2` | 7→5 완만한 압축 | 중반 긴장 유지 |
| `Config.Match.Rounds[3].eliminate` | (공통 `2`) | `3` | 5→2 결승 진출 구조 유지 (GDD §3) | 결승 2인 서든데스 유지 |
| `Config.Match.Rounds[4].eliminate` | (공통 `2`) | `0` | 결승은 1위 결정전 | 결승 우승 판정 |
| `Config.Combat.StealPercent` / `Min` / `Max` / `MaxLeader` | `0.10 / 1 / 3 / 4` | **유지** (단 `Roster.transfer` 전용) | 제로섬 코인 이전 유지, 바닥 복제 제거 | 타격당 코인 순생성 `0` |
| `Config.Coin.MaxFieldCoins` | `18` | `10` | 후반 수백 코인 인플레이션 차단 | R3/결승 1위 25~45코인 |
| `Config.Coin.SpawnInterval` | `2.0` | `3.5` | 분당 자동 보급 90 → ~34개로 억제 | 강탈 1~4개의 체감 가치 유지 |
| `Config.Coin.SpawnBatch` | (하드코딩 `3`) | `2` | 1회 중앙 머신 드롭량 상수화 | 0.57코인/초 상한 |
| `Config.Coin.RoundStartCoins` | (하드코딩 `8+6=14`) | `4` | 시작 시 이중 스폰 제거 | R1 시작 4코인(신규 3+중앙 1) |
| `Config.Coin.MachineDropMinRadius` | (없음, 전역 `0~40`) | `4` | 중앙 머신 주변 고리 보급 (`TEAM.md §6 #1`) | 중앙 교전 유도 |
| `Config.Coin.MachineDropMaxRadius` | (없음, 전역 `0~40`) | `14` | 중앙 머신 주변 고리 보급 | 중앙 교전 유도 |
| `Config.Coin.MachineContestedBlocks` | (없음, 전원 지급) | `true` | 다중 점령 인플레이션 차단 + 점령전 재미 | 단독 점령 시에만 +1/s |
| `Config.Spin.StarWeight` | `{ top=0.08, mid=0.12, low=0.18 }` | `{ top=0.06, mid=0.09, low=0.14 }` | 1,000판: 잭팟 36% 과다 → 자연 잭팟률 하향 | 매치당 자연 잭팟 12~15% |
| `Config.Spin.LowPityThreshold` | (없음) | `2` | 하위권 2회 연속 비-잭팟 후 3번째 스핀 천장 | 하위권 잭팟 체감 보장 |
| `Config.Spin.LowPityMaxPerMatch` | (없음) | `1` | 매치당 하위권 천장 1회 상한 | 1위 역차별·인플레 방지 |
| `Config.Onboarding.Enabled` | (없음) | `true` | 첫 60초 온보딩 제어 스위치 | 첫 스핀 25초 내 90% |
| `Config.Onboarding.StarterCoins` | (없음) | `3` | 0–10초 플레이어 앞 3코인 배치 | 무입력 1코인 자동 흡수 |
| `Config.Onboarding.AutoPickupRadius` | (없음) | `6.5` | 0–3초 자동 흡수 반경 | 1.5초 내 첫 코인 획득 |
| `Config.Onboarding.AutoPickupDuration` | (없음) | `3.0` | 자동 흡수 유지 시간(초) | 초반만 한정 |
| `Config.Onboarding.SpinReadyAt` | (없음) | `10` | 10초 시점 게이지 100 보충 + 발광 | 10–25초 첫 스핀 유도 |
| `Config.Onboarding.SurvivePhaseAt` | (없음) | `25` | 25초 이후 본 라운드 생존 구간 전환 | 25–60초 순위·위험선 학습 |
| `Config.Onboarding.FirstSpinOutcome` | (없음) | `"jackpot"` | 첫 스핀 잭팟 체험 고정 (`youtube-500 §3-③`) | 첫 판 완주율 70%+ |

### 4.2 스핀 확률 검산 표 (`SpinTable.lua`, 3릴 독립 · 5종 일반 심볼 균등 + 별 와일드)

단일 릴 가중치 검산: $w + 5 \times \frac{1 - w}{5} = 1.0000$ (100.00%).
3릴 결과 합 검산: $P(\text{Jackpot+Mega}) + P(\text{Triple}) + P(\text{Pair}) + P(\text{Blank}) = (w + (1 - w))^3 = 1.0000$.

| 순위 구간 | 별 $w$ | 일반 심볼 1종 $\frac{1-w}{5}$ | 릴 합 | 꽝 $0.48(1-w)^3$ | 2개 일치 | 3개 일치 | 잭팟(★2+) $3w^2-2w^3$ (메가 $w^3$) | 결과 합 | 5스핀 ≥1잭팟 | 6스핀 ≥1잭팟 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| **Top (1~2위)** | **6.00%** | 18.80% | 100.00% | 39.87% | 52.59% | 6.50% | **1.04%** (0.02%) | 100.00% | 5.1% | 6.1% |
| **Mid (중위권)** | **9.00%** | 18.20% | 100.00% | 36.17% | 54.06% | 7.49% | **2.28%** (0.07%) | 100.00% | 10.9% | 12.9% |
| **Low (하위 2명)** | **14.00%** | 17.20% | 100.00% | 30.53% | 55.38% | 8.76% | **5.33%** (0.27%) | 100.00% | 24.0% | 28.0% |
| **8인 가중 평균 (2/4/2)** | 9.50% | — | — | — | — | — | **2.73%** | — | **12.9%** | **15.3%** |

- **검증 포인트**:
  - 8인 평균 5~6스핀 자연 잭팟 경험률 = **12.9% ~ 15.3%** (목표 **12~15%** 정확히 부합).
  - 하위권/상위권 잭팟 비율 = $5.33 / 1.04 = 5.13\times$ (하위 역전 기대감 유지).
  - 하위권 천장(매치당 1회, 2연속 비-잭팟 후 3번째 스핀)으로 R1 생존한 하위권이 R2까지 최소 1회 반격 기회를 확보.

---

## 5. 변경 대상 파일 지도

| 경로 | 변경 요약 |
| --- | --- |
| `src/ReplicatedStorage/Shared/Config.lua` | §4.1 표의 키 추가·변경 (`Rounds[].eliminate`, `Coin.*`, `Spin.StarWeight`, `Spin.LowPity*`, `Onboarding.*`) |
| `src/ReplicatedStorage/Shared/SpinTable.lua` | `Config.Spin.StarWeight` 참조로 교체, `SpinTable.pickNormal(rng)` 헬퍼 추가 |
| `src/ServerScriptService/Server/Telemetry.lua` | **[신규]** 계측 이벤트 6종 링 버퍼 + 구조화 로그 + `AnalyticsService` `pcall` 훅 |
| `src/ServerScriptService/Server/Roster.lua` | `Roster.transfer` 신설, `Roster.gain` 골든 배율 사유 제한, 세션 통계(`matchesPlayed`/`firstSpinDone`), `nonJackpotSpins`/`pityCount`/`onboardStep`/`perfectGuards` 필드, `Roster.phase`/`roundIndex`/`roundStartedAt`/`dangerCount` 공유 상태, `snapshot`에 `dangerCount`/`onboardStep` 추가 |
| `src/ServerScriptService/Server/CombatService.lua` | `steal`/`burn`을 `Roster.transfer`로 교체, 타격 시 `CoinService.drop` 제거, 퍼펙트 가드 이전 우선 + `perfectGuards` 카운트 |
| `src/ServerScriptService/Server/CoinService.lua` | 중앙 머신 고리 드롭(`machineDropPosition`), `SpawnBatch` 사용, 중앙 머신 단독 점령(경합 시 중단), 온보딩 `AutoPickupRadius` 및 `onboard_coin` Fx |
| `src/ServerScriptService/Server/SpinService.lua` | 온보딩 첫 스핀 잭팟 고정 + `onboarding_spin_time` 계측, 하위권 천장(1회/매치) + `pity_spin` Fx, 모든 스핀 `spin_result_rank` 계측 |
| `src/ServerScriptService/Server/MatchService.lua` | 라운드별 `eliminate` 적용, `beginMatch` 중복 코인 스폰 제거, `matchesPlayed` 증가 + `match3_retained`, R1 온보딩 0/10/25초 스케줄링, R1 종료 `round1_complete`, 결과 시 `perfect_guard_count`, 로비 한 문장 부제 |
| `src/ServerScriptService/Main.server.lua` | `PlayerRemoving`에서 탈락 후 이탈 감지 → `elimination_quit` 계측 |
| `src/StarterPlayer/StarterPlayerScripts/Controllers/Hud.lua` | 동적 `dangerCount` 반영(`rankChip` 및 보드 위험 행 `▼` 빨간 강조), `onboardStep` 연출(`GRAB COINS` / `TAP SPIN!` + `spinButton` 골드 발광, 레이아웃 좌표 불변) |
| `src/StarterPlayer/StarterPlayerScripts/Controllers/Fx.lua` | `onboard_coin`, `pity_spin` 토스트 처리 |
| `tools/sim/scenario.lua` | 스펙 변경된 기존 단언 9건(`D2/D3/D4/D6/D12`, `F10/F11/F12/F13/F16/F21`)을 새 규칙 수치에 맞추고, **Section G(신규 규칙 검증 16건 이상)** 추가 |

---

## 6. 수용 기준 및 목표 지표

### 6.1 기능 수용 기준
- [ ] **제로섬 전투**: `CombatService.attack` 1회 실행 시 `victim.coin + attacker.coin` 합계 변화가 `0`이며(골든 모드 포함), `CoinService.count()`가 증가하지 않는다.
- [ ] **중앙 머신 보급 & 경합**: 자동 스폰 코인은 모두 중앙 반경 `[4, 14]` 안에 생성되고, 중앙 머신에 2명 이상이 서 있으면 `+1/s` 보너스가 멈추며 1명만 남으면 재개된다.
- [ ] **1R 탈락 완화**: 8인 매치에서 R1 정산 시 하위 **1명**만 탈락해 **7명**이 R2에 진출하고, R2 후 5명, R3 후 2명이 결승에 진출한다.
- [ ] **별 가중치 & 하위권 천장**: 20,000회 시뮬에서 `top ≈ 1.04%`, `mid ≈ 2.28%`, `low ≈ 5.33%` 범위 통과. 하위권이 비-잭팟 2회 후 3번째 스핀 시 `kind == "jackpot"`이 확정되고, 같은 매치에서 2회째 천장은 발동하지 않는다.
- [ ] **첫 60초 온보딩**: 신규 플레이어 1판째 R1 시작 후 무입력 2초 내 코인 ≥1 획득, 10초 시점 게이지 100 + `me.onboardStep == "spin"`, 첫 스핀 시 `kind == "jackpot"` 확정 및 `onboarding_spin_time` 계측 발생, 2판째부터는 미발동.
- [ ] **계측 6종**: `onboarding_spin_time`, `round1_complete`, `match3_retained`, `spin_result_rank`, `perfect_guard_count`, `elimination_quit` 전부 `Telemetry`에 기록된다.
- [ ] **모바일 UI 무결성**: `tools/sim/run_client.py` 31/31 전부 통과 (390×844 / 844×390 / 360×640 겹침 0, 버튼 44px 이상).

### 6.2 플레이테스트 목표 지표 (소프트 런치 검증 가설)

| 지표 | 목표 | 측정 이벤트 |
| --- | --- | --- |
| 1R 생존 인원 | 8명 중 6~7명 (설계값 7명) | `round1_complete` |
| 자연 잭팟 경험률 (매치당) | 12~15% | `spin_result_rank` (`pity=false, forcedFirst=false`) |
| 첫 스핀 도달 시간 | 25초 내 90% | `onboarding_spin_time` (`withinTarget=true`) |
| 첫 판 완주율 | 70%+ | `round1_complete` → `perfect_guard_count` (매치 종료) |
| 3판 잔존율 | 50%+ | `match3_retained` |
| 탈락 직후 이탈률 | 25% 이하 | `elimination_quit` |
