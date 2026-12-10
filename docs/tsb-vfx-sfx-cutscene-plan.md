# TSB(가장 강한 전장) VFX·SFX·컷씬 해부 → SLOTBRAWL V2 이식 계획

작성: 2026-12-10 · 대상: `SLOTBRAWL` V2 (Step 1 착수 전 사전 설계)
근거: TSB 실제 플레이·궁극기·임팩트 프레임 영상 7편 직접 프레임 관측 + **국내·해외 65편 메타 전수 조사(그중 10편 26프레임 추가 관측, `docs/research/tsb-50plus-videos.md`)** + Roblox 공식 게임 정보 + 오디오 밴드 에너지 측정
코드 수정·퍼블리시: **하지 않음**(이 문서만 추가). `src/`·`origin/main` 무변경.

---

## 0. 한눈 요약

1. **TSB의 타격감은 "이펙트의 화려함"이 아니라 "정지·번쩍·흔들림의 리듬"에서 나온다.** 실제 프레임을 뽑아 보면 M1 한 방은 ①명중 순간의 짧은 정지(프레임 단위 길이는 미측정, §11.1) ②카메라 미세 흔들림 ③짧은 색 플래시·백색 스파크 ④피격자 위치의 작은 링, 네 가지만 겹친다. 파티클 개수는 적고, **타이밍이 정확**하다.
2. **궁극기 컷씬은 7가지 문법의 조합**이다: 암전 컷 → 붓글씨/문양 풀스크린 카드 → 초근접 인서트(손·눈) → 항공(탑다운) 샷 → 백색 폭발·수렴 스피드라인 → 컬러 플레어·충격 링 → 잔해·연기 지속. 한 컷은 0.2~0.6초로 매우 짧고, 전체 1.5~2.2초 안에 끝난다.
3. **레터박스는 관측되지 않았다.** 표본 프레임 어디에도 상·하 검은 바는 없었고, 대신 ①HUD 위에 풀스크린 2D 카드 ②과노출 백색 ③비네트·색수차로 시선을 조인다. (편집자가 넣은 가공인지 원본인지는 프레임만으로 단정하지 않는다 — §11)
4. **V2 Step 1이 작업 도중 착지했다.** 시작 시점엔 연출 인프라가 없었지만, 지금 `main`에는 카메라 쉐이크·히트스톱·파편 풀·3비트 궁 컷씬·5키트가 이미 있다(§3). 그래서 이 계획은 "엔진 신설"이 아니라 **격차 5개(사운드·임팩트 프레임·잔상/실드·4타 구분·10키트/10컷씬)를 메우는 보강 계획**으로 다시 짰다.
5. **선행 조건 2개**: (a) 로블록스 오디오 자산은 소유/공개 허용 확인이 필요해 SFX는 `SoundId`를 Config에 두고 교체 가능하게 만든다. (b) 임팩트 프레임·붓글씨 카드는 **PNG 자산 업로드**가 필요하므로, 없을 때를 위한 절차적 폴백(흑백 반전 + 플래시 + 스피드라인)을 반드시 같이 구현한다.
6. **컷씬은 궁극기 시전자에게만 풀재생**, 피격자에게는 0.45초·근거리(60 stud) 관전자에게는 0.30초 인서트만 보인다(§8.1). 8인 난전에서 전원에게 2초 컷씬을 쏘면 "cutscene slop" 비판(TSB 커뮤니티에 실제로 그런 비판 영상이 있을 정도)을 그대로 반복한다.
7. **65편 확대 조사(§10)에서 빠져 있던 층이 나왔다**: 피니셔(그랩) 연출, 궁=버서크 모드의 스킬바 교체, 벽 콤보, 다운슬램 피니셔, 3D 임팩트 프레임 폴백, 캐릭터 쌍 컷신. 기존 7편이 못 본 것이고, §10.11이 Step 1.5/2로 나눠 배치했다.
8. **다음 착수(Step 1.5)에서 만들 것**: SFX 레이어 + 임팩트 프레임 + 잔상/가드 실드 + 4타 `hitIndex` + 스킬 캡션 + 연출 검사. 10키트·10컷씬 추가는 Step 2.

---

## 1. 근거와 방법

### 1.1 관측한 영상 (전부 실제 재생·프레임 추출)

| # | 제목 · 채널 | 길이/조회 | URL | 이 계획에서 쓰는 이유 |
| --- | --- | --- | --- | --- |
| V1 | ALL ULTIMATES IN STRONGEST BATTLEGROUNDS V2 · nik_ster010 | 21:33 · 56만 | https://www.youtube.com/watch?v=u06od1SMnJk | 궁극기 컷씬이 실제 게임에서 어떤 순서로 흐르는지 (스킬명 캡션 포함) |
| V2 | Every Cutscene In TSB · Sneeznia | 8:35 · "all 25 cutscenes" | https://www.youtube.com/watch?v=FcA3KxxbpqY | 컷씬 25종을 몰아 본 밀도·종류 파악 |
| V3 | COSMIC GAROU Update Trailer (OFFICIAL) · STUD | 3:40 · 317만 | https://www.youtube.com/watch?v=ZAMDGF-Wcy4 | 제작사급 트레일러의 컷 리듬·색·과노출 |
| V4 | Cosmic Garou Awakening 4K 60FPS Edited · CoolEditZ | 1:25 · 29만 | https://www.youtube.com/watch?v=6kSQCQk51kA | 각성 시퀀스 한 개를 촘촘히 (편집 가공 포함) |
| V5 | EVERY FAMOUS COMBO TUTORIAL · Incessant | 4:13 · 152만 | https://www.youtube.com/watch?v=3lm5HzvLbIA | M1 콤보 중 실제 히트 이펙트·HUD |
| V6 | What Perfect Blocking Looks Like · Tenjin | 14:20 · 112만 | https://www.youtube.com/watch?v=kM9TY9uXk3A | 가드·퍼펙트 블록 비주얼 |
| V7 | All Battlegrounds Impact Frames · Footyeeeee | 0:29 · 51만 | https://www.youtube.com/watch?v=LZuSLM6LumU | 임팩트 프레임 단독 모음(스타일 교과서) |

### 1.2 방법

- YouTube 페이지를 실제 브라우저로 열어 재생하고, 원하는 타임코드로 이동시켜 **화면 프레임을 캡처**했다(총 80여 프레임, 6칸 모자이크 + 결정적 순간 단일 프레임). 캡처본: `work_tsb/frames/` (이 작업 환경 경로, 48시간 정리 대상 아님).
- 서버 환경에서 `yt-dlp` 직접 다운로드는 YouTube 봇 차단("Sign in to confirm you're not a bot")으로 막혀 **브라우저 재생 → 프레임 캡처**로 우회했다. 이 때문에 오디오 트랙은 파일로 받지 못했다.
- 오디오는 브라우저의 Web Audio 분석기로 **밴드 에너지(20–120 / 120–300 / 300–1k / 1k–4k / 4k–12k Hz)** 를 50ms 간격으로 읽어 구조만 확인했다(§1.4). 귀로 듣고 판단한 것이 아니다.
- OpenRouter 무료 비전 모델 보조는 **쓰지 않았다.** 이 키는 `total_credits: 0`(무료 모델만 가능) 상태였고, 프레임 판독은 직접 눈으로 하는 편이 정확했다.

### 1.3 TSB 공식 정보 (Roblox 게임 페이지에서 확인)

| 항목 | 값 |
| --- | --- |
| 개발 | Yielding Arts (그룹, 인증 배지) |
| root place / universe | `10449761463` / `3808081382` |
| 공개 | 2022-08-02 · 방문 198억 · 즐겨찾기 790만 |
| 서버 정원 | 15명 (R6 morph 아바타) |
| 공식 조작 | G 궁극기 모드 · F 가드 · Q 대시 · Q(넘어졌을 때) 기상 · W 더블탭 달리기 · 좌클릭 펀치 · B 이모트 |
| 수상 | Innovation Awards '24 "Best Fighting Experience" |

→ **조작 매핑이 SLOTBRAWL의 4버튼(공격/가드/대시/스핀)과 거의 1:1**이다. 즉 우리는 "스핀"만 TSB의 "궁극기 모드" 자리에 얹으면 되고, 나머지 손맛 문법은 그대로 이식 가능하다.

### 1.4 오디오 구조 측정 (V1, 449.0–451.6초 구간)

50ms 간격 밴드 평균값(0–255):

```
449.04  218,202,164,124,108   ← 지속 저·중역 + 고역 꼬리
450.24  199,136,100, 44,  1   ← 고역이 거의 0까지 빠짐(긴장 구간)
450.99  190,151, 85, 16,  0   ← 임팩트 직전
451.04  211,231,218,184,110   ← 50ms 안에 전 밴드 급상승(광대역 트랜지언트)
451.46  250,201,158,112, 50   ← 저역이 가장 두꺼움
```

읽히는 것: **"저역 지속 → 고역이 사라지는 정적 → 광대역 한 방 → 저역이 두꺼워지는 여운"**. 우리 SFX 레이어 설계(§5.4)는 이 모양을 따른다. 단 이 음원은 크리에이터가 OST를 얹은 믹스이므로 **TSB 원본 SFX의 음색·음량을 특정하지 않는다**.

---

## 2. TSB 연출 문법 — 프레임에서 확인된 것

### 2.1 타격(M1) — "적은 요소, 정확한 타이밍"

V5의 69.4–70.5초 구간(0.2초 간격 6프레임)에서 관측:

| 요소 | 관측 내용 |
| --- | --- |
| 히트 스파크 | 피격 지점에 **청록~백색의 작은 스파크 덩어리**. 파티클 수는 화면에 수십 개 수준 |
| 궤적 | 공격자 팔/검에서 **반투명 청록 아크**. 한 프레임 두께가 얇고, 지속 0.1~0.15초 |
| 바닥 정보 | 피격자 발밑 **가느다란 흰 링**(직경 3~4 stud) |
| 카메라 | 추적 카메라가 유지되고, 명중 순간 **아주 짧은 롤/흔들림**. 큰 이동은 없음 |
| 피해 표기 | 머리 위에 **적색 "100%" 형태의 숫자**. 누적 피해 표시용 |
| 피격자 반응 | 짧은 경직 뒤 넉백, 넉백 중에도 스파크 잔류(경직 길이는 프레임 관측상 추정값, §11.1) |

V7(V7은 임팩트 프레임 모음)에서 4.5초·21초·26.5초는 **흰 배경 + 검은 붓 실루엣 + 모션 스미어**, 15초는 **흑백 크로스 플레어**, 19초는 **가느다란 흰 링**, 23초·25초는 **3D 해골을 렌더해 인서트**. 즉 TSB는 임팩트 프레임을 2D 실루엣과 3D 렌더 인서트 두 방식으로 섞는다.

→ 해석: 타격 연출의 승부는 **"명중 프레임에 무엇을 얼마나 오래 보여주는가"**다. 화려한 지속 파티클이 아니다.

### 2.2 대시·가드·퍼펙트 블록

V6에서 관측:

| 상태 | 관측 내용 |
| --- | --- |
| 가드 중 | 캐릭터 주위에 **흰 반투명 큐브(정육면체) + 머리 위 흰 원환(torus)**. 실루엣이 뭉개져 "막고 있다"는 정보가 즉시 읽힘 |
| 퍼펙트 블록 | 그 큐브가 **8개 작은 큐브로 쪼개져 흩어짐**(85초 프레임). 파편은 회전하며 낙하, 0.4~0.6초 뒤 소멸 |
| 결과 표기 | 115초 바닥에 **회색 잔해 더미**가 남음. 145초에는 금속 질감 **"GAME" 문자 킬 배너** |
| 기타 | 리더보드가 화면 우측 상단에 상시, 하단 중앙에 **"RAMPAGE" 게이지 + 카운터 숫자** |

V5 120초에서 대시/이동 후 **바닥에 회색 연기 퍼프 3~4개**가 남는다(윈드/더스트 계열).

### 2.3 일반 스킬 — 선딜 오라 → 궤적 → 파편

- V3 78초: **황금빛 초승달 아크 궤적**이 두 캐릭터 사이를 가로지름(두께 0.3~0.5 stud, 잔상 2~3겹).
- V3 96초: **검은 연기 덩어리 + 붉은 균열 발광 + 판형 잔해**가 공중에 뜬 상태로 0.5초 이상 유지.
- V1 415·500초: 캐릭터 발밑 **주황 바닥 에너지 방사 + 흰-청 화염 버스트 + 갈색 큐브 파편 수십 개**. 하단 중앙에 **"MASSIVE ENERGY OUTPUT"** 주황 캡션.
- V1 150초: **회색-연두 잔해 기둥**과 대각으로 내리꽂히는 흰 빛줄기.
- V4 80초: 거리 끝에 **거대 마젠타 발광 기둥**이 솟음(스킬의 "결과물"을 멀리 보여주는 연출).

→ 즉 스킬 1회 = ①시전자에 오라/포즈 ②짧은 궤적(아크·빔·링) ③피격/지형에 파편·연기 ④하단 캡션. 이 4단이 **거의 모든 스킬에서 반복**된다. 15키트를 공통 아키텍처로 뽑을 수 있는 근거다.

### 2.4 궁극기 컷씬 — 7가지 문법

V1·V2에서 확인된 컷씬 구성 요소(전부 실제 프레임):

| # | 문법 | 관측 위치·내용 | 길이 감각 |
| --- | --- | --- | --- |
| 1 | **암전 컷** | V1 69초: 화면 전체 검정, 좌상단 흰 점 하나 | 0.15~0.3초 |
| 2 | **풀스크린 붓글씨 카드** | V1 70.5초: 검정 배경 + 채도 높은 **붉은 「死」 붓글씨 + 잉크 튐**. HUD 완전히 사라짐 | 0.3~0.5초 |
| 3 | **초근접 인서트** | V1 74초: **거대한 붉은 손가락/주먹** 클로즈업, 검정 배경, 방사 광선. V3 14초: 어깨·팔 클로즈업 + 얕은 심도 | 0.2~0.4초 |
| 4 | **항공(탑다운) 샷** | V2 60초: 맵 전체가 보이는 상공에서 **수렴하는 흰 스피드라인**, V1 232초: 같은 성격의 부감 | 0.4~0.7초 |
| 5 | **과노출 백색 폭발** | V2 10초: 화면 대부분이 흰색으로 날아가고 **검은 실루엣 + 방사 스트릭**만 남음 | 0.3~0.5초 |
| 6 | **컬러 플레어·충격 링** | V2 260초: **4점 별 플레어 + 바닥 주황 아크 링**. V2 340초: 인물을 감싸는 오렌지 링 | 0.2~0.4초 |
| 7 | **잔해·연기 지속** | V1 76·80초: 컷씬이 끝난 뒤에도 **연기 덩어리 + 흰 파편 트레일**이 월드에 남아 1~2초 유지 | 1.0~2.0초 |

추가로 V2 380초(문양 소용돌이 + 거대 흑색 실루엣), V2 490초(거대 상어이빨 실루엣이 배경에 솟음), V4 42초(별하늘 배경 + 바닥 림라이트), V4 50초(흰 원환 다중 구체 = 도메인형)가 있다.

**중요:** 컷씬 중에도 하단 능력 바·좌상단 체력이 일부 프레임에 남아 있었다(V2 210초). TSB가 컷씬에서 HUD를 완전히 숨기는지는 **이 표본으로 확정하지 못했다**(§10). 다만 붓글씨 카드 프레임(V1 70.5초)에서는 HUD가 전혀 없었다 → **카드형 인서트 동안은 전면 오버레이가 HUD를 덮는다**는 것만 확실하다.

### 2.5 UI 문자 문법

| 요소 | 관측 |
| --- | --- |
| 스킬명 캡션 | 화면 하단 중앙, 대문자 영문, "MASSIVE ENERGY OUTPUT"(주황), "SAVAGE"(흰색), "GAME"(금속 3D) |
| 피해 표기 | 피격자 머리 위 "100%" 등 적색 숫자 |
| 게이지 | 하단 중앙 "RAMPAGE" 적색 세그먼트 바 + 카운터 |
| 상시 HUD | 좌상단 체력·이름, 우상단 관전자 리더보드(반투명 패널), 하단 중앙 능력 4~5칸 + 상단 키 그리드(T/Y/U, 1~5, Z/X/C/V 등) |
| 네임태그 | 캐릭터 머리 위 이름 + 얇은 HP 바 |

→ SLOTBRAWL은 이미 HUD(코인·순위·게이지·릴)가 있으므로, **"스킬명 캡션 + 피해 % + 리더보드" 세 개만 추가**해도 TSB 체감의 절반이 온다.

---

## 3. SLOTBRAWL 현황 진단 (2026-12-10 19:12 KST, `main` = `d3ce657`)

> **진단 시점 주의:** 이 작업을 시작한 19:08에는 `main`이 M0/M1 프로토타입(`8dc433d`)이었고 `Fx.lua`는 토스트·플래시뿐이었다. 작업 도중 **V2 Step 1(`e2ab235` → `fad6a2e` → `d3ce657`)이 병렬로 머지**되어, 지금 저장소에는 자유 난전·30초 3슬롯·5키트·궁 컷씬·타격감 1차가 이미 들어와 있다. 아래는 **현재 코드를 다시 읽고** 정리한 진단이다. (내가 `src/`를 고친 것이 아니라, 다른 작업이 같은 트리에 착지한 것이다.)

> **작업 트리가 살아 있다:** 이 문서를 쓰는 동안에도 다른 작업이 같은 트리에서 `Fx.lua`(587→655줄), `Hud.lua`, `FfaService.lua`, `tools/sim/client_check.lua`를 수정 중이었다(19:35 기준 커밋 전). 아래 격차 목록은 **19:12 스냅샷**이므로, 실제 착수 전에 `git status`와 해당 파일을 한 번 더 확인한다. 특히 G1(사운드)은 19:35 재확인에서도 `Sound` 참조 0건이었다.

### 3.1 이미 있는 것

| 파일 | 현재 구현 | 이 계획과의 관계 |
| --- | --- | --- |
| `Shared/Config.lua` (257줄, `v2.0.0-step1`) | `Config.Fx`에 `BaseFov 72`, `Hitstop{light .04/heavy .08/ult .14}`, `Shake{0.25/0.65/1.25}`, `FovPunch{2/5/10}`, `MaxDebrisParts 40`, `DebrisLife 3.5`, `DustLife .45`, `SparkLife .22`, `SwingLife .22`, `ImpactHold .14`, `DustCap 24`, `SparkCap 48`, `SpectatorRange 80` | **파라미터 체계가 이미 있음.** 이 계획의 값을 새 파일로 만들지 말고 여기에 키만 추가한다 |
| `Shared/KitTable.lua` (281줄) | 희귀도 5단계 × 대표 1키트 = **5키트**. `skill`/`ult`/`swingStyle`/`color` 포함 | 15키트까지 **10개 부족**(§7.3) |
| `Controllers/Fx.lua` (587줄) | 카메라 쉐이크·FOV 펀치·**히트스톱(애니메이션 트랙 정지)**·파트 풀(debris/dust/spark 상한)·스파크·먼지·크레이터·링·리본 스윙·차지 오라·블록/퍼펙트/가드브레이크/대시/스킬 궤적/블라스트/KO 분기 | §5의 뼈대는 **이미 구현됨**. 남은 건 4타 리듬·임팩트 프레임·사운드·잔상·실드 |
| `Controllers/Cutscene.lua` (520줄) | 궁 컷씬 **3비트**(기모으기 클로즈업 → 시그니처 → 임팩트), 레터박스 0.10, `SHOTS[kitId]` 카메라 샷, 시전자·피격자만 카메라 조작, 관전자는 거리 감쇠 쉐이크, 정상/abort/사망/타임아웃 **4경로 → restore()** | §8의 안전장치·시야 정책이 **이미 설계대로 들어가 있음**. §8.5 대조 결과 1(타임아웃)·3(사망 abort)·6(중복 방지)은 확인, 8(프레임 드랍)·9(HUD 페이드)·10(ducking)은 미구현 |
| `Server/CombatService.lua` (820줄) | `tier`(light/heavy/ult) 기반 Fx 브로드캐스트, `skill_fx`/`skill_cast`/`block`/`perfect`/`guard_break`/`dash`/`blast`/`ko` 이벤트 | **`hitIndex`는 아직 없음** — 4타 구분은 서버 페이로드 확장 필요 |
| `Server/FfaService.lua`·`SlotService.lua`·`Telemetry.lua` | 자유 난전 HP/리스폰/KO 보조, 30초 롤·시너지·핏티, 텔레메트리 | 연출과 직접 충돌 없음 |

### 3.2 격차 — 이 계획이 실제로 채워야 하는 것

| # | 격차 | 근거(코드) | 우선순위 |
| --- | --- | --- | --- |
| G1 | **사운드가 하나도 없다** | `Fx.lua`·`Cutscene.lua` 전체에 `Sound` 참조 0건 | **최상** — 지금 타격은 완전 무음이라 TSB 체감의 절반이 비어 있다 |
| G2 | **임팩트 프레임 없음** | `ColorCorrectionEffect`·`Saturation`·풀스크린 카드 참조 0건. `ImpactHold`는 컷씬 임팩트 정지에만 사용 | 상 (4타·궁 피니시) |
| G3 | **잔상·가드 실드 시각화 없음** | `dash`는 먼지 4개뿐, `block`은 스파크 3개 + 문구뿐. 큐브/원환/8조각 파편 없음 | 상 (B 영역) |
| G4 | **4타 구분 없음** | `CombatService`가 `tier`만 보냄. `hitIndex` 없음 → 4타 피니시를 별도 연출로 못 띄움 | 상 |
| G5 | **10키트·10컷씬 부족, 컷씬 하드코딩** | `KitTable` 5키트, `Cutscene.SHOTS` 5개 하드코딩 | 중 (Step 2) |
| G6 | **스킬명 캡션 없음** | `skill_cast`는 오라만. TSB식 하단 캡션(V1 415초) 미구현 | 중 |
| G7 | **연출 검사 없음** | `tools/sim/run_fx.py` 부재. 히트스톱/파편 상한/컷씬 복구 자동 검증 불가 | 중 |

### 3.3 재사용 원칙 (구현자가 지킬 선)

1. **새 파일을 만들기 전에 `Config.Fx`에 키가 있는지 본다.** 있으면 그 키를 쓴다(중복 정의 금지).
2. `Fx.lua`의 파트 풀(`spawn/despawn`)을 그대로 쓴다. 새로 `Instance.new` 루프를 만들지 않는다.
3. 컷씬 카메라 권한은 `Cutscene.lua` 한 곳에만 있다. 새 카메라 코드를 다른 파일에 만들지 않는다.
4. `CombatService` 판정 로직은 건드리지 않고, **페이로드 필드만 추가**한다.

---

## 4. 공통 FX 엔진 (A~D가 공유하는 토대)

### 4.1 원칙

1. **서버는 판정, 클라는 표현.** 히트스톱·카메라·파티클은 전부 클라이언트 로컬. 서버는 `hitIndex`/`position`/`amount`/`guardResult`만 보낸다.
2. **모든 연출은 파라미터 테이블에서 나온다.** 매직 넘버 금지, `Config.Fx`(공용 값) + `KitTable.lua`(키트별 색·모티프).
3. **예산 상한을 코드가 지킨다.** 파티클·파트·동시 컷씬 수를 런타임에 세고, 초과하면 낮은 우선순위부터 버린다(모바일 60fps 보호).
4. **모든 연출은 반드시 끝난다.** 컷씬·카메라·히트스톱은 시작 시 `token`을 발급하고, 정리 함수가 token을 검사해 **중복 복구·역복구를 막는다**.

### 4.2 파일 구조 (기존 유지 + 최소 신설)

```
[기존 유지]
src/ReplicatedStorage/Shared/
  Config.lua           -- Config.Fx 가 이미 연출 파라미터 단일 출처 (여기에 키 추가)
  KitTable.lua         -- 5키트 → 15키트로 확장
src/StarterPlayer/StarterPlayerScripts/Controllers/
  Fx.lua               -- 쉐이크/FOV/히트스톱/파트 풀/스파크/리본 (그대로 재사용)
  Cutscene.lua         -- 3비트 컷씬 + restore() (카메라 권한 독점)

[신설 — 이 계획이 추가하는 것]
src/ReplicatedStorage/Shared/
  CutsceneTable.lua    -- 15컷씬 스토리보드 (SHOTS 하드코딩을 데이터로 이동)
src/StarterPlayer/StarterPlayerScripts/Controllers/
  Fx/Audio.lua         -- A~E 레이어 사운드 (SoundId 비면 조용히 스킵)
  Fx/ImpactFrame.lua   -- 색반전 + 풀스크린 카드 (PNG 없으면 절차적 폴백)
  Fx/Afterimage.lua    -- 대시 잔상 + 가드 실드 큐브/원환
```

### 4.3 Fx 페이로드 규약 (현행 필드 + 추가 2개)

현재 서버는 이미 이벤트별로 아래 필드를 보내고, `Fx.lua`가 `kind`로 분기한다. **새 페이로드를 만들지 말고 필드만 늘린다.**

| kind | 현재 필드(코드 확인) | 추가할 필드 |
| --- | --- | --- |
| `hit` | `tier`(light/heavy/ult), `attacker`, `victim`, `position`, `amount`, `kitId` | **`hitIndex`(1..4)**, `v=2` |
| `swing` | `position`, `direction`, `kitId`, `index`, `finisher` | `theme`(색 계열) |
| `skill_cast` | `position`, `kitId`, `windup` | `caption` |
| `skill_fx` | `position`, `direction`, `length`, `kitId`, `id` | `preset`(arc/line/ring/burst/column/orbital) |
| `block` / `perfect` / `guard_break` | `attacker`, `victim`, `position` | `shieldPhase`(on/off/break) |
| `dash` | `id`, `position` | `ghost`(bool) |
| `blast` | `position`, `radius`, `kitId` | `theme` |
| `ko` | `victim`, `position` | - |
| `Cutscene` | `kitId`, `casterId`, `victimId`, `origin`, `look`, `victimPos`, `duration`, `impactTime`, `beats`, `abort` | `cards`, `audio` |

원칙: **서버는 이펙트 세부를 모른다.** `preset`·`theme`·`caption`은 `KitTable`에서 파생되므로, 연출만 바꾸고 싶을 때 서버 판정 파일을 열 필요가 없다.

### 4.4 예산 (현재 값 유지가 기본)

현재 `Config.Fx`가 이미 상한을 들고 있다. **이 계획은 상한을 올리지 않는다.**

| 항목 | 현재 값 | 이 계획의 사용 |
| --- | --- | --- |
| 파편 파트 | `MaxDebrisParts 40` · 수명 `3.5s` | 4타 피니시·궁 크레이터가 공유. 잔상 파트도 이 상한을 함께 쓴다 |
| 먼지 | `DustCap 24` | 대시·착지·폭발 |
| 스파크 | `SparkCap 48` | M1·퍼블록 |
| 리본/스윙 | `SwingLife 0.22` | 검격 계열 |
| 관전 거리 | `SpectatorRange 80` | 이 밖은 쉐이크·사운드 감쇠 |
| 풀스크린 컷씬 | 시전자·피격자만(코드 확인) | 유지 |

> 잔상(대시 3장)과 실드 큐브(6면)를 추가하면 파트가 늘어난다. **파편 상한을 올리는 대신 잔상은 0.15초 수명으로 회수**해 순간 증가만 허용한다(§6.1).

---

## 5. A. M1 4타 콤보 & 타격감

### 5.1 4타 설계 (현재는 `tier` 3단계 — 4타 구분 추가)

| 타 | 역할 | 코인 강탈 | 넉백 | tier 매핑 | 추가 요소 |
| --- | --- | --- | --- | --- | --- |
| 1타 | 잽 | 1 | 14 | `light` (hitstop .04 · shake .25 · FOV +2) | 좌우 교대 스파크 |
| 2타 | 훅 | 1 | 18 | `light` | 반대 방향 리본 |
| 3타 | 니/엘보 | 2 | 22 | `heavy` (.08 · .65 · +5) | 먼지 + 짧은 경직 |
| 4타 | **피니시**(다운/어퍼) | 2~3 | **54**(기존 `KnockbackFinal`) | `heavy` hitstop + `ult` FOV(+10) | **임팩트 프레임 + 크레이터 + 다운 0.6s** |

> 표의 값은 "어느 tier를 쓸지"를 정한 것이다. 실제 초·진폭은 `Config.Fx`의 기존 tier 키를 그대로 쓰고, 4타만 `ult` FOV를 빌려 쓴다(새 상수 금지).

- 서버는 지금 `tier`(light/heavy/ult)만 보낸다. **`hitIndex`(1~4)를 추가**하고, `Config.Fx.Hitstop/Shake/FovPunch`의 `tier` 키를 타별로 매핑한다(1타 light, 2타 light, 3타 heavy, 4타 heavy+`ult` FOV). 새 표를 만들지 않고 기존 키를 재사용하는 게 핵심.
- `Config.Combat.ComboHits`는 현재 값 확인 후 4로, `AttackCooldown`은 0.36 → **0.30**(4타 리듬. 시뮬 재검 필요).
- 4타는 기존 `KnockbackFinal`·`vertical 18` 값을 그대로 쓰고, 여기에 **다운 상태**(`ragdollLike`) 0.6초를 붙인다. R6 아바타는 `Humanoid.PlatformStand = true` 0.35초 + `WalkSpeed=0`으로 근사.

### 5.2 히트스톱 — 이미 구현됨 (확장만)

```lua
-- Fx/HitStop.lua (요지)
function HitStop.play(character, seconds)
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
    if not animator then return end
    local tracks = {}
    for _, t in ipairs(animator:GetPlayingAnimationTracks()) do
        tracks[#tracks+1] = t
        t:AdjustSpeed(0)          -- 애니메이션만 정지 (물리·판정은 계속)
    end
    task.delay(seconds, function()
        for _, t in ipairs(tracks) do
            if t.IsPlaying then t:AdjustSpeed(1) end
        end
    end)
end
```

위 방식이 **이미 `Fx.lua`의 `setTracksSpeed`/`hitstop`에 들어 있다**(2026-12-10 Step 1). 남은 일은 타별 값 분기와, 4타에서 임팩트 프레임을 **같은 시점에** 겹치는 것뿐이다.

- **물리와 판정은 멈추지 않는다.** 따라서 서버 판정과 어긋나지 않는다(데이터그램 재전송 없음).
- 원격 캐릭터에도 같은 함수를 적용하면 "맞은 쪽이 얼어붙는" 느낌이 모두에게 보인다.
- 0.1초 초과 금지(§4.4).

### 5.3 임팩트 프레임 (2프레임) — 신규

```lua
-- Fx/ImpactFrame.lua (요지)
-- 1) 흑백 반전: Lighting의 ColorCorrectionEffect를 잠깐 켠다
-- 2) 카드: ImageLabel(에셋 있으면) 또는 절차적 스피드라인(없으면)
function ImpactFrame.fire(root, cfg, theme)
    local cc = Instance.new("ColorCorrectionEffect")
    cc.Saturation = -1; cc.Contrast = 0.35; cc.Brightness = 0.05
    cc.Parent = Lighting
    local card = Instance.new("ImageLabel")  -- cfg.impactImage or 절차적 Frame
    card.Image = cfg.impactImage
    card.Size = UDim2.fromScale(1, 1)
    card.ImageTransparency = 0.15
    card.Parent = root

    task.delay(cfg.impactHold, function()   -- 0.033s × 2프레임
        card.ImageTransparency = 1
        cc.Saturation = 0; cc.Contrast = 0; cc.Brightness = 0
        task.delay(0.1, function() card:Destroy(); cc:Destroy() end)
    end)
end
```

- 자산이 없을 때의 **폴백**: 흰 `Frame` 1장(Transparency 0.1) + 검은 방사 `Frame` 8장(회전 배치) + `BlurEffect` 4 → 0.06초. 즉 "PNG 없이도 80% 느낌"이 나오게 먼저 만들고, PNG는 나중에 얹는다.
- **4타에서만** 발동. 1~3타는 스파크·링·쉐이크로만.
- 현재 코드에는 `ColorCorrectionEffect` 참조가 없어 **완전 신규**다. `ImpactHold`(0.14)는 컷씬 임팩트 정지에 이미 쓰이므로, 카드 노출 시간은 별도 키(`ImpactFrameHold 0.066`)로 둔다.

### 5.4 타격음 다층 레이어링 (SFX)

| 레이어 | 역할 | 길이 | 음량 | 비고 |
| --- | --- | --- | --- | --- |
| A. Transient | 명중 "찍" 소리 | 0.05~0.08s | 0 dB 기준 | `PlaybackSpeed` ±5% 랜덤(같은 소리 반복 방지) |
| B. Body | 타격의 "둔탁" | 0.12~0.2s | -4 dB | 1~3타 기본 |
| C. Sub | 저역 "쿵" | 0.2~0.35s | -2 dB | **4타 전용**, §1.4의 저역 두꺼워짐 |
| D. Tail | 잔향/공기 | 0.3~0.5s | -10 dB | 가드·퍼블록은 여기에 금속성 |
| E. Whoosh | 헛스윙 | 0.15s | -6 dB | `swing` 이벤트(이미 존재) |

- 재생은 `SoundService:PlayLocalSound(sound)` — 클라 전용이라 네트워크 비용 0.
- 사운드 ID는 `Config.Fx.Audio`에 두고 **비어 있으면 조용히 건너뛴다**(자산 미업로드 상태에서도 게임이 안 깨짐).
- 로블록스 오디오는 소유자/공개 허용 범위 확인이 필요하다(§11.3). 무료 라이브러리에서 골라 Studio의 오디오 권한 확인 후 ID를 넣는다.

### 5.5 판정 쪽 변경(서버, 최소)

`CombatService.attack`에서 `actor.combo`을 4까지 돌리고, `applyHit`에 `hitIndex`를 넘긴다. `hitIndex==4`일 때만 `KnockbackFinal`·`blast`·`downUntil`을 적용. **코인 강탈 규칙은 그대로**(§5.1 표의 값은 `Roster.stealAmount` 클램프 안에서 조정).

---

## 6. B. 대시 · 가드 · 카운터

> 현재 상태: `dash`는 먼지 4개(`self.dust`), `block`은 스파크 3개 + 문구, `perfect`는 스파크·링·플래시. **잔상·큐브·파편화는 전부 신규**다.

### 6.1 대시 잔상(Afterimage)

| 요소 | 사양 |
| --- | --- |
| 잔상 수 | 3장, 0.06초 간격 |
| 구현 | 캐릭터 전신 복제는 무겁다 → **몸통·머리 2파트만** 반투명 복제(Transparency 0.55, 0.15초 후 소멸). 8인 × 3장 = 24파트 상한 |
| 색 | `theme` 색을 살짝 섞은 단색(초기에는 `Color3.new(1,1,1)`) |
| 바닥 먼지 | 출발점에 `ParticleEmitter` 0.1초 버스트 1회 + 바닥 흰 링(직경 5) 0.2초 |
| 윈드 링 | 대시 방향으로 얇은 원환 1장, 스케일 0.6→1.8로 확장 |

### 6.2 가드 실드 — TSB의 큐브 문법 채택 (신규)

| 상태 | 연출 |
| --- | --- |
| 가드 시작 | 캐릭터 중심에 **반투명 큐브**(`MeshPart` 큐브 1장 + `SurfaceAppearance` 없이 `Transparency 0.5`, 와이어프레임 느낌은 `SelectionBox` 대신 얇은 `Part` 12개 엣지) + 머리 위 흰 원환. 0.25초 팝인 |
| 가드 유지 | 큐브 미세 회전(초당 30°), 가드 중 이동속도 60%는 기존 규칙 유지 |
| 일반 가드 | 큐브 표면 흰 플래시 + 금속성 "쨍" 1회, 공격자 팔 튕김 애니 0.2초 |
| **퍼펙트 블록** | ①히트스톱 0.08초 ②큐브가 **8조각으로 분해**(각 0.05~0.2 stud 큐브, 회전+낙하) ③화면 가장자리 청백 비네트 0.25초 ④저역 "웅" + 고역 "찡" 동시 ⑤시전자 머리 위 "PERFECT" 캡션 |
| 가드 브레이크 | 큐브가 **한 번에 산산조각**(16조각, 속도 30) + 카메라 쉐이크 0.6 + 붉은 비네트 |

근거: V6 55·85초의 흰 큐브/원환/큐브 파편화가 정확히 이 구조다.

### 6.3 카운터(가드 직후 반격)

- 퍼펙트 블록 후 **0.35초 반격 윈도**: 그 안에 공격하면 대미지 ×1.5, 4타 피니시 취급(임팩트 프레임 + 서브 저역).
- HUD: 반격 윈도 동안 화면 하단에 얇은 청백 게이지(0.35초간 감소).

---

## 7. C. 일반 스킬 구조 & 15키트 공통 아키텍처

### 7.1 스킬 1회의 표준 타임라인 (총 0.95~1.3초)

| 단계 | 시간 | 연출 | 판정 |
| --- | --- | --- | --- |
| T1 선딜 | 0.30~0.45s | 시전자 발밑 오라 링 + 포즈 고정(애니 1회) + 작은 색 파티클 | 없음(선입력 가능) |
| T2 발동 | 0.10~0.20s | 궤적 생성(아크/빔/구체), 카메라 FOV +3, 스킬명 캡션 | 서버 판정 1회(범위·방향) |
| T3 명중 | 0.15s | 피격자 스파크·넉백·링, 지형 파편 6~20개 | 대미지/코인 강탈 |
| T4 후딜 | 0.25~0.35s | 잔해 지속, 시전자 복귀 | 이동 가능 |

T1 동안 피격되면 **스킬 취소**(경직) — TSB의 "선딜을 읽고 끊는" 재미를 살린다. *(제안: 현재 서버가 선딜 중 피격을 어떻게 처리하는지 먼저 확인하고, 없으면 `CombatService` 판정에 취소 플래그만 추가한다.)*

### 7.2 KitSpec 스키마 (현행 구조 + 연출 필드만 추가)

`KitTable.lua`는 이미 `id/name/short/swingStyle/rarity/color/accent/m1/skill/ult/prop` 구조다. 새 구조를 만들지 말고 **연출 키만 덧붙인다**(아래 `+` 표시).

```lua
thunder_flash = {
    id = "thunder_flash",
    name = "THUNDER FLASH",
    short = "VOLT",
    swingStyle = "slash",
    rarity = "rare",
    color = Color3.fromRGB(255, 224, 56),
    accent = Color3.fromRGB(240, 248, 255),
    m1 = { range = 8.0, dmg = { 6, 6, 7, 11 }, knock = 54 },
    skill = {
        name = "BOLT DRAW", archetype = "dash_slash",
        range = 28, damage = 22, cd = 7.5, guardBreak = false,
        width = 4, knock = 40, windup = 0.20,
        + preset = "line", + caption = "BOLT DRAW", + sfx = { "wind", "crack" },
    },
    ult = {
        name = "SEVENFOLD FLASH", type = "grab",
        range = 14, damage = 54, duration = 2.4, impactTime = 2.05, knock = 76,
        beats = { 0.7, 1.9 },
        + cutscene = "cs_volt", + cards = { "card_slash", "caption" },
        + sfx = { "charge_low", "cut_in", "sub_hit", "tail" },
    },
    prop = { name = "VoltBlade", size = { 0.35, 0.35, 4.6 }, color = Color3.fromRGB(240, 248, 255) },
}
```

- 서버는 `shape`·`range`·`cooldown`만 읽어 판정하고, 클라는 `theme`·`trail`·`caption`만 읽어 그린다.
- **키트 교체(30초 자동 롤) 시 반드시 `SlotService`가 이전 키트의 트레일·오라·Trail 인스턴스를 회수**한다. 안 하면 30초마다 인스턴스가 누적된다.

### 7.3 15키트 목록 (현재 5 + 추가 10)

이미 `KitTable`에 5키트가 있다(등급별 1개). **그 5개는 이름·컨셉을 유지**하고, 나머지 10개를 같은 작명 규칙(영문 2단어, 동작 모티프)으로 채운다. 애니·캐릭터 고유명은 쓰지 않는다.

| 등급 | 코드명 | 상태 | 모티프 | 주 색 | M1 | 스킬 | 궁 컷씬 후크 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Common | `ELASTIC BRAWLER` | **기존** | 고무 팔 연타 | 형광 초록 | 팔 스냅 | WHIP SHOT(투사체) | COLOSSAL BARRAGE(그랩) — 항공 샷 + 수렴 스피드라인 |
| Common | `IRON WALL` | 신규 | 방패·반격 | 강철청 | 둔기 | 전방 방패 밀치기 | 성벽 방출 — 초저각 + 백색 과노출 |
| Common | `STONE FIST` | 신규 | 중량 주먹 | 회갈색 | 느린 강타 | 지면 균열 | 낙하 붕괴 — 탑다운 + 균열 |
| Uncommon | `NITRO STRIKER` | **기존** | 돌진 폭발 | 주황 | 잽→훅 | JET DETONATION(대시 폭발) | VORTEX DETONATOR — 붓글씨 카드 + 오렌지 링 |
| Uncommon | `FROST FANG` | 신규 | 얼음 송곳니 | 옅은 청 | 할퀴기 | 얼음 창 3연 | 빙결 참격 — 유리 파편 인서트 |
| Uncommon | `GALE EDGE` | 신규 | 바람 검 | 하늘 | 검격 | 회오리 참격 | 진공 베기 — 흑백 프리즈 + 수렴 스트릭 |
| Rare | `THUNDER FLASH` | **기존** | 전격 검 | 보라·흰색 | 검 | BOLT DRAW(대시 참격) | SEVENFOLD FLASH — 크로스 플레어 |
| Rare | `TIDE CALLER` | 신규 | 물결 | 청록 | 유체 타격 | 물 채찍 | 해일 — 수직 낙하 샷 |
| Rare | `GRAVE WEIGHT` | 신규 | 중력 | 남보라 | 무거운 주먹 | 중력장 | 중력 붕괴 — 다중 원환 + 회색 연기 |
| Epic | `RIPCORD FIEND` | **기존** | 사슬·톱 | 회청 | 톱 | RIPCORD HOOK(끌어오기) | OVERREV SHREDDER — 초근접 톱 인서트 |
| Epic | `VOID SEAM` | 신규 | 공간 절단 | 자주 | 단검 | 순간 이동 참격 | 공간 절단 — 검은 배경 + 흰 직선 |
| Epic | `ECHO DRUM` | 신규 | 소리·진동 | 회백 | 음파 주먹 | 충격파 | 공명 붕괴 — 원환 3중 확산 |
| Mythic | `HORIZON SAGE` | **기존** | 원거리 광선 | 진홍·보라 | 장타 | CRIMSON REPULSE(투사체) | VIOLET SINGULARITY(빔) — 별하늘 + 림라이트 |
| Mythic | `SUN VERDICT` | 신규 | 빛·심판 | 금색 | 광선 타격 | 빛의 창 | 심판 광선 — 4점 별 플레어 |
| Mythic | `STARFALL` | 신규 | 별·운석 | 남색 | 운석 주먹 | 유성 3발 | 별하늘 낙하 — 별 배경 + 낙하 궤적 |

> 컷씬 후크는 §8.4의 3비트(인서트 → 공간 샷 → 피니시)에 그대로 대입된다. 새 컷씬을 만들 때 카메라 코드를 쓰지 않고 `CutsceneTable` 행만 추가하는 것이 목표다.

### 7.4 15키트를 위한 공통 연출 프리셋

키트마다 새 코드를 쓰지 않도록 **6가지 궤적 프리셋**만 만든다.

| 프리셋 | 모양 | 파라미터 |
| --- | --- | --- |
| `arc` | 초승달 참격 | 반지름, 두께, 회전각, 잔상 수 |
| `line` | 직선 빔/돌진 | 길이, 폭, 발광 세기 |
| `ring` | 지면 원환 | 반지름, 확장 속도, 두께 |
| `burst` | 구체 폭발 | 반지름, 파편 수, 색 |
| `column` | 수직 기둥 | 높이, 두께, 상승 속도 |
| `orbital` | 회전 궤도(도메인형) | 개수, 반지름, 회전 속도 |

15키트 = 6프리셋 × 색/사운드/캡션 교체. 이게 Step 2의 핵심 절약 포인트다.

---

## 8. D. 궁극기 전용 컷씬

> **현재 상태:** `Cutscene.lua`가 이미 3비트·레터박스 0.10·`restore()`·서버 `abort` 신호·시전자/피격자 한정 카메라를 구현했다. 이 절은 그 위에 **①풀스크린 카드 ②사운드 ③데이터화(CutsceneTable) ④비트 시트 표준**을 얹는 설계다.
> **레터박스 참고:** TSB 표본에서는 상·하 검은 바가 관측되지 않았는데, 우리 `Cutscene.lua`는 이미 `LETTERBOX 0.10`을 쓴다. TSB에 없다는 사실이 우리 선택을 금하지는 않지만, "TSB 그대로"라는 명분은 약하므로 **0.06~0.10 중 무엇이 모바일에서 덜 답답한지 Step 1.5 리뷰에서 프레임 비교로 정한다**.
>
> §8.5 체크리스트 대조: **1(타임아웃 `duration+0.5`)·3(사망 abort)·6(중복 방지 `runs`)은 코드로 확인됨**. 2(리스폰)·4(매치 페이즈)는 서버 abort 신호 경로를 확인해야 하고, **8(프레임 드랍)·9(HUD 페이드)·10(배경음 ducking)은 미구현**이다.

### 8.1 누가 무엇을 보는가 (가장 중요한 결정)

8인 자유 난전에서 전원에게 2초 컷씬을 재생하면 조작감이 끊긴다. TSB 커뮤니티에는 "컷씬이 너무 많아졌다"는 비판 영상이 있을 정도다(`Is The Strongest Battlegrounds Becoming Cutscene SLOP?`, 2026-12 시점 13.8만 회). 같은 실수를 반복하지 않도록 **시야 정책을 먼저 정한다**.

| 대상 | 보이는 것 | 길이 |
| --- | --- | --- |
| 시전자 | **풀 컷씬**(카메라 트윈 + 카드 + 사운드) | 1.6~2.0s |
| 피격자(주 타깃) | 0.45s 축약형(백색 폭발 + 캡션 + 히트스톱) | 0.45s |
| 60 stud 이내 관전자 | 0.30s 임팩트 인서트(화면 가장자리 플래시 + 캡션) | 0.30s |
| 그 외 | 아무것도 없음(월드 이펙트만) | - |

시전자도 **입력 잠금 1.2초**를 넘기지 않는다. 궁은 매치당 1회(8인 모드)이므로 길게 만들어도 되지만, "길다"는 인상이 남으면 이후 매치에서 궁을 안 쓴다.

### 8.2 컷씬 상태 머신

```
IDLE ──ult:begin──▶ PRE(암전·카메라 잠금) ──▶ BEATS(비트 순차 재생) ──▶ PUNCH(타격 임팩트)
                                                                    └──▶ OUT(카메라 복구)
                                    ↑ 오류·사망·매치 종료·타임아웃 ──▶ ABORT(즉시 복구)
```

- 모든 전이는 `token`으로 검사한다. 새 컷씬이 시작되면 이전 token은 무효.
- `ABORT` 경로를 **정상 경로와 똑같은 복구 함수**로 통일해서, 어떤 이유로 끝나도 카메라·입력·HUD가 원상복구된다.

### 8.3 CutsceneTable 스키마 (15컷씬 데이터화)

```lua
-- CutsceneTable.lua (요지)
CutsceneTable.cs_ember = {
    duration = 1.85,
    camera = {
        { t = 0.00, mode = "freeze", fov = 70 },                       -- 암전 + 카메라 고정
        { t = 0.12, mode = "orbit",  center = "victim", radius = 9,
          height = 2.2, sweep = 120, ease = "QuadOut" },               -- 피격자 주위 반원 궤도
        { t = 0.75, mode = "low",    offset = {0, 0.6, -4}, look = "attacker" }, -- 초저각
        { t = 1.35, mode = "overhead", height = 28, tilt = -80 },      -- 항공 샷
    },
    cards = {
        { t = 0.05, id = "card_kanji_fire", hold = 0.30 },             -- 풀스크린 붓글씨
        { t = 0.80, id = "caption", text = "SCORCHED EARTH" },         -- 하단 캡션
    },
    flashes = {
        { t = 1.30, color = "white", strength = 1.0, hold = 0.10 },   -- 과노출
    },
    lightning = { { t = 0.00, value = 0 }, { t = 0.10, value = 0.65 } }, -- Lighting 밝기
    audio = { "charge_low", "cut_in", "sub_hit", "tail" },
    punchAt = 1.34,        -- 실제 판정·피해가 적용되는 시점(서버가 브로드캐스트)
}
```

- 컷씬은 **데이터**다. 15개를 코드로 쓰지 않고 이 표에 쌓는다. 새 궁은 표 한 덩어리 추가로 끝난다.
- `punchAt`이 중요하다. 시각적 피니시와 실제 대미지가 어긋나면 플레이어는 "맞았는데 안 맞았다"고 느낀다.

### 8.4 카메라 트윈 구현

```lua
-- Cutscene.lua (요지)
local saved = { type = cam.CameraType, cframe = cam.CFrame, fov = cam.FieldOfView }
cam.CameraType = Enum.CameraType.Scriptable

local function applyShot(shot)
    if shot.mode == "orbit" then
        local center = targetPos(shot.center)
        local angle = math.rad(shot.sweep) * progress
        local pos = center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * shot.radius
                   + Vector3.new(0, shot.height, 0)
        tweenCam(pos, center, shot.t)
    elseif shot.mode == "overhead" then
        tweenCam(targetPos("victim") + Vector3.new(0, shot.height, 0), targetPos("victim"), shot.t)
    end
    -- low / freeze / punch 모드도 같은 방식
end

local function restore()
    cam.CameraType = saved.type
    cam.CFrame = saved.cframe
    cam.FieldOfView = saved.fov
    inputLocked = false
    hud:SetVisible(true)
end
```

- `CameraType`은 **반드시 원래 값으로** 되돌린다(플레이어가 Shift Lock/1인칭을 쓰던 상태 포함).
- `Humanoid.CameraOffset`을 쓰는 경우(1인칭)도 저장/복구 대상.
- 트윈은 `TweenService` + `RunService.RenderStepped` 보간 중 하나로 통일한다(섞으면 덜컥거림).

### 8.5 안전장치 체크리스트 (구현 시 필수)

| # | 장치 | 구현 |
| --- | --- | --- |
| 1 | 하드 타임아웃 | `task.delay(duration + 1.0, function() if token == mine then abort() end end)` |
| 2 | 캐릭터 교체 | `player.CharacterAdded` 연결 → 즉시 abort |
| 3 | 사망 | `Humanoid.Died` → abort |
| 4 | 매치 페이즈 변경 | `MatchService` 페이즈 이벤트 → abort |
| 5 | 컷씬 중 이탈 | `PlayerRemoving` → abort(다른 플레이어 컷씬은 유지) |
| 6 | 중복 시작 | 클라당 동시 1개. 새 요청 오면 기존 abort 후 시작 |
| 7 | 오류 | 모든 비트를 `pcall`로 감싸고, 실패 시에도 `restore()` 호출 |
| 8 | 프레임 드랍 | `RenderStepped` delta > 0.1s가 2회 연속 → 남은 인서트 컷 스킵(카메라만 유지) |
| 9 | HUD | 컷씬 동안 HUD 페이드 아웃(0.15s), 복구 시 페이드 인 |
| 10 | 사운드 | 컷씬 중 배경음 ducking(-8 dB), 종료 후 복구 |

### 8.6 컷씬 비트 시트 3종 (V1·V2 관측 문법을 그대로 조합)

**① 화염계 `cs_ember` (1.85s)**

| t | 화면 | 사운드 |
| --- | --- | --- |
| 0.00 | 암전, 시전자 손 초근접 | `charge_low` (0.35s 상승) |
| 0.10 | 붓글씨 카드 「炎」(0.30s) | `cut_in` (짧은 금속성) |
| 0.45 | 피격자 주위 반원 궤도 카메라 | 무음(정적) |
| 0.80 | 하단 캡션 "SCORCHED EARTH" | 저역 지속 |
| 1.30 | 백색 과노출 + 화면 흔들림 | `sub_hit` + 고역 크랙 |
| 1.60 | 잔해·연기 유지, 카메라 복귀 | `tail` |

**② 검격계 `cs_gale` (1.70s)**

| t | 화면 |
| --- | --- |
| 0.00 | 흑백 프리즈 + 검끝 클로즈업 |
| 0.18 | 항공(탑다운) 샷, 수렴하는 흰 스피드라인 |
| 0.70 | 초승달 아크가 화면을 가로지름(잔상 3겹) |
| 1.10 | 흰 링 3중 확산 |
| 1.40 | 카메라 복귀 + 잔해 지속 |

**③ 중력계 `cs_grave` (2.00s)**

| t | 화면 |
| --- | --- |
| 0.00 | 암전 + 지면 균열 발광 |
| 0.25 | 탑다운, 맵 전체가 보이고 파편이 위로 뜸 |
| 0.85 | 시전자 초저각(아래에서 올려다봄) |
| 1.35 | 낙하 충격, 다중 원환 + 회색 연기 |
| 1.75 | 복귀 |

> 15종 전부 이 3비트 구조(인서트 → 공간 샷 → 피니시)를 유지한다. 컷씬마다 다른 건 **색·모양·카드 이미지·사운드**뿐이다.

---

## 9. E. SLOTBRAWL V2 적용 로드맵 (격차 기준)

### 9.1 전체 순서

```
Step 1   [완료, d3ce657] 자유 난전 · 30초 3슬롯 · 5키트 · 3비트 궁 컷씬 · 타격감 1차
Step 1.5 [이 계획의 본체] 격차 5개 보강 — 사운드 · 임팩트 프레임 · 잔상/실드 · 4타 · 캡션
Step 2   10키트 + 10컷씬 추가, 컷씬 데이터화(CutsceneTable), 카드 PNG/사운드 매핑
Step 3   로비 텔레포트 · 8인 자동 매칭 · 8인 모드 궁 1회 제한 UI
```

### 9.2 Step 1.5 — 격차별 작업 (T3 Code 스레드 단위)

| 스레드 | 격차 | 표면 | 산출물 | 수용 기준 |
| --- | --- | --- | --- | --- |
| S1.5-1 | G1 사운드 | Claude Code | `Controllers/Fx/Audio.lua`, `Config.Fx.Audio` (SoundId 표), `Fx.lua`·`Cutscene.lua` 호출 4곳 | SoundId가 빈 문자열이면 조용히 스킵, 오류 0. 재생은 `PlayLocalSound`만(서버 사운드 0) |
| S1.5-2 | G2 임팩트 프레임 | Claude Code | `Controllers/Fx/ImpactFrame.lua`, `Config.Fx.ImpactFrameHold` | PNG 없이 절차적 폴백 동작, 4타/궁 피니시에서만 발동, 0.066s 후 원복 |
| S1.5-3 | G3 잔상·실드 | Claude Code | `Controllers/Fx/Afterimage.lua` (대시 잔상 3장, 가드 큐브+원환, 퍼블록 8조각) | 파트 상한 준수(`Config.Fx.MaxDebrisParts` 공유), 8인 동시 가드 시 상한 초과 0 |
| S1.5-4 | G4 4타 | Claude Code | `CombatService` 페이로드 `hitIndex`, `Config.Combat.ComboHits=4`, `Config.Fx` 타별 매핑 | 4타째에만 다운·`ult` FOV, 코인 강탈 규칙 불변 |
| S1.5-5 | G6 캡션 | Claude Code | `Fx.say` 대신 하단 캡션 컴포넌트(스킬명·궁명), `KitTable[*].skill.caption` | 캡션은 0.9s 후 자동 소멸, HUD 겹침 0(클라 검사 통과) |
| S1.5-6 | G7 검사 | Claude Code | `tools/sim/run_fx.py` (신규) | 예산·복구·4타 매핑 검사 최소 12개 |
| S1.5-7 | 리뷰 | Gemini 4 Neon | 블라인드 비교(TSB 프레임 3장 vs 캡처 3장) | 지적 5개 이하 |

### 9.3 Neon → Claude Code 지시서 문구 (그대로 붙여넣기)

**S1.5-1 (사운드 레이어) 지시서**

```
SLOTBRAWL V2에 타격 사운드 레이어를 넣는다. 기준 문서: docs/tsb-vfx-sfx-cutscene-plan.md §5.4, §3.2(G1).

[수정 허용]
- src/ReplicatedStorage/Shared/Config.lua — Config.Fx.Audio 키 추가만
- src/StarterPlayer/StarterPlayerScripts/Controllers/Fx/Audio.lua (신규)
- src/StarterPlayer/StarterPlayerScripts/Controllers/Fx.lua — hit/swing/block/perfect/dash/skill/ult 분기에 재생 호출만 추가
- src/StarterPlayer/StarterPlayerScripts/Controllers/Cutscene.lua — 비트별 큐 재생 + 배경음 ducking

[수정 금지]
- 서버 판정 파일 전체(CombatService/FfaService/Roster), SpinTable.lua, KitTable의 확률·수치
- Config.Fx의 기존 키 값(추가만)

[수용 기준]
1. Config.Fx.Audio의 모든 SoundId가 ""여도 게임이 정상 동작(오류·경고 0).
2. 재생은 SoundService:PlayLocalSound만 사용, 서버에서 Sound를 만들지 않는다.
3. 같은 큐 0.05초 내 중복 재생 시 1회만(스로틀).
4. A~E 레이어(Transient/Body/Sub/Tail/Whoosh)가 hit tier·4타·퍼블록에 매핑되어 있다.
5. 컷씬 중 비배경음 -8dB ducking, restore()에서 원복.
6. 기존 4종 검사 전부 통과.
```

**S1.5-2 (임팩트 프레임) 지시서**

```
4타 피니시와 궁 피니시에 임팩트 프레임을 넣는다. 기준: 문서 §5.3.

[필수]
- ColorCorrectionEffect는 Lighting에 붙였다가 반드시 Destroy(중복 누적 금지)
- PNG 자산이 없으면 흰 프레임 + 방사 프레임 8장 + BlurEffect로 폴백
- 노출 0.066초(2프레임), 4타/궁에서만
- 히트스톱과 같은 프레임에 시작(체감상 "멈춤+번쩍"이 동시)

[수용 기준] 연속 20회 발동 후 Lighting에 ColorCorrectionEffect 잔여 0, HUD 프레임 잔여 0.
```

### 9.4 Step 2 — 10키트 + 10컷씬

| 순서 | 작업 | 비고 |
| --- | --- | --- |
| 1 | 6프리셋(`arc/line/ring/burst/column/orbital`) 모듈화 | 15키트의 공통 뼈대 |
| 2 | `KitTable` 10행 추가 (현재 5 → 15) | 등급별 3키트 균형 |
| 3 | `Cutscene.SHOTS` 하드코딩 → `CutsceneTable.lua` 데이터로 이동 | 15컷씬 3비트 유지 |
| 4 | 카드 이미지 5~7장 제작(붓글씨/문양/균열) | 없으면 폴백 유지 |
| 5 | 사운드 20~28개 매핑 | A~E 레이어 × 계열 |
| 6 | 키트 교체 회수 테스트 | 30초 롤 10회 후 인스턴스 증가 0 |

### 9.5 Step 3 — 로비·매칭

- 로비 탭 → `TeleportService` 예약 서버, 8인 자동 매칭
- 8인 모드 궁 1회 제한: HUD에 궁 아이콘 + 남은 횟수(0/1)
- 매치 종료 시 `SlotService`/컷씬 상태 초기화

### 9.6 검증 확장 (기존 4종 + 신규)

| 검사 | 파일 | 확인 |
| --- | --- | --- |
| 연출 예산 | `tools/sim/run_fx.py` (신규) | 8인 동시 타격 100회 후 debris/dust/spark 카운터 상한 이하 |
| 컷씬 복구 | `tools/sim/run_fx.py` | 정상/abort/사망/타임아웃 4경로에서 `restores` 증가·카메라 Custom 복귀 |
| 사운드 무해성 | `tools/sim/run_fx.py` | SoundId 전부 빈 값 상태로 1000프레임 실행, 오류 0 |
| 페이로드 스키마 | `tools/check_lua.py` 확장 | `hit`에 `hitIndex` 필수, `v` 버전 검사 |
| 캡션/HUD 겹침 | `tools/sim/run_client.py` 확장 | 캡션 사각형이 슬롯 바·핫바와 교차 0 |

## 10. 50+편 확대 조사 추가 발견 (놓친 연출·테크·캐릭터별 문법)

> **근거:** `docs/research/tsb-50plus-videos.md` — 국내·해외 **65편**(한국어 22 · 영어/글로벌 43), 설명문 59편, 유튜브 챕터 20편 **236개**, 그중 **10편 26프레임 직접 재생·관측**. 기존 7편(V1~V7)과 **중복 0편**. 아래에서 "프레임"은 실제 캡처, "챕터"는 제작자가 유튜브에 넣은 구획, "설명"은 영상 설명문을 뜻한다. 캡처본: `docs/research/frames/`.

### 10.0 이번 조사로 계획이 달라지는 지점 (5줄)

1. **피니셔(finisher)는 컷씬이 아니다.** 프레임 4종 모두 2인 그랩 + 파편 + 연기로 1~2초에 끝난다. 지금 계획에는 피니셔 개념 자체가 없어서, 4타 피니시를 "임팩트 프레임 + 크레이터"로만 설계한 상태다(§5.1). **4타와 별개로 '피니셔' 한 층이 더 있다.**
2. **궁은 '버서크 모드'다.** 프레임에서 스킬바가 통째로 교체되는 것을 확인했다(타츠마키 18:05→18:12). 컷신은 그 **진입 1회**에만 붙는다. 그래서 "미니 컷신(스킬)"과 "각성 컷신(궁)"을 나눠야 한다(10.4).
3. **벽 콤보·다운슬램 피니셔·래그돌 캔슬** — 기존 7편이 못 본 테크 3종이 챕터·프레임·영상 15편으로 확인됐다(10.3, 10.5, 10.6).
4. **임팩트 프레임은 2계열**이고, 그중 3D 계열은 **PNG 자산 없이** 재현 가능하다(10.7). 카드 PNG 업로드가 막혔을 때의 폴백 품질을 올릴 수 있다.
5. **컷신은 캐릭터 쌍(X X Y)으로도 발생한다**(10.8). 우리 `CutsceneTable`은 1인 기준이라 쌍 조건 필드가 필요하다.

### 10.1 캐릭터는 4층이다 — KitSpec에 `passive`·`finisher`·`ultMode`가 빠져 있다

`KJ FREE! … FULL SHOWCASE with RTX`(Death Skeleton, 25:27)의 챕터 **35개**는 캐릭터마다 같은 순서를 반복한다.

```
0:00 KJ → 0:45 KJ finishers → 0:58 KJ ultimate
3:52 The Strongest Hero → 4:17 … finishers → 4:31 … ultimate
… 11명에게서 예외 없이 반복 …
24:09 Downslam finishers   ← 캐릭터가 아니라 '동작' 단위
```

| 층 | TSB 근거 | SLOTBRAWL 현재 | 이 계획의 제안 |
| --- | --- | --- | --- |
| 무브셋(평타·스킬 4개) | 챕터 13개(캐릭터별), 프레임 스킬바 4칸 | `KitTable.skill` 있음 | 유지 |
| **피니셔** | 챕터 `… finishers`, 프레임 4장(10.2) | **없음** | `finisher = { name, range, duration, variant }` 추가 |
| **궁 + 모드** | 챕터 `ultimate`, 스킬바 교체 프레임 | `ult`(컷씬) 있음 | `ult.mode = { gaugeLabel, skills = {…4}, auraColor }` 추가 |
| **패시브** | `Every PASSIVE in TSB` 13종(챕터) | **없음** | `passive = { id, text }` — **표시부터** (판정은 Step 2 이후) |

- 구현 원칙은 §7.2와 같다. **새 구조를 만들지 않고 `KitTable.lua`에 필드만 덧붙인다.** 서버는 여전히 `skill`/`ult`의 판정 값만 읽고, `finisher`·`passive`는 클라 표현부터 붙인다.
- `passive`는 텍스트 배지 + 이펙트 1종으로 시작한다(예: "체력 30% 이하에서 오라"). 판정을 넣는 순간 `CombatService`가 커지므로 Step 2로 미룬다.
- **이름 작명 규칙은 TSB 내부 호칭에서 가져온다**: `Wild Psychic` · `Blade Master` · `Tech Prodigy` · `Undying Hero`처럼 **"능력/정체 2단어"**. 고유명 없이 캐릭터성이 읽힌다(§11.2 저작권 선과 같은 이유).

### 10.2 피니셔는 컷씬이 아니라 '그랩 연출'이다 — 가장 큰 오해

프레임 4종(전부 실제 캡처):

| 캐릭터 | 프레임 | 구도 | 보이는 요소 |
| --- | --- | --- | --- |
| 수이류(Martial Artist) | `tsb-new-suiryu-finisher-1952` | 피격자 위에 올라탄 측면 근접 | 주황 큐브 파편 비산 · 검은 연기 1덩어리 · 게이지 `DRAGON'S DESCENT` |
| 동제(Tech Prodigy) | `tsb-new-child-emperor-2230` | 정면, 시전자 작게 | **검은 연기 기둥** · 회색 파편 · 스킬바 4칸 |
| 타츠마키(Wild Psychic) | `tsb-fin2026-tatsumaki-219` | 측면 중거리 | 피격자 **붉은 실루엣 플래시** · 초록 아우라 · 방사형 각진 파편 · 스킬1에 `VARIANT`, 스킬4에 `USE TWICE` 표기 |
| KJ | `tsb-fin2026-kj-046` | 정면 중거리 | 중앙 **흰 섬광** · **호를 그리는 연기 궤적** · 뒤쪽 벽 구조물 |

공통점 5개: ①**컷 없음**(카메라가 한 번도 안 끊긴다) ②**레터박스 없음** ③**스킬명 캡션 없음** ④파편은 각진 회색/주황 큐브 6~12개 ⑤검은 연기 1덩어리 또는 흰 섬광 1회. 길이는 프레임 간격으로만 추정할 수 있어 **단정하지 않지만**, 4분에 11종을 담는 편집(10.3)과 합치면 **1~2초**가 합리적이다.

**설계 제안 — `finisher` 블록 (새 시스템 아님)**

| 파라미터 | 제안값 | 어디에 |
| --- | --- | --- |
| 지속 | 1.2s (관측 근거상 1~2초) | `KitTable.finisher.duration` |
| 카메라 | 현재 추적 카메라 유지 + 4~6 stud 푸시인 + 3° 기울임, `Cutscene.lua` **사용 안 함** | `Fx`에 `FinishCam` 소함수 |
| 파편/연기/섬광 | 각진 파편 8 · 검은 연기 1 · 흰 섬광 1 | 기존 `Fx` 파트 풀 재사용 |
| 발동 | 4타 다운 상태 + 대상 HP 25% 이하 | `CombatService` **페이로드 필드만**(`finisher=true`) |
| 캡션 | 없음 | — |

→ 지금 계획(§5.1)의 "4타 = 임팩트 프레임 + 크레이터 + 다운"은 유지하고, **피니셔를 그 위에 한 층 더** 얹는다. 4타는 콤보 마무리, 피니셔는 **킬 확정 연출**이다. 둘을 같은 것으로 취급하면 매 4타마다 킬 연출이 터져 "컷신 slop"과 같은 피로가 온다.

### 10.3 다운슬램 피니셔 = 지면 크레이터 (별도 챕터가 증거)

- 챕터 `24:09 Downslam finishers`(Death Skeleton) — 피니셔가 캐릭터당 1개가 아니라 **발동 경로별 변형**으로 존재한다.
- 프레임 `tsb-new-downslam-finisher-2412`: 사이타마가 눌러찍은 자리의 **지면이 각진 크레이터 조각으로 갈라져** 있고, 카메라는 근접·기울임. 스킬바는 `SERIOUS MODE`, 4번 스킬이 `Uppercut`.
- 즉 다운슬램(공중에서 내려찍기)으로 끝내면 **크레이터형 피니셔**, 그냥 잡으면 **그랩형 피니셔**(10.2)로 갈린다.

**SLOTBRAWL 반영:** `Config.Fx`의 기존 크레이터 함수를 그대로 쓰고, 각진 조각 8~12개를 `MaxDebrisParts 40` 안에서 돌린다. 동시 발동 제한(같은 팀 1회/2초)을 `Fx` 카운터로 건다. 파편 상한은 **올리지 않는다**(§4.4 원칙).

### 10.4 궁은 '버서크 모드'다 — 미니 컷신과 각성 컷신을 나눈다

타츠마키 프레임 3장이 전환을 그대로 보여준다.

| 시점 | 프레임 | 스킬바 | 상태 |
| --- | --- | --- | --- |
| 18:05 | `tsb-new-tatsumaki-ult-1805` | Crushing Pull / Windstorm Fury / Skewer Cutters / Explosive Push | 게이지 `BERSERK 0` |
| 18:12 | `tsb-new-tatsumaki-ult-1812` | **Cosmic Strike / Psychic Rocket / Terrible Tornado / Sky Shatter** | 초록 화염 **오라** |
| 18:20 | `tsb-new-tatsumaki-ult-1820` | 동일(교체 유지) | 카메라 대폭 상승 + 거대 판형 잔해 + 주황 충격 링 |

→ 궁을 쓰면 **①오라 ②스킬 4개 교체 ③게이지 0에서 재축적**. 컷신은 ②로 넘어가는 순간 1회.

> 아래 표의 **길이 값은 관측이 아니라 이 계획의 제안값**이다(프레임 간격으로 프레임 단위 길이를 잴 수 없다 — §11.1).

| 구분 | 미니 컷신 | 각성 컷신 |
| --- | --- | --- |
| 길이 | 0.5~0.9초 | 1.5~2.2초 (현행 §8.2 유지) |
| 컷 수 | 1 (추적 카메라 유지) | 3비트 (Scriptable) |
| 보여주는 것 | **스킬 1회의 결과** (궤적·명중·캡션) | **상태 전환** (오라·스킬바·눈/손 인서트) |
| TSB 근거 | 스킬명 캡션 `PUMPED UP` 프레임(`tsb-impactall-128`), V1 캡션 | 타츠마키 각성 프레임, V1 붓글씨 「死」 카드 |
| 우리 구현 | 기존 `skill_fx` + `caption` + FOV 펀치 | `CutsceneTable` 행 |

**이 구분이 G2(임팩트 프레임 없음)와 G6(스킬 캡션 없음)를 한 번에 메운다.** 스킬 캐스팅마다 0.066초 카드 1장 + 캡션 0.9초면 TSB 체감의 상당 부분이 온다(캡션은 이미 `Config.Fx.Caption.Life 0.9` 제안값이 있다).

**주의:** 스킬 4개를 교체하려면 `SlotService`의 30초 자동 롤과 충돌한다. 궁 모드 중에는 롤을 **궁 종료 후로 지연**한다(§11.4의 컷씬-롤 충돌과 같은 규칙).

### 10.5 벽 콤보(Wall Combo) — 맵 지오메트리가 전투 문법이다

프레임 2장:

- `tsb-wallcombo-020`(가강전 벽콤 모음 0:20): **흰 박스 벽**에 몰린 피격자가 **붉은 플래시**로 물들고 데미지 숫자 `43 / 44 / 74%`가 뜬다. 초록 참격 아크 + **연청색 잔상**. 카메라 낮게.
- `tsb-wallcombo-062`(1:02): 수이류가 **벽 코너**에서 연속 타격. 카메라 뒤로 빠짐.

영상 근거 4편: `가강전 벽콤 모음` · `모든 벽콤보 알려드립니다`(68초) · `모든 캐릭터 벽 콤보`(107초) · `Tech Prodigy 100% Wall Combo`. `Wrappium`의 타츠마키 가이드 설명에도 `Atomic Samurai Wall Combo and Gojo Wall Combo`가 언급된다 → **캐릭터별 벽콤이 따로 존재**한다. `Tech Prodigy 100% Wall Combo` 설명은 "4번째 M1과 대시 대신 트리니티 티어" 식으로 **입력 순서**를 적는다.

**SLOTBRAWL 반영(판정 변경 없이):**
1. 아레나에 **명시적 벽 콜라이더** 4~6개를 둔다. (현재 맵에 벽이 있는지는 코드 확인 필요 — 이 문서에서는 **미확인**.)
2. 벽 4 stud 이내에서 명중하면 페이로드에 `wallPin=true` → 카메라 각도 낮게, 참격 아크 색 진하게, 잔상 2장 추가. **데미지·넉백 변경 없음**(서버 무변경).
3. 벽 근처 4타 피니시는 크레이터 대신 **벽 균열 데칼**(파트 1개).
→ "벽을 등지면 죽는다"는 문법이 생기고, 이는 맵 디자인(벽 배치)만으로 난이도 조절이 된다.

### 10.6 래그돌 캔슬·백대시 캔슬·대시 테크 — '취소'가 아니라 '회복 창'으로

테크 영상 **15편**이 이번 표본에 들어왔다(목록: `docs/research/tsb-50plus-videos.md` §3의 category `tech`).

| 영상 | 무엇을 가르치나 |
| --- | --- |
| `BACKDASH CANCEL + RAGDOLL CANCEL TUTORIAL`(doopyGlop, 1:35) | 백대시 캔슬, 래그돌 캔슬 — 프레임 `tsb-ragdoll-030`에서 제작자 자막 "…if you dont ragdoll cancel close or around your enemy, you will be punished" |
| `How To RagDoll Cancel Tech`(aeryss, 0:57) | 래그돌 캔슬 단독 |
| `How To Be a GOD At Dashing`(Ehren, 11:35) | 대시 전투 8개 챕터(예측·고급 대시·방어·미스디렉션) |
| `How to Be Untouchable`(Tenjin, 15:16) | 회피·무빙 |
| `How To Do UPPERCUT Dash`(LordHeaven, 3:12) | 어퍼컷 대시 |
| `3 TSB Techs You NEED to Learn (Supa, Oreo, Dripz Dash)`(VoidRBX, 2:41) | 테크 3종 |
| `Tutorial on how to do (down slam) and (mini uppercut)`(ToddyHairyJabba, 0:31) | 다운슬램·미니 어퍼컷 |
| `Martial Artist Vanishing Kick Tech`(Orang, 0:16) | 무술가 배니싱 킥 |

프레임 `tsb-dash-165`(2:45)·`tsb-dash-455`(7:35)도 같은 결: **그리드 타일 바닥** 위에서 발밑에 **연청색 대시 궤적**이 남고, 흰 큐브 파편이 이동 경로를 따라 깔린다. 캡처 자체는 이동·위치 선점 장면이라 '대시 이펙트의 정확한 형태'로 단정하지 않고, **대시에 연청 계열 잔상 + 바닥 파편 흔적**이라는 정도만 근거로 쓴다.

프레임 `tsb-ragdoll-030`의 특징: **하이앵글 부감**, 각진 파편이 넓게 흩어짐, 검은 먼지 자국, 금빛 오라. 즉 테크 시연 영상은 "지금 무엇이 문제인지"를 부감으로 보여준다.

**설계 제안:** 래그돌 캔슬을 그대로 구현하면 클라가 다운 상태를 취소하고 서버는 여전히 다운으로 판정해 **위치가 어긋난다**. 대신 **기상 대시 창**으로 단순화한다.

- 다운 0.6초 중 **0.15~0.35초** 구간에 대시 입력 → 남은 다운을 0.2초로 단축(서버가 허용하는 범위).
- 화면에는 §6.1의 대시 잔상 3장(연청) — 프레임의 연청 잔상과 일치.
- 실패(창 밖 입력)는 지금처럼 그대로 다운 → "고수는 빨리 일어난다"는 체감만 남고, 판정은 서버 권위.

### 10.7 임팩트 프레임은 2계열 — PNG 없이 되는 3D 폴백이 실재한다

| 계열 | 프레임 | 구성 | 우리 구현 |
| --- | --- | --- | --- |
| 2D 잉크형 | `tsb-kj-impact-005` | 적/흑 번짐이 화면 전체, 흰 큐브 얼굴 + 금 간 눈, 동심원 윤곽, **게임 UI 이름표가 그대로 비침**(= 인게임 오버레이) | PNG 카드 (적/흑 · 백/흑 · 보라/흑 3장) |
| 3D 플레어형 | `tsb-kj-impact-125` | **붉은 4점 별 3개 + 세로 광주 2~3개**, 회색 판 배경, 작은 붉은 반짝임 | **파트 3개 + 빌보드 1개 + 색수차** (PNG 불필요) |

지금 계획의 폴백은 "흑백 반전 + 스피드라인"인데(§4.2, G2), TSB의 3D 계열은 **자산 없이도** 재현 가능하다. 그래서 `Fx/ImpactFrame.lua` 폴백 사양을 이렇게 바꾼다.

1. 1순위: PNG 카드(있을 때)
2. **2순위(신규): 4점 별 플레어 3개 + 수직 빔 2개 + 0.066초 색수차** — PNG 없이 동작
3. 3순위: 흑백 반전 + 스피드라인(현행 유지)

이러면 "카드 PNG 업로드 실패"가 연출 품질 문제로 이어지지 않는다(§11.3 자산 의존성 완화).

### 10.8 컷신은 '캐릭터 쌍'으로도 발생한다 — 우리 표는 1인 기준이다

프레임 3장의 제작자 라벨이 구조를 그대로 보여준다.

- `tsb-specialcut-012`: **`IRON GIANT`** — 거대 기계 2기가 아레나에 서고 카메라가 올려다본다(**스케일 점프**). 동제 계열.
- `tsb-specialcut-045`: **`… X KJ`** — 검은 우산/파라솔 형상이 펼쳐지고 가슴 앞 흰 스파이크 버스트.
- `tsb-specialcut-085`: **`…A X ZOMBIEMAN`** — 사방에서 두꺼운 흰 광선이 교차, 부감, 회색 파편.

라벨이 화면 왼쪽에서 잘려 **두 이름을 다 읽지는 못했지만**(`…MAN X KJ`, `…A X ZOMBIEMAN`), 형식이 `A X B`인 것은 분명하다. 즉 두 캐릭터가 만났을 때의 **특수 컷신(쌍 컷신)** 으로 읽힌다 — 이 해석은 라벨 형식에 근거한 추론이고, 발동 조건을 프레임으로 확인한 것은 아니다. 영상으로도 `Every Ultimate CLASHES`(ZippyPot, 15챕터) · `Clashing/Interaction CHARACTERS`(VexilityGaming)가 같은 현상을 다룬다.

**`CutsceneTable` 확장 제안:**

| 필드 | 값 | 의미 |
| --- | --- | --- |
| `pair` | `{ kitA, kitB }` 또는 `nil` | 둘 다 있으면 두 캐릭터가 근접했을 때만 발동 |
| `priority` | 1(개인 궁) / 2(쌍) | 동시 발동 시 높은 쪽만 |
| `maxDuration` | 쌍은 **≤1.5초** | 8인 난전 피로 방지 |
| `cooldown` | 같은 쌍 90초 · 전체 20초 | 스팸 방지 |

→ 쌍 컷신은 "1인 궁 컷신"보다 **짧고 드물게**. §8.1의 시야 정책(시전자·피격자만 풀재생)을 그대로 상속한다.

### 10.9 색·사운드 아이덴티티는 '게이지 이름 + 오라 색 + 궁 BGM' 3종 세트

프레임에서 캐릭터마다 **게이지 이름이 다르다**는 것을 확인했다.

| 캐릭터 | 게이지 표기(프레임) | 오라/색 |
| --- | --- | --- |
| 타츠마키 | `BERSERK` | 초록 화염 |
| 사이타마 | `SERIOUS MODE` | — (프레임은 크레이터만) |
| 수이류 | `DRAGON'S DESCENT` | 초록 아크 |
| 동제 | `IRON GIANT` | — |
| KJ | `20 SERIES` | 검정+흰 섬광 |
| (공용) | `RAMPAGE` | 적색 세그먼트 |

챕터 근거: `가강전의 모든 궁극기 브금`(23챕터) — 궁마다 BGM이 따로 있고, 한국 커뮤니티는 궁을 **별명**으로 부른다(`5 계절`, `무한 유연 작품`, `20-20-20 드롭킥`). 챕터에 `가만히 있을때`·`뛸때`·`궁 쓰고 노래`가 따로 있는 건 **대기·이동·궁 사운드가 캐릭터별로 관리**된다는 뜻이다.

유튜브 페이지에서 확인한 외부 근거(복제하지 않음): KJ 공식 테마곡 `Dive!! / A-One` **1,620만 회**, 팬 애니메이션 `KJ's Final Ride` **2,664만 회**. → **캐릭터당 테마 1곡**이 게임 밖 마케팅 자산으로 쓰인다.

**KitTable 확장:** `ult.theme = { gauge = "SERIOUS MODE", aura = Color3, bgm = "" }`. `bgm`은 **빈 문자열로 두고** 교체 가능하게만 만든다(§11.3 원칙과 동일). 게이지 이름은 텍스트 1줄이라 비용이 거의 없는데 체감 차이가 크다.

### 10.10 한국 유저가 실제로 말하는 것 (관측된 것만)

| 관측 | 근거 | 설계에 주는 것 |
| --- | --- | --- |
| "30초 컷신 즉사기는 너무하잖아" | `EK2OCycCaFs`(메미, 7:07) | 컷신·즉사 연출 **길이 상한**이 필요. 우리 상한: 컷신 2.2초(§8.2), 피니셔 1.2~1.6초 |
| "타격감 1등 … 금속배트" | `HAX7B2qD568`(동희, 10:56) | 타격감이 **캐릭터 셀링 포인트**. `KitTable`에 `hitfeel` 가중(tier 배율) 고려 |
| 벽콤·콤보 강의 수요 | 카테고리 `tech` 15편 · `combo` 3편 | 연습 더미·기술 목록 UI 필요(현재 구현 여부 **미확인**) |
| 방송형 소비 | `qUZPkkxdyHU` 프레임: 우측 채팅 오버레이 + 하단 스트리머 자막 | 화면이 **클립으로 잘려도** 캡션·데미지 숫자가 중앙 하단에 있어야 함 |
| "모든 캐릭터로 10연킬" 같은 도전 콘텐츠 | `yzOQ-4EqNtI`(시유, 15:09) | 캐릭터 로테이션 자체가 콘텐츠(우리 30초 롤과 같은 결) |

**관측되지 않은 것:** `렉`·`시인성`·`판정`을 제목·설명에 쓴 영상은 이번 65편에 **0편**이었다. 그러므로 "한국 유저는 렉과 시인성에 불만이 많다"고 쓰지 않는다. 이 세 항목은 **우리 플레이테스트 체크리스트**로 남긴다(§12.3 4번에 추가).

### 10.11 반영 우선순위 (격차 G1~G7과 연결)

| 항목 | 격차 | 단계 | 비용 | 근거 |
| --- | --- | --- | --- | --- |
| 피니셔 그랩 연출 + 다운슬램 크레이터 | G2·G4 | **Step 1.5** (4타와 같이) | 중 | 프레임 5 |
| 3D 별 플레어 임팩트 폴백 | G2 | Step 1.5 | 소 | 프레임 1 |
| 스킬 캡션 = 미니 컷신 | G6 | Step 1.5 | 소 | 챕터·프레임 |
| 게이지 이름 + 오라 색 | G1(체감) | Step 1.5 | 소 | 프레임 6 |
| 궁 테마 BGM 슬롯(빈 ID) | G1 | Step 1.5 | 소 | 챕터 23 |
| 벽 핀 연출 | G2 | Step 1.5 후반 | 소 | 프레임 2 |
| 기상 대시 창 | — | Step 2 | 중 | 영상 15 |
| `passive` 필드(표시) | G5 | Step 2 | 중 | 챕터 13 |
| 쌍 컷신(`pair`) | G5 | Step 2 | 대 | 프레임 3 |

### 10.12 이 조사로도 확정하지 못한 것

- 65편 중 **45편은 챕터가 없고**, 6편은 설명문이 비었다. 그 45편의 내부 구조는 모른다.
- **피니셔 발동 조건**(HP 임계인지 게이지인지) — 챕터에도 설명에도 없다.
- **벽 판정**이 물리 콜라이더인지 스크립트 판정인지.
- 컷신 총 개수, 컷신 중 HUD 숨김 여부(§11.1과 동일).
- 래그돌 캔슬의 **입력 프레임 수**.
- 원본 SFX의 음색·레이어 수(오디오 파일 미확보).
- 한국 유저의 렉·시인성·판정 반응(표본에 없음).

---

## 11. 미확인 · 리스크 · 하지 않을 것

### 11.1 확인하지 못한 것 (추측으로 채우지 않음)

| 항목 | 상태 |
| --- | --- |
| TSB 원본 **SFX 음색·음량** | 오디오 트랙을 파일로 받지 못해 **직접 청취 불가**. 밴드 에너지 구조만 측정(§1.4). 음색·레이어 개수는 미확인 |
| TSB가 컷씬 중 HUD를 숨기는지 | 표본에서 일부 프레임은 HUD가 남아 있었고, 붓글씨 카드 프레임은 HUD가 없었다. **확정 불가** |
| TSB의 실제 히트스톱 프레임 수 | 0.2초 간격 캡처로는 **프레임 단위 판별 불가**. 우리 값(0.045~0.10s)은 제안값 |
| 레터박스 사용 여부 | 표본 80여 프레임에서 **관측되지 않음**(우리 구현은 0.10 사용 중 — 유지/축소는 별도 판단, §8) |
| TSB 파티클/파트 실제 개수 | 셀 수 없음. §4.4 예산은 **공학적 제안값** |
| V4(4K edited)의 색수차·줌블러 | 편집자가 넣은 가공일 가능성 높음. **원본 효과로 단정하지 않음** |
| V1 채널의 "AI 생성" 라벨 | 영상에 AI 라벨이 붙어 있었으나, 게임 플레이 원본 여부는 확인 불가 |

### 11.2 저작권·심의 (반드시 지킬 선)

- 능력 이름·모티프에서 **애니메이션·캐릭터 고유명을 쓰지 않는다.** 동작과 이펙트만 오마주하고 이름은 오리지널(§7.3 표).
- 붓글씨 카드는 **한자 1자** 정도의 짧은 표의 문자를 쓰되, 특정 작품의 로고를 그대로 옮기지 않는다. 가능하면 자체 제작 PNG 또는 한글 자모 도형으로 대체.
- 임팩트 프레임 이미지는 **직접 제작**한다(타사 작품 프레임 캡처를 게임 자산으로 쓰지 않는다).
- TSB는 이용약관상 자산 복제 금지 대상이다. 이 문서는 **문법(타이밍·구조)** 만 참고한다.

### 11.3 로블록스 자산 의존성

| 자산 | 필요한 것 | 없을 때 |
| --- | --- | --- |
| 사운드 ID 20~28개 | Studio 오디오 권한 확인 후 ID 등록 | 조용히 스킵, 게임 정상 동작 |
| 카드 이미지 PNG 5~7장 | 업로드(계정 소유) | 절차적 폴백(흑백 반전 + 방사 프레임) |
| 궁 아이콘 | UI 이미지 | 텍스트 배지로 대체 |

### 11.4 성능 리스크

- 8인 × 파편 120 × 모바일 = 프레임 드랍 위험. **파편은 클라 로컬 생성**하고 서버는 위치만 보내는 현재 구조를 유지한다.
- 컷씬 중 카메라가 `Scriptable`일 때 다른 시스템(자동 카메라·HUD 조준)이 CFrame을 덮어쓰면 덜컥거린다. → 카메라 조작 권한을 `Camera.lua` 한 곳으로 모은다.
- 30초 자동 롤이 컷씬과 겹치면 키트 모델이 바뀌며 트레일이 끊긴다 → `SlotService`가 컷씬 중이면 **롤 적용을 컷씬 종료 후로 지연**한다.

### 11.5 하지 않을 것

- `slotbrawl/src/` 수정, 로블록스 퍼블리시, `origin/main` 푸시 — 이번 작업 범위 밖(브리프 지시).
- TSB의 특정 능력·이름·음원을 그대로 복제.
- 컷씬을 모든 플레이어에게 강제 재생.
- 히트스톱을 서버 판정에 넣는 것(판정 지연·데이터그램 문제).

---

## 12. 부록

### 12.1 프레임 캡처 목록 (재현용 타임코드)

| 영상 | 타임코드 | 관측 핵심 |
| --- | --- | --- |
| V1 u06od1SMnJk | 8 / 40 / 56 | 상시 HUD·리더보드·능력 키 그리드 |
| V1 | 66 | 적색-흑색 리본 참격 VFX, 머리 위 "100%" |
| V1 | 69 | 암전 컷 |
| V1 | 70.5 | 붓글씨 「死」 풀스크린 카드(적색/검정) |
| V1 | 74 | 거대 붉은 손 초근접 + 방사 광선 |
| V1 | 76 / 80 | 연기 덩어리 + 흰 파편 트레일 지속 |
| V1 | 150 | 잔해 기둥 + 흰 빛줄기 |
| V1 | 232 | 항공 부감 |
| V1 | 320 | "SAVAGE" 캡션 |
| V1 | 415 / 500 | 바닥 에너지 방사 + 큐브 파편, "MASSIVE ENERGY OUTPUT" |
| V2 FcA3KxxbpqY | 10 | 백색 과노출 + 흑색 실루엣 + 방사 스트릭 |
| V2 | 60 | 탑다운 + 수렴 스피드라인 |
| V2 | 110 | 백색 다이아 플래시 + 방사 스트릭 |
| V2 | 160 | 보라/흰 블록 초근접 |
| V2 | 260 | 4점 별 플레어 + 바닥 오렌지 아크 링 |
| V2 | 340 | 인물 감싸는 오렌지 링 |
| V2 | 380 | 문양 소용돌이 + 거대 흑색 실루엣 |
| V2 | 420 | 적색 "100%" 피해 표기 |
| V2 | 455 | 백열 구체 + 파편 비산 |
| V2 | 490 | 거대 실루엣 + 흰 연기 소용돌이 |
| V3 ZAMDGF-Wcy4 | 14 | 익스트림 클로즈업 + 얕은 심도 |
| V3 | 19 | 어두운 배경 오렌지 링(차지) |
| V3 | 29 | 흑백 슬래시 임팩트 프레임 |
| V3 | 78 | 황금 초승달 아크 궤적 |
| V3 | 96 | 검은 연기 + 붉은 균열 + 판형 잔해 |
| V3 | 140 | 렌즈플레어 + 수렴 스피드라인 |
| V4 6kSQCQk51kA | 3 | 보라 오라 버스트 + 검은 파편 |
| V4 | 42 | 별하늘 + 바닥 림라이트 |
| V4 | 50 | 흰 원환 다중 구체(도메인형) |
| V4 | 62 | 폭발 + 검은 스파이크 실루엣 |
| V4 | 74 | 흰 참격 아크 + 보라 잔상 |
| V4 | 80 | 거대 마젠타 기둥 |
| V5 3lm5HzvLbIA | 45 | 능력 키 그리드 + RAMPAGE 미터 + 관전자 리더보드 |
| V5 | 69.4~70.5 | M1 연타: 청록 스파크 + 바닥 흰 링 + 추적 카메라 |
| V5 | 95 | 다수 실루엣 관통 슬래시 |
| V5 | 120 | 회색 연기 퍼프 + 네임태그 HP 바 |
| V6 kM9TY9uXk3A | 55 | 흰 반투명 큐브 + 머리 위 원환 |
| V6 | 85 | 큐브 파편화(8조각) |
| V6 | 115 | 바닥 회색 잔해 더미 |
| V6 | 145 | 금속 "GAME" 킬 배너 |
| V7 LZuSLM6LumU | 4.5 / 21 / 26.5 | 흰 배경 + 흑색 붓 실루엣 + 모션 스미어 |
| V7 | 7.5 | 보라 뿔 + 적색 방사 |
| V7 | 15 | 흑백 크로스 플레어 |
| V7 | 19 | 얇은 흰 링 |
| V7 | 23 / 25 | 3D 해골 렌더 인서트 |
| V7 | 28~29 | 연기 + 잔해 + 백색 파편(게임플레이로 복귀) |

캡처 파일: `work_tsb/frames/` (모자이크 11장 + 단일 프레임 4장).

### 12.2 파라미터 요약표 (기존 키 + 추가 키)

**이미 있는 키 — 값만 조정**

| 키 | 현재 | 이 계획의 제안 | 비고 |
| --- | --- | --- | --- |
| `Fx.BaseFov` | 72 | 유지 | TSB 체감 FOV대 |
| `Fx.Hitstop.light/heavy/ult` | .04/.08/.14 | light .04, heavy .08, ult .14 유지 + **4타는 `heavy`+FOV `ult`** | 타별 매핑만 추가 |
| `Fx.Shake.light/heavy/ult` | .25/.65/1.25 | 유지 | 4타 피니시는 `heavy` |
| `Fx.FovPunch.light/heavy/ult` | 2/5/10 | 유지 | 4타는 `ult`(10) |
| `Fx.MaxDebrisParts` | 40 | 유지 | 올리지 않음 |
| `Fx.ImpactHold` | .14 | 유지(컷씬 전용) | 임팩트 프레임은 별도 키 |

**새로 추가할 키**

| 키 | 제안값 | 의미 |
| --- | --- | --- |
| `Fx.ImpactFrameHold` | 0.066 | 카드 노출 2프레임 |
| `Fx.ImpactFrameOn` | `{finisher=true, ult=true}` | 발동 조건 |
| `Fx.Audio.<layer>.<theme>` | `""` (SoundId) | A~E 레이어 × 계열 |
| `Fx.Audio.DuckDb` | -8 | 컷씬 중 배경음 |
| `Fx.Audio.Throttle` | 0.05 | 같은 큐 중복 방지 |
| `Fx.Ghost.Count` / `Ghost.Life` | 3 / 0.15 | 대시 잔상 |
| `Fx.Guard.ShieldLife` | 0.25 | 실드 팝인 |
| `Fx.Guard.BreakShards` | 8 | 퍼블록 파편 |
| `Fx.Caption.Life` | 0.9 | 스킬명 캡션 |
| `Combat.ComboHits` | 4 | 4타 |
| `Combat.AttackCooldown` | 0.30 (현재 0.36) | 4타 리듬 — 시뮬 재검 |

### 12.3 이 문서로 바로 이어지는 후속 작업

1. `SPEC-V2.md`(노트북 T3 Code)에 §3 격차 표와 §7.3 15키트 표를 반영 — **충돌 시 SPEC이 우선**.
2. Step 1.5 스레드 7개 중 **S1.5-1(사운드)·S1.5-4(4타)** 를 먼저 돌린다. 나머지는 그 결과를 보고 순서 조정.
3. 카드 PNG·사운드 ID 목록을 사용자에게 확인받아 `Config.Fx.Audio`와 `assets`에 채우기.
4. Step 1.5 완료 후 실기기 플레이테스트에서 **①4타 히트스톱이 모바일에서 답답하지 않은지 ②사운드가 없을 때와 있을 때 체감 차이 ③컷씬 레터박스 높이** 세 가지만 집중 확인.

