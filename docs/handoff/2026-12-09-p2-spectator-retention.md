# 작업 지시서 — 2차 우선순위(탈락자 즉시 재큐 · 관전 응원/저주 · 일일 퀘스트 3종 · M2 리텐션)

`docs/handoff-template.md` 양식에 따라 오케스트레이터(Gemini 4 Neon)가 구현 에이전트(Claude Code)에 넘기는 작업 지시서다.
구현 중 스펙에 없는 수치나 모호한 점이 나오면 **추측하지 말고 멈춘 뒤 질문**한다.

---

## 0. 메타

| 항목 | 값 |
| --- | --- |
| 작업 ID | `2026-12-09-p2-spectator-retention` |
| 마일스톤 | `M2 (P2: 우선순위 4 + M2 리텐션)` |
| 근거 스펙 | `SPEC-P2.md §1~§7`, `docs/GDD.md §3 · §5 · §7 · §8` |
| 근거 데이터 | `TEAM.md §6 #4`, `docs/youtube-500-success-analysis.md §3-④ · §5.1 · §5.2 · §5.4` |
| 구현 provider | Claude Code |
| worktree | `feat/p2-spectator-retention` |
| 선행 작업 | **`2026-12-09-p1-economy-r1-onboarding` 리뷰 수정(8/10 이상) 후 `main` 머지 완료본** |

> **착수 전 필수 확인**: 현재 `main`에 P1(`Telemetry.lua`, `Roster.transfer`, `Roster.phase/roundIndex/dangerCount`)이 머지되어 있는지 먼저 확인한다. P1이 머지되지 않은 상태라면 구현을 시작하지 말고 **"P1 머지 선행 필요"**로 멈추고 보고한다.

---

## 1. 목표

- **한 문장**: 탈락한 플레이어가 관전석에서 원탭 즉시 재큐(봇전 조기 종료 포함)·다음 이벤트 2택 투표·1위 저주/꼴찌 응원·관전 완주 보상(+1 다음 매치 코인)을 사용하고, 일일 퀘스트 3종·스핀 프리셋 해금·시즌 승점이 DataStore에 영속 저장되도록 서버 권위로 구현한다.
- **이번에 하지 않는 것**:
  - 별도 로비 Place 구축 및 멀티플레이스 예약 서버 매치메이킹(`Config.Requeue.PlaceId = 0` 비활성 훅만 포함)
  - 심볼 이모지 → Roblox 데칼 교체 (우선순위 5 — 별도 아트 사이클)
  - 코스메틱 상점 · 유료 시즌패스 · `MarketplaceService` 결제 연동
  - 추가 맵, 리더 미니맵, 라운드별 상세 요약 카드, 매치 시간 연장
  - Open Cloud 퍼블리시 (사용자 승인 전 금지)

---

## 2. 수정 범위

| 구분 | 경로 | 비고 |
| --- | --- | --- |
| 수정 허용 | `src/ReplicatedStorage/Shared/Config.lua` | §3 표의 키만 추가 (`Requeue.*`, `Spectator.*`, `Event.VoteDuration`, `Spin.Presets.*`, `Retention.*`) |
| 수정 허용 | `src/ReplicatedStorage/Shared/SpinTable.lua` | `rollReel`/`roll`에 선택적 3번째 인자 `presetId` 지원 (`nil`/`"balanced"`는 기존 5종 균등과 100% 동일) |
| 신규 생성 | `src/ServerScriptService/Server/DataService.lua` | DataStore(`UpdateAsync` + `pcall` 재시도 + `loaded`/`dirty` 보호 + `BindToClose`), 일일 퀘스트 3종 + UTC 리셋 + 자동 보상, XP/레벨/시즌 승점/프리셋 해금·선택, `session_return` |
| 신규 생성 | `src/ServerScriptService/Server/SpectatorService.lua` | `requestRequeue`, `shouldQuickRestart`, `cheer`, `curse` (자동 타깃·1회/라운드·6초 면역), `vote` 라우팅, 관전 완주 보상 판정 |
| 수정 허용 | `src/ServerScriptService/Server/Roster.lua` | 관전/프리셋 액터 필드 추가, `effective()`에 cheer/curse 속도·넉백 반영, `gain()` `"spectate_bonus"` 비골든 처리, `snapshot()`에 관전/프리셋 상태 추가 |
| 수정 허용 | `src/ServerScriptService/Server/EventService.lua` | R2+ 이벤트 10초 전 2택 투표 창, `castVote(actor, choiceIndex)`, 최다득표/0표·동률 폴백, `voteSnapshot(actor)` |
| 수정 허용 | `src/ServerScriptService/Server/CombatService.lua` | `victimStats.knockbackTaken` 적용, 인간 퍼펙트 가드 시 `DataService.addQuestProgress(player, "perfect_guard_5", 1)` |
| 수정 허용 | `src/ServerScriptService/Server/SpinService.lua` | `SpinTable.roll`/`rollReel`에 `actor.presetId` 전달, 인간 스핀 성공 시 `DataService.addQuestProgress(player, "spin_10", 1)` |
| 수정 허용 | `src/ServerScriptService/Server/BotService.lua` | 봇 이동속도에 `Roster.effective(actor).speed` 반영 |
| 수정 허용 | `src/ServerScriptService/Server/MatchService.lua` | `beginMatch` 관전 보너스 `+1` 1회 소모·프로필 동기화, `startRound` 관전 제한 리셋, `update` 조기 재큐 전환, `startResults(isQuick)` XP/SP·`top3_1`·관전 완주 보상·저장, `broadcast`에 `vote`/`meta` 추가 |
| 수정 허용 | `src/ServerScriptService/Main.server.lua` | `PlayerAdded` 로드, `PlayerRemoving` 강제 저장, `game:BindToClose` 일괄 저장, `Action` 원격 5종(`requeue`/`cheer`/`curse`/`spectate_vote`/`select_preset`) 추가 |
| 수정 허용 | `src/StarterPlayer/StarterPlayerScripts/Controllers/Hud.lua` | `spectatorPanel` 및 `metaPanel` 구축·반응형 배치(`SPEC-P2.md §5` 좌표 엄수)·전투 버튼과 상호 배타 표시. **기존 상단 패널 및 전투 버튼 좌표 변경 금지** |
| 수정 허용 | `src/StarterPlayer/StarterPlayerScripts/Controllers/Input.lua` | 신규 버튼 9종(`cheer`/`curse`/`requeue`/`vote1`/`vote2`/프리셋 4종) 입력 바인딩 |
| 수정 허용 | `src/StarterPlayer/StarterPlayerScripts/Controllers/Fx.lua` | `cheer`/`curse`/`quest_done`/`preset_unlocked`/`stay_bonus` 토스트 및 `requeue` 배너 처리 |
| 조건부 허용 | `tools/sim/scenario.lua` | **파일 끝 Section H(P2 검증 ≥20건) 추가만 허용.** 기존 Section A~G 검사 수정·삭제·약화 금지 |
| 조건부 허용 | `tools/sim/client_check.lua` | **파일 끝 `U20~U27`(P2 패널 3뷰포트 겹침/화면내/44px 검증) 추가만 허용.** 기존 `U1~U19` 수정·삭제 금지 |
| 수정 금지 | `tools/sim/mock_roblox.lua`, `tools/sim/build_tree.lua`, `tools/sim/run.py`, `tools/sim/run_client.py`, `tools/check_lua.py`, `tools/build_rbxlx.py` | 하네스·빌더 일절 수정 금지 |
| 수정 금지 | `src/ServerScriptService/Server/ArenaBuilder.lua`, `CoinService.lua`, `Net.lua`, `Telemetry.lua` | 기존 인터페이스 그대로 사용 (`Telemetry.record(event, data, player)` 호출 시 반드시 `player` 전달) |
| 수정 금지 | `src/StarterPlayer/StarterPlayerScripts/ClientMain.client.lua`, `Controllers/Reels.lua` | 이번 범위 밖 |
| 수정 금지 | `default.project.json`, `docs/PUBLISH.md`, `SPEC.md`, `SPEC-P2.md`, `TEAM.md`, `AGENTS.md` | 문서·설정 파일 수정 금지 |
| 수정 금지 | `roblox-game/` | 별도 라이브 게임 |

### P1 블라인드 리뷰 교훈 — 구현 시 필수 준수 사항
1. **매직 넘버 하드코딩 금지 (`AGENTS.md #2`)**: §3 표의 모든 수치·쿨다운·면역·보상·임계값은 반드시 `Config.lua`에서 읽는다.
2. **순환 `require` 금지**: `DataService`는 `Config`/`Telemetry`만, `SpectatorService`는 `MatchService`를 `require`하지 않고 `Roster.phase`/`roundIndex`와 `EventService`를 사용한다.
3. **텔레메트리 `player` 인자 필수**: `Telemetry.record(eventName, data, player)` 호출 시 인간 플레이어 이벤트는 반드시 3번째 인자 `player`를 전달한다(누락 시 실서버 `AnalyticsService` 전송 누락).
4. **DataStore 로드 실패 보호**: `GetAsync` 실패로 `loaded == false`인 프로필은 `PlayerRemoving`/`BindToClose`에서도 절대 `UpdateAsync`로 덮어쓰지 않는다.
5. **모바일 오버플로우 차단**: 신규 패널과 모든 행에 `ClipsDescendants = true` + `TextTruncate = Enum.TextTruncate.AtEnd` 적용.
6. **스타일 (`AGENTS.md`)**: 탭 들여쓰기, Luau 타입 어노테이션 금지(Lua 5.1 파서 호환), `script.Parent` 상대 `require`, 소멸 가능 인스턴스 `pcall` 가드.

---

## 3. 밸런스·확률 표 (표에 없는 값은 넣지 않는다)

| 키 (`Config.lua`) | 현재 | 목표 | 근거 | 목표 지표 |
| --- | --- | --- | --- | --- |
| `Requeue.QuickRestartDelay` | (신규) | `2.0` | 인간 0명 생존 + 재큐 시 조기 종료 카운트다운 | `elimination_quit` ≤ 25% |
| `Requeue.QuickResultsTime` | (신규) | `2.5` | 조기 전환 시 축약 결과창(정산·저장 보장) | 정산 누락 0건 |
| `Requeue.PlaceId` | (신규) | `0` | 단일 Place 기본 비활성 훅 | 단일/멀티 양립 |
| `Spectator.ActionMaxPerRound` | (신규) | `1` | 관전자 1인당 라운드별 응원/저주 합산 1회 | 스팸 차단 |
| `Spectator.CheerGauge` | (신규) | `15` | 최하위 생존자 스핀 게이지 +15% | 하위 반전 + 제로섬 |
| `Spectator.CheerSpeed` | (신규) | `0.12` | 최하위 이동속도 +12% | 추격/도주 체감 |
| `Spectator.CheerDuration` | (신규) | `3.0` | 응원 지속 3초 | 짧은 임팩트 |
| `Spectator.CheerImmunity` | (신규) | `6.0` | 응원 종료 후 6초 재적용 면역 | 다중 중첩 차단 |
| `Spectator.CurseSlow` | (신규) | `0.12` | 1위 이동속도 -12% | `GDD §6` 1위 견제 |
| `Spectator.CurseKnockback` | (신규) | `0.15` | 1위 피격 넉백 +15% | 링아웃 변수 |
| `Spectator.CurseDuration` | (신규) | `3.0` | 저주 지속 3초 | 억울함 상한 |
| `Spectator.CurseImmunity` | (신규) | `6.0` | 저주 종료 후 6초 재적용 면역 | 무한 슬로우 차단 |
| `Spectator.BonusMinActions` | (신규) | `1` | 관전 보상 수령 최소 개입 횟수 | AFK 방지 |
| `Spectator.StayBonusCoin` | (신규) | `1` | 다음 매치 시작 +1코인 (상한 1, 비골든) | `TEAM.md §6 #4` |
| `Event.VoteDuration` | (신규) | `10` | 이벤트 10초 전 2택 투표 창 | `GDD §7` |
| `Spin.Presets.balanced` | (신규) | `unlockLevel=1, deltas={0,0,0,0,0}` | 기존 5종 균등 유지 | 하위 호환 |
| `Spin.Presets.attack` | (신규) | `unlockLevel=2, flame=+0.03, bomb=+0.03, shield=-0.03, magnet=-0.03` | `GDD §5`, `youtube-500 §3-④` | 2~3판 내 2번째 해금 |
| `Spin.Presets.mobility` | (신규) | `unlockLevel=3, speed=+0.03, magnet=+0.03, flame=-0.03, bomb=-0.03` | `GDD §5` 기동형 | 중기 목표 |
| `Spin.Presets.defense` | (신규) | `unlockLevel=4, shield=+0.06, speed=-0.03, bomb=-0.03` | `GDD §5` 수비형 | 장기 목표 |
| `Retention.DataStoreName` | (신규) | `"SLOTBRAWL_Profile_v1"` | 프로필 저장소 키 | 스키마 분리 |
| `Retention.SeasonId` | (신규) | `"S1"` | 시즌 ID | 시즌 리셋 기준 |
| `Retention.SaveMinInterval` | (신규) | `10` | 최소 저장 간격(초) | 쓰로틀 방지 |
| `Retention.SaveRetries` | (신규) | `3` | `pcall` 재시도 횟수 | 장애 복원 |
| `Retention.LevelThresholds` | (신규) | `{ 0, 100, 250, 450 }` | Lv1~Lv4 누적 XP | 첫 세션 Lv2 도달 |
| `Retention.LevelStepAfter` | (신규) | `250` | Lv5+ 레벨당 XP | 선형 성장 |
| `Retention.RankRewards` | (신규) | `1:{60,30}, 2:{45,22}, 3:{35,16}, 4:{28,12}, 5:{22,8}, 6:{22,8}, 7:{15,5}, 8:{15,5}` | 전 순위 XP/SP 지급 | 완주 동기 |
| `Retention.XpSpectateFinish` / `SpSpectateFinish` | (신규) | `15` / `5` | 관전 완주 보너스 XP/SP | `elimination_quit` 감소 |
| `Retention.DailyQuests` | (신규) | `perfect_guard_5(5,50,20)`, `spin_10(10,50,20)`, `top3_1(1,60,30)` | `youtube-500 §3-④` 3종 | D1 재방문 |
| `Retention.SeasonTiers` | (신규) | `BRONZE(0), SILVER(100), GOLD(250), DIAMOND(500)` | 시즌 표시 티어 | 진행 가시화 |

### 확률 검산식 (`SpinTable.lua`)
- 단일 릴 합: $w + \sum_{s \in \text{Order}} (\frac{1-w}{5} + \Delta_s) = 1.0000$ (전 프리셋 $\sum \Delta_s = 0$, 최소 심볼 확률 $\ge 14.2\% > 0$).
- 별 가중치 $w$ (`0.06 / 0.09 / 0.14`) 불변 → 4종 프리셋 모두 **잭팟(★2+) 확률 `top 1.04% / mid 2.28% / low 5.33%` 동일**.
- 상세 검산표는 `SPEC-P2.md §4.2` 참조.

---

## 4. 수용 기준

### A. 탈락자 즉시 재큐 & 관전 완주 보상
- [ ] **Given** 1인(인간) + 봇 7명 매치에서 인간 플레이어가 R1 탈락 후 관전석에 있을 때 **When** `Action("requeue")`를 보내면 **Then** `actor.requeueReady == true`가 되고 `Telemetry`에 `requeue_request`가 기록되며, `2.0초` 내 `startResults(true)`를 거쳐 새 매치로 진입한다.
- [ ] **Given** 인간 플레이어 2명이 참가한 매치에서 1명만 탈락하고 1명이 생존 중일 때 **When** 탈락자가 `Action("requeue")`를 보내면 **Then** `requeueReady == true`만 등록되고 진행 중인 매치는 조기 종료되지 않는다.
- [ ] **Given** 탈락한 인간 플레이어가 관전 액션(투표/응원/저주)을 1회 이상 실행하고 `startResults`까지 남았을 때 **Then** `+15 XP / +5 SP`와 `spectateBonusPending = true`가 기록되고, 다음 매치 R1 시작 시 정확히 `+1` 코인(골든 배율 미적용)이 1회 지급된 뒤 `spectateBonusPending == false`로 소모된다.

### B. 관전 응원 / 저주 & 이벤트 2택 투표
- [ ] **Given** R2 진행 중 탈락한 인간 관전자가 `Action("cheer")`를 보낼 때 **Then** 현재 생존자 최하위 액터의 게이지가 `+15%` 오르고 3초간 `effective().speed`가 `+0.12` 증가하며, 코인 변화는 `0`이다. 같은 라운드에 2번째 `cheer`/`curse` 요청은 거부된다.
- [ ] **Given** 탈락한 인간 관전자가 `Action("curse")`를 보낼 때 **Then** 현재 1위 리더에게 3초간 `speed -0.12`, `knockbackTaken +0.15`가 적용되고, 직후 다른 관전자가 9초(지속 3초 + 면역 6초) 내에 다시 `curse`를 보내면 `"target_immune"`으로 거부되며 횟수를 소모하지 않는다.
- [ ] **Given** 생존 중인 플레이어가 `cheer`/`curse`/`spectate_vote`/`requeue`를 보낼 때 **Then** 서버가 전부 거부한다.
- [ ] **Given** R2 이벤트 10초 전 투표 창이 열렸을 때 **When** 관전자 2명이 후보 2번, 1명이 후보 1번에 투표하고 마감되면 **Then** 후보 2번 이벤트가 `"CROWD PICK · ..."`으로 발동하고, 0표/동률 시 기존 순환 이벤트가 발동한다.

### C. 일일 퀘스트 3종 · DataStore · 프리셋 · 계측
- [ ] **Given** 인간 플레이어가 퍼펙트 가드 5회 / 스핀 10회 / 매치 3위 이내 1회를 달성할 때 **Then** 각 퀘스트가 목표 도달 즉시 1회 자동 완료되어 XP/SP가 지급되고 `Fx("quest_done")` 및 `Telemetry("quest_complete")`가 기록되며, 추가 달성 시 중복 지급되지 않는다.
- [ ] **Given** 가상 시계(`GAME.step(86400)`)로 UTC 날짜가 다음 날로 넘어갈 때 **Then** 일일 퀘스트 3종이 `{ progress = 0, claimed = false }`로 초기화된다.
- [ ] **Given** 플레이어가 `100 XP`를 돌파해 Lv2가 될 때 **Then** `unlockedPresets.attack == true`로 자동 해금되고 `Telemetry("preset_unlocked")`가 기록되며, 로비/결과에서 `select_preset("attack")`은 성공하고 라운드 중 `select_preset`은 거부된다.
- [ ] **Given** `attack` 프리셋으로 20,000회 스핀 시뮬을 실행할 때 **Then** `flame + bomb` 단일 릴 출현율이 `balanced`보다 유의미하게 높고(`mid` 기준 약 `42.4%` vs `36.4%`), 잭팟률은 기존 범위(`mid ≈ 2.28%`)를 유지한다.
- [ ] **Given** 플레이어가 이탈 후 동일 `UserId`로 재접속하거나 `G.CLOSE_SERVER()`가 호출될 때 **Then** `UpdateAsync`로 저장된 `xp`, `level`, `seasonPoints`, `unlockedPresets`, `selectedPreset`, `daily`, `matchesPlayed`, `firstSpinDone`이 복원된다. 또한 `G.DATASTORE_FAILURES`로 로드가 실패한 세션에서는 기존 DataStore 값을 덮어쓰지 않는다.
- [ ] **Given** 모바일 `390×844`, `844×390`, `360×640`에서 `spectatorPanel`과 `metaPanel`을 검증할 때 **Then** `tools/sim/run_client.py` 기존 31건 + 신규 `U20~U27` 전부 통과하며 겹침 0, 신규 버튼 9종 모두 44px 이상이다.

---

## 5. 필수 검증 (4종 전부)

```bash
python3 tools/check_lua.py        # Luau 파싱 (18 → 20파일: DataService, SpectatorService 추가)
python3 tools/sim/run.py          # 서버 시뮬 (P1 기준 + Section H ≥20건 추가)
python3 tools/sim/run_client.py   # 모바일 HUD (31 → 39검사: U20~U27 추가)
python3 tools/build_rbxlx.py      # Rojo 빌드 + 20스크립트 바이트 대조
```

- `tools/sim/scenario.lua` Section H 최소 포함 항목(≥20건):
  - `H1~H3`: 탈락자 즉시 재큐(인간 0명 시 조기 전환 → `startResults` 경유 확인) + 타 인간 생존 시 중단 안 함 + 생존자 재큐 거부
  - `H4~H6`: 관전 응원(최하위 게이지 +15% / 속도 +12% / 코인 0) + 라운드당 1회 제한 + 생존자 거부
  - `H7~H9`: 관전 저주(1위 감속 -12% / 넉백 +15% / 코인 0) + 6초 면역 창 중첩 차단 + 봇 속도 반영
  - `H10~H12`: R2 이벤트 2택 투표(다수결 승리 / 중복·생존자 거부 / 0표·동률 순환 폴백)
  - `H13~H14`: 관전 완주 보상(`+15 XP/+5 SP` + 다음 매치 R1 `+1` 코인 1회 소모 및 비골든 검증)
  - `H15~H17`: 일일 퀘스트 3종(`perfect_guard_5`, `spin_10`, `top3_1`) 적립·자동 지급·중복 방지 + UTC 24h 리셋
  - `H18~H20`: Lv2 `attack` 프리셋 해금 + 로비 선택 허용/라운드 중 거부 + 20,000회 프리셋 확률 검산
  - `H21~H23`: DataStore 재접속 복원 + `BindToClose` 저장 + 로드 실패 시 덮어쓰기 차단 + `Telemetry` P2 5종 이벤트 기록
- `tools/sim/client_check.lua` `U20~U27`:
  - 3뷰포트(`390×844`, `844×390`, `360×640`)에서 `spectatorPanel` / `metaPanel` 화면 내·기존 패널 무겹침·버튼 9종 `>= 44px`·상태 전환 시 전투 버튼과 상호 배타 가시성 검증.
- 검사 수가 줄어드는 것은 금지. 실패 시 원문 출력을 요약하지 말고 그대로 보고한다.

---

## 6. Studio MCP 확인 (UI·씬 변경 포함 — 필수)

1. Roblox Studio에서 `Assistant → … → Manage MCP Servers → Enable Studio as MCP server` 활성화.
2. `Quick connect`에서 Claude Code 연결 후 `"list my open Roblox Studio windows"`로 열려 있는 place 이름 확인.
3. 플레이테스트 진입 후 아래 4가지를 확인·캡처해 보고에 첨부:
   - 로비 화면(`390×844`): 하단 `metaPanel`에 레벨/SP, 일일 퀘스트 3줄, 프리셋 버튼 4종(`BAL/ATK/MOB/DEF`, 잠금 표시 포함) 표시 및 상단 패널 무겹침.
   - R1 탈락 후 관전(`390×844`): 전투 버튼 4개 숨김 + 하단 `spectatorPanel`(`CHEER / CURSE / PLAY NEXT` + 투표 2버튼 또는 상태 문구) 표시 및 무겹침.
   - `844×390` 가로 화면: `spectatorPanel`과 `metaPanel`이 `board`/`spinPanel`/`banner`와 겹치지 않음.
   - `PLAY NEXT` 클릭(인간 0명 생존 시): 2초 카운트다운 → 결과창 → 새 매치 정상 진입.

검증 4종을 MCP 확인으로 대체하지 않는다.

---

## 7. 교차 리뷰 체크리스트 (다른 스레드가 블라인드 채점)

리뷰어는 **구현 대화를 받지 않는다.** `git diff main...feat/p2-spectator-retention`, 검증 4종 출력, `390×844`/`844×390` 캡처만 본다.

- [ ] 응원·저주·투표·퀘스트 어디에서도 라운드 중 새 코인이 생성되지 않으며, 관전 보너스 `+1`은 다음 매치 시작 시 상한 1회·비골든으로만 소모되는가
- [ ] 재큐·응원·저주·투표·퀘스트·프리셋 해금/선택이 100% 서버에서만 판정되는가
- [ ] DataStore가 `UpdateAsync` + `pcall` 재시도를 쓰고, 로드 실패(`loaded=false`) 덮어쓰기 차단·최소 저장 간격·`BindToClose` 플러시가 빠짐없이 구현됐는가
- [ ] `390×844` / `844×390` / `360×640`에서 `spectatorPanel`/`metaPanel`과 기존 HUD 간 겹침, 44px 미만 터치 버튼, 텍스트 잘림/오버플로우가 없는가
- [ ] `Telemetry.record` 모든 호출에 인간 `player` 인자가 누락 없이 전달되는가
- [ ] 영문 문구가 설명조·AI 티·오탈자 없이 `SPEC-P2.md §2`와 일치하는가
- [ ] `Config.lua` 외 파일에 매직 넘버 밸런스 값이 몰래 들어가지 않았으며 순환 `require`가 없는가
- [ ] 기존 테스트가 수정/삭제되지 않고 검사 수가 정상 증가했는가

**점수**: `/10` · **8점 미만이면 머지 금지**. 사유는 `docs/review/2026-12-09-p2-spectator-retention.md`.

---

## 8. 보고 형식

```
1. 결과: 완료 / 부분 완료 / 막힘
2. 커밋: <hash> (feat/p2-spectator-retention)
3. 변경 파일: <경로 — 한 줄 설명>
4. 검증: check_lua OK(20) / run <N>/<N> / run_client 39/39 / build 바이트 일치(20)
5. Studio MCP: <place명 + 4개 확인 항목 결과>
6. 스펙 대비 차이: <없음 또는 무엇을 왜 바꿨는지>
7. 미해결·질문: <오케스트레이터가 결정할 것>
```

---

## 9. 막혔을 때

- P1이 아직 `main`에 머지되지 않았거나 Studio MCP·권한 문제로 막히면 우회하지 말고 멈춘 뒤 원인·필요 조치를 보고한다.
- 스펙이나 테스트 간 모순이 발견되면 임의로 수치를 바꾸지 말고 질문 1개로 정리해 보고한다.
- 퍼블리시가 필요해 보여도 실행하지 말고 `"승인 필요"`로 보고한다.
