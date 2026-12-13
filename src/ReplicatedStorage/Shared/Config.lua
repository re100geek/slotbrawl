--[[
	SLOTBRAWL · 밸런스 설정 (V2 Step 1)

	"설정 값 분리" 원칙: 밸런스 수치는 전부 이 파일에 모은다(키트별 수치는 KitTable.lua).
	V2: FFA / SlotRoll / Combat / Arena / Bot / Fx 가 접속 즉시 난전 모드의 수치다.
	Match / Coin / Event / Spin 섹션은 Step 3 (8인 서바이벌 분리)에서 재사용하므로 그대로 둔다.
]]

local Config = {}

Config.Version = "v2.0.0-step1"
Config.DefaultMode = "ffa"
Config.GameName = "SLOTBRAWL"

-- 매치 ---------------------------------------------------------------
Config.Match = {
	MaxActors = 8,
	FillWithBots = true,
	LobbyTime = 6,
	SettleTime = 5,
	ResultsTime = 9,
	ResetTime = 2,
	-- Rounds[i].eliminate 가 없을 때만 쓰는 기본값
	EliminatePerRound = 2,
	-- 8 → 7 → 5 → 2 → 우승자. 1R은 탈락 1명으로 첫 1분 이탈을 막는다.
	Rounds = {
		{ id = "R1", label = "ROUND 1", duration = 60, eliminate = 1 },
		{ id = "R2", label = "ROUND 2", duration = 60, eliminate = 2 },
		{ id = "R3", label = "ROUND 3", duration = 60, eliminate = 3 },
		{ id = "FINAL", label = "FINAL", duration = 45, eliminate = 0 },
	},
	HudHz = 5,
}

-- 아레나 --------------------------------------------------------------
Config.Arena = {
	Radius = 44,
	FloorY = 0,
	FloorThickness = 2,
	VoidY = -30,
	-- 8인 서바이벌(Step 3) 전용 패드 반지름. FFA 패드는 SpawnRadius.
	SurvivalSpawnRadius = 20,
	CenterRadius = 8.5,
	TileCount = 16,
	TileOpenPerRound = 2,

	-- V2 FFA 광장(Zone A). 반지름 160 = 초기 80 의 2배(면적 4배). 아래 거리 값은 모두 이 반지름 기준이다.
	FfaRadius = 160,
	-- 스폰 좌표 24개(16~24인 서버). 안쪽 링 SpawnInnerCount 개 + 바깥 링 나머지.
	-- 프롭 링(엄폐 66 · 단상 주변 48 · 벤치 114 · 나무 140+)과 겹치지 않는 반지름을 골랐다.
	SpawnPads = 24,
	SpawnInnerRadius = 76,
	SpawnOuterRadius = 124,
	SpawnInnerCount = 10,
	PropRespawnTime = 12, -- Step 2 (파괴 프롭) 에서 사용
	-- 외곽 담장이 열린 낙하 절벽 2곳(각도 deg, 폭 deg). 링아웃 재미용.
	CliffGaps = { { center = 90, width = 34 }, { center = 270, width = 34 } },
}

-- 전투 ---------------------------------------------------------------
Config.Combat = {
	-- 서바이벌(Step 3)에서 쓰는 기존 키
	Range = 7.5,
	Knockback = 28,
	KnockbackFinal = 54,
	KnockbackLeaderBonus = 6,
	StunTime = 0.55,
	GuardRange = 1.15,
	PerfectGuardCoins = 2,
	DashVertical = 8,
	StealPercent = 0.10,
	StealMin = 1,
	StealMax = 3,
	StealMaxLeader = 4,
	FlawlessHitsForToken = 3,
	VoidPenalty = 3,

	-- V2 공용 전투 골격
	FacingDot = 0.25,
	ComboHits = 4,
	ComboWindow = 1.1,
	AttackCooldown = 0.30,
	FinisherRecovery = 0.55,
	HitStun = 0.35,
	FinisherStun = 0.55,
	GuardDamageMul = 0.15,
	GuardMaxHold = 3.5,
	PerfectGuardWindow = 0.25,
	PerfectGuardStun = 0.70,
	DashCooldown = 2.5,
	DashPower = 68,
	DashInvuln = 0.25,
	UltGaugeMax = 100,
	UltCharge = { hit = 5, skill = 10, victim = 4, perfectGuard = 18, ko = 25, perSecond = 0.8 },
	-- 스펙 표에 없는 구현 기본값: 1~3타 약 넉백, 궁극기 직후 추가 무적 여유
	LightKnockback = 14,
	UltInvulnPad = 0.30,
	-- 퍼펙트 블록 스팸 방지: 가드를 놓은 뒤 다시 올리기까지 서버가 강제하는 대기
	GuardCooldown = 0.45,
	GuardWalkMul = 0.6,
	-- 런치(위로 뜨는 속도): 약타/강타/스킬/궁
	Launch = { light = 4, heavy = 14, finisher = 12, skill = 12, pull = 24, grab = 28, beam = 24 },
	-- 돌진 폭파 스킬이 폭발하기까지 이동 시간
	BlastTravel = 0.30,
	BlastLift = 4,
	-- 벽 콤보(연출 전용): 외곽 담장 안쪽면에서 이 거리 안에서 맞으면 hit 페이로드에 wallPin=true.
	-- 대미지·넉백·스턴은 그대로다(서버 판정 불변, 클라 카메라/균열 연출만 바뀐다).
	WallPinRange = 6,
	-- 기상 대시 창: 다운(4타 피니시·궁 적중) 시작 후 From~To 초 사이에 대시를 누르면
	-- 남은 다운이 Recover 초로 줄고 DashPower*Power 로 굴러 나간다(무적 없음, 대시 쿨다운 소모).
	WakeDash = { From = 0.15, To = 0.35, Recover = 0.2, Power = 0.6 },
	-- 4타 적중 뒤 대상 HP 가 최대치의 이 비율 이하(KO 포함)면 피니셔 그랩 연출(grab=true). 판정 불변.
	FinisherGrabHpRatio = 0.25,
}

-- 각성(버서크) 모드: 궁극기 임팩트 직후 Duration 초 동안
--   · 스킬바 4칸이 각성 이름/오라 색으로 바뀌고(Hud, 표시)
--   · 서버가 대미지(M1·스킬·궁) +DamageBonus, 걷기 속도 +SpeedBonus 를 적용한다(서버 권위).
-- 버프는 awakenUntil 시각 비교로만 켜지므로 시간이 지나면 자동으로 원래대로 돌아오고,
-- 사망(KO)·전투 리셋·퇴장 시에도 awakenUntil=0 으로 즉시 해제된다. 쿨다운·대시 속도는 바꾸지 않는다.
Config.Awaken = {
	Duration = 10,
	DamageBonus = 0.15,
	SpeedBonus = 0.12,
}

-- 코인 ---------------------------------------------------------------
Config.Coin = {
	Value = 1,
	-- 필드 코인은 중앙 머신 주변 고리에서만 보급한다(타격은 순수 이전이라 코인을 만들지 않음)
	SpawnInterval = 3.5,
	SpawnBatch = 2,
	MaxFieldCoins = 10,
	RoundStartCoins = 4,
	MachineDropMinRadius = 4,
	MachineDropMaxRadius = 14,
	-- 바닥 가장자리에서 보급 코인이 떨어지지 않게 두는 안쪽 여유
	MachineDropEdgeMargin = 3,
	PickupRadius = 4.0,
	MagnetMultiplier = 2.0,
	MachineRadius = 8.5,
	MachineRate = 1.0,
	-- true 면 머신 반경 안에 생존자가 정확히 1명일 때만 +MachineRate/s
	MachineContestedBlocks = true,
	StartCoins = 0,
	SpinChargeOnPickup = 2,
}

-- 첫 60초 온보딩 (세션 첫 매치 R1 전용) ----------------------------------
Config.Onboarding = {
	Enabled = true,
	StarterCoins = 3,
	-- 스타터 코인 배치(패드 기준, 중앙 방향 앞/옆). 기본 줍기 반경(4)보다 바깥에 두고
	-- AutoPickupRadius 까지 줍기 반경이 서서히 넓어지게 해서 코인이 1프레임에 사라지지 않게 한다.
	StarterAhead = 5,
	StarterSide = 3.5,
	StarterLifetime = 20,
	AutoPickupRadius = 6.5,
	AutoPickupDuration = 3.0,
	SpinReadyAt = 10,
	SurvivePhaseAt = 25,
	FirstSpinOutcome = "jackpot",
}

-- 스핀 ---------------------------------------------------------------
Config.Spin = {
	GaugeMax = 100,
	Windup = 1.2,
	Charge = {
		hit = 6,
		victim = 4,
		perfectGuard = 20,
		coinPickup = 2,
		perSecond = 1.5,
	},
	-- 순위 구간별 "별(와일드)" 가중치 (기획안 5장)
	StarWeight = { top = 0.06, mid = 0.09, low = 0.14 },
	-- 하위권 천장: 비-잭팟 N회 뒤 다음 스핀을 잭팟으로 확정, 매치당 상한
	LowPityThreshold = 2,
	LowPityMaxPerMatch = 1,
	PairDuration = 8,
	TripleDuration = 12,
	BlankDuration = 3,
	BlankRefund = 0.5,
	GoldenDuration = 10,
	MegaGoldenDuration = 12,
	GoldenCoinMul = 2,
	GoldenAttack = 0.4,
	GoldenGauge = 50,
	MaxTokens = 2,
	RerollWindow = 5,
	MaxBuffs = 3,
}

-- 봇 ----------------------------------------------------------------
Config.Bot = {
	-- 서바이벌(Step 3) 기존 키
	Count = 7,
	Speed = 15,
	ChaseCoinBias = 0.62,
	SpinAtGauge = 96,
	AttackRange = 6.2,
	AttackCooldown = 0.75,
	KnockbackResist = 0.7,

	-- V2 FFA 아바타 봇
	WalkSpeed = 16,
	ThinkInterval = 0.25,
	SkillChance = 0.35,
	UltChance = 0.40,
	GuardChance = 0.20,
	GuardHold = 0.4,
	GuardRange = 9,
	AttackRangeMul = 0.9,
	KeepRangeMul = 0.6,
	Names = { "Brawler_01", "Brawler_02", "Brawler_03", "Brawler_04", "Brawler_05", "Brawler_06", "Brawler_07" },
}

-- 필드 이벤트 -------------------------------------------------------
Config.Event = {
	Enabled = true,
	WarnTime = 3,
	Cooldown = { min = 14, max = 20 },
	CoinRain = { count = 10, duration = 12 },
	GiantCoin = { value = 10, lifetime = 14 },
	SpinRush = { charge = 30 },
}

-- V2: 접속 즉시 자유 난전(FFA) ----------------------------------------------
Config.FFA = {
	MaxHP = 100,
	RespawnTime = 2.5,
	SpawnProtection = 1.5,
	KoAssistWindow = 6.0,
	KoHeal = 25,
	KoUltCharge = 25,
	-- MinActors: 사람이 적을 때 봇으로 채우는 총원. MaxActors: 사람+봇 총원 상한(서버 24인 기준).
	MinActors = 6,
	MaxActors = 24,
	MaxPlayers = 24,
	-- 리더보드: 상위 N명 + 내 순위 한 줄(24명이 와도 목록이 넘치지 않는다)
	BoardRows = 5,
	HudHz = 5,
}

-- V2: 30초 자동 3슬롯 롤 ------------------------------------------------------
Config.SlotRoll = {
	SlotCount = 3,
	Interval = 30,
	MinKeepSeconds = 5,
	SwapCooldown = 0.15,
	-- 슬롯 잠금: 카드 1칸을 다음 자동 롤에서 그대로 유지한다(롤 한 번에 소모, 기본 제공)
	LockCooldown = 0.25, -- 토글 연타 방지(초, 서버 판정)
	LockRollGrace = 2.6, -- 롤 적용 직후 롤 연출(약 2.5초) 동안은 잠금 토글을 받지 않는다(재잠금 역전 방지)
	-- 합 100. 3슬롯 롤당 Mythic >= 1 확률 = 1 - 0.97^3 = 8.73%
	Weights = { common = 44, uncommon = 28, rare = 16, epic = 9, mythic = 3 },
	PityRolls = 10,
	PityMythicShare = 0.25,
	PairDmgBonus = 0.15,
	PairCdReduce = 0.15,
	TripleDmgBonus = 0.30,
	TripleCdReduce = 0.25,
	TripleUltFill = 100,
}

-- V2: 클라이언트 타격감 · 슬롯 롤 연출 ---------------------------------------
Config.Fx = {
	BaseFov = 72,
	Hitstop = { light = 0.04, heavy = 0.08, ult = 0.14 },
	Shake = { light = 0.25, heavy = 0.65, ult = 1.25 },
	FovPunch = { light = 2, heavy = 5, ult = 10 },
	MaxDebrisParts = 40,
	DebrisLife = 3.5,
	DustLife = 0.45,
	SparkLife = 0.22,
	-- 슬롯 롤: 릴이 도는 시간(첫 슬롯이 멈추는 시각)과 왼쪽부터 하나씩 멈추는 간격.
	-- 정지 시각 1.00 / 1.38 / 1.76초, 마지막 정지 +RollSettleDelay = settle(결과 문구·효과음), settle +RollResultHold = 롤 연출 종료(전체 2.53초).
	RollFirstStop = 1.00,
	RollStagger = 0.38,
	RollSettleDelay = 0.22,
	RollResultHold = 0.55,
	RollPopScale = 1.12, -- 슬롯 바가 이미 RollBarScale 배로 커진 상태에서 얹는 펀치(rollGeometry 는 펑을 포함하지 않는다)
	-- 롤 글자 릴: 초당 스쳐 가는 칸 수 / 정지 시 Quad Out 감속 시간 / 3번 슬롯 시너지 예고(멈추기 전 맥박 구간) /
	-- Epic·Mythic 빛줄기 수명(전투 시야를 가리지 않게 슬롯 바 주변에만)
	RollScrollSpeed = 16,
	RollDecelTime = 0.42,
	-- 2D 기울기 그래프: 슬롯이 하나 잠길 때마다(n = 잠긴 수) 카드 회전 = -RollTiltDeg × n,
	-- 카드 i 의 y 오프셋 = -(i-1) × RollTiltStepY × n (오른쪽으로 갈수록 계단식으로 올라간다).
	-- 3번 정지 +RollTiltReturnDelay 뒤 RollTiltReturnTime(Back Out)으로 0 으로 탄성 복귀. 한 단계 이동은 RollTiltStepTime.
	RollTiltDeg = 4,
	RollTiltStepY = 8,
	RollTiltStepTime = 0.14,
	RollTiltReturnDelay = 0.18,
	RollTiltReturnTime = 0.32,
	-- 카드 중심을 잇는 추세선(슬롯 바 뒤)
	RollTrendThickness = 2,
	-- 롤 시작 시 슬롯 바 확대(UIScale). 화면 폭을 넘지 않게 Hud 가 상한을 건다(좁은 폰에서는 1에 가까워진다).
	RollBarScale = 1.55,
	RollBarScaleTime = 0.2,
	-- 확대된 바 때문에 결과 배너가 내려갈 때, 확대된 바 아래변에서 띄우는 여유(px). 복귀 오버슈트·아래 이동분을 흡수한다.
	RollBannerGap = 12,
	-- 3번 정지 기울기가 위 줄(ROLL 타이머·KO 칩)·상단바·터치 버튼을 침범하지 않게 Hud.rollGeometry 가 y 상승량을 줄이거나(k)
	-- 모든 카드를 아래로 내릴 수 있는(d) 최대 px. 넓은 화면은 k=1, d=0 이라 스펙 수치 그대로다.
	RollTiltMaxDrop = 8,
	-- 모바일 세로 2+1 배치에서 아랫줄(3번)을 내리는 최대 px(r×n/3). 회전한 윗줄 카드와 겹치지 않게 Hud.rollGeometry 가 정한다.
	RollStackDrop = 12,
	-- 예고 맥박: 2번 정지 후 RollTeaseDelay 뒤 첫 맥박, RollTeaseLead/2 간격 두 번, 마지막 맥박 후 RollTeaseLead/2 뒤 3번 정지.
	-- 1·2번이 같을 때만 3번 정지가 그만큼 늦어진다(Hud.rollSchedule 이 Hud·Fx 공용 계산).
	RollTeaseLead = 0.34,
	RollTeaseDelay = 0.08,
	RollBeamTime = 0.4,
	-- 베기 리본(스윙 궤적) 수명, 궁 임팩트 홀드, 파편/스파크 상한, 관전자 감쇠 거리
	SwingLife = 0.22,
	ImpactHold = 0.14,
	DustCap = 24,
	SparkCap = 48,
	SpectatorRange = 80,
	FlashCap = 20,
	-- 다수 동시 전투 과부하 방지(클라이언트): 내 타격이 아닌 먼 교전은 VFX/숫자를 생략하고 동시 표시 수를 제한
	FarVfxCut = 0.12, -- relevance 가 이 값 미만이면 스파크/먼지/플레어 생략(소리만 약하게)
	DamageNumberRange = 70, -- 이 거리 밖의 남의 타격 숫자는 띄우지 않는다
	DamageNumberCap = 10, -- 동시 표시 상한
	-- 피격 플레어(캐릭터에 겹치는 후광) 크기 배율과 수명. 0.15초 안팎으로 짧게 사라진다.
	HitFlareScale = { light = 1.3, heavy = 1.9, ult = 3.0 },
	HitFlareLife = 0.15,

	-- 임팩트 프레임: 4타 피니시 · 가드 브레이크 · 궁 임팩트에서 화면이 2프레임(0.066초) 흑백 대비 → 백색 섬광으로 번쩍인다.
	-- 내가 관여한 타격만, 직전 발동 뒤 Cooldown 초 안에는 다시 터지지 않는다(1초에 1번 이하 = 광과민성 가이드의 초당 3회 미만).
	ImpactFrameOn = true, -- 광과민성 배려: false 로 두면 임팩트 프레임(번쩍임)만 꺼지고 나머지 연출은 그대로
	ImpactFrameHold = 0.066,
	ImpactFrameCooldown = 1.0,
	ImpactFrameSpokes = 10,
	-- 방향성 카메라 펀치(스터드): 타격 방향으로 카메라가 밀렸다가 복귀한다(쉐이크와 별개, 히트스톱 중엔 유지)
	CamPunch = { light = 0.22, heavy = 0.7, ult = 1.4 },
	CamPunchDecay = 10,
	-- 가드 적중 파란 충격파 / 가드 브레이크 8조각 큐브 파편
	GuardShockLife = 0.34,
	GuardCubeLife = 0.3,
	BreakShards = 8,
	BreakShardLife = 0.65,
	BreakShardSpeed = 22,
	-- 대시 잔상(몸통·머리 2파트 × GhostCount 장, GhostGap 간격, GhostLife 수명). 기상 대시는 연청색.
	GhostCount = 3,
	GhostGap = 0.06,
	GhostLife = 0.15,
	-- 다운슬램(4타/궁 적중 시 지면) 각진 파편 수와 같은 자리 재발동 간격 / 벽 균열 수명
	SlamShards = 10,
	SlamThrottle = 0.35,
	WallCrackLife = 2.2,
	-- 피니셔 그랩(4타 + 대상 HP 25% 이하): 카메라 푸시인(스터드)·기울기(도)·길이(초), 각진 파편 수
	FinisherDuration = 1.2,
	FinisherPush = 5,
	FinisherTilt = 3,
	FinisherShards = 8,
	-- 궁 컷씬 문법(Cutscene.lua): 레터박스 높이 비율, 배경 어둡게(ColorCorrection), 임팩트 직전 슬로모션, 종료 후 카메라 복귀
	Cut = {
		Letterbox = 0.10,
		DimBrightness = -0.22,
		DimSaturation = -0.3,
		DimContrast = 0.15,
		BlackoutTime = 0.12, -- 진입 암전 컷
		SlowScale = 0.3, -- 임팩트 직전 월드 VFX/카메라 진행 배율
		SlowWindow = 0.34, -- 임팩트 직전 이 시간 동안 슬로모션
		SlowZoom = 14, -- 슬로모션 중 FOV 를 이만큼 좁힌다(줌인)
		ReturnBlend = 0.28, -- 컷씬 종료 후 카메라가 추적 시점으로 되돌아오는 시간
		TitleLife = 1.3, -- 궁 이름 타이포가 화면에 머무는 시간 상한
	},
}

-- V4: HUD 캐주얼 개편 -----------------------------------------------------------
-- HUD 의 모든 숫자는 여기에만 둔다(Hud.lua 는 이 표를 읽기만 한다).
Config.Hud = {
	-- 기준 해상도 4단. ref = min(w * 9 / 16, h) 를 이 표에서 선형 보간한다(범위 밖은 양 끝 값).
	-- s: 상단 패널·글자 배율, card: 슬롯 카드 {가로, 세로}
	Tiers = {
		{ w = 1920, h = 1080, s = 1.00, card = { 176, 92 } },
		{ w = 1280, h = 720, s = 0.85, card = { 152, 80 } },
		{ w = 850, h = 480, s = 0.72, card = { 136, 76 } },
		{ w = 640, h = 360, s = 0.62, card = { 128, 72 } },
	},
	-- safe rect: HUD 영역(상단바 아래) 대비 비율
	Safe = { top = 0.08, bottom = 0.06, side = 0.04 },
	Gap = 8, -- 상단 4개(statusPanel/rollTimer/koChip/slotBar)와 슬롯 바 아래 흐름 사이 최소 여백(테두리·그림자 제외)
	-- 캐주얼 시각 언어: 외곽선 · 라운드 · 아래 오프셋 그림자 · 버튼 눌림
	Outline = 2,
	Radius = 10,
	Shadow = 2,
	PressDepth = 2,
	-- 상단 한 줄 기본 크기(s 를 곱한다) / 최소값
	TopH = 60, TopMinH = 44,
	StatusW = 220, StatusMinW = 120,
	TimerW = 170, TimerMinW = 74,
	KoW = 150, KoMinW = 84,
	BannerH = 40, BannerMinH = 30,
	CenterH = 28,
	FlowMin = { banner = 24, center = 20, combo = 24 }, -- 세로가 모자란 작은 PC 창에서 흐름 줄 높이 하한
	ComboH = 34,
	ComboSize = { min = 20, max = 30 },
	-- 슬롯 카드: 최소 128x72 아래로는 줄이지 않는다. 좁은 화면은 롤 중 슬롯 바 전체를 확대해 읽는다.
	CardMin = { 128, 72 },
	CardGap = 6,
	RarityBand = 4, -- 카드 상단 희귀도 색 띠 두께
	OddsMinText = 11, -- 확률 글자 최소 크기
	MinContrast = 4.5, -- 확률 글자 대비(WCAG)
	NameMaxLines = 2,
	-- 롤 확대·기울기는 Config.Fx.RollBarScale / RollTilt* 가 정한다. 상단 칩·ROLL 타이머와 슬롯 바 사이 세로 간격은
	-- 확대된 바가 기울어 올라가는 높이만큼 확보하되(Hud.tiltReserve) 이 값(px)을 넘기지 않고, 아래 흐름이 모자라면 줄인다.
	TiltGapMax = 96,
	-- 슬롯 잠금 토글: 보이는 아이콘은 작게(Icon), 실제 누르는 투명 TextButton 은 크게(Hit >= 36). 둘은 따로 둔다.
	-- 아이콘은 카드 윗변에 걸쳐 시너지 태그 왼쪽(Gap px 띄움)에 놓고, 히트박스는 아이콘 윗변에서 아래로 Hit px(둘 다 윗변 위로 Lift px).
	SlotLock = { Icon = 18, Hit = 36, Gap = 4, MinHit = 36, Lift = 6 }, -- Lift: 카드 윗변 위 돌출 px. 줄 간격(CardGap) 이하여야 윗줄 카드를 침범하지 않는다
	CardTagLift = 11, -- 카드 윗변 위로 돌출되는 키캡·시너지 태그 높이(18px 알약의 절반 9 + 외곽선 2). 롤 확대 시 x1.55
	SlotMaxY = 0.30, -- 슬롯 바 윗변이 놓일 수 있는 가장 낮은 위치(HUD 높이 비율)
	-- 행동 버튼 5개: 지름 = 화면 높이 x BtnRatio (최소 BtnMin). 세로 화면은 폭의 BtnPortraitMaxW 를 넘지 않는다.
	BtnRatio = 0.12,
	BtnMin = 44,
	BtnMax = 88, -- PC 핫바 버튼 지름 상한(1920x1080 이상에서 과대 방지)
	TouchBtnMax = 96, -- 터치 도크 버튼 지름 상한(태블릿)
	BtnShrinkOk = 0.7, -- 세로 화면에서 슬롯 바 위 간격을 지키려고 버튼을 줄여도 되는 하한(지름 비율)
	BtnGap = 8,
	BtnPortraitMaxW = 0.2,
	JumpReserve = 140, -- 모바일 점프 버튼 자리(우하단 정사각형)
	ReadyPulse = { thick = 4, up = 0.08, down = 0.25 }, -- 쿨다운이 끝나는 순간 테두리가 1회 굵어졌다 돌아온다
	-- 피드백 레이어(전부 연출 전용, 판정은 서버)
	HitMarker = { life = 0.15, size = 30, arm = 10, thick = 3, outline = 1, pop = 1.4 }, -- 내 타격: 화면 중앙 X 마커
	HitArc = { span = 120, life = 0.5, thick = 8, edge = 0.03, segments = 9 }, -- 피격: 가장자리 방향 호
	SkillName = { life = 0.8, rise = 14, maxSize = 22, minSize = 13 }, -- 스킬 사용: 버튼 위 스킬명
	KillCam = { life = 1.5, zoom = 6, turn = 0.55, panelW = 300, panelH = 92, dim = 0.5 }, -- 사망: 킬캠 + KILLED BY
}

-- V2: 효과음(SFX) ------------------------------------------------------------
-- 전부 Creator Store 무료 오디오다. 2026-12-10 Studio 에서 ContentProvider:PreloadAsync 로
-- IsLoaded=true, TimeLength>0 을 확인한 ID 만 넣었다(괄호 안은 확인된 길이 초).
-- maxLength: 꼬리가 긴 소스를 이 시간(초)에서 잘라 겹침/소음을 막는다.
Config.Sfx = {
	Master = 1.0,
	MaxVoices = 20,
	RollOffMin = 14,
	RollOffMax = 90,
	Sounds = {
		hitLight = { id = "rbxassetid://126976659766267", volume = 0.55, speed = 1.2, maxLength = 0.55 }, -- Hit - Impact - Punch - Blunt (1.53)
		hitHeavy = { id = "rbxassetid://132555084427990", volume = 0.8, speed = 1.0, maxLength = 0.9 }, -- Hit - Punch - Impact - Blunt - Debris (1.62)
		swing = { id = "rbxassetid://74419593834838", volume = 0.45, speed = 1.1, maxLength = 0.7 }, -- Sword Swoosh Sound (0.88)
		block = { id = "rbxassetid://9125672551", volume = 0.6, speed = 1.15, maxLength = 0.7 }, -- Metal Impact, Sledge Hammer Hit on I-Beam (1.27)
		perfect = { id = "rbxassetid://9125740334", volume = 0.85, speed = 1.35, maxLength = 1.0 }, -- Pipe Impact, Light Metallic Ringing (1.28)
		guardBreak = { id = "rbxassetid://9125781216", volume = 0.7, speed = 0.8, maxLength = 0.9 }, -- Pot Clank Hit Metal Pan (1.68)
		dash = { id = "rbxassetid://120777847710409", volume = 0.5, speed = 1.0, maxLength = 0.7 }, -- momentum dash whoosh (0.87)
		slotSpin = { id = "rbxassetid://9119220620", volume = 0.5, speed = 1.0, maxLength = 0.8 }, -- Slot Machine 19, ticks and clicks (0.81)
		slotStop = { id = "rbxassetid://3299794881", volume = 0.6, speed = 1.0, maxLength = 0.6 }, -- Slot Machine Stop (0.58)
		winChime = { id = "rbxassetid://74417157313184", volume = 0.7, speed = 1.0, maxLength = 1.2 }, -- donation chime (1.15)
		jackpot = { id = "rbxassetid://125620971196322", volume = 0.8, speed = 1.0, maxLength = 2.5 }, -- slot machine win (2.52)
		ultCharge = { id = "rbxassetid://114129417539712", volume = 0.7, speed = 1.0, maxLength = 1.9 }, -- Charged Warp Sound Effect (1.85)
		ultImpact = { id = "rbxassetid://93530870983093", volume = 1.0, speed = 1.0, maxLength = 2.6 }, -- Explosion2 (4.84)
	},
}

return Config
