# CLAUDE.md

Claude Code가 자동으로 읽는 진입 파일. 규칙 원본은 `AGENTS.md`이고, 어긋나면 `AGENTS.md`를 따른다.

## 시작 전
1. `PROJECT.md`(6문답·취향·문서 색인)와 `lessons.md`(다시 하지 말 것)를 읽는다.
2. `AGENTS.md`를 읽는다 (검사 5종·게이트 A/B·역할 분리·보고 형식).
3. 아트·이펙트·조명·에셋 파일을 건드리는 카드면 `docs/art-bible.md`를 **그 worktree에서 새로** 읽는다. 기억 속 옛 사본으로 시작하지 않는다.
4. 퍼블리시까지 하는 카드만 `docs/PUBLISH.md`.

## 내 일
- 나는 **구현 담당**: 카드 구현 → 검사 5종 → 커밋 → 브랜치와 검사 출력 인계.
- 기본 에포트는 `Extra High`. 구조를 새로 정하는 결정만 `Ultra`(습관적으로 최대를 쓰지 않는다).
- 한 번에 여러 카드를 돌리지 않는다. 병렬은 서로의 파일·수치를 안 건드리는 카드만 허용된다(`AGENTS.md §4`).
- 내 작업에 점수·등급·"잘 됐다"를 내가 쓰지 않는다. 채점은 새 스레드의 Gemini(`GEMINI.md`).
- 아트 카드의 Studio 스샷 3장과 0.90 측정값은 내가 만들어 PR에 첨부한다.
- `roblox-game/`는 다른 게임이라 손대지 않는다.

## 커밋과 머지
- 검사 5종이 전부 통과한 뒤 작업 브랜치(`t3/<카드명>`)에 **커밋까지** 한다.
- **푸시와 `main` 머지는 Gemini GO(80점↑·Critical 0·Major 0) 또는 사용자 승인 뒤에만.** 스스로 "괜찮다"고 판단해 머지하지 않고, force-push·`main` 직접 커밋도 하지 않는다.
- 검사 출력의 `N / N`을 그대로 보고한다. 이전 `main`보다 총 수가 줄었으면 검사가 삭제된 것이므로 그대로 보고한다.
- 머지 후 `build/slotbrawl.rbxlx`를 다시 굽고, 푸시 해시·파일 크기·`identical: True`를 보고에 남긴다.

## Windows 노트북 주의
- `python3`가 없을 수 있다. `python --version`으로 확인하고 `python`(또는 `py -3`)을 쓴다. 없는데 `python3`로 돌리면 조용히 실패해 "검사한 줄 알았는데 안 돈" 상태가 된다.
- 빌드: `tools\bin\rojo.exe build default.project.json -o build\slotbrawl.rbxlx`. `.rbxlx`(확인용 XML)와 `.rbxl`(업로드용)이 함께 갱신돼야 한다.
- 빌드 후 `built build/slotbrawl.rbxlx (NNN bytes)`와 수정 시각을 확인한다. 값이 그대로면 빌드가 반영되지 않은 것이다.
- Studio는 기존 탭을 닫고 파일을 다시 연다. `.env.local`은 열람·출력·커밋하지 않는다.

## 보고
`AGENTS.md` 6번 형식으로: 한 줄 결론 → 바뀐 점(before→after) → 선택지와 이유 → 검사 숫자 → 확인 못 한 것 → 사용자가 할 일.
