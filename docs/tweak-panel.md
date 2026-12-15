# tweak-panel.md — Studio 플레이 중 수치를 만지는 패널

지금은 수치 하나를 확인하려면 플레이를 끄고 `Config.lua`를 고치고 다시 F5를 눌러야 한다. 30초짜리 롤 타이밍이나 타격 감각은 그 사이에 손에서 사라진다. 이 문서는 **플레이를 멈추지 않고** 수치를 바꾸고, 마음에 든 값만 파일로 되돌리는 방법이다.

Roblox에서는 F5가 "플레이 시작"이라 웹처럼 화면 위 패널을 띄우기 어렵다. 그래서 **채팅 명령 + Output 복붙**으로 같은 일을 한다.

## 1. 쓰는 사람과 범위

- **플레이스 소유자(개발자)만.** Studio 로컬 플레이에서만 켠다.
- 배포된 게임에서는 꺼진다(`Config.Debug.Tweak = false` 기본값). 켜 둔 채 퍼블리시하면 안 된다.
- 바꿀 수 있는 값은 **`Config.lua`에 있는 수치**뿐이다. 코드 로직·능력 정의·심볼 가중치 테이블은 대상이 아니다.

## 2. 명령 (Studio 플레이 중 채팅)

| 입력 | 하는 일 |
| --- | --- |
| `/tweak` | 지금 바꿀 수 있는 키와 현재 값을 화면에 한 번 띄운다 |
| `/tweak <키> <값>` | 값을 바꾼다. 범위를 벗어나면 거부하고 Output에 이유를 쓴다 |
| `/tweak show` | 지금 값·기본값·바뀐 키를 오버레이에 계속 표시(토글) |
| `/tweak reset` | 이번 플레이에서 바꾼 값을 전부 기본값으로 되돌린다 |
| `/tweak save` | 바꾼 값만 Output에 **복붙 가능한 블록**으로 출력한다 |

키 이름은 `Config.lua` 경로를 점으로 쓴다: `Combat.Range`, `Combat.DashPower`, `Combat.PerfectGuardWindow`, `SlotRoll.Interval`, `SlotRoll.LockRollGrace`, `Event.CoinRain.duration`, `Fx.Hitstop.ult`.

## 3. 구현 규칙

1. **서버에서만 적용한다.** `/tweak`는 서버 스크립트가 받아 값을 바꾼다. 클라이언트가 보낸 값을 결과(피해·코인·롤)로 쓰지 않는다. 화면 표시만 클라이언트가 그린다.
2. **소유자 확인.** `Players.PlayerAdded` 시점에 `player.UserId == game.CreatorId`(또는 Studio 로컬 서버)인지 확인하고, 아니면 명령을 무시하고 조용히 넘어간다.
3. **범위 검사표를 코드 옆에 둔다.** 키마다 `{ min, max }`를 두고, 벗어나면 거부 + Output 한 줄(`tweak rejected: Combat.Range 12 > 12.0`). 범위는 `docs/art-bible.md`·`docs/GDD.md`의 상한과 맞춘다.
4. **저장은 파일 쓰기가 아니라 복붙.** `/tweak save`는 Output에 아래 형태로 출력한다. Studio 플러그인 없이 파일을 직접 고치는 것은 하지 않는다.

```text
-- 2026-12-15 tweak session (변경 2건)
Coin.StealMax = 4
Combat.DashPower = 74
```

5. **오버레이는 화면을 가리지 않는다.** 좌상단 4줄 이내, 배경 반투명, 게임 HUD(상단바·슬롯 카드)와 겹치지 않는 위치. 폰에서는 켜지 않는다(개발자 PC 전용).
6. **끝나면 저장 → `Config.lua`에 붙여넣기 → 검사 5종 → 커밋.** 이 순서를 지킨다. 플레이 중에 바꾼 값은 플레이가 끝나면 사라지므로, 저장하지 않은 조정은 없던 일이 된다.

## 4. 채팅이 막힐 때의 대체 경로

TextChatService 정책·필터·음소거 때문에 채팅이 안 되면 같은 함수를 Studio Command Bar에서 부른다(서버 컨텍스트).

```lua
-- Studio → Command Bar (Server 컨텍스트)
_G.SBTweak("Combat.Range", 8)
_G.SBTweakSave()
```

`_G.SBTweak`는 §3의 검사·범위 확인을 그대로 통과시킨다. 채팅 명령은 이 함수의 얇은 껍데기일 뿐이므로, 둘 중 하나만 구현해도 나머지는 5줄이다.

## 5. 하지 않는 것

- 클라이언트가 판정하는 구조(클라가 값을 보내 피해·코인·롤 결과를 바꾸는 것)로 만들지 않는다.
- 배포 빌드에서 켜 두지 않는다. 퍼블리시 전 `Config.Debug.Tweak` 확인을 `docs/PUBLISH.md` 체크리스트에 넣는다.
- 이 패널로 밸런스 "느낌"을 확정하지 않는다. 확정은 `Config.lua` 커밋과 `decisions.md` 한 줄로 한다.
- 패널 자체를 게임 기능(플레이어용 설정)으로 확장하지 않는다. 플레이어 설정은 로비·FTUE 카드의 일이다.

## 6. 카드로 만들 때

- 대상 파일: `src/ServerScriptService/Server/` 새 모듈 1개(`TweakService.lua`) + `Main.server.lua` 부팅 1줄 + `Config.lua`의 `Debug` 섹션.
- 수용 기준: ① 소유자가 아닌 플레이어의 `/tweak`는 아무 일도 일어나지 않는다 ② 범위 밖 값은 거부되고 Output에 이유가 남는다 ③ `/tweak save` 출력만으로 `Config.lua`를 고칠 수 있다 ④ `Debug.Tweak=false`에서 명령이 무시된다.
- 검사: 서버 시뮬에 4개(위 ①~④) 추가. 게이트 A.
