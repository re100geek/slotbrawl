# glossary.md — 용어 한 줄 설명

새 용어가 나오면 여기에 한 줄 추가한다. **설명은 코드를 읽지 않아도 이해되는 말로**, 위치는 실제 파일로 적는다(없는 경로를 적으면 `tools/check_docs.py`가 실패시킨다).

| 용어 | 한 줄 설명 | 코드 위치 |
| --- | --- | --- |
| 게이트 A | 로직·UI 카드의 통과 조건. 검사 5종 전부 통과 + 새 동작에 검사 1개 추가 | `AGENTS.md §3` |
| 게이트 B | 아트·VFX 카드의 통과 조건. 게이트 A + 아트 바이블 수치 + 스튜디오 스크린샷 3장 + 합성 유사도 0.90 | `docs/art-bible.md` |
| 합성 유사도 | 레퍼런스와 결과를 실루엣·비율·색·질감으로 가중 합산해 0~1로 만든 점수(가중치는 `AGENTS.md §3`) | 측정 스크립트 없음 — 수동 계산, 값은 PR에 기재 |
| 서버 권위 | 코인·피해·롤 결과·탈락은 서버만 결정하고 클라이언트는 예측·연출만 한다 | `src/ServerScriptService/Server/CombatService.lua` |
| Rojo | `.lua` 파일 트리를 Roblox place 파일(`.rbxlx`)로 구워 주는 도구. 이 저장소 빌드의 유일한 경로 | `default.project.json`, `tools/build_rbxlx.py` |
| worktree | 같은 저장소를 다른 폴더에 따로 체크아웃해 카드별로 격리하는 작업 공간. T3 Code의 `New worktree`가 만든다 | — |
| OBB | 회전한 사각형(카드) 기준으로 겹침·터치를 재는 계산. 축 정렬(AABB)로 재면 회전한 카드에서 틀린다 | `tools/sim/client_check.lua` |
| 롤 | 30초마다 3슬롯이 자동으로 돌아 능력 3칸을 채우는 것. 결과는 서버가 정한다 | `src/ServerScriptService/Server/SlotService.lua` |
| 롤 페어 / 트리플 | 같은 키트가 2칸(페어)·3칸(트리플) 나온 상태. 페어·트리플에 시너지 배수를 준다 | `Config.lua`의 시너지 항목(배수 적용은 미구현) |
| 스타터 보너스 | 첫 롤을 페어로 고정해 주는 초반 보정(라벨은 `STARTER BONUS`) | 미구현 — 카드 ② |
| 슬롯 잠금 | 3번 슬롯 1칸을 다음 자동 롤까지 그대로 유지하는 기능. 아이콘 18px + 히트박스 36px | `src/StarterPlayer/StarterPlayerScripts/Controllers/Hud.lua` |
| 시프트락 | 카메라를 캐릭터 뒤에 고정해 조준을 돕는 조작(PC Shift, 모바일 버튼). 슬롯 잠금과 다른 기능 | 미구현 — 카드 ⑥ |
| 선입력 버퍼 | 후딜 중에 누른 입력을 잠깐 저장해 두었다가 다음 동작으로 이어 주는 장치. 스턴에 들어가면 비운다 | 미구현 — 카드 ④ |
| 어시스트 | 처치를 도운 사람에게도 코인·기록을 나눠 주는 규칙(합의 60/40) | `Config.FFA.KoAssistWindow` — 판정만 있고 분배는 미구현 |
| 각성 | 궁극기를 쓴 뒤 일정 시간 강화 상태(추가 피해·이동). 지속 시간은 `Config.Awaken` | `src/ReplicatedStorage/Shared/Config.lua` |
| 히트스톱 | 타격 순간 화면을 아주 짧게 멈춰 무게를 주는 연출. 강도는 light/heavy/ult | `Config.Fx.Hitstop`, `Controllers/Fx.lua` |
| 피니셔 | 4타 마무리처럼 1~2초 안에 끝나는 강한 마무리 연출. 컷신과 다르다 | `docs/tsb-vfx-sfx-cutscene-plan.md` |
| 오마주 네이밍 | 원작 이름을 그대로 쓰지 않고 분위기만 살린 이름(15키트) | `src/ReplicatedStorage/Shared/KitTable.lua` |
| 텔레메트리 | 플레이 지표를 서버에서 익명으로 남기는 기록(식별자는 별칭) | `src/ServerScriptService/Server/Telemetry.lua` |
| canary | 새 모델·에포트로 바꿨을 때 실력 차이를 재는 고정 소작업 1개와 기대 결과 | `docs/eval/canary.md` |
| 블라인드 교차 리뷰 | 만든 AI와 다른 스레드가 결과물만 보고 100점제로 채점하는 절차 | `GEMINI.md`, `docs/review/` |
| 에포트 | 모델이 답을 만들 때 쓰는 추론량. 기본 `Extra High`, 아키텍처 결정만 `Ultra` | `TEAM.md §3` |
| T3 Code | 스레드별 모델 전환·worktree 격리·지시서 인계를 맡는 컨트롤 플레인 | `TEAM.md §3` |
