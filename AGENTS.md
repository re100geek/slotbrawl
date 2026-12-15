# AGENTS.md

SLOTBRAWL 저장소에서 일하는 모든 사람(AI 포함)의 공통 규칙. `CLAUDE.md`(구현)와 `GEMINI.md`(채점)는 이 파일을 가리키는 짧은 진입점이고, 어긋나면 이 파일이 이긴다.

## 0. 시작 전 (세션마다)
- `PROJECT.md`(6문답·취향·문서 색인)와 `lessons.md`(다시 하지 말 것)를 먼저 읽는다. 기억 속 옛 사본으로 시작하지 않는다.
- 결정이 걸린 문제면 `decisions.md`에서 이미 내린 결정인지 확인한다. 재검토 조건이 채워졌을 때만 다시 연다.
- 모르는 용어는 `glossary.md`에 있고, 없으면 한 줄로 설명한 뒤 추가한다.
- **에포트 기본값 `Extra High`**, 아키텍처·구조를 새로 정하는 결정만 `Ultra`. 습관적으로 최대 추론을 쓰지 않는다.

## 1. 절대 규칙
- **서버 권위**: 코인·피해·스핀 결과·탈락은 서버(`CombatService`, `SpinService`, `CoinService`, `MatchService`)만 결정한다. 클라이언트는 연출·예측만 하고, 클라가 보낸 값을 결과로 믿지 않는다.
- **밸런스 수치**는 `src/ReplicatedStorage/Shared/Config.lua`, 심볼 정의·가중치는 `SpinTable.lua`에만 둔다.
- **`roblox-game/`는 다른 게임이다. 손대지 않는다.**
- **개인정보 금지**(공개 저장소): 실명·학교·주소·전화·계정·초대 링크를 코드·주석·문서·예시 문자열에 넣지 않는다. 예시는 `Player1`, `서울고등학교`.
- **`.env.local`**(Open Cloud 키)은 출력·커밋하지 않는다.
- 한 카드 = 한 가지 일. 로직 수정과 아트 개편을 한 카드에 섞지 않는다.

## 2. 검사 5종 — 하나라도 실패하면 머지 금지
```bash
python tools/check_lua.py        # 모든 Luau 문법
python tools/sim/run.py          # 서버 동작 시나리오
python tools/sim/run_client.py   # HUD 배치·OBB 겹침·Fx/Cutscene
python tools/build_rbxlx.py      # Rojo 빌드 + 스크립트 바이트 대조
python tools/check_docs.py       # 문서 경로·검사 개수·채점 척도
```
- 판정은 출력의 `N / N`이 전부 통과인지로 한다. **검사 수를 줄이지 않는다** — 이전 `main`보다 총 수가 적으면 검사가 삭제된 것이므로 리뷰에서 지적한다.
- **문서에 검사 개수를 적지 않는다.** 개수는 코드가 바뀌면 달라지므로, 문서에는 명령만 쓰고 결과는 출력에서 읽는다. 개수를 적으면 `check_docs.py`가 현재 출력과 대조해 어긋나면 실패시킨다.
- 새 동작을 넣으면 `tools/sim/` 시나리오도 같은 카드에서 추가한다.
- 해석기는 기기 것을 쓴다: Windows 노트북은 `python`, macOS/Linux는 `python3`.
- 퍼블리시는 `docs/PUBLISH.md` 순서대로, Open Cloud API에서 리비전 확인까지.

## 3. 머지 게이트 — 바뀐 파일 경로로 자동 분류
`git diff --name-only`로 판단한다. 카드 제목이 아니라 파일이 기준이고, 애매하면 **엄격한 쪽(게이트 B)**이 이긴다.

| 게이트 | 해당 파일 | 통과 조건 |
| --- | --- | --- |
| **A · 로직/UI** | 위 B 목록이 아닌 나머지 전부 — `Main.server.lua`, 서버 서비스(`MatchService`·`CombatService`·`CoinService`·`SpinService`·`SlotService`·`EventService`·`FfaService`·`BotService`·`Roster`·`Net`), `Config/Kit/SpinTable`, `Controllers/Hud`·`Reels`·`Input`, `ClientMain`, `tools/` | 검사 5종 (OBB 겹침 `S24` 포함), 카드 PR에 OBB 결과 기재 |
| **B · 아트/VFX** | `Controllers/Fx.lua`, `Controllers/Cutscene.lua`, `Server/ArenaBuilder.lua`, `Assets`/에셋 ID(`rbxassetid://`·메시·텍스처·사운드), `Lighting`/`Sky`/`Atmosphere`, `docs/art-bible.md` | 검사 5종 **+** `docs/art-bible.md` 수치 준수 + Studio 스샷 3장(고정 카메라, 기준 vs 결과) + 합성 유사도 **0.90점 이상** |

- 결과가 보이게 바뀌는 `Config.lua` 수정(색·밝기·사운드 ID)도 게이트 B다. HUD 배치·글자만 바뀌면 A다.
- 유사도 = `0.35*실루엣 + 0.25*비율 + 0.25*색(ΔE) + 0.15*질감`.
- 아트 바이블 수치는 상한이다. 바꾸려면 같은 카드에서 `docs/art-bible.md`를 고치고 이유를 적는다.
- 게이트 실패는 **같은 카드 안에서** 고친다. 다음 카드로 넘기거나 스스로 면제하지 않는다.

## 4. 15키트는 5개씩 3웨이브 · 병렬은 의존성 0인 카드만
- 15개를 한 번에 구현하지 않는다. 웨이브 1(5키트) → 웨이브 2(5키트) → 웨이브 3(5키트).
- 각 웨이브는 위 게이트를 통과해 `main`에 머지된 뒤 다음 웨이브를 시작한다.
- 그 웨이브의 실패는 그 웨이브 안에서 고친다.
- **동시에 돌리는 카드는 서로의 파일·수치를 건드리지 않을 때만.** 같은 파일(`Config.lua`·`Hud.lua`)을 두 카드가 고치면 순서대로 하고, 겹치는 카드는 동시에 열지 않는다.

## 5. 역할 분리 — 만드는 AI ≠ 채점하는 AI
- **구현 = Claude Code**(`New worktree`): 카드 구현 → 검사 5종 → 커밋 → 브랜치 인계. **자기 점수·"잘 됐다" 판정 금지.**
- **채점 = Gemini**(새 스레드, 기본 `Gemini 4 Neon`): 커밋을 직접 읽고(`git show`, `git diff main...<branch>`) 검사 5종을 직접 실행. **코드 수정 금지.**
- **GO 기준 = 80점 이상 · Critical 0 · Major 0** (100점 척도 하나). Minor는 같은 카드에서 고치거나 `TODO.md`에 적는다.
- 점수와 사유는 `docs/review/<날짜>-<카드>.md`에 남긴다(커밋 메시지에만 적지 않는다).
- **푸시·`main` 머지**는 GO 판정 또는 사용자 명시 승인 뒤에만. force-push, `main` 직접 커밋 금지.
- 한 모델이 만들고 채점까지 하면 PR 맨 위에 그 사실을 적고, 점수는 참고용으로만 본다.

## 6. 보고는 쉬운 한국어로
- 바뀐 점은 함수 이름이 아니라 사용자가 보는 before → after.
- 고른 방식·버린 대안·그 이유를 비전공자도 이해하게 풀어 쓴다.
- 검사 숫자는 출력 그대로, 확인하지 못한 것은 "확인 못 함"으로 적는다.
- 수동 단계(Studio 촬영, 퍼블리시, 실기기 테스트)는 번호를 붙인다. 처음 나오는 용어는 한 줄로 풀어 쓴다.

## 7. 구조 (게이트 분류용)
- `src/ServerScriptService/Server/*` — 서비스 1개당 파일 1개, `Main.server.lua`는 부팅만.
- `src/ReplicatedStorage/Shared/*` — 양쪽이 같이 쓰는 설정·테이블.
- `src/StarterPlayer/StarterPlayerScripts/` — `ClientMain.client.lua` + `Controllers/`.
- 모듈 require는 `script.Parent` 기준. 들여쓰기 탭, 타입 표기 없는 Luau(하네스 파서가 Lua 5.1 기반).
- 사라질 수 있는 인스턴스를 만지는 Roblox 호출은 `pcall`로 감싼다.
