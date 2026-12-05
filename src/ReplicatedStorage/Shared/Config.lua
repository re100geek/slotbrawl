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
	EliminatePerRound = 2,
	Rounds = {
		{ id = "R1", label = "ROUND 1", duration = 60 },
		{ id = "R2", label = "ROUND 2", duration = 60 },
		{ id = "R3", label = "ROUND 3", duration = 60 },
		{ id = "FINAL", label = "FINAL", duration = 45 },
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
	SpawnInterval = 2.0,
	MaxFieldCoins = 18,
	MaxDropCoins = 14,
	PickupRadius = 4.0,
	MagnetMultiplier = 2.0,
	MachineRadius = 8.5,
	MachineRate = 1.0,
	DropLifetime = 12,
	StartCoins = 0,
	SpinChargeOnPickup = 2,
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
	StarWeight = { top = 0.08, mid = 0.12, low = 0.18 },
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
