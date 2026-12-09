--[[
	SLOTBRAWL · 밸런스 설정 (M0 + M1 프로토타입)

	기획안 9장 "설정 값 분리" 원칙: 밸런스 수치는 전부 이 파일에 모은다.
	여기 값만 고치면 스핀 확률·전투·코인·라운드가 한 번에 바뀐다.
]]

local Config = {}

Config.Version = "v0.1.0-m1"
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
	VoidY = -22,
	SpawnRadius = 20,
	CenterRadius = 8.5,
	TileCount = 16,
	TileOpenPerRound = 2,
}

-- 전투 ---------------------------------------------------------------
Config.Combat = {
	Range = 7.5,
	FacingDot = 0.2,
	AttackCooldown = 0.36,
	ComboHits = 3,
	ComboWindow = 1.2,
	Knockback = 28,
	KnockbackFinal = 54,
	KnockbackLeaderBonus = 6,
	StunTime = 0.55,
	GuardMaxHold = 3,
	GuardRange = 1.15,
	PerfectGuardWindow = 0.25,
	PerfectGuardCoins = 2,
	DashCooldown = 3,
	DashPower = 62,
	DashVertical = 8,
	DashInvuln = 0.28,
	StealPercent = 0.10,
	StealMin = 1,
	StealMax = 3,
	StealMaxLeader = 4,
	FlawlessHitsForToken = 3,
	VoidPenalty = 3,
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
	Count = 7,
	Speed = 15,
	ChaseCoinBias = 0.62,
	GuardChance = 0.22,
	SpinAtGauge = 96,
	ThinkInterval = 0.25,
	AttackRange = 6.2,
	AttackCooldown = 0.75,
	KnockbackResist = 0.7,
	Names = { "Sparky", "Bolt", "Cog", "Zapp", "Tinny", "Fizz", "Gizmo" },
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

return Config
