# SPEC-P2.md — SLOTBRAWL 2차 개선 마일스톤 (P2: 탈락자 즉시 재큐 · 관전 응원/저주 · 일일 퀘스트 3종 · M2 리텐션)

- **작성일**: 2026-12-09
- **작성자**: 오케스트레이터 (Gemini 4 Neon)
- **대상 마일스톤**: M2 (P1 머지 완료본 위에 우선순위 4번 + M2 리텐션 코어 반영)
- **선행 조건**: P1 (`SPEC.md`, `t3/p1-economy-r1-onboarding`)의 블라인드 교차 리뷰 필수 수정 6건(80/100 이상 통과) 및 `main` 머지 완료 후 분기
- **근거 문서**: `TEAM.md §6 #4`, `AGENTS.md`, `docs/youtube-500-success-analysis.md §3-④ · §5.1 · §5.2 · §5.4`, `docs/GDD.md §3 · §5 · §7 · §8`, `TODO.md (M2)`
- **원칙**: 서버 권위 판정 · 모든 밸런스 수치는 `src/ReplicatedStorage/Shared/Config.lua` 단일 출처 · 심볼/프리셋 확률은 `SpinTable.lua` · 전투 제로섬 코인 경제 불변

---

## 1. 목표 한 문장

> 조기 탈락한 플레이어가 관전석에서 **원탭 즉시 재큐 · 다음 이벤트 2택 투표 · 1위 저주/꼴찌 응원 · 관전 완주 보상**으로 방을 떠나지 않고, **일일 퀘스트 3종 · 스핀 프리셋 해금 · 시즌 승점의 DataStore 영속 저장**으로 다음 날 다시 돌아올 이유를 만든다.

### 이번 마일스톤 범위 밖 (하지 않는 것)
- 별도 로비 Place 구축 및 `TeleportService` 멀티플레이스 예약 서버 매치메이킹(단, 단일 `Config.Requeue.PlaceId` 옵트인 훅만 비활성 기본값 `0`으로 구비 — 실제 멀티플레이스 배포는 M3)
- 심볼 이모지 → Roblox 데칼 에셋 교체 (우선순위 5번 — 별도 아트 사이클)
- 코스메틱 상점 · 시즌패스 유료 결제(`MarketplaceService`) · Robux 상품 (M3/M4)
- 리더 미니맵 · 라운드별 히스토리 상세 요약 카드 · 추가 맵(캡슐 공장 / 네온 볼링장)
- 4~5분 매치 시간 연장 또는 맵 크기 확대 (`TEAM.md §6` 금지 사항)
- Open Cloud 퍼블리시 (블라인드 교차 리뷰 80/100 이상 + 사용자 승인 후 진행)

---

## 2. 카피 확정 (영문 UI · 짧고 직관적 · 설명조 금지)

근거: `TEAM.md §5 #3`, `docs/review/2026-12-09-p1-economy-r1-onboarding.md §3-3` (PC/모바일 공용 동사 사용, 스포일러·설명조 금지, 44px 버튼에 맞는 짧은 라벨).

| 용도 | 확정 문구 (EN) | 비고 |
| --- | --- | --- |
| 관전 응원 버튼 | `CHEER` | 최하위 생존자 지원 |
| 관전 저주 버튼 | `CURSE` | 1위 리더 견제 |
| 관전 즉시 재큐 버튼 (대기 전 / 완료) | `PLAY NEXT` / `QUEUED ✓` | 터치·클릭 공용 |
| 관전 상태 안내 (투표 비활성 시) | `WATCH FOR +1 NEXT COIN` | 관전 완주 보상 예고 |
| 관전 상태 안내 (재큐 완료 + 타 인간 생존) | `QUEUED · WATCH FOR +1 COIN` | 방 유지 유도 |
| 봇만 남았을 때 조기 재시작 배너 | `NEXT MATCH` / `ALL PLAYERS READY` | 2초 카운트다운 |
| 응원 발동 토스트 (`Fx`) | `CHEER! <name> +15% SPIN` | 1.1초, `COLORS.turquoise` |
| 저주 발동 토스트 (`Fx`) | `CURSE! <name> SLOWED` | 1.1초, `COLORS.red` |
| 이벤트 투표 확정 배너 (`Announce`) | `CROWD PICK · <EVENT>` | 1.6초, `COLORS.yellow` |
| 관전 완주 보상 토스트 (`Fx`) | `STAY BONUS: +1 NEXT COIN` | `startResults` 시 지급 알림 |
| 퀘스트 완료 토스트 (`Fx`) | `QUEST DONE! +<xp> XP` | 자동 수령, 1.4초, `COLORS.gold` |
| 프리셋 해금 토스트 (`Fx`) | `UNLOCKED: <PRESET>` | 레벨업 해금 시, 1.6초, `COLORS.gold` |
| 일일 퀘스트 3종 라벨 | `PERFECT GUARD` / `SPIN 10 TIMES` / `FINISH TOP 3` | 우측 `2/5`·`10/10 ✓` 표기 |
| 스핀 프리셋 4종 축약 버튼 라벨 | `BAL` / `ATK` / `MOB` / `DEF` | 잠금 시 `LV2`·`LV3`·`LV4` 부기 |
| 시즌 티어 4종 라벨 | `BRONZE` / `SILVER` / `GOLD` / `DIAMOND` | 헤더 `LV.2 · SILVER 120 SP` |

---

## 3. 시스템별 상세 스펙

### 3.1 탈락자 즉시 재큐 + 관전 완주 보상 (`SpectatorService.lua`, `MatchService.lua`)

**문제 (근거: `TEAM.md §6 #4`, `youtube-500 §5.2`)**
- 현재 M0/M1은 탈락 시 관중석으로 이동한 뒤 다음 매치까지 1~3분간 아무 조작도 없이 기다려야 한다. 특히 1~2인 + 봇 방에서 인간이 먼저 탈락하면 봇끼리 싸우는 화면만 보다 방을 떠난다.

**확정 규칙**
1. **원탭 재큐 등록 (`Action: "requeue"`)**:
   - 대상: `actor.alive == false` AND `not actor.isBot` AND `(Roster.phase == "round" or Roster.phase == "settle")`.
   - 생존자·로비/결과 상태·봇의 요청은 서버가 거부한다.
   - 토글이 아니라 **확정 등록(`actor.requeueReady = true`)**으로 처리한다(중복 클릭은 무해하게 현재 상태 유지).
   - 등록 즉시 `Telemetry.record("requeue_request", { userId, roundIndex, quickTriggered, aliveHumans }, actor.player)` 기록.
2. **단일 서버 조기 매치 전환 (인간 생존자 0명 규칙)**:
   - `SpectatorService.shouldQuickRestart()`가 매 `MatchService.update(dt)` 틱마다 검사:
     - 조건: `aliveHumanCount() == 0` AND `queuedSpectatorHumanCount() >= 1` AND `not MatchService.quickRestarting`.
   - 조건 충족 시:
     - `MatchService.quickRestarting = true`로 잠그고 `MatchService.phaseEndsAt = math.min(MatchService.phaseEndsAt, Roster.now() + Config.Requeue.QuickRestartDelay)` (`2.0초`)로 단축.
     - `Net.fireAll("Announce", { kind = "requeue", text = "NEXT MATCH", sub = "ALL PLAYERS READY" })` 전송.
     - 2.0초 만료 시 라운드/정산을 스킵하고 **반드시 `MatchService.startResults(true)` (축약 결과 시간 `Config.Requeue.QuickResultsTime = 2.5초`)**로 진입한다.
     - **중요**: `startResults`를 거치므로 순위 XP·시즌 승점·퀘스트(`top3_1`)·관전 보상·`DataService` 저장이 **단 한 건도 누락되지 않는다.**
3. **타 인간 생존 중 동작 & 멀티플레이스 훅**:
   - 다른 인간 플레이어가 아레나에 살아 있으면 진행 중인 매치를 절대 끊지 않는다.
   - `Config.Requeue.PlaceId > 0`인 경우에만 `pcall(TeleportService.TeleportAsync, TeleportService, Config.Requeue.PlaceId, { actor.player })`를 시도(기본값 `0` = 동일 서버 대기 + 관전 개입 유도).
4. **관전 완주 보상 (제로섬 코인 경제 보호)**:
   - 조건: 인간 플레이어가 매치 중 탈락(`actor.eliminatedAt > 0`)한 뒤 **이탈하지 않고 `startResults` 시점까지 접속 유지** AND **해당 매치에서 관전 액션(`cheer` / `curse` / `spectate_vote`)을 1회 이상 실행**(`actor.spectateActions >= Config.Spectator.BonusMinActions` = `1`).
   - 보상:
     - 즉시: `+15 XP` (`Config.Retention.XpSpectateFinish`), `+5 SP` (`Config.Retention.SpSpectateFinish`).
     - 다음 매치: `profile.spectateBonusPending = true` (불리언 플래그 — **상한 1코인, 누적 불가**).
   - 소모 시점: 다음 매치 `MatchService.beginMatch()` R1 시작 시 `profile.spectateBonusPending == true`이면 `Roster.gain(actor, Config.Spectator.StayBonusCoin, "spectate_bonus")` (`+1`, 골든 배율 미적용) 지급 후 즉시 `profile.spectateBonusPending = false`로 소모하고 `DataService.markDirty(actor.player)`.
   - **제로섬 확인**: 전투·라운드 진행 중 새 코인 발행은 `0`을 유지한다. 다음 매치 시작 `+1`은 플레이어당 최대 1회(상한 1)이며 `Roster.GOLDEN_REASONS`에 포함하지 않는다.

---

### 3.2 관전 응원 / 저주 + 다음 필드 이벤트 2택 투표 (`SpectatorService.lua`, `EventService.lua`)

**설계 원칙**
- 모바일 `390×844`에서 복잡한 타깃 목록 선택 없이 **원탭 2버튼(`CHEER` / `CURSE`) + 투표 2버튼**만으로 즉시 개입한다.
- 모든 대상 선정·쿨다운·면역·투표 집계는 **100% 서버 권위**로 처리한다.
- 코인을 직접 생성하거나 빼앗지 않아 제로섬 경제와 억울함 상한(`GDD §6`)을 지킨다.

#### A. 관전 응원 (`CHEER`) · 저주 (`CURSE`)
| 항목 | 응원 (`Action: "cheer"`) | 저주 (`Action: "curse"`) |
| --- | --- | --- |
| 실행 권한 | `not actor.alive` AND `not actor.isBot` AND `Roster.phase == "round"` | 동일 |
| 사용 한도 | 관전자 1인당 **라운드당 총 1회** (`cheer`·`curse` 합산 `Config.Spectator.ActionMaxPerRound = 1`) | 동일 |
| 자동 타깃 (서버) | 현재 생존자 최하위 1명 (`ranked[#ranked]`, 생존 ≥ 2명) | 현재 생존자 1위 리더 (`ranked[1]`, 생존 ≥ 2명) |
| 효과 | 스핀 게이지 `+15%` (`CheerGauge`) + 이동속도 `+12%` (`CheerSpeed`) `3.0초` (`CheerDuration`) | 이동속도 `-12%` (`CurseSlow`) + 피격 넉백 `+15%` (`CurseKnockback`) `3.0초` (`CurseDuration`) |
| 중첩·어뷰징 차단 | 대상이 `cheerUntil > now` 또는 `cheerImmuneUntil > now`면 거부(`"target_immune"`, 횟수 미소모) | 대상이 `curseUntil > now` 또는 `curseImmuneUntil > now`면 거부(`"target_immune"`, 횟수 미소모) |
| 면역 창 | 효과 종료 후 `CheerImmunity = 6.0초` (`cheerImmuneUntil = now + Duration + Immunity`) | 효과 종료 후 `CurseImmunity = 6.0초` (`curseImmuneUntil = now + Duration + Immunity`) |
| 코인 변화 | **0** (제로섬 유지) | **0** (제로섬 유지) |
| 계측 | `Telemetry.record("spectator_action", { userId, action = "cheer", targetId, roundIndex }, actor.player)` | `Telemetry.record("spectator_action", { userId, action = "curse", targetId, roundIndex }, actor.player)` |

- **스탯 적용 위치**:
  - `Roster.effective(actor)`에 `cheerActive = actor.cheerUntil > now`, `curseActive = actor.curseUntil > now`를 반영:
    - `cheerActive`: `stats.speed = stats.speed + Config.Spectator.CheerSpeed` (`+0.12`).
    - `curseActive`: `stats.speed = math.max(-0.4, stats.speed - Config.Spectator.CurseSlow)` (`-0.12`), `stats.knockbackTaken = Config.Spectator.CurseKnockback` (`+0.15`).
  - `CombatService.applyHit`: `power = power * (1 + stats.knockback) * (1 + victimStats.knockbackTaken)`.
  - `BotService.update`: 봇 이동속도도 `Roster.effective(actor).speed`를 반영해 봇이 1위/꼴찌일 때도 응원/저주가 동일하게 체감되도록 한다.
- **라운드 리셋**: `MatchService.startRound(index)`에서 모든 액터의 `spectateUsedThisRound = 0`, `cheerUntil = 0`, `curseUntil = 0`, `cheerImmuneUntil = 0`, `curseImmuneUntil = 0` 초기화.

#### B. 다음 필드 이벤트 2택 투표 (`EventService.lua`)
- **발생 시점**: R2 이상(`roundIndex >= 2`), 다음 이벤트 예정 시각 `EventService.nextAt`의 **`Config.Event.VoteDuration` (`10초`) 전**부터 `EventService.nextAt`까지 투표 창(`EventService.vote`)을 연다.
  - R2 시작 시 첫 이벤트까지의 대기 시간(`Cooldown.min = 14s`)이 `VoteDuration(10s)`보다 크므로 매 이벤트 전에 자연스럽게 10초 투표 창이 열린다.
- **후보 선정 (2택 1)**:
  - 전체 풀 `ROTATION = { "coin_rain", "giant_coin", "spin_rush" }`.
  - 직전 발동 이벤트(`lastEventId`)를 제외한 2종을 후보 `{ id1, id2 }`로 출제(첫 투표면 `{ "coin_rain", "giant_coin" }`, 다음은 `{ "giant_coin", "spin_rush" }` 등 결정론적 페어 순환).
- **투표 접수 (`Action: "spectate_vote", choiceIndex`)**:
  - 검증: `EventService.vote ~= nil` AND `not actor.alive` AND `not actor.isBot` AND `(choiceIndex == 1 or choiceIndex == 2)` AND `not EventService.vote.voters[actor.id]`.
  - 성공 시 `voters[actor.id] = choiceIndex`, `counts[choiceIndex] = counts[choiceIndex] + 1`, `actor.spectateActions = (actor.spectateActions or 0) + 1`, `Telemetry.record("spectator_action", { userId, action = "vote", choice = options[choiceIndex], roundIndex }, actor.player)`.
- **투표 마감 (`now >= EventService.nextAt`)**:
  - `counts[1] > counts[2]` → `options[1]` 채택 (`byCrowd = true`).
  - `counts[2] > counts[1]` → `options[2]` 채택 (`byCrowd = true`).
  - **0표 또는 동률**: 기존 `ROTATION` 순환(`rotationIndex % #ROTATION + 1`)으로 폴백 (`byCrowd = false`) → **기존 서버 시뮬레이션 하위 호환 100% 보장!**
  - `EventService.pending = { id = chosenId, at = now + Config.Event.WarnTime, byCrowd = byCrowd }` 설정 후 `EventService.vote = nil`.
  - `byCrowd == true`일 때 `Announce` 문구를 `"CROWD PICK · " .. LABELS[chosenId]`로 전송.
- **HUD 스냅샷 전달**:
  - `MatchService.broadcast()`에서 `snapshot.vote = EventService.voteSnapshot(actor)` 추가(관전자에게만 non-nil 또는 전원에게 전달하고 관전 패널에서만 표시):
    `{ id = vote.id, options = { { id, label, votes }, { id, label, votes } }, timeLeft = math.ceil(vote.endsAt - now), myChoice = vote.voters[actor.id] }`.

---

### 3.3 일일 퀘스트 3종 (`DataService.lua`, `CombatService.lua`, `SpinService.lua`, `MatchService.lua`)

근거: `docs/youtube-500-success-analysis.md §3-④ · §5.1` (최소 3개만 우선 구현, DataStore에 진행도 저장).

| ID | 영문 라벨 | 목표 | 적립 조건 (100% 서버 판정, 인간 전용) | 보상 (XP / 시즌 승점) |
| --- | --- | ---: | --- | ---: |
| `perfect_guard_5` | `PERFECT GUARD` | `5` | `CombatService.applyHit`에서 인간 방어자가 `"perfect"` 판정 성공 시 `+1` | `+50 XP` / `+20 SP` |
| `spin_10` | `SPIN 10 TIMES` | `10` | `SpinService.spin`이 `true`를 반환할 때 인간 액터 `+1` (리롤 제외) | `+50 XP` / `+20 SP` |
| `top3_1` | `FINISH TOP 3` | `1` | `MatchService.startResults` 시점에 접속 중인 참가 인간 플레이어의 최종 순위 `<= 3`일 때 `+1` | `+60 XP` / `+30 SP` |

**확정 규칙**
1. **일일 리셋 (UTC 일자 기준)**:
   - `DataService.dayKey(timestamp)` = `os.date("!%Y-%m-%d", timestamp or os.time())`.
   - `load(player)` 시 및 `addQuestProgress` 호출 전 `profile.dailyKey ~= currentDay`이면 3종 모두 `{ progress = 0, claimed = false }`로 초기화하고 `profile.dailyKey = currentDay`, `markDirty`.
2. **자동 완료·보상 지급**:
   - `progress = math.min(target, progress + delta)`.
   - `not entry.claimed and entry.progress >= target`이 되는 즉시 `entry.claimed = true`, `DataService.grantReward(player, reward.xp, reward.sp, "quest:" .. questId)` 호출, `Net.fire(player, "Fx", { kind = "quest_done", questId = questId, label = cfg.label, xp = reward.xp, sp = reward.sp })`, `Telemetry.record("quest_complete", { userId, questId, dayKey }, player)`.
3. **중복 지급 차단**: `entry.claimed == true`이면 재적립·재지급 불가.
4. **경제 분리**: 퀘스트 보상은 XP·시즌 승점만 지급하며 **아레나 코인을 절대 발행하지 않는다.**

---

### 3.4 M2 리텐션: DataStore 영속 저장 · 스핀 프리셋 해금 · 시즌 승점 · 재방문 계측 (`DataService.lua`, `SpinTable.lua`)

근거: `docs/youtube-500-success-analysis.md §3-④ · §5.1 · §5.4`, `docs/GDD.md §5 · §8`, `docs/review/2026-12-09-p1-economy-r1-onboarding.md §1-4`.

#### A. DataStore 프로필 저장소 (`src/ServerScriptService/Server/DataService.lua` 신설)
- **Store / Key**: `DataStoreService:GetDataStore(Config.Retention.DataStoreName)` (`"SLOTBRAWL_Profile_v1"`), 키 `"u_" .. tostring(player.UserId)`.
- **프로필 기본 스키마 (`version = 1`)**:
  - `xp = 0`, `level = 1`
  - `seasonId = Config.Retention.SeasonId` (`"S1"`), `seasonPoints = 0`
  - `matchesPlayed = 0`, `wins = 0`, `top3Count = 0`, `firstSpinDone = false` *(P1 리뷰 §1-4 영속화 해소)*
  - `selectedPreset = "balanced"`, `unlockedPresets = { balanced = true }`
  - `dailyKey = DataService.dayKey()`, `daily = { perfect_guard_5 = { progress = 0, claimed = false }, spin_10 = { progress = 0, claimed = false }, top3_1 = { progress = 0, claimed = false } }`
  - `spectateBonusPending = false`
  - `lastLoginDay = ""`, `loginStreak = 0`
- **안전성 규칙 (`TEAM.md §5` DataStore 체크리스트)**:
  1. **로드 보호 (`loaded` 플래그)**: `DataService.load(player)`가 `pcall(store.GetAsync, ...)`로 최대 `Config.Retention.SaveRetries` (`3`)회 시도. 성공 시 `entry.loaded = true`, 실패 시 메모리 기본 프로필로 폴백하되 **`entry.loaded = false` 유지 → 실패 상태에서 DataStore를 절대 덮어쓰지 않음**(기존 데이터 유실 방지!).
  2. **`UpdateAsync` 병합 저장**: `DataService.save(player, force)`는 `entry.loaded and entry.dirty`일 때만 `UpdateAsync` 실행. `force == false`이면 마지막 저장 후 `Config.Retention.SaveMinInterval` (`10초`) 미만일 때 스킵(쓰로틀/중복 저장 차단). 저장 성공 시에만 `entry.dirty = false`.
  3. **수명주기 훅 (`Main.server.lua`)**:
     - `PlayerAdded` → `DataService.load(player)` → `Roster`의 `matchesPlayed`, `firstSpinDone`, `presetId` 동기화 + 재방문 계측(`session_return`) 기록.
     - `MatchService.startResults()` → 순위 보상·퀘스트·관전 보상 적립 후 `DataService.save(player, false)`.
     - `PlayerRemoving` → `DataService.save(player, true)` 후 메모리 캐시 정리.
     - `game:BindToClose` → `DataService.saveAll()` 호출(접속 중인 모든 `loaded and dirty` 인간 플레이어 강제 저장).
  4. **시즌 교체 방어**: 로드된 `profile.seasonId ~= Config.Retention.SeasonId`이면 `seasonId`를 갱신하고 `seasonPoints = 0`으로 초기화(레벨·XP·해금 프리셋은 영구 유지).

#### B. 레벨 · XP · 시즌 승점 · 스핀 프리셋 해금
- **레벨업 곡선 (`Config.Retention.LevelThresholds`)**:
  - Lv1: `0 XP` → `balanced` 기본 해금
  - Lv2: **`100 XP`** → **`attack` 프리셋 해금** (첫 세션 2~3판 + 일일 퀘스트 1개로 ~10분 내 달성 → "2번째 프리셋 해금" 즉시 체감!)
  - Lv3: **`250 XP`** → **`mobility` 프리셋 해금**
  - Lv4: **`450 XP`** → **`defense` 프리셋 해금**
  - Lv5+: `450 + (level - 4) * 250 XP` (선형 증가)
- **프리셋 선택 규칙 (`Action: "select_preset", presetId`)**:
  - **허용 시점**: `Roster.phase == "lobby" or Roster.phase == "results"` (전투 라운드 중 변경 시도 시 서버가 `"locked_in_match"` 거부).
  - **해금 검증**: `profile.unlockedPresets[presetId] == true`일 때만 적용(`Config.Spin.Presets[presetId]` 존재 여부도 검증).
  - 적용 시 `profile.selectedPreset = presetId`, `actor.presetId = presetId`, `DataService.markDirty(player)`.
  - 봇은 항상 `"balanced"` 사용.
- **스핀 프리셋 가중치 적용 (`SpinTable.lua`)**:
  - `SpinTable.rollReel(rng, starWeight, presetId)` 및 `SpinTable.roll(rng, starWeight, presetId)`에 선택적 3번째 인자 `presetId` 추가(`nil` 또는 `"balanced"`이면 기존 5종 균등과 100% 동일 → 기존 시뮬 테스트 무변경 호환!).
  - 별 가중치 $w$는 프리셋과 무관하게 **불변**이며, 일반 심볼 5종 각각의 확률은 $\frac{1 - w}{5} + \Delta_s$ (`\sum \Delta_s = 0`)로 계산한다.
- **재방문(D1) 계측 (`session_return`)**:
  - `DataService.load(player)` 완료 시 이전 `lastLoginDay`와 오늘 `dayKey`를 비교(UTC 자정 기준 일수 차 `daysSinceLast`).
  - `daysSinceLast == 1` → `loginStreak = loginStreak + 1`, `isD1 = true`.
  - `daysSinceLast > 1` → `loginStreak = 1`, `isD1 = false`.
  - 최초 접속(`lastLoginDay == ""`) → `loginStreak = 1`, `daysSinceLast = 0`, `isD1 = false`.
  - `lastLoginDay ~= today`일 때 `lastLoginDay = today`, `markDirty`, `Telemetry.record("session_return", { userId, daysSinceLast, loginStreak, isD1 }, player)`.

---

## 4. 밸런스·확률 확정 표

### 4.1 `Config.lua` 추가·변경 수치

| 키 (`src/ReplicatedStorage/Shared/Config.lua`) | 현재 | 목표 | 근거 | 목표 지표 |
| --- | --- | --- | --- | --- |
| `Requeue.QuickRestartDelay` | (신규) | `2.0` | 인간 생존자 0명 + 재큐 시 봇전 대기 제거 | `elimination_quit` 25% 이하 |
| `Requeue.QuickResultsTime` | (신규) | `2.5` | 조기 전환 시에도 `startResults` 정산·저장 완주 | 보상/저장 누락 0건 |
| `Requeue.PlaceId` | (신규) | `0` | 단일 Place 기본값(0=비활성, 멀티플레이스 시 운영 설정) | 단일/멀티 양립 |
| `Spectator.ActionMaxPerRound` | (신규) | `1` | 관전자 1인 라운드당 응원/저주 합산 1회 제한 | 스팸·억울함 차단 |
| `Spectator.CheerGauge` | (신규) | `15` | 최하위 생존자 스핀 게이지 +15% 지원 (코인 0) | 하위 역전 변수 + 제로섬 유지 |
| `Spectator.CheerSpeed` | (신규) | `0.12` | 최하위 이동속도 +12% | 추격/도주 체감 |
| `Spectator.CheerDuration` | (신규) | `3.0` | 응원 지속 3초 | 짧은 임팩트 |
| `Spectator.CheerImmunity` | (신규) | `6.0` | 응원 종료 후 6초 재적용 면역 | 다중 관전자 중첩 방지 |
| `Spectator.CurseSlow` | (신규) | `0.12` | 1위 이동속도 -12% (스노우볼 견제) | `GDD §6` 1위 견제 |
| `Spectator.CurseKnockback` | (신규) | `0.15` | 1위 피격 넉백 +15% | 링아웃 변수 |
| `Spectator.CurseDuration` | (신규) | `3.0` | 저주 지속 3초 | 과도한 좌절 방지 |
| `Spectator.CurseImmunity` | (신규) | `6.0` | 저주 종료 후 6초 재적용 면역 | 1위 무한 슬로우 차단 |
| `Spectator.BonusMinActions` | (신규) | `1` | 투표/응원/저주 ≥1회 참여 후 완주 시 보상 | AFK 무임승차 차단 |
| `Spectator.StayBonusCoin` | (신규) | `1` | 다음 매치 시작 시 +1코인 (상한 1, 비누적) | `TEAM.md §6 #4` 관전 보상 |
| `Event.VoteDuration` | (신규) | `10` | 이벤트 예고 전 10초 관전자 2택 투표 창 | `GDD §7` 다수결 투표 |
| `Spin.Presets.balanced` | (신규) | `unlockLevel=1, deltas={0,0,0,0,0}` | M0/M1 기본 균등 유지 | 기존 테스트 호환 |
| `Spin.Presets.attack` | (신규) | `unlockLevel=2, flame=+0.03, bomb=+0.03, shield=-0.03, magnet=-0.03` | `GDD §5`, `youtube-500 §3-④` 2번째 해금 | 첫 세션 10분 내 해금 |
| `Spin.Presets.mobility` | (신규) | `unlockLevel=3, speed=+0.03, magnet=+0.03, flame=-0.03, bomb=-0.03` | `GDD §5` 기동형 | 중기 성장 목표 |
| `Spin.Presets.defense` | (신규) | `unlockLevel=4, shield=+0.06, speed=-0.03, bomb=-0.03` | `GDD §5` 수비형 | 장기 성장 목표 |
| `Retention.DataStoreName` | (신규) | `"SLOTBRAWL_Profile_v1"` | 프로필 DataStore 버저닝 | 스키마 마이그레이션 대비 |
| `Retention.SeasonId` | (신규) | `"S1"` | 시즌 승점 리셋 단위 | 시즌제 기반 |
| `Retention.SaveMinInterval` | (신규) | `10` | 최소 저장 간격(초) | DataStore 쓰로틀 방지 |
| `Retention.SaveRetries` | (신규) | `3` | `pcall` 재시도 횟수 | 일시 장애 복원 |
| `Retention.LevelThresholds` | (신규) | `{ 0, 100, 250, 450 }` | Lv1~Lv4 누적 XP, Lv5+ `+250/Lv` | 2~3판 → Lv2 해금 |
| `Retention.LevelStepAfter` | (신규) | `250` | Lv4 초과 레벨당 필요 XP | 무한 성장 |
| `Retention.RankRewards` | (신규) | `1:{60,30}, 2:{45,22}, 3:{35,16}, 4:{28,12}, 5:{22,8}, 6:{22,8}, 7:{15,5}, 8:{15,5}` | 전 순위 XP/SP 차등 지급 (`GDD §3`) | 하위권 이탈 완화 |
| `Retention.XpSpectateFinish` / `SpSpectateFinish` | (신규) | `15` / `5` | 탈락 후 완주 관전자 추가 보상 | `elimination_quit` 감소 |
| `Retention.DailyQuests` | (신규) | `perfect_guard_5(5, 50xp, 20sp)`, `spin_10(10, 50xp, 20sp)`, `top3_1(1, 60xp, 30sp)` | `youtube-500 §3-④` 일일 퀘스트 3종 | D1 재방문 동기 |
| `Retention.SeasonTiers` | (신규) | `BRONZE(0), SILVER(100), GOLD(250), DIAMOND(500)` | 시즌 승점 표시 티어 | 목표감 부여 |

### 4.2 스핀 프리셋 확률 검산 표 (`SpinTable.lua`, P1 `StarWeight = { 0.06, 0.09, 0.14 }` 기준)

검산식:
- 단일 릴 합: $w + \sum_{s \in \text{Order}} \left(\frac{1-w}{5} + \Delta_s\right) = w + (1 - w) + 0 = 1.0000$ (100.00%).
- 3릴 결과 합: $P(\text{Blank}) + P(\text{Pair}) + P(\text{Triple}) + P(\text{Jackpot+Mega}) = 1.0000$ (100.00%).
- **핵심 불변량**: 모든 프리셋에서 별 가중치 $w$가 동일하므로 **잭팟+메가 확률($3w^2 - 2w^3$)은 4종 프리셋 모두 정확히 동일**하다.

| 프리셋 | 구간 | 별 $w$ | 🔥 / ⚡ / 🛡 / 🧲 / 💣 (%) | 릴 합 | 꽝 | 2개 일치 | 3개 일치 | 잭팟(★2+) | 결과 합 |
| --- | --- | ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| **balanced** | Top | 6.00% | 18.8 / 18.8 / 18.8 / 18.8 / 18.8 | 100.00% | 39.87% | 52.59% | 6.50% | **1.04%** | 100.00% |
| **balanced** | Mid | 9.00% | 18.2 / 18.2 / 18.2 / 18.2 / 18.2 | 100.00% | 36.17% | 54.06% | 7.49% | **2.28%** | 100.00% |
| **balanced** | Low | 14.00% | 17.2 / 17.2 / 17.2 / 17.2 / 17.2 | 100.00% | 30.53% | 55.38% | 8.76% | **5.33%** | 100.00% |
| **attack** | Top | 6.00% | **21.8** / 18.8 / 15.8 / 15.8 / **21.8** | 100.00% | 39.26% | 52.93% | 6.77% | **1.04%** | 100.00% |
| **attack** | Mid | 9.00% | **21.2** / 18.2 / 15.2 / 15.2 / **21.2** | 100.00% | 35.58% | 54.35% | 7.78% | **2.28%** | 100.00% |
| **attack** | Low | 14.00% | **20.2** / 17.2 / 14.2 / 14.2 / **20.2** | 100.00% | 29.97% | 55.60% | 9.09% | **5.33%** | 100.00% |
| **mobility** | Top | 6.00% | 15.8 / **21.8** / 18.8 / **21.8** / 15.8 | 100.00% | 39.26% | 52.93% | 6.77% | **1.04%** | 100.00% |
| **mobility** | Mid | 9.00% | 15.2 / **21.2** / 18.2 / **21.2** / 15.2 | 100.00% | 35.58% | 54.35% | 7.78% | **2.28%** | 100.00% |
| **mobility** | Low | 14.00% | 14.2 / **20.2** / 17.2 / **20.2** / 14.2 | 100.00% | 29.97% | 55.60% | 9.09% | **5.33%** | 100.00% |
| **defense** | Top | 6.00% | 18.8 / 15.8 / **24.8** / 18.8 / 15.8 | 100.00% | 38.99% | 53.06% | 6.92% | **1.04%** | 100.00% |
| **defense** | Mid | 9.00% | 18.2 / 15.2 / **24.2** / 18.2 / 15.2 | 100.00% | 35.32% | 54.45% | 7.94% | **2.28%** | 100.00% |
| **defense** | Low | 14.00% | 17.2 / 14.2 / **23.2** / 17.2 / 14.2 | 100.00% | 29.73% | 55.66% | 9.28% | **5.33%** | 100.00% |

---

## 5. 모바일 HUD 레이아웃 확정 (390×844 · 844×390 · 360×640 무겹침 검증)

기존 `Hud.LAYOUT`의 상단 패널(`coin`, `rank`, `board`, `timer`, `event`, `spin`)과 `BUTTONS`/`BUTTONS_SHORT` 좌표는 변경하지 않는다. 신규 패널 2개는 **초기 `Visible = false`**로 생성하고, 페이즈/생존 상태에 따라 전투 버튼 4개와 **상호 배타적으로 전환**한다.

| 상태 | 전투 버튼 4개 (`PUNCH/SPIN/GUARD/DASH`) | `spectatorPanel` | `metaPanel` |
| --- | --- | --- | --- |
| `round` / `settle` + `me.alive == true` | **표시** | 숨김 | 숨김 |
| `round` / `settle` + `me.alive == false` | 숨김 | **표시** | 숨김 |
| `lobby` / `results` | 숨김 | 숨김 | **표시** |

### 확정 좌표 및 버튼 크기 (전 뷰포트 겹침 0 · 터치 44px 이상)
1. **`spectatorPanel`**:
   - 세로(`height >= 520`): `anchor = {0.5, 1}`, `pos = {0.5, 0, 1, -16}`, `size = {340, 106}`
     - `390×844` → `X: [25..365], Y: [722..828]` / `360×640` → `X: [10..350], Y: [518..624]`
   - 가로(`height < 520`): `anchor = {0.5, 1}`, `pos = {0.5, 0, 1, -12}`, `size = {340, 100}`
     - `844×390` → `X: [252..592], Y: [278..378]` (좌측 `board X<=148`, 우측 `spinPanel X>=632`, 상단 `banner/centerInfo Y<=155`와 겹침 0)
   - 내부 버튼 (전부 `H = 44px >= 44px`, `TextTruncate.AtEnd`, `ClipsDescendants = true`):
     - 1행(`Y = 6`): `cheerButton`(`X=6, W=104, H=44`), `curseButton`(`X=118, W=104, H=44`), `requeueButton`(`X=230, W=104, H=44`)
     - 2행(`Y = 56` 세로 / `Y = 52` 가로): 투표 열림 시 `voteButton1`(`X=6, W=160, H=44`), `voteButton2`(`X=174, W=160, H=44`); 비활성 시 상태 라벨(`X=6, W=328, H=44`)
2. **`metaPanel`**:
   - 세로(`height >= 520`): `anchor = {0.5, 1}`, `pos = {0.5, 0, 1, -16}`, `size = {340, 144}`
     - `390×844` → `X: [25..365], Y: [684..828]` / `360×640` → `X: [10..350], Y: [480..624]`
   - 가로(`height < 520`): `anchor = {0.5, 1}`, `pos = {0.5, 0, 1, -12}`, `size = {340, 132}`
     - `844×390` → `X: [252..592], Y: [246..378]` (상단 패널과 겹침 0)
   - 내부 요소 (`ClipsDescendants = true`, 전 텍스트 `TextTruncate.AtEnd`):
     - 헤더(`Y=6, H=18`): 레벨·시즌 티어·SP + 스트릭
     - 일일 퀘스트 3행(`Y=26/45/64` 세로 `H=18`, `Y=24/41/58` 가로 `H=16`)
     - 프리셋 버튼 4개(`Y=92` 세로 / `Y=82` 가로, `H=44px >= 44px`, `W=78px`, `X=6 / 89 / 172 / 255`): `BAL`, `ATK`, `MOB`, `DEF`

---

## 6. 변경 대상 파일 지도 (순환 `require` 금지)

의존 계층: `Config` → `SpinTable / Net / Telemetry / ArenaBuilder` → `DataService / Roster` → `CoinService / SpinService` → `CombatService / EventService / BotService` → `SpectatorService` → `MatchService` → `Main.server.lua`.

| 경로 | 변경 요약 |
| --- | --- |
| `src/ReplicatedStorage/Shared/Config.lua` | §4.1 표의 키 추가 (`Requeue.*`, `Spectator.*`, `Event.VoteDuration`, `Spin.Presets.*`, `Retention.*`) |
| `src/ReplicatedStorage/Shared/SpinTable.lua` | `rollReel(rng, starWeight, presetId)` / `roll(rng, starWeight, presetId)` 프리셋 가중치 지원 (기본 `balanced` 무변경 호환) |
| `src/ServerScriptService/Server/DataService.lua` | **[신규]** DataStore(`UpdateAsync` + `pcall` 재시도 + `loaded`/`dirty` 보호 + `BindToClose`), 일일 퀘스트 3종 적립·UTC 리셋·자동 수령, 레벨/XP/시즌 승점/프리셋 해금·선택, 재방문 스트릭 + `session_return` |
| `src/ServerScriptService/Server/SpectatorService.lua` | **[신규]** 탈락자 `requestRequeue`, `shouldQuickRestart`, `cheer`, `curse` (자동 타깃·1회/라운드·면역 창), `vote` 위임, 관전 완주 보너스 판정 |
| `src/ServerScriptService/Server/Roster.lua` | 액터 필드(`presetId`, `requeueReady`, `spectateActions`, `spectateUsedThisRound`, `cheerUntil`, `curseUntil`, `cheerImmuneUntil`, `curseImmuneUntil`), `effective()`에 cheer/curse 속도·넉백 반영, `gain()` `"spectate_bonus"` 비골든 처리, `snapshot()`에 `requeueReady`/`spectateUsed`/`presetId` 추가 |
| `src/ServerScriptService/Server/EventService.lua` | R2+ 이벤트 예고 전 `VoteDuration(10s)` 2택 투표 창 관리, `castVote(actor, choiceIndex)`, 최다득표/0표·동률 폴백, `voteSnapshot(actor)` |
| `src/ServerScriptService/Server/CombatService.lua` | `victimStats.knockbackTaken` 적용, 인간 방어자 퍼펙트 가드 시 `DataService.addQuestProgress(player, "perfect_guard_5", 1)` 호출 |
| `src/ServerScriptService/Server/SpinService.lua` | `SpinTable.roll`/`rollReel`에 `actor.presetId` 전달, 인간 스핀 성공 시 `DataService.addQuestProgress(player, "spin_10", 1)` 호출 |
| `src/ServerScriptService/Server/BotService.lua` | 봇 이동속도에 `Roster.effective(actor).speed` 반영(응원/저주 체감 일치) |
| `src/ServerScriptService/Server/MatchService.lua` | `beginMatch` 시 관전 완주 보너스 `+1` 소모 + 프로필 동기화, `startRound` 시 라운드 관전 제한 초기화, `update` 시 조기 재큐 단축 전환, `startResults(isQuick)` 시 순위 XP/SP·`top3_1` 퀘스트·관전 완주 보상·`DataService.save`, `broadcast` 시 `vote`·`meta` 스냅샷 첨부 |
| `src/ServerScriptService/Main.server.lua` | `PlayerAdded` 시 `DataService.load`, `PlayerRemoving` 시 `DataService.save(player, true)`, `game:BindToClose` 시 `DataService.saveAll()`, `Action` 원격에 `requeue` / `cheer` / `curse` / `spectate_vote` / `select_preset` 분기 추가 |
| `src/StarterPlayer/StarterPlayerScripts/Controllers/Hud.lua` | `spectatorPanel` 및 `metaPanel` 구축·반응형 배치·상호 배타 표시(`Hud.applyLayout` 포함) |
| `src/StarterPlayer/StarterPlayerScripts/Controllers/Input.lua` | 신규 버튼 9개(`cheer`, `curse`, `requeue`, `vote1`, `vote2`, `preset` 4종) 터치/클릭 바인딩 → `Action` 전송 |
| `src/StarterPlayer/StarterPlayerScripts/Controllers/Fx.lua` | `cheer`, `curse`, `quest_done`, `preset_unlocked`, `stay_bonus` 토스트 및 `requeue` 배너 처리 |
| `tools/sim/scenario.lua` | 기존 섹션 무변경, 파일 끝에 **Section H(P2 서버 검증 ≥20건)** 추가 |
| `tools/sim/client_check.lua` | 기존 `U1~U19` 무변경, 파일 끝에 **P2 UI 레이아웃 검증(`U20~U27`, 3뷰포트 × 겹침·화면내·44px)** 추가 |

---

## 7. 수용 기준 및 목표 지표

### 7.1 기능 수용 기준
- [ ] **즉시 재큐**: 탈락한 인간 플레이어가 `Action("requeue")` 요청 시 `requeueReady == true`가 되고, 살아있는 인간이 0명이면 `QuickRestartDelay(2.0s)` 후 `startResults(true)`를 거쳐 새 매치로 진입한다. 다른 인간이 살아 있으면 진행 중인 매치를 중단하지 않는다.
- [ ] **관전 완주 보상 & 제로섬**: 탈락 후 응원/저주/투표 ≥1회 참여 + `startResults`까지 잔류 시 `+15 XP / +5 SP`와 `spectateBonusPending = true`가 부여되고, 다음 매치 R1 시작 시 정확히 `+1` 코인(골든 배율 미적용)을 1회만 지급하고 플래그를 해제한다.
- [ ] **응원/저주 서버 권위**: 관전자 `cheer`는 최하위 생존자에게 게이지 `+15%` + 이동 `+12%`(3초), `curse`는 1위 리더에게 이동 `-12%` + 피격 넉백 `+15%`(3초)를 적용하며 코인 변화는 `0`이다. 라운드당 1회 초과·생존자 요청·면역 창(`6초`) 내 중첩 요청은 전부 거부된다.
- [ ] **이벤트 2택 투표**: R2+ 이벤트 10초 전 투표 창이 열리고, 관전자 다수결로 다음 이벤트가 결정된다. 0표/동률 시 기존 순환으로 폴백하며, 생존자 투표·중복 투표·잘못된 선택은 거부된다.
- [ ] **일일 퀘스트 3종**: `perfect_guard_5`, `spin_10`, `top3_1`이 서버 판정으로 적립되고 목표 도달 시 XP/SP가 1회 자동 지급되며, UTC 자정 경과 시 3종이 `0 / unclaimed`로 리셋된다.
- [ ] **DataStore 영속화 & 프리셋**: `UpdateAsync`로 저장·복원되고(로드 실패 시 덮어쓰기 차단, `BindToClose` 플러시), `100 XP`(Lv2) 달성 시 `attack` 프리셋이 자동 해금된다. 프리셋은 로비/결과에서만 변경 가능하며 라운드 중 변경은 거부된다. 20,000회 스핀 시뮬에서 `attack` 프리셋의 `flame+bomb` 비율이 `balanced` 대비 유의미하게 높고 잭팟률은 불변이다.
- [ ] **계측 5종**: `requeue_request`, `spectator_action`, `quest_complete`, `preset_unlocked`, `session_return`이 `Telemetry`에 모두 기록된다(`player` 인자 누락 금지).
- [ ] **모바일 UI 무결성**: `tools/sim/run_client.py` 기존 31건 + 신규 `U20~U27` 전부 통과 (`390×844`, `844×390`, `360×640` 겹침 0, 신규 버튼 9종 전부 44px 이상).

### 7.2 플레이테스트 목표 지표 (소프트 런치 검증 가설)

| 지표 | 목표 | 측정 이벤트 | 비고 |
| --- | --- | --- | --- |
| 탈락 직후 이탈률 (`elimination_quit`) | **25% 이하** | `elimination_quit` / 전체 탈락 인간 | `TEAM.md §6 #4`, `youtube-500 §5.4` |
| 탈락자 관전 개입률 (투표·응원·저주 ≥1회) | **40%+** | `spectator_action` | 관전 체류 동기 검증 |
| 첫 세션 3판 잔존율 (`match3_retained`) | **50%+** | `match3_retained` | 즉시 재큐 + Lv2 프리셋 해금 시너지 |
| 첫 세션 일일 퀘스트 ≥1종 달성률 | **60%+** | `quest_complete` | 목표 난이도 적정성 |
| D1 리텐션 | **측정만 수행 (3주 후 목표 설정)** | `session_return` (`isD1 = true`) | `youtube-500 §5.4` 원칙 |
