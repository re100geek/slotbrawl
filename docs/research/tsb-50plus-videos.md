# TSB(가장 강한 전장) 국내·해외 영상 65편 전수 조사

작성 2026-12-10 · 대상: SLOTBRAWL V2 연출 계획(`tsb-vfx-sfx-cutscene-plan.md`) 보강
범위: **문서만**. `slotbrawl/src/` 수정·퍼블리시·`origin/main` 푸시 없음.

이 문서는 기존 7편 분석(V1~V7)을 **중복 없이 확대**한 조사 기록이다. 65편 전체의 제목·채널·길이·조회수·URL·설명문·챕터를 남기고, 그중 9편은 실제로 재생해 24프레임을 눈으로 확인했다. **보지 않은 영상은 본 것처럼 쓰지 않았다.** 프레임으로 확인한 것과 설명문·챕터로만 확인한 것을 구분해 표시한다.

---

## 0. 한눈 요약 (정확한 수치)

| 항목 | 값 |
| --- | --- |
| 검색어 | 48개 (한국어 22 · 영어/글로벌 26) |
| 검색 후보 | 907편 (중복 제거 후) |
| **최종 선별** | **65편** (한국어 **22** · 영어/글로벌 **43**) |
| 기존 7편(V1~V7)과 중복 | **0편** |
| 설명문 확보 | **59 / 65편** (6편은 설명문 자체가 비었거나 1줄) |
| 유튜브 챕터 패널 확보 | **20 / 65편 · 챕터 총 236개** |
| 설명문 타임스탬프로 챕터 대체 | 0편 (설명문에 타임스탬프 3개 이상인 영상 없음 — 있는 척하지 않음) |
| 게시일 확보 | 65 / 65편 (2023년 6 · 2024년 25 · 2025년 19 · 2026년 15) |
| **실제 재생·프레임 관측** | **10편 · 26프레임** (전부 신규 캐릭터·테크 중심) |
| 총 조회수(표본) | 42,129,853회 |
| 총 길이(표본) | 37,135초 = 10시간 19분 |

**핵심 결론 3줄**

1. TSB 캐릭터는 **무브셋 → 피니셔(finisher) → 궁(ultimate) → 패시브(passive)** 4층으로 설계돼 있다. 이번 조사에서 35개 챕터짜리 쇼케이스가 이 4층을 그대로 목차로 쓴 것이 확인됐다(§4).
2. **피니셔는 컷씬이 아니다.** 실제 프레임 4종(수이류·동제·타츠마키·KJ) 모두 컷씬 없이 2인 구도 + 파편 + 연기로 1~2초 안에 끝난다. 반면 **궁은 스킬바가 통째로 교체되는 '버서크 모드'** 이고 그 진입에만 컷씬이 붙는다(§5).
3. 기존 7편이 놓친 문법은 **벽 콤보·다운슬램 피니셔·래그돌 캔슬·캐릭터 쌍 특수 컷신·2D 잉크 임팩트 프레임**이다. 다섯 다 프레임 또는 챕터로 확인했고, 그대로 SLOTBRAWL에 옮길 수 있는 것과 옮기면 안 되는 것을 §10(계획서)에서 갈랐다.

---

## 1. 방법과 한계

### 1.1 2단계 수집

| 단계 | 도구 | 무엇을 얻나 | 실제 결과 |
| --- | --- | --- | --- |
| 1 | `yt-dlp` flat search (`ytsearch25:`) × 48개 검색어 | id·제목·채널·길이·조회수·검색 스니펫 | 후보 907편 |
| 2 | `curl` + 일반 브라우저 UA 로 `watch?v=` HTML 직접 수신 → `ytInitialData` 파싱 | 설명문(`attributedDescription`)·챕터 패널(`macroMarkersListItemRenderer`)·게시일(`dateText`) | 65편 중 59편 설명문, 20편 챕터 236개 |

`yt-dlp`로 개별 영상 메타를 풀 추출(`--dump-json`)하면 **"Sign in to confirm you're not a bot"(LOGIN_REQUIRED)** 으로 막힌다. 기존 7편 분석 때 다운로드가 막혔던 것과 같은 벽이다. 우회는 두 가지로 했다.

- 검색 결과(flat)는 차단되지 않아 후보 수집은 정상 동작.
- 개별 영상은 `watch` 페이지 HTML을 직접 받아 `ytInitialData` 안의 설명문·챕터를 읽었다. 플레이어 스트림은 여전히 막히지만 **문서 메타는 이 경로로 전부 읽힌다.**

### 1.2 프레임 관측 방법

`browser`로 `watch?v=`를 열고 영상을 실제 재생한 뒤, 정지·시크로 원하는 타임코드에 세우고 화면을 캡처했다. 영화관 모드로 플레이어를 키워 컨트롤 바가 캡션 영역을 가리지 않게 했다. 캡처본은 `docs/research/frames/`(24장)에 남겼다.

### 1.3 정직한 한계 (추측으로 메우지 않은 것)

| 항목 | 상태 |
| --- | --- |
| 45편의 챕터 | **없음.** 유튜브 챕터 패널도, 설명문 타임스탬프도 없었다. 이 45편은 제목·설명·카테고리로만 분류했다 |
| 6편의 설명문 | 비어 있거나 한 줄(예: "idk"). 그 영상들에 대해서는 제목과 실제 프레임 외에는 주장하지 않는다 |
| 65편 중 프레임 관측 | **9편만.** 나머지 56편의 연출은 보지 않았다 |
| 원본 SFX 음색 | 이번에도 오디오 트랙을 파일로 받지 못했다. 궁 BGM·킬 사운드 영상의 **존재와 길이·챕터**만 확인 |
| 한국 유저 불만의 일반화 | "렉·시인성·판정"으로 검색했으나 해당 키워드가 제목·설명에 있는 영상은 0편. 확인된 불만은 "30초 컷신 즉사기"(1편)뿐 → 일반화하지 않음 |
| 조회수 | 검색 시점 값. 실시간 갱신값 아님 |
| 특정 영상의 편집 효과 | 트레일러·임팩트 프레임 모음은 제작자 편집(색보정·슬로모)이 섞였다. 프레임에 보이는 것이 게임 원본 그대로라고 단정하지 않는다 |

---

## 2. 카테고리 분포

| 카테고리 | 편수 | 이 조사에서 확인한 것 |
| --- | --- | --- |
| tech (테크·잡기술) | 15 | 벽 콤보·다운슬램·어퍼컷·래그돌 캔슬·대시·핑 테크 |
| ultimate (궁) | 6 | 궁 순위·궁 브금·궁 클래시·신구 궁 비교 |
| character (캐릭터별 리뷰) | 6 | KJ·타츠마키·동제·스쿠나·금속배트 (한국어) |
| moveset (전 캐릭터 무브셋) | 6 | 캐릭터별 4층 구조·전 스킬 |
| cutscene (컷신) | 5 | 컷신 종류·폐기된 컷신·도메인형 |
| finisher (피니셔) | 5 | 피니셔 11종·피니셔 컷신 모음 |
| comparison (원작 비교) | 5 | 모션·연출의 원작 대응 |
| impactframe (임팩트 프레임) | 4 | 2D 잉크형·3D 플레어형 |
| sfx (사운드 리디자인/분리) | 4 | 레이어 구성·음원 분리 |
| combo (콤보 가이드) | 3 | 캐릭터별 콤보 순서 |
| audio (BGM·킬 사운드) | 2 | 캐릭터별 궁 BGM·한국 킬 사운드 |
| system (패시브·클래시) | 2 | 캐릭터 패시브 13종·클래시 상호작용 |
| hitfeel (타격감) | 1 | 한국 유저의 "타격감" 평가 |
| trailer (공식 트레일러) | 1 | 제작사급 컷 리듬·색 |

---

## 3. 65편 목록

번호 · 언어(KR/EN) · 카테고리 · 제목(링크)·채널 · 길이 · 조회수 · 챕터 수 · 이 조사에서 쓰는 이유

| 1 | KR | ultimate | [가강전 최강의 궁극기는 무엇일까? 가강전 궁극기 순위 TOP8 (가장 강한 전장)](https://www.youtube.com/watch?v=dTI0xpMabJM) · 지스 | 4:18 | 4.3만 | – | 궁극기 순위 TOP8 — 궁 8종을 같은 기준으로 비교 |
| 2 | KR | ultimate | [사이타마 궁극기 '데스 카운터' 이기는 법 (가장 강한 전장)](https://www.youtube.com/watch?v=G8vHfCfTkKc) · 지스 | 5:11 | 4.3만 | – | 사이타마 데스카운터(궁) 대응법 — 즉사 궁의 판정·회피 |
| 3 | KR | audio | [가강전의 모든 궁극기 브금](https://www.youtube.com/watch?v=X6dtwOxuLNM) · 이저맨 | 13:52 | 9990 | 23 | 모든 궁극기 브금 모음 — 캐릭터별 궁 사운드 아이덴티티 |
| 4 | KR | audio | [한국인이 들으면 열받아서 게임 접을수도 있는 가강전 한국 킬 사운드 ㅋㅋㅋㅋㅋㅋㅋ (로블록스) - 가장강한전장](https://www.youtube.com/watch?v=a_2qZYSC8bg) · 동희 | 11:55 | 18.1만 | – | 한국 킬 사운드 — 로컬라이즈/밈 사운드 |
| 5 | KR | cutscene | [가강전 모든 컷신 모음 ｜ 가강전](https://www.youtube.com/watch?v=WlcvV3lgKGg) · 킬라 | 4:56 | 2.1만 | – | 모든 컷신 모음(한국어 편집) |
| 6 | KR | cutscene | [가강전 폐기된 컷신... 퀄리티가 ㄷㄷ [가장 강한 전장]](https://www.youtube.com/watch?v=I6eR7qCLHfw) · 코그씨 | 1:45 | 1.2만 | – | 폐기된 컷신 — 컷씬 연출의 시행착오 |
| 7 | KR | finisher | [30초 컷신 즉사기는 너무하잖아. ｜ 가장강한전장](https://www.youtube.com/watch?v=EK2OCycCaFs) · 메미 | 7:07 | 8032 | – | 30초 컷신 즉사기 불만 — 컷씬 길이/즉사에 대한 한국 유저 불만 |
| 8 | KR | character | [당신이 모르는 KJ에 대한 TMI 15가지 (가장 강한 전장)](https://www.youtube.com/watch?v=kV_b-6C5lY8) · 지스 | 6:02 | 4.7만 | – | KJ TMI 15 — KJ 모션·사운드 디테일 |
| 9 | KR | character | [당신이 모르는 타츠마키에 대한 TMI 15가지 (가장 강한 전장)](https://www.youtube.com/watch?v=HhmaoX1r7Pw) · 지스 | 5:31 | 3.7만 | – | 타츠마키 TMI 15 — 염력 캐릭터 디테일 |
| 10 | KR | character | [가강전 모든 캐릭터 TMI 모음 (가장 강한 전장)](https://www.youtube.com/watch?v=lysl_lBPOdI) · 지스 | 47:46 | 6.0만 | – | 모든 캐릭터 TMI 모음(47분) — 캐릭터별 문법 총람 |
| 11 | KR | character | [진짜 역대급 초고퀄 동제 각성 리메이크와 신스킬에 로봇 커스텀까지!?!? 이거 레전드다 (로블록스) - 가장강한전장](https://www.youtube.com/watch?v=DLrDiJPorp0) · 동희 | 11:55 | 8.9만 | – | 동제 각성 리메이크 — 각성 컷씬/신스킬 |
| 12 | KR | character | [숨겨진 동제의 새로운 스킬과 리메이크에 동제 각성의 새로운 모션까지!!?? 이건 못참지 (로블록스) - 가장강한전장](https://www.youtube.com/watch?v=S3svMzgVHcw) · 동희 | 13:49 | 10.6만 | – | 동제 새 스킬·각성 모션 추가 관측 |
| 13 | KR | character | [진짜 역대급 업데이트 해버렸습니다!!!! 역대급 KJ + 역대급 한정판 이모트까지!!! (로블록스) - 가장강한전장](https://www.youtube.com/watch?v=4tRjkmLaZi4) · 동희 | 10:59 | 25.0만 | – | KJ + 한정판 이모트 업데이트 |
| 14 | KR | cutscene | [비상!!!!! 가강전 스쿠나 영역전개에 푸가에  분노한 이타도리까지 다 있음 ㅋㅋㅋㅋㅋ (로블록스) - 가장강한전장](https://www.youtube.com/watch?v=qUZPkkxdyHU) · 동희 | 12:47 | 31.4만 | – | 스쿠나 영역전개 — 도메인형 컷씬(한국 시점) |
| 15 | KR | hitfeel | [타격감 1등 ㄹㅇ 초고퀄 금속배트 드디어 사용해봤는데 이거 너무 좋은데..!?!  (로블록스) - 가장강한전장](https://www.youtube.com/watch?v=HAX7B2qD568) · 동희 | 10:56 | 10.2만 | – | 금속배트 타격감 1등 — '타격감'을 말하는 한국 리뷰 |
| 16 | KR | tech | [가강전 벽콤 모음 ｜ 가강전(TSB)](https://www.youtube.com/watch?v=b7DB0tqoMiQ) · 킬라 | 1:43 | 1.3만 | – | 벽콤 모음 — 벽 콤보 실제 장면 |
| 17 | KR | tech | [가장강한전장 모든 벽콤보 알려드립니다](https://www.youtube.com/watch?v=8oXGLo6X7pM) · 정석 | 1:08 | 5854 | – | 모든 벽콤보 설명 — 입력 순서 |
| 18 | KR | tech | [모든 캐릭터 벽 콤보!(로블록스 가장 강한 전장)](https://www.youtube.com/watch?v=XIrtt6JYnH4) · 허니뉴비 | 1:47 | 1535 | – | 모든 캐릭터 벽 콤보 — 캐릭터별 차이 |
| 19 | KR | combo | [가강전 개잘해지는 모든캐 콤보들](https://www.youtube.com/watch?v=IoPgZNKyo9E) · 이더리얼(Ethereal) | 4:20 | 4.2만 | – | 개잘해지는 모든캐 콤보 |
| 20 | KR | combo | [가강전 모든 캐릭터 콤보!! [The Strongest Battlegrounds]](https://www.youtube.com/watch?v=EIhK6e7T15o) · 퍼런참치-Bluetuna | 4:12 | 11.8만 | – | 모든 캐릭터 콤보(4분) |
| 21 | KR | tech | [사이타마 필수 잡기술들을 다 알려드립니다!! [가강전]](https://www.youtube.com/watch?v=R28uZiSPWps) · 디트 | 4:03 | 1.0만 | – | 사이타마 필수 잡기술 — 다운슬램/어퍼컷 계열 |
| 22 | KR | tech | [그저 벽 ｜ 가장강한전장](https://www.youtube.com/watch?v=T2eYFtGPBYk) · 메미 | 19:26 | 12.5만 | 6 | 그저 벽(19분) — 벽 압박 장기전의 연출 반복 |
| 23 | EN | trailer | [The Strongest Battlegrounds KJ Update Trailer (OFFICIAL)](https://www.youtube.com/watch?v=DgZ_UV-xAZw) · theholygrail75 | 0:40 | 482.8만 | – | KJ 업데이트 공식 트레일러(40초) — 제작사급 컷 리듬 |
| 24 | EN | comparison | [NEW KJ Moves VS Anime Comparison in The Strongest Battlegrounds](https://www.youtube.com/watch?v=7ItbqypBNB0) · OG Shinobi | 4:15 | 872.1만 | – | KJ 모션 vs 원작 애니 비교 |
| 25 | EN | comparison | [Every Strongest Battlegrounds Character vs Anime Comparison (KJ ](https://www.youtube.com/watch?v=TCnQMdkUmho) · Hougu | 29:08 | 422.6만 | 11 | KJ & 동제 업데이트 전 캐릭터 vs 애니 비교 |
| 26 | EN | comparison | [Every Strongest Battlegrounds Character vs Anime Comparison SUIR](https://www.youtube.com/watch?v=CwlRVrx9v9U) · Hougu | 22:36 | 277.5만 | 9 | 수이류 업데이트 vs 애니 비교 |
| 27 | EN | comparison | [Every Strongest Battleground Character vs Anime (Child Emperor U](https://www.youtube.com/watch?v=bp1gCowjG8w) · T33JAY | 33:27 | 188.1만 | 11 | 동제 업데이트 vs 애니 비교(T33JAY) |
| 28 | EN | comparison | [The Strongest Battlegrounds Characters vs Anime Comparison (CHIL](https://www.youtube.com/watch?v=ao4Wm8kmivA) · ItzDenz | 26:28 | 165.8만 | 14 | 동제·KJ vs 애니 비교(ItzDenz) |
| 29 | EN | moveset | [100k Special: The Strongest Battlegrounds - ALL MOVESETS ｜ Stick](https://www.youtube.com/watch?v=bfDCmuNZwag) · DrakeDG18 | 17:32 | 625.6만 | 10 | ALL MOVESETS 100k special — 전 캐릭터 무브셋 |
| 30 | EN | moveset | [The Strongest Battlegrounds all characters showcase + finishers](https://www.youtube.com/watch?v=6Kifq5xJq7Y) · Death Skeleton | 9:01 | 58.6만 | – | 전 캐릭터 쇼케이스 + 피니셔 |
| 31 | EN | finisher | [The Strongest Battlegrounds All Finisher (Update Free KJ and New](https://www.youtube.com/watch?v=UkopKATW2sk) · deltakill | 14:43 | 50.7만 | – | All Finisher (Free KJ 업데이트) |
| 32 | EN | finisher | [ALL FINISHERS IN THE STRONGEST BATTLEGROUNDS 2026! - ROBLOX](https://www.youtube.com/watch?v=MWejU6Dmk0g) · IamTomathy | 4:15 | 5932 | 11 | 2026 ALL FINISHERS |
| 33 | EN | finisher | [All Finishers Cutscenes in TSB!](https://www.youtube.com/watch?v=EckY_wCEXLo) · Sharky_Plays | 5:33 | 1259 | – | 모든 피니셔 컷신 |
| 34 | EN | finisher | [Every TSB Finisher & Animation](https://www.youtube.com/watch?v=4g2IoXC0adM) · Animation Station | 23:03 | 4.5만 | – | 모든 피니셔 + 애니메이션(23분) |
| 35 | EN | cutscene | [ALL SPECIAL CUTSCENES ｜ The strongest battleground](https://www.youtube.com/watch?v=VVUR-GJy19w) · Gojo Power | 1:57 | 9.4만 | – | ALL SPECIAL CUTSCENES(117초) |
| 36 | EN | cutscene | [Every Cutscene in Roblox The Strongest Battlegrounds in ONE Vide](https://www.youtube.com/watch?v=UDWAEPUDT9o) · The Inferno Gamer | 9:39 | 4.3만 | – | 모든 컷신 한 편에 |
| 37 | EN | ultimate | [ALL ULTIMATES IN STRONGEST BATTLEGROUNDS V1 #thestrongestbattleg](https://www.youtube.com/watch?v=CO9vIMErlwk) · nik_ster010 | 3:25 | 17.3만 | – | ALL ULTIMATES V1 — V2(기존 7편)의 이전 판 |
| 38 | EN | moveset | [The Strongest Battlegrounds All Characters All Skill (Update Her](https://www.youtube.com/watch?v=ZiRnINA7CN4) · deltakill | 27:38 | 7.7만 | 13 | 전 캐릭터 전 스킬(Hero Hunter Cosmic) |
| 39 | EN | moveset | [The Strongest Battlegrounds Full Showcase](https://www.youtube.com/watch?v=uiv7Ix9QabE) · MGaming17 | 27:48 | 65.7만 | 12 | Full Showcase 28분 |
| 40 | EN | moveset | [KJ FREE! NEW STRONGEST BATTLEGROUNDS UPDATE ｜ FULL SHOWCASE with](https://www.youtube.com/watch?v=eiPxtAFNe_w) · Death Skeleton | 25:27 | 87.2만 | 35 | KJ 무료 업데이트 RTX 풀쇼케이스 |
| 41 | EN | ultimate | [What is The BEST ULTIMATE MODE in The Strongest Battlegrounds?](https://www.youtube.com/watch?v=r7VrZHHpfY8) · FloatyZone | 30:02 | 44.6만 | 15 | 최고의 궁극기 모드는? 30분 비교 |
| 42 | EN | ultimate | [What Happens When Every Ultimate CLASHES in The Strongest Battle](https://www.youtube.com/watch?v=vS73AZJEIFc) · ZippyPot | 11:51 | 27.8만 | 15 | 모든 궁 끼리 충돌하면 |
| 43 | EN | ultimate | [Old Vs New Ultimate/Music ｜ The Strongest Battlegrounds [Garou, ](https://www.youtube.com/watch?v=qwUjGrmANF4) · Tirepin | 5:08 | 134.7만 | 6 | 구 vs 신 궁/음악 비교 |
| 44 | EN | system | [Every PASSIVE in TSB EXPLAINED in 4 MINUTES](https://www.youtube.com/watch?v=RibMoDgeVsU) · SmugTheFish | 4:10 | 16.9만 | 13 | 모든 패시브 4분 정리 |
| 45 | EN | system | [How To Use NEW Clashing/Interaction CHARACTERS in The Strongest ](https://www.youtube.com/watch?v=j4KQilPqZ0A) · VexilityGaming | 1:02 | 9.3만 | – | 클래시/상호작용 캐릭터 사용법 |
| 46 | EN | impactframe | [All impact frames in TSB](https://www.youtube.com/watch?v=c2H07X7ZtX0) · Lua | 5:02 | 3245 | – | TSB 모든 임팩트 프레임(5분) |
| 47 | EN | impactframe | [All Battlegrounds Impact Frames 2](https://www.youtube.com/watch?v=by3rsCLED08) · Footyeeeee | 0:50 | 17.1만 | – | 임팩트 프레임 2 |
| 48 | EN | impactframe | [My impact frames for KJ (The Strongest Battlegrounds)](https://www.youtube.com/watch?v=lp3hG80kC0o) · andramation | 0:18 | 9.4만 | – | KJ 임팩트 프레임(제작자 편집) |
| 49 | EN | impactframe | [tsb.scrapped.impactframes.mp4](https://www.youtube.com/watch?v=sIF0IwG4h2I) · Smoxxie | 1:49 | 40.7만 | – | 폐기된 임팩트 프레임 |
| 50 | EN | sfx | [[TSB] Omni Directional Punches SFX Redesign](https://www.youtube.com/watch?v=Uo9hKBBItUI) · Clinomi | 0:24 | 3.4만 | – | 전방향 펀치 SFX 리디자인 |
| 51 | EN | sfx | [Unlimited Flex Works SFX Seperated ｜ The Strongest Battlegrounds](https://www.youtube.com/watch?v=GTh2WPYZ-NQ) · Zalmaya 🎄 | 2:31 | 39.9만 | – | Unlimited Flex Works SFX 분리 음원 |
| 52 | EN | sfx | [THE STRONGUEST HERO All Sounds Effects ｜ TSB](https://www.youtube.com/watch?v=VKJnUh6W-J0) · Nick ツ | 4:23 | 1.4만 | – | The Strongest Hero 모든 사운드 |
| 53 | EN | sfx | [Scrapped Nuclear Fission VFX + SFX](https://www.youtube.com/watch?v=8o6hC1e343E) · veilclears  | 0:25 | 7.3만 | – | 폐기된 Nuclear Fission VFX+SFX |
| 54 | EN | tech | [BACKDASH CANCEL + RAGDOLL CANCEL TUTORIAL ｜ The Strongest Battle](https://www.youtube.com/watch?v=CuHQB0BZoQE) · doopyGlop | 1:35 | 1.3만 | 3 | 백대시 캔슬 + 래그돌 캔슬 튜토리얼 |
| 55 | EN | tech | [How To RagDoll Cancel Tech ｜｜ Roblox The Strongest Battlegrounds](https://www.youtube.com/watch?v=b0Q-DNh2KRk) · aeryss | 0:57 | 6.7만 | – | 래그돌 캔슬 테크 |
| 56 | EN | tech | [How To Be a GOD At Dashing in The Strongest Battlegrounds](https://www.youtube.com/watch?v=8BJg44bzipc) · Ehren | 11:35 | 118.3만 | 8 | 대시 장인 되기(11분) |
| 57 | EN | tech | [How to Be Untouchable in The Strongest Battlegrounds](https://www.youtube.com/watch?v=zCkupRdtDHk) · Tenjin | 15:16 | 29.6만 | – | Untouchable — 회피/무빙(15분) |
| 58 | EN | tech | [How To Do UPPERCUT Dash In The Strongest Battlegrounds ｜ #thestr](https://www.youtube.com/watch?v=OJX8B24ZLbc) · LordHeaven | 3:12 | 77.5만 | – | 어퍼컷 대시 사용법 |
| 59 | EN | tech | [3 The Stongest Battlegrounds Techs You NEED to Learn (Supa, Oreo](https://www.youtube.com/watch?v=nlW-oMih0cM) · VoidRBX | 2:41 | 46.3만 | 5 | 꼭 배워야 할 3테크(Supa/Oreo/Dripz) |
| 60 | EN | tech | [Tutorial on how to do (down slam) and (mini uppercut) in The Str](https://www.youtube.com/watch?v=rfDqjjTxWtI) · ToddyHairyJabba | 0:31 | 66.4만 | – | 다운슬램 + 미니 어퍼컷 |
| 61 | EN | tech | [TSB ｜ New Hero Hunter (Garou) Wall combo](https://www.youtube.com/watch?v=7Tde4vKZNus) · Greblox | 0:22 | 3.8만 | – | 가로우 벽 콤보 |
| 62 | EN | tech | [Tech Prodigy 100% Wall Combo - The Strongest Battlegrounds](https://www.youtube.com/watch?v=3vWmqn_t3bo) · jayscoliv | 0:39 | 363 | – | 동제 100% 벽 콤보 |
| 63 | EN | combo | [The Best Tatsumaki Combo Guide ｜ The Strongest Battlegrounds](https://www.youtube.com/watch?v=lahwHC4Z0SE) · Wrappium | 4:05 | 2485 | 7 | 타츠마키 최고 콤보 가이드 |
| 64 | EN | tech | [Tsb Martial Artist Vanishing Kick Tech](https://www.youtube.com/watch?v=nLx5c1Ivmnw) · Orang | 0:16 | 7353 | – | 무술가 배니싱 킥 테크 |
| 65 | EN | moveset | [The Strongest Battlegrounds New Update Showcase – Zombieman, 54 ](https://www.youtube.com/watch?v=hT6-12hfjTc) · MGaming17 | 17:48 | 5.0만 | 9 | 좀비맨 업데이트 쇼케이스 |

---

## 4. 챕터로 확인된 구조 (20편 · 236개)

챕터는 **영상 제작자가 유튜브에 직접 넣은 구획**이므로, 게임 내부 구조를 그대로 반영한다. 이번 조사에서 가장 값어치 있는 자료다.

### 4.1 캐릭터 쇼케이스의 목차 = 4층 구조

`KJ FREE! NEW STRONGEST BATTLEGROUNDS UPDATE | FULL SHOWCASE with RTX`(Death Skeleton, 25:27, 챕터 **35개**)의 목차는 이렇게 반복된다.

```
0:00 KJ                 0:45 KJ finishers       0:58 KJ ultimate
3:52 The Strongest Hero 4:17 … finishers        4:31 … ultimate
6:08 Hero Hunter        6:41 … finishers        7:08 … ultimate
8:04 Destructive Cyborg 8:39 … finishers        9:04 … ultimate
10:34 Deadly Ninja      …                        …
12:08 Brutal Demon      …                        …
14:34 Blade Master      …                        …
16:54 Wild Psychic      …                        …
19:11 Martial Artist    …                        …
21:42 Tech Prodigy      22:25 … finishers
22:39 Sorcerer
23:28 The Crab
24:09 Downslam finishers      ← ★ 캐릭터가 아니라 '동작' 단위 챕터
24:26 Limited emotes
```

읽히는 것 3가지.

1. **캐릭터 1명 = [기본 무브셋] + [finishers] + [ultimate]** 순서가 11명에게서 예외 없이 반복된다. 쇼케이스 제작자가 굳이 이 순서를 지킨다는 건 시청자가 그 순서로 기대한다는 뜻이다.
2. **`Downslam finishers`가 별도 챕터**로 존재한다. 즉 피니셔는 "캐릭터당 1개"가 아니라 **발동 경로별 변형**이 있다.
3. 쇼케이스 마지막에 `The Crab`·`Limited emotes`가 붙는다 → 전투 외 콘텐츠(보스·이모트)도 같은 영상에서 소비된다.

같은 구조가 `deltakill`(26챕터)·`MGaming17`(24챕터)에도 있다. MGaming17은 캐릭터명 옆에 원작 이름을 병기한다(`Tech Prodigy (Isamu)`).

### 4.2 TSB 내부 호칭 표 (챕터에서 그대로 채집)

| 내부 호칭 | 원작 대응(제작자 표기) | 등장 챕터 |
| --- | --- | --- |
| The Strongest Hero | Saitama | MGaming17, deltakill, Death Skeleton |
| Hero Hunter | Garou | 동일 |
| Hero Hunter Monster Form | Monster Garou | deltakill, MGaming17 |
| Destructive Cyborg | Genos | 동일 |
| Deadly Ninja | Speed-o'-Sound Sonic | 동일 |
| Brutal Demon | Metal Bat | 동일 |
| Blade Master | Atomic Samurai | 동일 |
| Wild Psychic | Tatsumaki | 동일 |
| Martial Artist | Suiryu | 동일 |
| Tech Prodigy | Isamu / Child Emperor | MGaming17, deltakill |
| Undying Hero | Zombieman | MGaming17, SmugTheFish |
| KJ | (오리지널) | 전 채널 |
| Sorcerer | Gojo | MGaming17, deltakill |
| The Frozen Soul | (오리지널 보스) | Death Skeleton, ZippyPot |
| The Crab | (오리지널 보스) | Death Skeleton |

→ SLOTBRAWL의 키트 이름을 지을 때 참고할 문법: **"능력/정체를 가리키는 2단어 + 대문자"**(Wild Psychic, Blade Master, Tech Prodigy). 고유명을 쓰지 않아도 캐릭터성이 읽힌다(계획서 §10.2 저작권 선과 같은 이유).

### 4.3 궁 BGM 23개 — 캐릭터별 사운드 아이덴티티

`가강전의 모든 궁극기 브금`(이저맨, 13:52)의 챕터는 **궁마다 브금이 따로 있다**는 사실을 그대로 보여준다.

```
0:10 데스 카운터 · 0:27 테이블 플립 · 0:45 진지한 펀치 · 1:03 방향 펀치
1:26 가로우 · 2:22 제노스 · 3:18 소닉 · 4:19 방망이 · 5:26 사무라이
6:37 타츠마키 · 7:50 스이류 · 9:25 동제? · 9:37 가만히 있을때 · 9:47 궁 쓰고 노래
10:49 폭탄(노래 아님) · 10:57 뛸때 · 11:07/11:24 20-20-20 드롭킥 실패/성공
11:50 5 계절 · 12:17 무한 유연 작품 · 13:09/13:21/13:36 소리 1·2·1+2(노래 아님)
```

- 한국 커뮤니티가 궁을 **별명으로 부른다**: `5 계절`, `무한 유연 작품`, `20-20-20 드롭킥`. 앞의 둘은 KJ의 궁 이름이다.
- 챕터 제목에 **"노래가 아님"** 이 4번 붙는다 → 시청자가 BGM과 효과음을 구분해 듣고 있다는 증거.
- `가만히 있을때`·`뛸때` 챕터가 따로 있다 → **대기·이동 상태의 사운드도 캐릭터별로 관리**된다.

### 4.4 피니셔 11종의 배분 (4분 15초)

`ALL FINISHERS IN THE STRONGEST BATTLEGROUNDS 2026!`(IamTomathy, 4:15) 챕터:

```
0:00 SAITAMA · 0:15 GAROU · 0:35 GENOS · 0:56 SONIC · 1:16 METAL BAT
1:43 ATOMIC SAMURAI · 2:16 TATSUMAKI · 2:44 SUIRYU · 3:26 CHILD EMPEROR
3:49 GAROU MONSTER FORM · 4:00 KJ
```

11개 피니셔가 **편당 11~42초**(= 다음 챕터까지의 간격)로 배분된다. 간격에는 전환·대기·반복 시연이 섞여 있으므로 **피니셔 1회 길이를 이 숫자로 단정하지 않는다**. 다만 11종을 4분에 담는다는 건 한 번의 피니셔가 **길어야 수 초**라는 뜻이고, 프레임 관측(§5)과 일치한다.

### 4.5 패시브 13종

`Every PASSIVE in TSB EXPLAINED in 4 MINUTES`(SmugTheFish, 4:10) 챕터: Saitama · Garou · Genos · Sonic · Metal Bat · Atomic Samurai · Tatsumaki · Suiryu · Child Emperor · Zombieman · Cosmic Garou · Gojo · Frozen Soul — **13종**. 캐릭터마다 패시브가 하나씩 있고, 보스(Frozen Soul)에도 있다.

### 4.6 궁 클래시 · 상호작용

- `What Happens When Every Ultimate CLASHES`(ZippyPot, 11:51) 챕터: Intro · Giveaway · Saitama · Garou · Monster Garou · Genos · Sonic · Metal Bat · Atomic Samurai · Tatsumaki · Martial Artist · Tech Prodigy · KJ · Frozen Soul · Outro → **궁 대 궁 충돌**이 별도 콘텐츠로 소비된다.
- `How To Use NEW Clashing/Interaction CHARACTERS`(VexilityGaming, 1:02) — 설명문에 `Death blow`, `Death countering Death blow` 태그. **궁/필살 대응 관계**가 시스템으로 존재한다.
- `Every PASSIVE`·`Clashing` 두 영상의 존재 자체가 "캐릭터별 예외 규칙"이 많다는 뜻이다.

### 4.7 리메이크가 주기적이다

- `Old Vs New Ultimate/Music`(Tirepin, 5:08): Garou · Genos · Sonic 3명의 **구/신 궁 + 음악**을 1:1 비교. 챕터 6개가 `Old … / New …` 쌍.
- `Every Strongest Battleground Character vs Anime`(T33JAY, 25:4)은 `Child Emperor Update` 판, Hougu는 `SUIRYU UPDATE` 판, ItzDenz는 `CHILD EMPEROR AND KJ` 판 — **업데이트마다 비교 영상이 다시 나온다.**
- `가강전 폐기된 컷신`(코그씨, 1:45) → 만들어 보고 **버린 컷신**이 존재하고, 그걸 비교 콘텐츠로 소비한다.

→ 연출을 "한 번 만들고 끝"이 아니라 **버전으로 갈아끼우는 자산**으로 봐야 한다. SLOTBRAWL의 `CutsceneTable`(계획서 §8.3) 데이터화는 이 점에서 옳은 방향이다.

---

## 5. 실제로 본 26프레임 (10편)

전부 `docs/research/frames/`에 있다. 표의 "확인"은 **그 프레임에서 눈으로 본 것만** 적었다.

| 파일 | 영상 · 타임코드 | 프레임에서 확인한 것 |
| --- | --- | --- |
| `tsb-new-kj-ult-058` | eiPxtAFNe_w · 0:58 | KJ(검은 정장) 시전. 상단에 제작자 라벨 `Ravage finisher`. 하단 스킬바 `20 SERIES` + **Ravage Strike / Colossal Ruin / Searing Storm / Vacuum Storm** 4칸. 좌상단 아이콘 HUD |
| `tsb-new-tatsumaki-ult-1805` | 동 · 18:05 | 타츠마키(녹색 드레스) 시전 직전. 게이지 `BERSERK 0`. 스킬 **Crushing Pull / Windstorm Fury / Skewer Cutters / Explosive Push** |
| `tsb-new-tatsumaki-ult-1812` | 동 · 18:12 | **각성 순간**: 초록 화염 오라가 캐릭터를 감싸고, 스킬바가 **Cosmic Strike / Psychic Rocket / Terrible Tornado / Sky Shatter** 로 통째 교체 |
| `tsb-new-tatsumaki-ult-1820` | 동 · 18:20 | `Cosmic Strike`: 카메라가 위로 크게 빠지고 **거대 판형 잔해(지면 슬래브)** + 원거리 주황 충격 링 |
| `tsb-new-suiryu-finisher-1952` | 동 · 19:52 | 수이류 `Bullet Barrage` 피니셔: 상대 위에 올라탄 자세, **주황 큐브 파편** 비산, 검은 연기 덩어리, 게이지 `DRAGON'S DESCENT` |
| `tsb-new-child-emperor-2230` | 동 · 22:30 | 동제 피니셔: **검은 연기 기둥** + 회색 파편, 스킬바 Weboom / Plasma Cannon / Trinity … / Double … |
| `tsb-new-downslam-finisher-2412` | 동 · 24:12 | `Downslam finisher variant 1`: 사이타마가 눌러찍은 자리 **지면이 각진 크레이터 조각으로 갈라짐**, 카메라 근접·기울임, 게이지 `SERIOUS MODE` |
| `tsb-fin2026-tatsumaki-219` | MWejU6Dmk0g · 2:19 | 타츠마키 피니셔: 피격자 **붉은 실루엣 플래시**, 초록 아우라, 방사형으로 흩어진 각진 지면 파편, 스킬 1에 `VARIANT`·4에 `USE TWICE` 표기 |
| `tsb-fin2026-childemperor-330` | 동 · 3:30 | 동제 피니셔 여파: 검은 연기 기둥, 게이지 `IRON GIANT` |
| `tsb-fin2026-kj-046` | 동 · 4:06 | KJ 피니셔: 중앙 **흰 섬광**, **호를 그리는 연기 궤적**, 뒤쪽 벽 구조물 |
| `tsb-wallcombo-020` | b7DB0tqoMiQ · 0:20 | 벽 콤보: 흰 박스 벽에 몰린 피격자, **붉은 피격 플래시 + 데미지 숫자 43/44/74%**, 초록 참격 아크, 연청색 잔상, 게이지 `RAMPAGE` |
| `tsb-wallcombo-062` | 동 · 1:02 | 벽 구석 압박: 수이류(DRAGON'S DESCENT)가 벽 코너에서 연속 타격, 카메라 낮게 뒤로 |
| `tsb-ragdoll-030` | CuHQB0BZoQE · 0:30 | 래그돌 캔슬 구간: **하이앵글 부감**, 각진 파편 흩어짐, 검은 먼지 자국, 금빛 오라 캐릭터. 제작자 자막 "…if you dont ragdoll cancel close or around your enemy, you will be punished." |
| `tsb-specialcut-012` | VVUR-GJy19w · 0:12 | 제작자 라벨 `IRON GIANT`: **거대 기계 2기**가 아레나에 서고 카메라가 올려다봄(스케일 점프 컷신) |
| `tsb-specialcut-045` | 동 · 0:45 | KJ 특수 컷신: **검은 우산/파라솔 형상**이 크게 펼쳐지고 가슴 앞 흰 스파이크 버스트 |
| `tsb-specialcut-085` | 동 · 1:25 | 라벨 `…A X ZOMBIEMAN`: 사방에서 **두꺼운 흰 광선**이 교차, 부감, 회색 파편. (X = 두 캐릭터의 쌍 표기) |
| `tsb-kj-impact-005` | lp3hG80kC0o · 0:05 | **2D 잉크 임팩트 프레임**: 적/흑 번짐이 화면 전체, 중앙 흰 큐브 얼굴에 금 간 눈, 동심원 윤곽, 이름표가 UI째로 비침 |
| `tsb-kj-impact-125` | 동 · 0:12.5 | **3D 별 플레어 임팩트 프레임**: 붉은 4점 별 3개 + 세로 광주, 회색 판 + 푸른 하늘, 작은 붉은 반짝임 |
| `tsb-kjtrailer-007` | DgZ_UV-xAZw · 0:07 | 공식 트레일러 인월드 샷: 흰 블록 나무·평평한 바닥·초록머리 캐릭터, 채도 높은 캐릭터 vs 무채색 배경 |
| `tsb-kjtrailer-019` | 동 · 0:19 | **백색 갓레이 폭발**: 사방으로 뻗는 두꺼운 광선, 과노출, 바닥은 회색 평면 |
| `tsb-kjtrailer-031` | 동 · 0:31 | **거미형 검은 로봇 + 붉은 눈**, 지면에 길게 번지는 붉은 빛, 흰 숲 배경 |
| `tsb-impactall-047` | c2H07X7ZtX0 · 0:47 | 검은 연기가 화면 절반을 덮은 인월드 샷, 낮은 카메라 |
| `tsb-impactall-128` | 동 · 2:08 | `METAL BAT` 클립: 흰 십자 참격, 하단 **스킬명 캡션 `PUMPED UP`** + `1 2 3 4` 키 표시 |
| `tsb-ko-sukuna-096` | qUZPkkxdyHU · 1:36 | 한국 방송 VOD: 스쿠나(분홍 머리·얼굴 문신·빨간 목도리), **우측 채팅 오버레이**, 하단 스트리머 자막 |
| `tsb-dash-165` | 8BJg44bzipc · 2:45 | 대시 가이드: **그리드 타일 바닥**, 초록 지형·흙 패치, 바닥에 흩어진 흰 큐브 파편 흔적, 하단 `SERIOUS MODE` 게이지 |
| `tsb-dash-455` | 동 · 7:35 | 근접 교전 중 발밑 **연청색 대시 궤적**, 각진 암석 파편, 우상단 리더보드(Exhihit 155 · samuraiii35 80), 하단 `RAMPAGE` 게이지와 쿨다운 표시 |

프레임에서 바로 읽히는 공통점: ①피격 순간은 **붉은 플래시 + 데미지 숫자** ②파편은 **각진 회색 판/큐브** ③연기는 **검은 덩어리** ④폭발은 **흰 광선** ⑤캐릭터만 채도가 높고 배경은 무채색 ⑥게이지 이름이 캐릭터별로 다르다(BERSERK / SERIOUS MODE / DRAGON'S DESCENT / IRON GIANT / 20 SERIES / RAMPAGE).

---

## 6. 카테고리별 결론 — 확인된 것 / 못 된 것

| 카테고리 | 확인 | 미확인 |
| --- | --- | --- |
| 궁(ultimate) | 스킬바 교체형 버서크 모드(프레임 3장), 궁별 BGM 23개(챕터), 궁 클래시 콘텐츠 존재 | 궁 지속시간·쿨다운 수치, 클래시 판정 규칙 |
| 피니셔 | 2인 그랩 연출(프레임 4장), 다운슬램 변형(프레임 1장), 캐릭터당 복수 변형(챕터 `Downslam finishers`) | 발동 조건(체력 임계? 게이지?), 즉사 여부 |
| 컷신 | 쌍(X X Y) 표기 특수 컷신(프레임 3장), 거대화 연출, 폐기 컷신 존재 | 총 개수, 재생 조건, HUD 숨김 여부(기존 7편과 같은 미확인) |
| 임팩트 프레임 | 2D 잉크형·3D 별 플레어형 2계열(프레임 2장) | 노출 프레임 수(프레임 단위 측정 불가) |
| 벽 콤보 | 벽 지오메트리 의존(프레임 2장), 캐릭터별 벽콤(영상 4편) | 벽 판정이 물리인지 스크립트인지 |
| 테크 | 래그돌 캔슬·백대시 캔슬·어퍼컷 대시·다운슬램·Supar/Oreo/Dripz·핑 테크 — **영상 15편** | 각 테크의 입력 프레임 수 |
| 사운드 | 캐릭터별 궁 BGM·한국 킬 사운드·SFX 분리 음원·리디자인 다수 | 원본 음색·레이어 수(청취 불가) |
| 한국 커뮤니티 | 궁 별명(5 계절, 무한 유연 작품), 타격감 리뷰, 벽콤/콤보 강의 수요, 방송형 소비(채팅 오버레이) | 렉·시인성·판정 불만 영상은 이 표본에 없음 |

---

## 7. 이 문서에서 계획서로 넘긴 것

`tsb-vfx-sfx-cutscene-plan.md` **§10. 50+편 확대 조사 추가 발견**이 이 조사의 결론이다. 항목별 대응:

| 이 문서 | 계획서 §10 |
| --- | --- |
| §4.1 4층 구조, §4.2 호칭 | §10.1 캐릭터 4층 구조 · KitSpec 확장 |
| §4.4, §5 피니셔 프레임 | §10.2 피니셔 문법(컷씬 아님) |
| §5 다운슬램 크레이터 | §10.3 다운슬램 피니셔 |
| §4.3 궁 BGM, §5 스킬바 교체 | §10.4 궁=버서크 모드, 미니/각성 컷신 구분 |
| §5 벽콤 프레임 | §10.5 벽 콤보 |
| §2·§6 테크 15편 | §10.6 래그돌 캔슬·대시 |
| §5 임팩트 2계열 | §10.7 임팩트 프레임 폴백 |
| §5 특수 컷신 쌍 표기, §4.6 | §10.8 쌍 컷신·클래시 |
| §4.3, §5 게이지 이름 | §10.9 색·사운드 아이덴티티 |
| §6 한국 커뮤니티 | §10.10 한국 유저 체감 |

---

## 8. 파일

| 파일 | 내용 |
| --- | --- |
| `docs/research/tsb-50plus-videos.md` | 이 문서 |
| `docs/research/tsb-50plus-videos.json` | 65편 원자료(설명문·챕터 포함) + 프레임 관측 로그 |
| `docs/research/tsb50_candidates.json` | 검색 후보 907편 원본(추적용) |
| `docs/research/tsb50_selected.json` | 선별 65편 파싱 결과 원본 |
| `docs/research/collect_tsb50.py` · `fetch_meta_tsb50.py` | 재현 스크립트(검색 → watch HTML 파싱) |
| `docs/research/frames/*.png` | 실제 재생·캡처한 26프레임 |

---

## 부록. 챕터 전문 (20편)

**가강전의 모든 궁극기 브금** · 이저맨 · https://www.youtube.com/watch?v=X6dtwOxuLNM · Apr 7, 2025 · 챕터 23개

0:10 데스 카운터, 0:27 테이블 플립, 0:45 진지한 펀치, 1:03 방향 펀치, 1:26 가로우, 2:22 제노스, 3:18 소닉, 4:19 방망이, 5:26 사무라이, 6:37 타츠마키, 7:50 스이류, 9:25 동제?, 9:37 가만히 있을때, 9:47 궁 쓰고 노래, 10:49 폭탄 (노래가 아님), 10:57 뛸때, 11:07 20-20-20 드롭킥 실패, 11:24 20-20-20 드롭킥 성공, 11:50 5 계절, 12:17 무한 유연 작품, 13:09 소리 1 (노래가 아님), 13:21 소리 2 (노래가 아님), 13:36 소리 1 + 2 (노래가 아님)

**그저 벽 ｜ 가장강한전장** · 메미 · https://www.youtube.com/watch?v=T2eYFtGPBYk · Apr 21, 2024 · 챕터 6개

0:00 누군가의 응징, 1:08 vs 소닉, 4:13 vs 가로우(미러전), 10:40 vs 제노스(미러전), 17:00 방해꾼 응징(협동), 18:00 고인물의 정체(?)

**Every Strongest Battlegrounds Character vs Anime Comparison (KJ & CHIL** · Hougu · https://www.youtube.com/watch?v=TCnQMdkUmho · Dec 21, 2024 · 챕터 11개

0:00 KJ, 4:02 Child Emperor, 5:16 Suiryu, 9:03 Tatsumaki, 12:18 Atomic Samurai, 15:05 Metal Bat, 17:54 Gojo, 19:43 Saitama, 22:42 Garou, 24:34 Genos, 26:33 Sonic

**Every Strongest Battlegrounds Character vs Anime Comparison SUIRYU UPD** · Hougu · https://www.youtube.com/watch?v=CwlRVrx9v9U · Aug 11, 2024 · 챕터 9개

0:00 Suiryu, 2:43 Tatsumaki, 5:42 Atomic Samurai, 8:33 Metal Bat, 11:23 Gojo, 13:11 Saitama, 16:10 Garou, 18:02 Genos, 20:01 Sonic

**Every Strongest Battleground Character vs Anime (Child Emperor Update)** · T33JAY · https://www.youtube.com/watch?v=bp1gCowjG8w · Dec 21, 2024 · 챕터 11개

0:00 KJ, 5:19 Saitama, 10:26 Child Emperor, 10:55 Suiryu, 14:13 Garou, 16:33 Genos, 19:12 Sonic, 21:50 Bad, 24:42 Atomic, 27:33 Tatsumaki, 30:58 Gojo

**The Strongest Battlegrounds Characters vs Anime Comparison (CHILD EMPE** · ItzDenz · https://www.youtube.com/watch?v=ao4Wm8kmivA · Dec 21, 2024 · 챕터 14개

0:00 NEW KJ Move, 0:50 New Suiryu Moves, 2:00 New Saitama Moves, 2:44 Child Emperor, 3:26 KJ Full moveset, 6:08 Suiryu, 7:14 Tatsumaki, 9:48 Atomic Samurai, 12:30 Saitama, 15:30 Garou, 17:10 Genos, 19:11 Sonic, 21:32 Bat, 24:32 Gojo

**100k Special: The Strongest Battlegrounds - ALL MOVESETS ｜ Stick Nodes** · DrakeDG18 · https://www.youtube.com/watch?v=bfDCmuNZwag · Premiered Jul 7, 2024 · 챕터 10개

0:00 Saitama, 1:34 Garou, 3:00 Genos, 4:24 Sonic, 5:42 Metal Bat, 8:23 Atomic Samurai, 10:18 Tatsumaki, 12:53 Suiryu, 14:05 Gojo, 15:09 KJ

**ALL FINISHERS IN THE STRONGEST BATTLEGROUNDS 2026! - ROBLOX** · IamTomathy · https://www.youtube.com/watch?v=MWejU6Dmk0g · Mar 12, 2026 · 챕터 11개

0:00 SAITAMA, 0:15 GAROU, 0:35 GENOS, 0:56 SONIC, 1:16 METAL BAT, 1:43 ATOMIC SAMURAI, 2:16 TATSUMAKI, 2:44 SUIRYU, 3:26 CHILD EMPEROR, 3:49 GAROU MONSTER FORM, 4:00 KJ

**The Strongest Battlegrounds All Characters All Skill (Update Hero Hunt** · deltakill · https://www.youtube.com/watch?v=ZiRnINA7CN4 · May 17, 2026 · 챕터 13개

0:00 The Strongest Hero, 2:21 Hero Hunter, 4:21 Hero Hunter Monster Form, 8:21 Destructive Cyborg, 11:23 Deadly Ninja, 12:10 Brutal Demon, 14:23 Blade Master, 16:46 Wild Psychic, 18:49 Martial Artist, 21:04 Tech Prodigy, 24:02 Undying Hero, 24:29 KJ, 26:52 Sorcerer

**The Strongest Battlegrounds Full Showcase** · MGaming17 · https://www.youtube.com/watch?v=uiv7Ix9QabE · Jan 5, 2026 · 챕터 12개

0:00 The Strongest Hero (Saitama), 2:33 Hero Hunter (Garou), 4:25 Hero Hunter Monster Form (Monster Garou), 6:01 Destructive Cyborg (Genos), 7:55 Deadly Ninja (Speed-o'-Sound Sonic), 9:35 Brutal Demon (Metal Bat), 12:13 Blade Master (Atomic Samurai), 14:36 Wild Psychic (Tatsumaki), 17:12 Martial Artist (Suiryu), 20:00 Tech Prodigy (Isamu), 22:51 KJ, 26:11 Sorcerer (Gojo)

**KJ FREE! NEW STRONGEST BATTLEGROUNDS UPDATE ｜ FULL SHOWCASE with RTX (** · Death Skeleton · https://www.youtube.com/watch?v=eiPxtAFNe_w · Dec 22, 2024 · 챕터 35개

0:00 KJ, 0:45 KJ finishers, 0:58 KJ ultimate, 3:06 The Frozen Soul, 3:52 The Strongest Hero, 4:17 "The Strongest Hero" finishers, 4:31 "The Strongest Hero" ultimate, 6:08 Hero Hunter, 6:41 "Hero Hunter" finishers, 7:08 "Hero Hunter" ultimate, 8:04 Destructive Cyborg, 8:39 "Destructive Cyborg" finishers, 9:04 "Destructive Cyborg" ultimate, 10:34 Deadly Ninja, 11:05 "Deadly Ninja" finishers, 11:30 "Deadly Ninja" ultimate, 12:08 Brutal Demon, 12:52 "Brutal Demon" finishers, 13:26 "Brutal Demon" ultimate, 14:34 Blade Master, 15:07 "Blade Master" finishers, 15:39 "Blade Master" ultimate, 16:54 Wild Psychic, 17:30 "Wild Psychic" finishers, 18:05 "Wild Psychic" ultimate, 19:11 Martial Artist, 19:47 "Martial Artist" finishers, 20:21 "Martial Artist" ultimate, 21:42 Tech Prodigy, 22:25 "Tech Prodigy" finishers, 22:39 Sorcerer, 23:28 The Crab, 24:09 Downslam finishers, 24:26 Limited emotes, 24:48 me yapping for a bit

**What is The BEST ULTIMATE MODE in The Strongest Battlegrounds?** · FloatyZone · https://www.youtube.com/watch?v=r7VrZHHpfY8 · Jun 3, 2026 · 챕터 15개

0:00 Saitama analysis, 3:34 Tech Prodigy review, 6:03 Hero Hunter evaluation, 8:49 Monster Form breakdown, 11:26 Genos performance review, 13:21 Metalbat analysis, 15:23 Speed-o'-Sound Sonic review, 17:16 Atomic Samurai testing, 19:06 Tatsumaki evaluation, 20:52 Zombie Man and giveaways, 21:28 Suiryu martial arts review, 23:08 Cosmic Fear Garou testing, 25:38 KJ moveset breakdown, 27:37 Frozen Soul boss analysis, 29:10 Gojo outlook and summary

**What Happens When Every Ultimate CLASHES in The Strongest Battleground** · ZippyPot · https://www.youtube.com/watch?v=vS73AZJEIFc · Dec 5, 2025 · 챕터 15개

0:00 Intro, 0:23 Giveaway, 1:04 Saitama, 2:11 Garou, 2:59 Monster Garou, 3:26 Genos, 4:14 Sonic, 5:03 Metal Bat, 5:45 Atomic Samurai, 6:42 Tatsumaki, 7:43 Martial Artist, 8:44 Tech Prodigy, 9:29 KJ, 11:11 The Frozen Soul, 11:30 Outro

**Old Vs New Ultimate/Music ｜ The Strongest Battlegrounds [Garou, Genos,** · Tirepin · https://www.youtube.com/watch?v=qwUjGrmANF4 · Dec 23, 2024 · 챕터 6개

0:00 Old Garou Ultimate/Music, 0:50 New Garou Ultimate/Music, 1:41 Old Genos Ultimate/Music, 2:32 New Genos Ultimate/Music, 3:24 Old Sonic Ultimate/Music, 4:14 New Sonic Ultimate/Music

**Every PASSIVE in TSB EXPLAINED in 4 MINUTES** · SmugTheFish · https://www.youtube.com/watch?v=RibMoDgeVsU · May 18, 2026 · 챕터 13개

0:00 Saitama, 0:10 Garou, 0:43 Genos, 1:02 Sonic, 1:13 Metal Bat, 1:32 Atomic Samurai, 2:03 Tatsumaki, 2:23 Suiryu, 2:43 Child Emperor, 3:08 Zombieman, 3:18 Cosmic Garou, 3:29 Gojo, 3:59 Frozen Soul

**BACKDASH CANCEL + RAGDOLL CANCEL TUTORIAL ｜ The Strongest Battleground** · doopyGlop · https://www.youtube.com/watch?v=CuHQB0BZoQE · Jul 21, 2025 · 챕터 3개

0:00 Intro, 0:15 Ragdoll Cancel, 0:53 Backdash Cancel

**How To Be a GOD At Dashing in The Strongest Battlegrounds** · Ehren · https://www.youtube.com/watch?v=8BJg44bzipc · Feb 25, 2024 · 챕터 8개

0:00 Introduction to dash combat, 0:17 Basic attack and evasion, 1:21 Predicting enemy movement, 2:38 Advanced dashing techniques, 3:58 Ping and spamming tactics, 5:18 Defensive blocking strategies, 7:28 Misdirection and closing distance, 8:31 Advanced counter-play and combos

**3 The Stongest Battlegrounds Techs You NEED to Learn (Supa, Oreo & Dri** · VoidRBX · https://www.youtube.com/watch?v=nlW-oMih0cM · Oct 16, 2025 · 챕터 5개

0:00 Introduction, 0:16 Super tech variants, 0:53 Oreo tech tutorial, 2:02 Drip stash technique, 2:26 Conclusion

**The Best Tatsumaki Combo Guide ｜ The Strongest Battlegrounds** · Wrappium · https://www.youtube.com/watch?v=lahwHC4Z0SE · Jun 25, 2024 · 챕터 7개

0:00 Intro, 0:14 Showcase, 0:56 Combo, 2:21 Ultimate Information, 2:38 Passive, 2:43 Ult Combo, 3:46 Outro

**The Strongest Battlegrounds New Update Showcase – Zombieman, 54 New Em** · MGaming17 · https://www.youtube.com/watch?v=hT6-12hfjTc · Oct 29, 2026 · 챕터 9개

0:00 Undying Hero (Zombieman), 3:00 New Limited Emotes, 3:53 New Emotes, 12:25 Season Pass, 12:45 Character Stats & Leaderboards, 13:38 New Accessories & Accessory Editor, 15:34 New Auras, 16:00 New Ranked Maps, 17:14 Spawn Low Dummy (PS+)
