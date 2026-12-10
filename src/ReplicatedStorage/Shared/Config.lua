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
	-- 슬롯 롤: 릴이 도는 시간(첫 슬롯이 멈추는 시각)과 왼쪽부터 하나씩 멈추는 간격
	RollFirstStop = 0.45,
	RollStagger = 0.22,
	RollPopScale = 1.38,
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
