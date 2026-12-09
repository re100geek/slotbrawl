# 작업 지시서 — 1차 우선순위(제로섬 코인 · 1R 탈락 완화 · 첫 60초 온보딩)

`docs/handoff-template.md` 양식에 따라 오케스트레이터(Gemini 4 Neon)가 구현 에이전트(Claude Code)에 넘기는 작업 지시서다.
구현 중 스펙에 없는 수치나 모호한 점이 나오면 **추측하지 말고 멈춘 뒤 질문**한다.

---

## 0. 메타

| 항목 | 값 |
| --- | --- |
| 작업 ID | `2026-12-09-p1-economy-r1-onboarding` |
| 마일스톤 | `M1.5 (P1 우선순위 1~3)` |
| 근거 스펙 | `SPEC.md §1~§6`, `docs/GDD.md §3·§5·§6` |
| 근거 데이터 | `TEAM.md §6`, `docs/youtube-500-success-analysis.md §3·§5`, 1,000판 시뮬 결과 |
| 구현 provider | Claude Code |
| worktree | `feat/p1-economy-r1-onboarding` |
| 선행 작업 | 없음 (`main` M0+M1 프로토타입 기준) |

---

## 1. 목표

- **한 문장**: 신규 플레이어가 첫 60초 안에 코인 자동 흡수 → 발광 SPIN 첫 잭팟 체험 → 1R 7/8 생존을 겪도록 만들고, 타격 제로섬 이전·중앙 머신 보급·별 가중치 하향(6/9/14%)·하위권 천장 1회·계측 6종을 서버 권위로 구현한다.
- **이번에 하지 않는 것**:
  - 탈락자 응원 투표 UI · 관전 보상 1코인 (우선순위 4번 — 다음 사이클)
  - 심볼 이모지 → Roblox 데칼 에셋 교체 (우선순위 5번 — 별도 사이클)
  - DataStore 영속 저장 · 일일 퀘스트 · 프리셋 해금 · 코스메틱 상점 (M2)
  - 맵 크기 확대 또는 매치/라운드 시간 변경
  - Open Cloud 퍼블리시 (사용자 승인 전 금지)

---

## 2. 수정 범위

| 구분 | 경로 | 비고 |
| --- | --- | --- |
| 수정 허용 | `src/ReplicatedStorage/Shared/Config.lua` | §3 표의 키만 추가·변경 |
| 수정 허용 | `src/ReplicatedStorage/Shared/SpinTable.lua` | `Config.Spin.StarWeight` 참조 + `pickNormal(rng)` 헬퍼 추가 (심볼 효과 수치는 변경 금지) |
| 신규 생성 | `src/ServerScriptService/Server/Telemetry.lua` | 계측 6종 링 버퍼 + `[TELEMETRY]` 로그 + `AnalyticsService` `pcall` 훅 |
| 수정 허용 | `src/ServerScriptService/Server/Roster.lua` | `transfer` 신설, `gain` 골든 배율 사유 제한, 세션/천장/온보딩 상태 필드, `phase`/`roundIndex`/`roundStartedAt`/`dangerCount` 공유 필드, `snapshot` 확장 |
| 수정 허용 | `src/ServerScriptService/Server/CombatService.lua` | `steal`/`burn`을 `Roster.transfer`로 전환, 타격 시 `CoinService.drop` 제거, 퍼펙트 가드 이전 우선 + `perfectGuards` 집계 |
| 수정 허용 | `src/ServerScriptService/Server/CoinService.lua` | 중앙 머신 고리 드롭(`machineDropPosition`), `SpawnBatch` 사용, 중앙 머신 경합 중단, 온보딩 `AutoPickupRadius` + `onboard_coin` Fx |
| 수정 허용 | `src/ServerScriptService/Server/SpinService.lua` | 온보딩 첫 스핀 잭팟 고정 + `onboarding_spin_time`, 하위권 천장 1회/매치 + `pity_spin` Fx, 모든 스핀 `spin_result_rank` |
| 수정 허용 | `src/ServerScriptService/Server/MatchService.lua` | 라운드별 `eliminate`(1/2/3/0), `beginMatch` 중복 코인 스폰 제거, 온보딩 0/10/25초 스케줄, `round1_complete`/`match3_retained`/`perfect_guard_count`, 로비 한 문장 부제 |
| 수정 허용 | `src/ServerScriptService/Main.server.lua` | `PlayerRemoving`에서 `elimination_quit` 계측 추가 |
| 수정 허용 | `src/StarterPlayer/StarterPlayerScripts/Controllers/Hud.lua` | 동적 `dangerCount` 반영(보드 `▼` 빨간 행 + `rankChip`), `onboardStep` 연출(`GRAB COINS` / `TAP SPIN!` + `spinButton` 골드 발광). **기존 패널/버튼 위치·크기(`LAYOUT`, `BUTTONS`, `BUTTONS_SHORT`)는 변경 금지** |
| 수정 허용 | `src/StarterPlayer/StarterPlayerScripts/Controllers/Fx.lua` | `onboard_coin`, `pity_spin` 토스트 처리 |
| 조건부 허용 | `tools/sim/scenario.lua` | **아래 지정된 2가지만 허용**: (1) 스펙이 변경한 기존 단언 11건(`D2/D3/D4/D6/D12`, `F10/F11/F12/F13/F16/F21`)을 새 규칙 값으로 갱신, (2) 파일 끝에 **Section G(신규 규칙 검사 ≥16건)** 추가. 기존 검사 삭제·약화 금지 |
| 수정 금지 | `tools/sim/client_check.lua`, `tools/sim/mock_roblox.lua`, `tools/sim/build_tree.lua`, `tools/sim/run.py`, `tools/sim/run_client.py`, `tools/check_lua.py`, `tools/build_rbxlx.py` | 하네스·클라이언트 레이아웃 검사·빌더는 일절 수정 금지 |
| 수정 금지 | `src/ServerScriptService/Server/ArenaBuilder.lua`, `BotService.lua`, `EventService.lua`, `Net.lua` | 이번 범위 밖 |
| 수정 금지 | `src/StarterPlayer/StarterPlayerScripts/ClientMain.client.lua`, `Controllers/Input.lua`, `Controllers/Reels.lua` | 이번 범위 밖 |
| 수정 금지 | `default.project.json`, `docs/PUBLISH.md`, `SPEC.md`, `TEAM.md`, `AGENTS.md` | 문서·프로젝트 설정 건드리지 말 것 |
| 수정 금지 | `roblox-game/` | 별도 라이브 게임 |

- **주의 (순환 `require` 금지)**: `MatchService`가 `SpinService`/`CoinService`를 `require`하므로, `SpinService`/`CoinService`는 `MatchService`를 `require`하지 말고 `Roster.phase`, `Roster.roundIndex`, `Roster.roundStartedAt`, `Roster.dangerCount`를 읽는다.
- **스타일 (`AGENTS.md`)**: 탭 들여쓰기, Luau 타입 어노테이션 금지(Lua 5.1 파서 호환), `script.Parent` 상대 require, 소멸 가능한 인스턴스 접근은 `pcall` 가드.

---

## 3. 밸런스·확률 표 (표에 없는 값은 넣지 않는다)

| 키 (`Config.lua`) | 현재 | 목표 | 근거 | 목표 지표 |
| --- | --- | --- | --- | --- |
| `Match.Rounds[1].eliminate` | `2` (공통) | `1` | 1,000판: 1R 조기 탈락 방지 | 1R 생존 7/8 (87.5%) |
| `Match.Rounds[2].eliminate` | `2` (공통) | `2` | 7 → 5 압축 | 중반 텐션 유지 |
| `Match.Rounds[3].eliminate` | `2` (공통) | `3` | 5 → 2 결승 진출 유지 | 결승 2인 서든데스 |
| `Match.Rounds[4].eliminate` | `2` (공통) | `0` | 결승 라운드 | 우승자 결정 |
| `Combat.StealPercent / Min / Max / MaxLeader` | `0.10 / 1 / 3 / 4` | **유지** | 제로섬 이전 유지 | 타격 순생성 `0` |
| `Combat.PerfectGuardCoins` | `2` | **유지** (이전 우선) | 공격자 코인에서 먼저 이전, 부족분만 보전 | 실전 인플레 억제 + `C11` 유지 |
| `Coin.MaxFieldCoins` | `18` | `10` | 후반 코인 인플레 차단 | R3/결승 1위 25~45코인 |
| `Coin.SpawnInterval` | `2.0` | `3.5` | 분당 보급 90 → ~34개 | 1~4 강탈 가치 유지 |
| `Coin.SpawnBatch` | (하드코딩 `3`) | `2` | 중앙 머신 1회 드롭량 | 0.57코인/초 상한 |
| `Coin.RoundStartCoins` | (하드코딩 `8+6`) | `4` | 시작 이중 스폰 제거 | R1 시작 4코인 |
| `Coin.MachineDropMinRadius` | (신규) | `4` | 중앙 머신 고리 보급 | 중앙 교전 유도 |
| `Coin.MachineDropMaxRadius` | (신규) | `14` | 중앙 머신 고리 보급 | 중앙 교전 유도 |
| `Coin.MachineContestedBlocks` | (신규) | `true` | 2인 이상 동시 점령 발행 차단 | 단독 점령 시 +1/s |
| `Spin.StarWeight` | `{ top=0.08, mid=0.12, low=0.18 }` | `{ top=0.06, mid=0.09, low=0.14 }` | 1,000판: 잭팟 36% 과다 | 매치당 자연 잭팟 12~15% |
| `Spin.LowPityThreshold` | (신규) | `2` | 비-잭팟 2회 후 3번째 스핀 천장 | 하위권 역전 경험 |
| `Spin.LowPityMaxPerMatch` | (신규) | `1` | 매치당 천장 1회 상한 | 1위 역차별 방지 |
| `Onboarding.Enabled` | (신규) | `true` | 60초 온보딩 활성화 | 첫 스핀 25초 내 90% |
| `Onboarding.StarterCoins` | (신규) | `3` | R1 시작 시 신규 앞 3코인 배치 | 무입력 1코인 자동 흡수 |
| `Onboarding.AutoPickupRadius` | (신규) | `6.5` | 0~3초 자동 흡수 반경 | 1.5초 내 첫 코인 |
| `Onboarding.AutoPickupDuration` | (신규) | `3.0` | 자동 흡수 지속(초) | 초반 한정 |
| `Onboarding.SpinReadyAt` | (신규) | `10` | 10초 시점 게이지 100 보충 | 10~25초 첫 스핀 |
| `Onboarding.SurvivePhaseAt` | (신규) | `25` | 25초 시점 생존 구간 전환 | 25~60초 순위 학습 |
| `Onboarding.FirstSpinOutcome` | (신규) | `"jackpot"` | 첫 스핀 잭팟 고정 | 첫 판 완주율 70%+ |

### 확률 검산식 (`SpinTable.lua`)
- 단일 릴: $w + 5 \times \frac{1-w}{5} = 1.0000$
  - `top` ($w=0.06$): 별 6.00% + 일반 5종 각 18.80% = 100.00% → 잭팟(★2+) **1.04%**, 꽝 **39.87%**
  - `mid` ($w=0.09$): 별 9.00% + 일반 5종 각 18.20% = 100.00% → 잭팟(★2+) **2.28%**, 꽝 **36.17%**
  - `low` ($w=0.14$): 별 14.00% + 일반 5종 각 17.20% = 100.00% → 잭팟(★2+) **5.33%**, 꽝 **30.53%**
- 8인(2/4/2) 가중 평균 1스핀 잭팟 = **2.73%** → 5~6스핀 매치 자연 잭팟 경험률 **12.9% ~ 15.3%** (목표 12~15%).

---

## 4. 수용 기준

### A. 제로섬 코인 경제
- [ ] **Given** 공격자(5코인, 일반 또는 골든 모드)와 피해자(20코인)가 교전할 때 **When** `CombatService.attack`으로 타격하면(화염 화상 버프 포함) **Then** `attacker.coin + victim.coin` 총합 변화는 `0`이고 `CoinService.count()`는 증가하지 않는다.
- [ ] **Given** 공격자가 10코인을 가진 상태에서 피해자가 퍼펙트 가드에 성공할 때 **When** `CombatService.applyHit`가 `"perfect"`를 반환하면 **Then** 공격자 -2 / 피해자 +2로 총합 변화가 `0`이다(단, 공격자가 0코인인 기존 `C11`에서는 피해자 +2 유지).
- [ ] **Given** 라운드 진행 중 자동 스폰이 실행될 때 **When** `CoinService.update`가 코인을 생성하면 **Then** 모든 신규 필드 코인의 중심 거리(`Vector3(x,0,z).Magnitude`)는 `[4, 14]` 범위 안에 있고 필드 코인 수는 `10`을 넘지 않는다.
- [ ] **Given** 중앙 머신 반경(`8.5`) 안에 생존자가 2명 있을 때 **When** 1.5초 경과하면 **Then** 두 명 모두 머신 보너스 코인이 `0`이고, 1명이 이탈해 1명만 남으면 `+1/s`가 정상 지급된다.

### B. 1R 탈락 완화 · 별 가중치 · 하위권 천장
- [ ] **Given** 8인 매치에서 R1(60초)이 종료될 때 **When** 정산이 완료되면 **Then** 코인 최하위 **1명**만 탈락하고 **7명**이 R2에 진출한다(R2 종료 후 5명, R3 종료 후 2명 결승).
- [ ] **Given** `SpinTable.starWeightFor`를 8인 기준 1위/4위/7위로 호출할 때 **Then** `0.06 / 0.09 / 0.14`를 반환하고, 20,000회 시뮬에서 `top ∈ (0.6%, 1.6%)`, `mid ∈ (1.7%, 3.0%)`, `low ∈ (4.4%, 6.4%)`, `low > top * 2`를 만족한다.
- [ ] **Given** 하위권(`low`) 액터가 비-잭팟 스핀을 2회 연속 기록한 뒤 **When** 같은 매치에서 하위권 상태로 3번째 스핀을 실행하면 **Then** 결과는 `kind == "jackpot"`으로 확정되고, 이후 같은 매치에서 비-잭팟 2회를 다시 쌓아도 천장은 재발동하지 않는다(`LowPityMaxPerMatch = 1`).

### C. 첫 60초 온보딩 · 계측 · 모바일 UI
- [ ] **Given** 세션 첫 매치(`matchesPlayed == 1`)의 인간 플레이어가 R1에 입장할 때 **When** 아무 입력 없이 2초가 지나면 **Then** 패드 앞 스타터 코인 중 최소 1개를 자동 흡수해 `coin >= 1`이 되고 `Fx("onboard_coin")`이 전송된다.
- [ ] **Given** 위 플레이어가 R1 경과 10초까지 스핀하지 않았을 때 **When** 10초에 도달하면 **Then** `gauge == 100`과 `snapshot.me.onboardStep == "spin"`이 전송되고, 플레이어가 `spin`을 요청하면 서버가 `kind == "jackpot"`을 확정하며 `Telemetry`에 `onboarding_spin_time`이 기록된다.
- [ ] **Given** 위 플레이어가 2번째 매치에 진입할 때 **When** R1이 시작되면 **Then** 온보딩 자동 흡수·10초 게이지 보충·첫 스핀 잭팟 고정이 발동하지 않는다.
- [ ] **Given** 매치 1~3판과 탈락 후 이탈 시나리오를 실행할 때 **Then** `Telemetry`에 `onboarding_spin_time`, `round1_complete`, `match3_retained`, `spin_result_rank`, `perfect_guard_count`, `elimination_quit` 6종이 모두 기록된다.
- [ ] **Given** `Hud.lua`를 `390×844`, `844×390`, `360×640`에서 빌드·갱신할 때 **Then** `tools/sim/run_client.py` 31/31 전부 통과하고, 겹침·44px 미만 버튼이 없다.
- [ ] **서버 권위**: 클라이언트는 `onboardStep`/`dangerCount`/`Fx`를 표시만 하며 코인·스핀·탈락·계측을 결정하지 않는다.

---

## 5. 필수 검증 (4종 전부)

```bash
python3 tools/check_lua.py        # Luau 파싱 (17 → 18파일: Telemetry.lua 추가)
python3 tools/sim/run.py          # 서버 시뮬 (96 → 112+검사: Section G 추가)
python3 tools/sim/run_client.py   # 모바일 HUD 31/31검사 (수정 없이 그대로 통과)
python3 tools/build_rbxlx.py      # Rojo 빌드 + 18스크립트 바이트 대조
```

- `scenario.lua` 변경 내역:
  - 기존 단언 갱신(11건, 스펙 변경분만): `D2, D3, D4, D6, D12` (별 가중치 6/9/14% 반영), `F10, F11, F12, F13, F16, F21` (R1=1명 탈락 → 7명 생존, R2=2명 탈락 → 5명 생존, R3=3명 탈락 → 2명 결승).
  - 신규 추가(Section G, 16건 이상):
    - `G1~G4`: 일반 타격 제로섬 + 골든 타격 제로섬 + 타격 시 바닥 코인 미생성 + 퍼펙트 가드 코인 이전
    - `G5~G7`: 자동 스폰 중앙 머신 고리 `[4, 14]` 제한 + `MaxFieldCoins=10` 상한 + 중앙 머신 2인 경합 시 미지급
    - `G8~G10`: 하위권 2연속 비-잭팟 후 3회차 천장 잭팟 확정 + 매치당 1회 상한 + 자연 잭팟 시 카운터 리셋
    - `G11~G14`: 1판째 R1 무입력 자동 흡수 + 10초 게이지 100/`onboardStep=="spin"` + 첫 스핀 잭팟 고정 + 2판째 온보딩 미발동
    - `G15~G16`: `Telemetry` 6종 이벤트(`onboarding_spin_time`, `round1_complete`, `match3_retained`, `spin_result_rank`, `perfect_guard_count`, `elimination_quit`) 기록 검증
- 검사 수가 줄어드는 것은 금지. 실패 시 원문 출력을 요약하지 말고 그대로 보고한다.

---

## 6. Studio MCP 확인 (UI·씬 변경 포함 — 필수)

1. Roblox Studio에서 `Assistant → … → Manage MCP Servers → Enable Studio as MCP server` 활성화.
2. `Quick connect`에서 Claude Code 연결 후 `"list my open Roblox Studio windows"`로 열려 있는 place 이름 확인.
3. 플레이테스트 진입 후 아래 4가지를 확인·캡처해 보고에 첨부:
   - R1 0~3초: 스폰 패드 앞 스타터 코인 3개 배치 + 무입력 1코인 자동 흡수 + `GRAB COINS` 표시.
   - R1 10초: `SPIN!` 버튼 골드 발광 + `TAP SPIN!` 표시 (390×844 에뮬레이션에서 버튼/패널 겹침 없음).
   - R1 25~60초: 생존자 보드 최하위 1명 빨간 `▼` 강조 + 로비 문구 `"8 FIGHT FOR COINS. LOWEST FALLS."`.
   - 중앙 머신 주변 코인 드롭 반경 확인(맵 외곽에 흩어지지 않음).

검증 4종을 MCP 확인으로 대체하지 않는다.

---

## 7. 교차 리뷰 체크리스트 (다른 스레드가 블라인드 채점)

리뷰어는 **구현 대화를 받지 않는다.** `git diff main...feat/p1-economy-r1-onboarding`, 검증 4종 출력, 390×844 캡처만 본다.

- [ ] 타격(`steal`/`burn`), 골든 모드, 퍼펙트 가드, 필드 보급 어디에서도 의도치 않은 코인이 생성되지 않는가(제로섬 유지)
- [ ] 라운드 탈락 인원(1/2/3/0), 첫 스핀 고정, 하위권 천장, 계측이 모두 서버에서만 결정되는가
- [ ] 순환 `require`나 인스턴스 소멸 미가드(`pcall` 누락)가 없는가
- [ ] 390×844 / 844×390 / 360×640에서 HUD 겹침, 44px 미만 터치 영역, 잘림이 없는가
- [ ] 인게임 영문 문구(`GRAB COINS`, `TAP SPIN!`, `OUTLAST THE DROP`, `COMEBACK SPIN!`, `8 FIGHT FOR COINS. LOWEST FALLS.`)가 설명조·AI 티·오탈자 없이 스펙과 일치하는가
- [ ] `Config.lua` 외 파일에 매직 넘버 밸런스 값이 몰래 들어가지 않았는가
- [ ] 기존 테스트가 삭제/약화되지 않고 검사 수가 `96 → 112+`로 증가했는가

**점수**: `/10` · **8점 미만이면 머지 금지**. 사유는 `docs/review/2026-12-09-p1-economy-r1-onboarding.md`.

---

## 8. 보고 형식

```
1. 결과: 완료 / 부분 완료 / 막힘
2. 커밋: <hash> (feat/p1-economy-r1-onboarding)
3. 변경 파일: <경로 — 한 줄 설명>
4. 검증: check_lua OK(18) / run <N>/<N> / run_client 31/31 / build 바이트 일치(18)
5. Studio MCP: <place명 + 4개 확인 항목 결과>
6. 스펙 대비 차이: <없음 또는 무엇을 왜 바꿨는지>
7. 미해결·질문: <오케스트레이터가 결정할 것>
```

---

## 9. 막혔을 때

- Studio MCP 연결이나 환경·권한 문제로 막히면 우회하지 말고 멈춘 뒤 원인·필요 권한을 보고한다.
- 스펙이나 테스트 간 모순이 발견되면 임의로 수치를 바꾸지 말고 질문 1개로 정리해 보고한다.
- 퍼블리시가 필요해 보여도 실행하지 말고 `"승인 필요"`로 보고한다.
