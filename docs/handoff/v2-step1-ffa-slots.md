# 작업 지시서 — V2 Step 1 (본인 아바타 · 즉시 FFA 자유 난전 · 30초 자동 3슬롯 롤 · 대표 5키트 + 궁극기 컷씬 프로토타입)

`docs/handoff-template.md` 양식에 따라 오케스트레이터(Gemini 4 Neon)가 구현 에이전트(Claude Code)에 넘기는 **SLOTBRAWL V2 리부트 1단계** 작업 지시서다.
스펙에 없는 수치나 모호한 점이 나오면 **임의로 결정하지 말고 멈춘 뒤 질문**한다.

---

## 0. 메타

| 항목 | 값 |
| --- | --- |
| 작업 ID | `v2-step1-ffa-slots` |
| 마일스톤 | `V2 Reboot · Step 1 / 3` |
| 근거 스펙 | `SPEC-V2.md §1 ~ §8` |
| 구현 provider | Claude Code |
| worktree | `feat/v2-step1-ffa-slots` |
| 선행 작업 | 없음 (현재 `main` 기준 V2 리부트 1단계 착수) |

---

## 1. 목표

- **한 문장**: 플레이어가 접속 즉시 **로블록스 본인 아바타**로 로우 폴리 FFA 전장에 스폰되어, **30초마다 자동 롤되는 3개 능력 슬롯**으로 **희귀도별 대표 5키트(`Common ~ Mythic`)의 일반공격·스킬·전용 TSB식 궁극기 컷씬**과 타격감 VFX를 실시간 난전 PvP로 플레이할 수 있도록 서버 권위로 구현한다.
- **이번에 하지 않는 것 (Step 2 / Step 3 범위 — 절대 손대지 말 것)**:
  - 나머지 10개 키트 및 10개 궁극기 컷씬 구현 (Step 2)
  - 전장 프롭 파괴/12초 리스폰 로직 (Step 1은 로우 폴리 전장 + 정적 프롭 배치까지만, 파괴 기믹은 Step 2)
  - HUD `LOBBY` 탭 · 로비 광장 텔레포트 · 8인 서바이벌 자동 매칭 · 매치당 궁극기 1회 제한 (Step 3)
  - DataStore 프로필 영속화 · 일일 퀘스트 · 유료 상점
  - 기존 8인 서바이벌 모듈(`MatchService.lua`, `CoinService.lua`, `EventService.lua`, `SpinService.lua`, `SpinTable.lua`, `Reels.lua`) 삭제 금지 (Step 3에서 재사용)
  - Open Cloud 퍼블리시 (블라인드 리뷰 8/10 이상 + 사용자 승인 전 금지)

---

## 2. 수정 범위

| 구분 | 경로 | 비고 |
| --- | --- | --- |
| 수정 허용 | `src/ReplicatedStorage/Shared/Config.lua` | §3 표의 V2 키(`FFA`, `SlotRoll`, `Combat`, `Arena`, `Bot`, `Fx`) 추가/갱신. 기존 `Match`/`Coin`/`Event`/`Spin` 섹션은 Step 3 재사용을 위해 유지 |
| 신규 생성 | `src/ReplicatedStorage/Shared/KitTable.lua` | 5희귀도 가중치 + Step 1 대표 5키트(`elastic_brawler`, `nitro_striker`, `thunder_flash`, `saw_fiend`, `infinite_void`) 전체 스탯/팔레트/컷씬 메타 + RNG/롤/시너지 판정 헬퍼 |
| 수정 허용 | `src/ServerScriptService/Server/Net.lua` | `Net.NAMES`에 `"Cutscene"` 추가 (`{ "Action", "State", "Spin", "Fx", "Announce", "Cutscene" }`) |
| 수정 허용 | `src/ServerScriptService/Server/Roster.lua` | V2 필드(`hp`, `maxHp`, `ko`, `streak`, `ultGauge`, `slots`, `activeSlot`, `synergy`, `skillReadyAt`, `slotSwapReadyAt`, `cutsceneUntil`, `respawnAt`, `lastHitBy`, `lastHitAt`, `pityRolls`, `pendingRoll`, `skipNextRoll`, `mode`) 및 FFA 스냅샷(`Roster.ffaSnapshot`) 추가. 기존 서바이벌 함수 시그니처 유지 |
| 신규 생성 | `src/ServerScriptService/Server/SlotService.lua` | 30초 서버 동기화 자동 3슬롯 롤, 스폰 직후 초기 롤 + 5초 유예, 컷씬 중 롤 예약(`pendingRoll`), 10연속 비-Epic+ 천장, 페어(`x2`)/트리플(`x3 JACKPOT`) 시너지, `switchSlot(actor, index)`, 슬롯별 스킬 쿨다운 조회/갱신 |
| 수정 허용 | `src/ServerScriptService/Server/ArenaBuilder.lua` | 로우 폴리 기본 에셋 FFA 전장(`Zone A`, 반지름 `80`, 콘크리트 광장 + 잔디 외곽 + 석재 담장 + 낙하 절벽 2곳 + 로우 폴리 나무/벤치/기둥/바위 정적 배치 + 8개 분산 스폰 패드). `SpawnLocation`은 아레나 안전 패드에 배치 |
| 수정 허용 | `src/ServerScriptService/Server/CombatService.lua` | 키트 기반 4연타 `attack`, 5키트 아키타입 `skill`(`projectile_snap`, `dash_blast`, `dash_slash`, `grapple_pull`, `projectile_blast`), `ult` 시전 + 컷씬 잠금(`cutsceneUntil`/`invulnUntil`) + `impactTime` 지연 서버 판정, `guard`(85% 경감 + 0.25초 퍼펙트 블록), `dash`(0.25초 무적), HP/KO/낙하 판정 |
| 수정 허용 | `src/ServerScriptService/Server/BotService.lua` | **장난감 로봇 박스+바이저 완전 제거.** 로우 폴리 블록형 휴머노이드 6파트 아바타 더미(`Head/Torso/LeftArm/RightArm/LeftLeg/RightLeg`, 중립명 `Brawler_01`~`Brawler_07`)로 교체 + FFA AI(추격·M1·스킬·가드·궁극기) + `MinActors(6)` 자동 백필/퇴장 |
| 신규 생성 | `src/ServerScriptService/Server/FfaService.lua` | 접속 즉시 FFA 참전(`onPlayerAdded`, `onCharacterAdded`), 본인 아바타 유지(신체 덮어쓰기 금지, 임시 무기/발밑 희귀도 링/HP 빌보드만 부착), KO 회복·스트릭·2.5초 안전 패드 리스폰, 5Hz `State` 브로드캐스트, `FfaService.update(dt)` |
| 수정 허용 | `src/ServerScriptService/Main.server.lua` | 부트 대상을 `FfaService.start()`로 전환, `Action` 원격에 `attack`/`skill`/`ult`/`slot`/`guard`/`guard_off`/`dash` 연결, `Heartbeat`에서 `FfaService.update(dt)` 호출 |
| 수정 허용 | `src/StarterPlayer/StarterPlayerScripts/Controllers/Hud.lua` | V2 FFA 모바일 우선 HUD(`statusPanel`, `rollTimer`, `koChip`, `slotBar`+`slotBtn1~3`, `attackButton`/`skillButton`/`ultButton`/`guardButton`/`dashButton`, `banner`). §4 확정 좌표 엄수 |
| 수정 허용 | `src/StarterPlayer/StarterPlayerScripts/Controllers/Input.lua` | PC(`LMB`/`Z`, `E`, `R`, `F`/`X`, `Q`/`C`, `1`/`2`/`3`) + 모바일 8버튼(전투 5 + 슬롯 3) 바인딩 |
| 수정 허용 | `src/StarterPlayer/StarterPlayerScripts/Controllers/Fx.lua` | TSB 타격감 엔진: `Fx.step(dt)` 카메라 트라우마 쉐이크 + FOV 펀치 + 히트스톱 + 먼지 구름 + 방사형 로우 폴리 크레이터 + 네온 스파크 + 슬롯 롤 팝 연출 |
| 신규 생성 | `src/StarterPlayer/StarterPlayerScripts/Controllers/Cutscene.lua` | 대표 5키트 전용 3비트 `Scriptable` 카메라 액션 컷씬 + 상하 레터박스 + 월드 VFX + 주변 관전자 비간섭(카메라 탈취 금지) + `duration + 0.5s` 및 사망 시 강제 카메라 복원 안전장치 |
| 수정 허용 | `src/StarterPlayer/StarterPlayerScripts/ClientMain.client.lua` | `Cutscene` 원격 연결, `RenderStepped`에서 `Fx.step(dt)`·`Cutscene.step(dt)` 구동, 리스폰 시 `Cutscene.abort()` 안전 복원 |
| 수정 허용 | `tools/sim/scenario.lua` | V2 Step 1 서버 검증 시나리오로 전면 갱신(**최소 45개 검사** — §6 항목 전부 포함) |
| 수정 허용 | `tools/sim/client_check.lua` | V2 Step 1 모바일 HUD 검증으로 전면 갱신(**최소 35개 검사** — 3뷰포트 × 8버튼 44px/겹침0/화면내 + 상태 갱신) |
| 보존 (수정 금지) | `src/ServerScriptService/Server/MatchService.lua`, `CoinService.lua`, `EventService.lua`, `SpinService.lua`, `Telemetry.lua`, `src/ReplicatedStorage/Shared/SpinTable.lua`, `src/StarterPlayer/StarterPlayerScripts/Controllers/Reels.lua` | Step 3 재사용을 위해 삭제·수정 금지 (`Telemetry.record` 인터페이스 그대로 호출) |
| 수정 금지 | `tools/sim/mock_roblox.lua`, `tools/sim/build_tree.lua`, `tools/sim/run.py`, `tools/sim/run_client.py`, `tools/check_lua.py`, `tools/build_rbxlx.py` | 하네스·빌더 수정 금지(Roblox 전용 API는 게임 코드에서 `pcall` 가드) |
| 수정 금지 | `default.project.json`, `docs/PUBLISH.md`, `SPEC-V2.md`, `AGENTS.md`, `roblox-game/` | 설정·문서·타 프로젝트 수정 금지 |

### 구현 시 필수 준수 사항
1. **DMCA 원명 0건**: 코드·주석·문자열·UI·키트 ID 어디에도 원작 만화/애니명이나 원작 캐릭터명을 절대 쓰지 않는다.
2. **순환 `require` 금지**: `Config` → `KitTable / Net / Telemetry / ArenaBuilder` → `Roster` → `SlotService` → `CombatService` → `BotService` → `FfaService` → `Main.server.lua`.
3. **Lua 5.1 파서 호환**: Luau 타입 어노테이션(`: number`, `export type` 등) 및 `continue` 키워드 사용 금지(`tools/check_lua.py` 실패 원인). 탭 들여쓰기 준수.
4. **카메라 고착 원천 차단**: `Cutscene.lua`는 모든 카메라 조작을 `pcall`로 감싸고, 정상 종료·중단·캐릭터 사망·타임아웃(`duration + 0.5s`) 4경로 모두 `CameraType = Enum.CameraType.Custom`과 레터박스 숨김을 보장한다.
5. **본인 아바타 무손상**: `StarterPlayer` 설정이나 서버 스크립트에서 플레이어 캐릭터의 `Head/Torso/Shirt/Pants/Accessory`를 삭제·교체하지 않는다.

---

## 3. 밸런스·확률 및 대표 5키트 확정 표 (표에 없는 값은 넣지 않는다)

### 3.1 `Config.lua` V2 확정 수치

| 키 (`Config.lua`) | 목표 값 | 용도 |
| --- | --- | --- |
| `Config.Version` | `"v2.0.0-step1"` | 서버 부트 버전 |
| `Config.DefaultMode` | `"ffa"` | 기본 접속 모드 |
| `Config.FFA.MaxHP` | `100` | 기본 최대 체력 |
| `Config.FFA.RespawnTime` | `2.5` | KO 후 부활 대기(초) |
| `Config.FFA.SpawnProtection` | `1.5` | 스폰/부활 직후 무적(초) |
| `Config.FFA.KoAssistWindow` | `6.0` | 마지막 타격자 KO 귀속 창(초) |
| `Config.FFA.KoHeal` | `25` | KO 처치 회복량 |
| `Config.FFA.KoUltCharge` | `25` | KO 처치 궁극기 게이지 충전 |
| `Config.FFA.MinActors` | `6` | FFA 최소 인원(부족분 아바타 봇 백필) |
| `Config.FFA.HudHz` | `5` | 상태 스냅샷 전송 주기 |
| `Config.SlotRoll.SlotCount` | `3` | 고정 3슬롯 |
| `Config.SlotRoll.Interval` | `30` | 자동 3슬롯 롤 주기(초) |
| `Config.SlotRoll.MinKeepSeconds` | `5` | 글로벌 롤까지 5초 미만일 때 신규 스폰 1회 유예 |
| `Config.SlotRoll.SwapCooldown` | `0.15` | 슬롯 1/2/3 전환 쿨다운(초) |
| `Config.SlotRoll.Weights` | `{ common=44, uncommon=28, rare=16, epic=9, mythic=3 }` | 희귀도 가중치 (합 `100`) |
| `Config.SlotRoll.PityRolls` | `10` | 10연속 비-Epic+ 후 다음 롤 3번 슬롯 Epic+(75/25) 확정 |
| `Config.SlotRoll.PityMythicShare` | `0.25` | 천장 발동 시 Mythic 비율(`0.25`), 나머지 Epic(`0.75`) |
| `Config.SlotRoll.PairDmgBonus` | `0.15` | 동일 키트 2슬롯 대미지 +15% |
| `Config.SlotRoll.PairCdReduce` | `0.15` | 동일 키트 2슬롯 스킬 CD -15% |
| `Config.SlotRoll.TripleDmgBonus` | `0.30` | 동일 키트 3슬롯 대미지 +30% |
| `Config.SlotRoll.TripleCdReduce` | `0.25` | 동일 키트 3슬롯 스킬 CD -25% |
| `Config.SlotRoll.TripleUltFill` | `100` | 트리플 잭팟 시 궁극기 게이지 즉시 충전 |
| `Config.Combat.ComboHits` | `4` | 4연타 콤보 |
| `Config.Combat.ComboWindow` | `1.1` | 콤보 유지 창(초) |
| `Config.Combat.AttackCooldown` | `0.30` | 기본공격 쿨다운(초) |
| `Config.Combat.FinisherRecovery` | `0.55` | 4타 피니셔 후딜레이(초) |
| `Config.Combat.HitStun` | `0.35` | 일반 피격 경직(초) |
| `Config.Combat.FinisherStun` | `0.55` | 4타/스킬 피격 경직(초) |
| `Config.Combat.FacingDot` | `0.25` | 정면 판정 최소 내적 |
| `Config.Combat.GuardDamageMul` | `0.15` | 일반 가드 피해 배율(85% 경감) |
| `Config.Combat.GuardMaxHold` | `3.5` | 가드 최대 홀드(초) |
| `Config.Combat.PerfectGuardWindow` | `0.25` | 퍼펙트 블록 창(초) |
| `Config.Combat.PerfectGuardStun` | `0.70` | 퍼펙트 블록 공격자 경직(초) |
| `Config.Combat.DashCooldown` | `2.5` | 방향 대시 쿨다운(초) |
| `Config.Combat.DashPower` | `68` | 대시 속도 |
| `Config.Combat.DashInvuln` | `0.25` | 대시 무적 시간(초) |
| `Config.Combat.UltGaugeMax` | `100` | 궁극기 게이지 최대치 |
| `Config.Combat.UltCharge` | `{ hit=5, skill=10, victim=4, perfectGuard=18, ko=25, perSecond=0.8 }` | 궁극기 충전량 |
| `Config.Arena.FfaRadius` | `80` | 로우 폴리 FFA 광장 반지름 |
| `Config.Arena.FloorY` | `0` | 바닥 높이 |
| `Config.Arena.VoidY` | `-30` | 낙하 KO 판정 높이 |
| `Config.Arena.SpawnRadius` | `46` | 8개 스폰 패드 반지름 |
| `Config.Bot.WalkSpeed` | `16` | 아바타 봇 이동속도 |
| `Config.Bot.ThinkInterval` | `0.25` | 봇 판단 주기(초) |
| `Config.Bot.SkillChance` | `0.35` | 봇 스킬 사용 확률 |
| `Config.Bot.UltChance` | `0.40` | 봇 궁극기 사용 확률 |
| `Config.Bot.GuardChance` | `0.20` | 봇 가드 확률 |
| `Config.Bot.Names` | `{ "Brawler_01", "Brawler_02", "Brawler_03", "Brawler_04", "Brawler_05", "Brawler_06", "Brawler_07" }` | 중립 아바타 더미 이름 |
| `Config.Fx.BaseFov` | `72` | 기본 카메라 FOV |
| `Config.Fx.Hitstop` | `{ light=0.04, heavy=0.08, ult=0.14 }` | 히트스톱 시간(초) |
| `Config.Fx.Shake` | `{ light=0.25, heavy=0.65, ult=1.25 }` | 카메라 쉐이크 강도(스터드) |
| `Config.Fx.MaxDebrisParts` | `40` | 동시 크레이터/파편 파트 상한 |

### 3.2 확률 검산식 (`KitTable.lua`)

- 단일 슬롯 희귀도 합: $44 + 28 + 16 + 9 + 3 = \mathbf{100.00\%}$.
- 3슬롯 롤당 Mythic ≥ 1 확률: $1 - 0.97^3 = \mathbf{8.73\%}$.
- 3슬롯 롤당 Epic+ ≥ 1 확률: $1 - 0.88^3 = \mathbf{31.85\%}$.
- `KitTable.EnabledOrder = { "elastic_brawler", "nitro_striker", "thunder_flash", "saw_fiend", "infinite_void" }` (Step 1: 희귀도당 1개씩 총 5개 활성; Step 2에서 희귀도별 2개씩 추가 시 롤 로직 무변경).

### 3.3 Step 1 대표 5키트 수치 & 컷씬 사양 (`KitTable.lua`)

| 키트 ID | 표시명 / 약어 | 희귀도 | 대표색 (RGB) | M1 4타 (사거리 / 대미지 / 4타 넉백) | 스킬 (이름 / 아키타입 / 사거리 / 대미지 / CD / GB) | 궁극기 (이름 / 타입 / 범위 / 대미지 / duration / impactTime) |
| --- | --- | --- | --- | --- | --- | --- |
| `elastic_brawler` | `ELASTIC BRAWLER` / `ELASTIC` | `common` | `(235, 72, 72)` | `8.5` / `5,5,6,10` (26) / `52` | `WHIP SHOT` / `projectile_snap` / `22` / `18` / `7.0s` / `false` | `COLOSSAL BARRAGE` / `grab` / `12` / `46` / `2.2s` / `1.85s` |
| `nitro_striker` | `NITRO STRIKER` / `NITRO` | `uncommon` | `(255, 132, 36)` | `7.5` / `5,6,6,11` (28) / `56` | `JET DETONATION` / `dash_blast` / `20` (폭발 r9) / `20` / `7.5s` / `true` | `VORTEX DETONATOR` / `grab` / `12` / `50` / `2.3s` / `1.95s` |
| `thunder_flash` | `THUNDER FLASH` / `VOLT` | `rare` | `(255, 224, 56)` | `8.0` / `6,6,7,11` (30) / `54` | `BOLT DRAW` / `dash_slash` / `28` / `22` / `7.5s` / `false` | `SEVENFOLD FLASH` / `grab` / `14` / `54` / `2.4s` / `2.05s` |
| `saw_fiend` | `RIPCORD FIEND` / `RIPCORD` | `epic` | `(255, 92, 34)` | `8.5` / `6,7,7,12` (32) / `56` | `RIPCORD HOOK` / `grapple_pull` / `22` / `24` / `8.0s` / `true` | `OVERREV SHREDDER` / `grab` / `13` / `58` / `2.5s` / `2.10s` |
| `infinite_void` | `HORIZON SAGE` / `HORIZON` | `mythic` | `(164, 72, 255)` | `8.5` / `7,7,8,13` (35) / `60` | `CRIMSON REPULSE` / `projectile_blast` / `28` / `26` / `8.5s` / `true` | `VIOLET SINGULARITY` / `beam` / `38` (폭 `12`) / `62` / `2.8s` / `2.30s` |

- **5종 컷씬 프로토타입 연출 (`Cutscene.lua`)**: 각 키트 ID별로 `SPEC-V2.md §4.3`에 명시된 3비트(Beat 1 기 모으기 클로즈업 → Beat 2 전용 키트 시그니처 액션·월드 VFX → Beat 3 `impactTime` 히트스톱·쉐이크·크레이터 폭발) 카메라 키프레임과 프리미티브 VFX를 구현한다.

---

## 4. 모바일 HUD 확정 좌표 및 입력 매핑

좌표 기준은 `SPEC-V2.md §6`을 그대로 적용한다. 모든 텍스트 행에 `ClipsDescendants = true`, `TextTruncate = Enum.TextTruncate.AtEnd`를 설정한다.

### 상단 패널 (공통)
- `statusPanel`: `anchor={0,0}`, `pos={0,8,0,8}`, `size={120,52}` (HP 바 + ULT 바)
- `rollTimer`: `anchor={0.5,0}`, `pos={0.5,0,0,8}`, `size={92,44}` (`ROLL 0:30`)
- `koChip`: `anchor={1,0}`, `pos={1,-8,0,8}`, `size={96,44}` (`KO 0 · 🔥0`)

### 세로 (`height >= 520`: `390×844`, `360×640`)
- `slotBar`: `anchor={0.5,0}`, `pos={0.5,0,0,66}`, `size={340,56}` (내부 `slotBtn1~3`: 각 `108×48`, `X = 4 / 116 / 228, Y = 4`)
- `banner`: `anchor={0.5,0}`, `pos={0.5,0,0,130}`, `size={320,40}`
- `attackButton`(`ATK`): `anchor={1,1}`, `pos={1,-12,1,-112}`, `size={76,76}`
- `skillButton`(`SKILL`): `anchor={1,1}`, `pos={1,-96,1,-112}`, `size={76,76}`
- `ultButton`(`ULT`): `anchor={1,1}`, `pos={1,-12,1,-196}`, `size={76,60}`
- `guardButton`(`BLOCK`): `anchor={1,1}`, `pos={1,-96,1,-196}`, `size={60,60}`
- `dashButton`(`DASH`): `anchor={1,1}`, `pos={1,-164,1,-196}`, `size={60,60}`

### 가로 (`height < 520`: `844×390`)
- `slotBar`: `anchor={0.5,1}`, `pos={0.5,-50,1,-12}`, `size={264,54}` (내부 `slotBtn1~3`: 각 `82×46`, `X = 5 / 91 / 177, Y = 4`)
- `banner`: `anchor={0.5,0}`, `pos={0.5,0,0,62}`, `size={320,38}`
- `attackButton`: `anchor={1,1}`, `pos={1,-108,1,-12}`, `size={68,68}`
- `skillButton`: `anchor={1,1}`, `pos={1,-184,1,-12}`, `size={68,68}`
- `ultButton`: `anchor={1,1}`, `pos={1,-260,1,-12}`, `size={68,68}`
- `guardButton`: `anchor={1,1}`, `pos={1,-108,1,-88}`, `size={60,56}`
- `dashButton`: `anchor={1,1}`, `pos={1,-176,1,-88}`, `size={60,56}`

### 입력 매핑 (`Input.lua`)
- PC: `LMB` / `Z` → `attack`, `E` → `skill`, `R` → `ult`, `F` / `X` 홀드 → `guard` / `guard_off`, `Q` / `C` → `dash`, `1` / `2` / `3` → `slot`(1/2/3).
- 모바일: `attackButton`, `skillButton`, `ultButton`, `guardButton`(홀드), `dashButton`, `slotBtn1~3` 전부 `MouseButton1` + `Touch` 바인딩.

---

## 5. 수용 기준

### A. 본인 아바타 & 즉시 FFA 난전
- [ ] **Given** 서버 부팅 직후 플레이어가 접속할 때 **When** `onPlayerAdded`/`onCharacterAdded`가 실행되면 **Then** 로비 대기 없이 즉시 FFA 전장(`Zone A`) 스폰 패드에 배치되고, 플레이어 아바타 본체는 교체·삭제되지 않으며, 초기 3슬롯이 즉시 지급되고 `1.5초` 스폰 무적이 적용된다.
- [ ] **Given** FFA 인간 인원이 `6명` 미만일 때 **Then** `BotService`가 부족분만큼 블록형 6파트 아바타 더미(`Brawler_01`~`Brawler_06`)를 생성해 총 `6명`을 유지하고, 인간이 추가 입장하면 초과 봇이 정리된다. 기존 장난감 로봇 이름(`Sparky`/`Bolt` 등)이나 `Visor` 파트는 존재하지 않는다.
- [ ] **Given** 공격자가 피격자의 HP를 `0` 이하로 만들거나 `VoidY(-30)` 아래로 떨어뜨릴 때 **Then** 공격자에게 `ko +1`, `streak +1`, `HP +25`(상한 100), `ultGauge +25`(상한 100)가 지급되고, 피격자는 `2.5초` 후 가장 먼 안전 패드에서 `HP = 100`과 `1.5초` 무적으로 리스폰된다.

### B. 30초 자동 3슬롯 롤 & 희귀도·시너지
- [ ] **Given** FFA 실행 중 `GAME.step(30)`으로 30초가 경과할 때 **Then** 모든 생존 전투원의 3슬롯이 서버에서 자동 재추첨되고 `Telemetry("slot_roll")`이 기록된다. 단, 글로벌 롤 5초 미만 잔여 시점에 스폰한 플레이어는 첫 틱을 유예한다.
- [ ] **Given** `KitTable.rollSlot`을 `20,000회` 시뮬레이션할 때 **Then** `common ≈ 44%`, `uncommon ≈ 28%`, `rare ≈ 16%`, `epic ≈ 9%`, `mythic ≈ 3%`가 각각 허용 오차(±1.5%p, Mythic ±0.6%p) 내에 들어오고, 10연속 비-Epic+ 시 다음 롤 3번 슬롯이 반드시 `epic` 또는 `mythic`으로 확정된다.
- [ ] **Given** 3슬롯 결과에 동일 키트가 2개(페어)면 해당 키트 대미지 `+15%`/스킬 CD `-15%`가, 3개(트리플 잭팟)면 대미지 `+30%`/스킬 CD `-25%`/즉시 `ultGauge = 100` + 전체 배너가 서버에서 적용된다.
- [ ] **Given** 플레이어가 `Action("slot", 2)`를 보낼 때 **Then** `activeSlot == 2`로 전환되며, 슬롯 1에서 스킬을 써서 쿨다운에 걸려도 슬롯 2의 스킬은 독립 쿨다운으로 즉시 사용 가능하다.

### C. 대표 5키트 전투 & 궁극기 컷씬 프로토타입
- [ ] **Given** 대표 5키트(`elastic_brawler`, `nitro_striker`, `thunder_flash`, `saw_fiend`, `infinite_void`) 각각을 장착한 상태에서 **When** M1 4연타 및 스킬을 시전하면 **Then** `KitTable` 정의 수치대로 대미지·가드브레이크·넉백·그랩(pull)·돌진이 서버에서 판정되고, 일반 가드는 피해 `85%` 경감, `0.25초` 퍼펙트 블록은 공격자 `0.7초` 경직 + 방어자 `ultGauge +18`을 부여한다.
- [ ] **Given** `ultGauge == 100`인 플레이어가 `Action("ult")`를 보낼 때 **Then** 서버가 게이지를 `0`으로 소모하고 `Cutscene` 원격을 발송하며, `duration` 동안 시전자(및 그랩 피격자)에게 `cutsceneUntil`/`invulnUntil`을 걸고, 정확히 `impactTime` 경과 시점에 권위 대미지와 넉백을 적용한다. 컷씬 도중 30초 롤이 도래하면 롤은 `pendingRoll`로 지연되어 컷씬 종료 후 적용된다.
- [ ] **Given** 클라이언트 `Cutscene.lua`에서 5키트 컷씬이 재생된 뒤 종료되거나 캐릭터가 사망할 때 **Then** `CurrentCamera.CameraType`이 예외 없이 `Enum.CameraType.Custom`으로 복원되고 레터박스가 숨겨진다. 주변 관전자의 카메라는 절대 탈취하지 않는다.

### D. 모바일 HUD 무결성 & 계측
- [ ] **Given** `390×844`, `844×390`, `360×640` 3개 뷰포트에서 `Hud.build` + `Hud.applyLayout`을 실행할 때 **Then** 상단 3패널(`statusPanel`, `rollTimer`, `koChip`), `slotBar`(내부 3버튼), 전투 5버튼 전부 화면 안에 있고, 서로 겹침 `0`이며, 8개 인터랙티브 버튼 모두 `>= 44×44px`다.
- [ ] **Given** FFA 입장·30초 롤·궁극기 시전·KO 발생 시 **Then** `Telemetry`에 `ffa_join`, `slot_roll`, `ult_cast`, `ko_event`가 인간 `player` 인자와 함께 기록된다.

---

## 6. 필수 검증 (4종 전부)

```bash
python3 tools/check_lua.py        # Luau(Lua 5.1) 파싱 — 전 파일 0 에러
python3 tools/sim/run.py          # V2 Step 1 서버 시뮬 (≥45 검사)
python3 tools/sim/run_client.py   # V2 Step 1 모바일 HUD 3뷰포트 (≥35 검사)
python3 tools/build_rbxlx.py      # Rojo 빌드 + 전 스크립트 바이트 대조
```

### `tools/sim/scenario.lua` 필수 포함 검사 (≥45건)
- **Section A (부트·아바타·봇 백필, 7건)**: FFA 즉시 부트, 접속 즉시 스폰 + 초기 3슬롯 + 스폰 무적, `MinActors(6)` 블록형 아바타 봇 백필, 인간 추가 시 봇 축소, 장난감 로봇 명칭/바이저 부재 확인, `ArenaBuilder` 반지름 80 & 스폰 패드 8개.
- **Section B (30초 자동 롤·확률·천장·시너지, 10건)**: 30초 경과 전체 자동 롤, 5초 유예 스폰 보호, 20,000회 5희귀도 분포 검산(`44/28/16/9/3%`), 10연속 비-Epic+ 천장 발동, 페어(`x2`) 대미지/CD 적용, 트리플(`x3`) 대미지/CD + 즉시 궁 100%, 슬롯 1/2/3 전환 + 스왑 쿨다운 + 슬롯별 독립 스킬 CD.
- **Section C (전투 기본기 & 대표 5키트, 12건)**: M1 4연타 콤보 + 4타 넉백, 일반 가드 85% 경감, 0.25초 퍼펙트 블록(0피해 + 0.7초 스턴 + 궁 +18), 방향 대시 0.25초 무적 + 2.5초 CD, 5키트 각각의 스킬 아키타입(`elastic_brawler` 원거리 펀치, `nitro_striker` 돌진 폭파+GB, `thunder_flash` 28스터드 직선 베기, `saw_fiend` 그랩 끌기+GB, `infinite_void` 반발탄+GB) 적중/쿨다운 판정.
- **Section D (궁극기 컷씬 & 지연 판정, 8건)**: 게이지 100 미만 거부, 5키트 각각 궁극기 시전 + `Cutscene` 이벤트 발행, 컷씬 중 외부 타격 무적 + 슬롯 전환 차단, `impactTime` 도달 전 피해 0 → 도달 후 정확히 `ult.damage` 적용, 컷씬 중 30초 롤 도달 시 `pendingRoll` 지연 후 종료 시 반영.
- **Section E (KO·회복·리스폰·계측·보존, 8건)**: HP 0 KO → 어태커 `ko+1 / streak+1 / HP+25 / ult+25`, 낙하(`VoidY`) KO 귀속, 2.5초 후 최원거리 패드 리스폰 + 무적, 텔레메트리 4종(`ffa_join`/`slot_roll`/`ult_cast`/`ko_event`) 기록, Step 3용 기존 서바이벌 모듈 require 무손상 확인.

### `tools/sim/client_check.lua` 필수 포함 검사 (≥35건)
- 3뷰포트(`390×844`, `844×390`, `360×640`) × (`statusPanel`/`rollTimer`/`koChip`/`slotBar` 화면 내 + 무겹침, 전투 5버튼 + 슬롯 3버튼 화면 내 + 무겹침 + `>= 44×44px`, 버튼 vs 패널 무겹침).
- `Hud.update` 상태 갱신(HP/ULT 바, `ROLL 0:24`, `KO 3 · 🔥2`, 3슬롯 키트명·희귀도색·활성 테두리·스킬 CD, 궁극기 100% 강조, 5초 이하 롤 타이머 강조).

---

## 7. Studio MCP 확인 (씬·아바타·컷씬·UI 변경 포함 — 필수)

1. Roblox Studio에서 `Assistant → … → Manage MCP Servers → Enable Studio as MCP server` 활성화 및 연결 후 `"list my open Roblox Studio windows"`로 place 확인.
2. 플레이테스트 진입 후 아래 5가지를 직접 확인하고 캡처를 보고에 첨부:
   - **본인 아바타 스폰**: 장난감 로봇이 아닌 실제 로블록스 아바타로 FFA 광장에 즉시 스폰되며, 주변 봇이 블록형 아바타 더미로 보임.
   - **로우 폴리 전장 & 타격감**: 기본 에셋 로우 폴리 광장(콘크리트/잔디/담장/나무/벤치)에서 M1 4타·스킬 적중 시 히트스톱·카메라 쉐이크·먼지/크레이터 VFX 출력.
   - **30초 자동 3슬롯 롤**: 타이머 `0:00` 도달 시 3개 슬롯 카드가 롤링 후 새 키트·희귀도 색으로 갱신되고, `1/2/3` 또는 탭으로 활성 슬롯 전환.
   - **궁극기 액션 컷씬 & 카메라 복구**: 게이지 100%에서 궁극기 발동 시 레터박스 + 3비트 `Scriptable` 카메라 연출이 재생되고 종료 후 일반 3인칭 카메라로 깔끔히 복귀.
   - **모바일 뷰포트**: `390×844`(세로) 및 `844×390`(가로)에서 상단 3패널·3슬롯 바·전투 5버튼 무겹침 확인.

검증 4종을 Studio MCP 확인으로 대체하지 않는다.

---

## 8. 교차 리뷰 체크리스트 (다른 스레드가 블라인드 채점)

리뷰어는 구현 대화를 받지 않고 `git diff main...feat/v2-step1-ffa-slots`, 검증 4종 출력, Studio 캡처만 검토한다.

- [ ] 코드·주석·UI·키트 ID 전체에 원작 애니/캐릭터 고유명사(DMCA 위험)와 개인정보가 0건인가
- [ ] 플레이어 본인 아바타가 손상 없이 스폰되고, 장난감 로봇 코드/모델/봇 이름이 완전히 제거되었는가
- [ ] 대미지·KO·30초 롤·희귀도 확률·천장·시너지·컷씬 `impactTime` 판정이 100% 서버 권위인가
- [ ] `Cutscene.lua`가 정상 종료·사망·타임아웃 모든 경로에서 카메라를 `Custom`으로 복원하며, 주변 관전자 카메라를 탈취하지 않는가
- [ ] 모든 밸런스 수치가 `Config.lua` / `KitTable.lua`에만 있고 매직 넘버 하드코딩 및 순환 `require`가 없는가
- [ ] `390×844` / `844×390` / `360×640`에서 겹침 `0`, 8개 버튼 전부 `>= 44×44px`, 텍스트 오버플로우 `0`인가
- [ ] Step 3용 기존 8인 서바이벌 모듈(`MatchService`, `CoinService`, `EventService`, `SpinService`, `SpinTable`, `Reels`)이 삭제·훼손되지 않았는가
- [ ] 4종 검증(`check_lua`, `sim/run` ≥45, `sim/run_client` ≥35, `build_rbxlx`)이 전부 통과했는가

**점수**: `/10` · **8점 미만이면 머지 금지**. 사유는 `docs/review/v2-step1-ffa-slots.md`.

---

## 9. 보고 형식

```text
1. 결과: 완료 / 부분 완료 / 막힘
2. 커밋: <hash> (feat/v2-step1-ffa-slots)
3. 변경 파일: <경로 — 한 줄 설명>
4. 검증: check_lua OK(<N>파일) / run <N>/<N> / run_client <N>/<N> / build 바이트 일치(<N>스크립트)
5. Studio MCP: <place명 + 5개 확인 항목 결과 및 캡처>
6. 스펙 대비 차이: <없음 또는 무엇을 왜 바꿨는지>
7. 미해결·질문: <오케스트레이터가 결정할 것>
```

---

## 10. 막혔을 때

- 권한·Studio MCP·빌드 도구 문제로 막히면 우회하지 말고 멈춘 뒤 원인과 필요 조치를 보고한다.
- 스펙 수치나 모킹 한계로 모순이 생기면 임의로 바꾸지 말고 질문 1개로 정리해 보고한다.
- 퍼블리시는 실행하지 말고 `"승인 필요"`로 보고한다.
