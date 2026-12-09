--[[
	SLOTBRAWL · 스핀 팝 심볼 정의 (기획안 5장)

	서버가 이 표만 보고 확률을 계산한다. 클라이언트는 표시용 문구/글리프만 쓴다.
	- 심볼 5종: flame / speed / shield / magnet / bomb  (균등 가중치)
	- 별(star): 와일드. 순위 구간에 따라 가중치가 달라진다(수치는 Config.Spin.StarWeight).
]]

local Config = require(script.Parent:WaitForChild("Config"))

local SpinTable = {}

SpinTable.Order = { "flame", "speed", "shield", "magnet", "bomb" }

SpinTable.Symbols = {
	flame = {
		name = "FLAME",
		glyph = "🔥",
		color = { 255, 108, 64 },
		pair = { attack = 0.30, burn = 1 },
		triple = { attack = 0.60, burn = 2, burst = true },
		blurbPair = "ATK +30% · BURN +1",
		blurbTriple = "ATK +60% · FIRE BURST",
	},
	speed = {
		name = "SPEED",
		glyph = "⚡",
		color = { 255, 214, 84 },
		pair = { speed = 0.25, dashCd = 0.40 },
		triple = { speed = 0.40, dashAttack = true },
		blurbPair = "MOVE +25% · DASH -40%",
		blurbTriple = "MOVE +40% · DASH PUNCH",
	},
	shield = {
		name = "SHIELD",
		glyph = "🛡",
		color = { 96, 200, 255 },
		pair = { guardLoss = 0.50 },
		triple = { guardLoss = 1.0, guardRange = 1.3 },
		blurbPair = "COIN LOSS -50%",
		blurbTriple = "NO COIN LOSS",
	},
	magnet = {
		name = "MAGNET",
		glyph = "🧲",
		color = { 255, 96, 150 },
		pair = { magnet = 2.0 },
		triple = { magnet = 3.0, stealCoin = true },
		blurbPair = "PICKUP x2",
		blurbTriple = "PICKUP x3 · STEAL DROPS",
	},
	bomb = {
		name = "BOMB",
		glyph = "💣",
		color = { 150, 150, 168 },
		pair = { knockback = 1.50 },
		triple = { knockback = 1.5, blast = true },
		blurbPair = "KNOCKBACK +50%",
		blurbTriple = "BLAST FINAL HIT",
	},
	star = {
		name = "STAR",
		glyph = "⭐",
		color = { 255, 232, 120 },
		pair = {},
		triple = {},
		blurbPair = "GOLDEN MODE",
		blurbTriple = "MEGA JACKPOT",
	},
}

-- 랭크 구간: top(1~2위) / mid / low(하위 2명)
function SpinTable.starWeightFor(rank, aliveCount)
	local weights = Config.Spin.StarWeight
	return weights[SpinTable.tierFor(rank, aliveCount)]
end

function SpinTable.tierFor(rank, aliveCount)
	if aliveCount > 2 and rank <= 2 then
		return "top"
	elseif aliveCount > 2 and rank >= aliveCount - 1 then
		return "low"
	end
	return "mid"
end

local function newFallbackRng(seed)
	math.randomseed(seed or 1234567)
	return {
		NextNumber = function(_self)
			return math.random()
		end,
	}
end

function SpinTable.newRng(seed)
	local ok = pcall(function()
		return Random.new(0)
	end)
	if ok and Random then
		return Random.new(seed or os.clock() * 1000)
	end
	return newFallbackRng(seed)
end

local function pickFromOrder(rng)
	local index = math.floor(rng:NextNumber() * #SpinTable.Order) + 1
	if index < 1 then
		index = 1
	elseif index > #SpinTable.Order then
		index = #SpinTable.Order
	end
	return SpinTable.Order[index]
end

-- 일반 심볼 5종 중 균등 추첨 (별 제외). 천장·온보딩이 세 번째 릴을 채울 때 쓴다.
function SpinTable.pickNormal(rng)
	return pickFromOrder(rng)
end

-- 확정 잭팟(천장·온보딩)용 릴: 별 2개 + 일반 심볼 1개, 별 위치는 무작위로 섞는다.
function SpinTable.jackpotReels(rng)
	local reels = { "star", "star", "star" }
	local slot = math.min(3, math.floor(rng:NextNumber() * 3) + 1)
	reels[slot] = pickFromOrder(rng)
	return reels
end

-- 릴 1개: 별 확률만 starWeight, 나머지는 5종 균등.
function SpinTable.rollReel(rng, starWeight)
	if rng:NextNumber() < starWeight then
		return "star"
	end
	return pickFromOrder(rng)
end

-- 결과 판정: 별 2개 이상 = 잭팟, 그 외 별은 와일드로 쓴다.
function SpinTable.evaluate(reels)
	local stars = 0
	local counts = {}
	for _, id in ipairs(reels) do
		if id == "star" then
			stars = stars + 1
		else
			counts[id] = (counts[id] or 0) + 1
		end
	end

	if stars >= 3 then
		return { kind = "mega", symbol = "star", tier = 3, stars = stars }
	elseif stars == 2 then
		return { kind = "jackpot", symbol = "star", tier = 2, stars = stars }
	end

	local bestSymbol, bestCount = nil, 0
	for _, id in ipairs(SpinTable.Order) do
		local c = counts[id] or 0
		if c > bestCount then
			bestSymbol, bestCount = id, c
		end
	end

	if not bestSymbol then
		return { kind = "blank", symbol = nil, tier = 0, stars = stars }
	end

	if stars == 1 then
		if bestCount >= 2 then
			return { kind = "triple", symbol = bestSymbol, tier = 3, stars = stars }
		end
		return { kind = "pair", symbol = bestSymbol, tier = 2, stars = stars }
	end

	if bestCount >= 3 then
		return { kind = "triple", symbol = bestSymbol, tier = 3, stars = stars }
	elseif bestCount == 2 then
		return { kind = "pair", symbol = bestSymbol, tier = 2, stars = stars }
	end
	return { kind = "blank", symbol = nil, tier = 0, stars = stars }
end

function SpinTable.roll(rng, starWeight)
	local reels = {
		SpinTable.rollReel(rng, starWeight),
		SpinTable.rollReel(rng, starWeight),
		SpinTable.rollReel(rng, starWeight),
	}
	local outcome = SpinTable.evaluate(reels)
	outcome.reels = reels
	return outcome
end

function SpinTable.sym(id)
	return SpinTable.Symbols[id]
end

function SpinTable.describe(outcome)
	if not outcome then
		return ""
	end
	if outcome.kind == "mega" then
		return "MEGA JACKPOT · GOLDEN 12s"
	elseif outcome.kind == "jackpot" then
		return "JACKPOT · GOLDEN 10s"
	elseif outcome.kind == "blank" then
		return "BLANK · small boost + 50% gauge back"
	end
	local sym = SpinTable.Symbols[outcome.symbol]
	if not sym then
		return outcome.kind
	end
	local blurb = outcome.kind == "triple" and sym.blurbTriple or sym.blurbPair
	return string.format("%s %s · %s", sym.name, outcome.kind == "triple" and "x3" or "x2", blurb)
end

return SpinTable
