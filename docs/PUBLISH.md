# 퍼블리시 절차 (Roblox Open Cloud)

## 타깃

| 항목 | 값 |
| --- | --- |
| Universe | `10781003292` (표시 이름 "제목 없는 체험", 현재 PRIVATE, 소유 `@BananaGame_s` / `users/12042095907`) |
| Root Place | `106709451626725` (`BananaGame_s's Place: 12042026_2`) |
| 자격증명 | `.env.local` — `ROBLOX_API_KEY`, `ROBLOX_UNIVERSE_ID`, `ROBLOX_PLACE_ID` |

- `10781003292`는 Place가 아니라 **Universe ID**다. 퍼블리시 대상은 root place `106709451626725`.
- 키는 `@BananaGame_s` 계정의 Open Cloud 키(`universe-places:write`). 이 Universe에 읽기/쓰기 접근 확인됨(2026-12-05).
- `roblox-game/.env.re100325.bak` 키는 이 Universe에 **404** → 사용하지 않는다.

## 1. 검사 + 빌드

```bash
python3 tools/check_lua.py        # 문법
python3 tools/sim/run.py          # 서버 시나리오
python3 tools/sim/run_client.py   # HUD 레이아웃
python3 tools/build_rbxlx.py      # Rojo 빌드 + 스크립트 바이트 대조
python3 tools/check_docs.py       # 문서 경로·검사 개수·채점 척도
```

산출물
- `build/slotbrawl.rbxl` — **업로드용 바이너리** (`application/octet-stream`)
- `build/slotbrawl.rbxlx` — 확인용 XML (업로드하면 `DataLoss`로 거부됨)

올리기 전 확인 두 가지
- `Config.Debug.Tweak`가 `false`인가 — 개발자용 `/tweak` 패널이 배포 빌드에 켜져 있으면 안 된다(`docs/tweak-panel.md`).
- `git status`에 `.env.local`과 `build/`가 올라갈 파일로 잡히지 않는가.

## 2. 업로드 (신형 엔드포인트)

```bash
set -a; . ./.env.local; set +a
curl -s -X POST "https://apis.roblox.com/universes/v1/$ROBLOX_UNIVERSE_ID/places/$ROBLOX_PLACE_ID/versions?versionType=Published" \
  -H "x-api-key: $ROBLOX_API_KEY" -H "Content-Type: application/octet-stream" \
  --data-binary @build/slotbrawl.rbxl
# → {"versionNumber": N}
```

구형 엔드포인트(`PATCH /assets/v1/assets/{placeId}`, multipart)도 동작하지만
operation 폴링이 필요하다.

## 3. 결과 확인

```bash
curl -s "https://apis.roblox.com/assets/v1/assets/$ROBLOX_PLACE_ID" -H "x-api-key: $ROBLOX_API_KEY"
```

- `revisionId`가 방금 올린 버전보다 커졌는지
- `moderationResult.moderationState` = `Approved`, `state` = `Active`
- `isPublished` = `true`

## 4. 폰에서 확인

1. Roblox 앱에서 `@BananaGame_s` 계정으로 로그인.
2. Creator Dashboard → Creations → 해당 체험 → **Play**
   (Universe가 PRIVATE라 소유자만 입장 가능. 공개는 대시보드에서.)
3. 입장 시 동작 확인
   - 회색 원형 아레나 + 중앙 코인 머신 + 8개 스폰 패드
   - 좌상단 코인/순위/보드, 상단 타이머, 우상단 스핀 팝(3릴)
   - 우하단 PUNCH / SPIN / GUARD / DASH 버튼 (점프 버튼 자리는 비어 있음)
   - 6초 뒤 `ROUND 1` 배너 → 60초 라운드 → `FLOOR OPENING` 5초 → 하위 2명 탈락
4. 버튼을 눌러 타격·가드·대시, 게이지가 차면 SPIN.

## 5. 퍼블리시 이력

| 시각(UTC) | 리비전 | 내용 | 결과 |
| --- | --- | --- | --- |
| 2026-12-05 12:07 | **3** | M0+M1 프로토타입 최초 퍼블리시: 회색 박스 아레나 · 3연타/가드/대시 · 코인 · 라운드 정산 · 봇 7명 · 스핀 팝(3릴 6심볼·잭팟·리롤) · 필드 이벤트 · 모바일 HUD. `build/slotbrawl.rbxl`(스크립트 17개 바이트 대조 통과), 서버 시뮬 96검사 / HUD 31검사 통과 | `versionNumber` 3, `revisionId` 3, **moderationState=Approved · isPublished=true · state=Active** |

## 6. 함정 (기존 프로젝트에서 실측)

- **XML(.rbxlx) 업로드는 거부된다** (`DataLoss: Place Content Corrupted`). 반드시 바이너리 `.rbxl`.
- 업로드는 비동기다. 응답의 `versionNumber`를 확인하기 전에 같은 파일을 다시 올리지 않는다.
- 퍼블리시해도 **이미 돌고 있는 서버**는 구버전으로 남는다. 새 서버가 뜨는 시점에 적용된다.
  Open Cloud 재시작은 `universe:write` 스코프가 필요하다(현재 키에는 없음) → Creator Hub에서 직접.
- API 키는 로그·커밋에 남기지 않는다. `.env.local`은 `.gitignore`에 포함.
