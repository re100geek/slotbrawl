# 작업 지시서 템플릿 (Neon → Claude Code)

Gemini 4 Neon(오케스트레이터)이 Claude Code에 일을 넘길 때 쓰는 표준 양식이다.
**스펙이 아니라 지시서다.** 스펙은 `SPEC.md`에 있고, 이 문서는 "이번 스레드에서 무엇을 어디까지 바꾸고, 무엇으로 통과를 판정하는가"만 담는다.

## 쓰는 순서 (5분)

1. `SPEC.md`에서 이번 작업 문단을 복사해 §1에 한 문장으로 줄인다.
2. §2에 **바꿀 파일**과 **건드리면 안 되는 파일**을 실제 경로로 적는다.
3. §3에 수치를 표로 확정한다. 표에 없는 값은 구현자가 정하지 않는다.
4. §4 수용 기준을 체크 가능한 문장으로 쓴다(측정 가능한 값 포함).
5. §5~§7은 기본값 그대로 두고, 이번 작업에 필요한 것만 덧붙인다.
6. T3 Code 새 스레드에서 `@`로 이 문서를 참조하고 "이 지시서대로 구현해"라고 한 줄 붙인다.

---

## 0. 메타

| 항목 | 값 |
| --- | --- |
| 작업 ID | `<YYYY-MM-DD>-<기능-slug>` |
| 마일스톤 | `M0 / M1 / M2 …` |
| 근거 스펙 | `SPEC.md §__, docs/GDD.md §__` |
| 근거 데이터 | `docs/youtube-500-success-analysis.md §__, 1,000판 시뮬 결과` |
| 구현 provider | Claude Code |
| worktree | `<branch-name>` |
| 선행 작업 | `<없음 / 작업 ID>` |

## 1. 목표

- **한 문장**: `<무엇을, 누가, 언제 겪게 되는가>`
- **이번에 하지 않는 것**: `<범위 밖 항목을 명시 — 이게 없으면 범위가 터진다>`

## 2. 수정 범위

| 구분 | 경로 | 비고 |
| --- | --- | --- |
| 수정 허용 | `src/ServerScriptService/Server/<파일>.lua` | `<무엇을>` |
| 수정 허용 | `src/ReplicatedStorage/Shared/Config.lua` | §3 표의 키만 |
| 수정 금지 | `src/ReplicatedStorage/Shared/SpinTable.lua` | 심볼 가중치는 별도 작업 |
| 수정 금지 | `tools/sim/*`, `tools/check_lua.py` | **테스트를 고쳐서 통과시키지 말 것** |
| 수정 금지 | `default.project.json`, `docs/PUBLISH.md` 이력 | |
| 수정 금지 | `roblox-game/` | 별도 라이브 게임 |

- 공용 모듈을 새로 만들면 `src/ReplicatedStorage/Shared/`에 두고 `script.Parent` require 규칙을 지킨다.

## 3. 밸런스·확률 표 (표에 없는 값은 넣지 않는다)

| 키 (`Config.lua`) | 현재 | 목표 | 근거 | 목표 지표 |
| --- | --- | --- | --- | --- |
| `<Elimination.Round1>` | `<2명>` | `<0~1명>` | 1,000판: 1R 하위권 4.0% | 1R 생존 6~7/8 |
| `<Spin.StarWeights>` | `<8/12/18>` | `<…>` | 잭팟 36% 과다 | 잭팟 12~15% |
| `<Coin.StealPct>` | `<10%>` | `<유지>` | 제로섬 유지 | 후반 코인 중앙값 |

- 확률은 **표와 합이 맞는지** 검산식을 함께 적는다(예: 가중치 합 100, 각 심볼 % 명시).
- "느낌"으로 조정 금지. 구현 중 값이 애매하면 **멈추고 질문**한다.

## 4. 수용 기준

- [ ] `<Given/When/Then 형태의 관찰 가능한 문장>`
- [ ] `<계측 이벤트 이름과 발생 시점>` — 예: `onboarding_spin_time`, `round1_complete`, `elimination_quit`
- [ ] `<모바일 390×844에서 겹침 없음 / 터치 영역 44px 이상>`
- [ ] `<서버가 판정하고 클라이언트는 예측만 한다>`

## 5. 필수 검증 (5종 전부)

```bash
python3 tools/check_lua.py        # Luau 파싱
python3 tools/sim/run.py          # 서버 시뮬
python3 tools/sim/run_client.py   # 모바일 HUD
python3 tools/build_rbxlx.py      # Rojo 빌드 + 바이트 대조
python3 tools/check_docs.py       # 문서 경로·검사 개수·채점 척도
```

- 검사 개수는 **출력이 정본**이다. 이 지시서나 보고에 개수를 박지 않는다(박으면 `check_docs.py`가 어긋남을 잡는다).
- 검사 수가 변하면 **왜 변했는지** 보고에 적는다(기능 추가로 늘어난 것은 정상, 줄어든 것은 설명 필요).
- 실패 시 실패 출력 원문을 붙인다. 요약하지 않는다.
- 새 규칙을 넣었으면 `tools/sim/scenario.lua`에 검사를 **추가**한다(기존 검사 수정 금지).

## 6. Studio MCP 확인 (씬·UI 변경 시)

1. Studio에서 `Assistant → … → Manage MCP Servers → Enable Studio as MCP server` 켜기.
2. `Quick connect`에서 Claude Code(필요 시 Antigravity) 켜기.
3. "list my open Roblox Studio windows"로 place 이름 확인.
4. `<확인할 것: HUD 위치, 리엘 회전, 아레나 크기 등>`을 캡처해 보고에 첨부.

검증 5종을 MCP 확인으로 대체하지 않는다.

## 7. 교차 리뷰 체크리스트 (다른 스레드가 채점)

리뷰어는 **구현 대화를 받지 않는다.** `git diff`와 스크린샷만 본다.

- [ ] 코인이 새로 생성되는 지점이 없는가(제로섬 유지)
- [ ] 라운드 정산·탈락 순서가 서버에서만 결정되는가
- [ ] DataStore 저장 누락·중복 저장이 없는가
- [ ] 390×844에서 HUD 겹침, 44px 미만 터치 영역이 없는가
- [ ] 문구가 설명조·AI 티 없이 짧은가(영문 라벨 철자 포함)
- [ ] 스펙에 없는 수치가 몰래 들어가지 않았는가
- [ ] 검사 수가 줄지 않았는가
- [ ] 문서에 검사 개수·없는 폴더 경로를 새로 박지 않았는가(`check_docs.py`)

**점수**: `/100` · **80점 미만이면 머지 금지**(GO = 80점↑·Critical 0·Major 0). 사유는 `docs/review/<날짜>-<기능>.md`.

## 8. 보고 형식

```
1. 결과: 완료 / 부분 완료 / 막힘
2. 커밋: <hash> (branch)
3. 변경 파일: <경로 — 한 줄 설명>
4. 검증: 검사 5종 출력 그대로(check_lua / run / run_client / build / check_docs), 실패 0
5. 스펙 대비 차이: <없음 또는 무엇을 왜 바꿨는지>
6. 미해결·질문: <오케스트레이터가 결정할 것>
```

## 9. 막혔을 때

- 권한·경로 문제로 막히면 **직접 우회 구현하지 말고 멈춘다.** 무엇이 막혔는지, 어떤 권한이 필요한지 적어 보고한다.
- 스펙이 모순이면 구현하지 말고 질문 1개로 정리한다.
- 퍼블리시가 필요해 보이면 하지 말고 "승인 필요"로 보고한다.

---

## 붙여넣기용 빈 양식

```text
# 작업 지시서 — <기능>

## 0. 메타
- 작업 ID: <YYYY-MM-DD-slug>
- 마일스톤: <M0/M1/M2>
- 근거: SPEC.md §<n> / GDD §<n> / youtube-500 §<n>
- worktree branch: <branch>

## 1. 목표
- 한 문장: <...>
- 하지 않는 것: <...>

## 2. 수정 범위
- 허용: <path — 무엇을>
- 금지: tools/sim/*, tools/check_lua.py, default.project.json, docs/PUBLISH.md 이력, roblox-game/

## 3. 수치 (표에 없는 값 금지)
| 키 | 현재 | 목표 | 근거 |
| --- | --- | --- | --- |
| <Config 키> | <값> | <값> | <근거> |

## 4. 수용 기준
- [ ] <관찰 가능한 문장>
- [ ] 계측: <이벤트명>
- [ ] 모바일 390×844 겹침 없음

## 5. 검증
python3 tools/check_lua.py
python3 tools/sim/run.py
python3 tools/sim/run_client.py
python3 tools/build_rbxlx.py
python3 tools/check_docs.py

## 6. Studio MCP
- <확인할 씬/UI 항목>

## 7. 리뷰
- 3종(경제·상태 / 모바일 UI / AI 티) + 점수 80/100 이상

## 8. 보고
- 결과·커밋·변경 파일·검증 출력·스펙 차이·질문
```
