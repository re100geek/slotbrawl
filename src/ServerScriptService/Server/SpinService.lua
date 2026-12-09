--[[
	SLOTBRAWL · 스핀 팝 (M1, 기획안 5장)

	서버 권위 RNG. 클라이언트는 결과와 연출용 정보만 받는다.
	- 게이지가 차면 스핀(1.2초 연출, 그동안 공격 불가)
	- 3릴 6심볼(별=와일드), 순위 구간에 따라 별 가중치는 Config.Spin.StarWeight
	- 별 2개 = 잭팟(골든 10초), 별 3개 = 메가 잭팟
	- 결과 확인 후 리롤 토큰으로 릴 1개 다시 돌리기
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local SpinTable = require(Shared:WaitForChild("SpinTable"))

local Roster = require(script.Parent:WaitForChild("Roster"))
local Net = require(script.Parent:WaitForChild("Net"))
local Telemetry = require(script.Parent:WaitForChild("Telemetry"))

local SpinService = {}

local rng = SpinTable.newRng()

function SpinService.charge(actor, amount)
	if not actor or not actor.alive then
		return
	end
	actor.gauge = math.clamp(actor.gauge + amount, 0, Config.Spin.GaugeMax)
end

function SpinService.ready(actor)
	return actor and actor.alive and actor.gauge >= Config.Spin.GaugeMax and Roster.now() >= actor.spinUntil
end

local function payloadFor(actor)
	local pending = actor.pendingSpin
	if not pending then
		return nil
	end
	return {
		reels = pending.reels,
		kind = pending.outcome.kind,
		symbol = pending.outcome.symbol,
		tier = pending.outcome.tier,
		blurb = SpinTable.describe(pending.outcome),
		spinId = pending.id,
		windup = Config.Spin.Windup,
		window = Config.Spin.RerollWindow,
		tokens = actor.tokens,
		applied = pending.applied,
	}
end

function SpinService.pushState(actor)
	if actor.player then
		local payload = payloadFor(actor)
		if payload then
			Net.fire(actor.player, "Spin", payload)
		end
	end
end

----------------------------------------------------------------- 효과 적용
local function clearApplied(actor)
	local pending = actor.pendingSpin
	if not pending then
		return
	end
	if pending.buffRefs then
		for _, buff in ipairs(pending.buffRefs) do
			for i, existing in ipairs(actor.buffs) do
				if existing == buff then
					table.remove(actor.buffs, i)
					break
				end
			end
		end
	end
	if pending.goldenGranted then
		actor.goldenUntil = 0
	end
	pending.buffRefs = {}
	pending.goldenGranted = false
end

local function applyOutcome(actor, outcome)
	local now = Roster.now()
	local pending = actor.pendingSpin
	pending.buffRefs = pending.buffRefs or {}
	pending.applied = true
	if pending.pityToast then
		pending.pityToast = false
		Net.fire(actor.player, "Fx", { kind = "pity_spin" })
	end

	if outcome.kind == "mega" then
		actor.goldenUntil = now + Config.Spin.MegaGoldenDuration
		pending.goldenGranted = true
		SpinService.charge(actor, Config.Spin.GoldenGauge)
		Net.fireAll("Fx", { kind = "mega", name = actor.name })
		return "MEGA JACKPOT"
	elseif outcome.kind == "jackpot" then
		actor.goldenUntil = now + Config.Spin.GoldenDuration
		pending.goldenGranted = true
		SpinService.charge(actor, Config.Spin.GoldenGauge)
		Net.fireAll("Fx", { kind = "jackpot", name = actor.name })
		return "JACKPOT"
	elseif outcome.kind == "blank" then
		local buff = Roster.addBuff(actor, "blank", 0, Config.Spin.BlankDuration, { kind = "blank" })
		table.insert(pending.buffRefs, buff)
		SpinService.charge(actor, Config.Spin.GaugeMax * Config.Spin.BlankRefund)
		return "BLANK"
	end

	local duration = outcome.kind == "triple" and Config.Spin.TripleDuration or Config.Spin.PairDuration
	local buff = Roster.addBuff(actor, outcome.symbol, outcome.tier, duration, { kind = "symbol" })
	table.insert(pending.buffRefs, buff)
	return SpinTable.describe(outcome)
end

----------------------------------------------------------------- 스핀
function SpinService.spin(actor, opts)
	if not actor or not actor.alive then
		return false, "dead"
	end
	local now = Roster.now()
	if now < actor.spinUntil then
		return false, "busy"
	end
	if actor.gauge < Config.Spin.GaugeMax then
		return false, "gauge"
	end

	local rank = Roster.rankOf(actor)
	local aliveCount = Roster.aliveCount()
	local effectiveRank = rank > 0 and rank or aliveCount
	local starWeight = SpinTable.starWeightFor(effectiveRank, aliveCount)
	local tier = SpinTable.tierFor(effectiveRank, aliveCount)

	-- 확정 잭팟 판정: 온보딩 첫 스핀 > 하위권 천장 (둘 다 서버에서만 결정)
	local forcedFirst = Config.Onboarding.Enabled
		and Config.Onboarding.FirstSpinOutcome == "jackpot"
		and not actor.isBot
		and actor.onboard
		and not actor.firstSpinDone
		and Roster.phase == "round"
		and Roster.roundIndex == 1
	local pity = not forcedFirst
		and not actor.isBot
		and tier == "low"
		and actor.pityCount < Config.Spin.LowPityMaxPerMatch
		and actor.nonJackpotSpins >= Config.Spin.LowPityThreshold

	actor.gauge = 0
	actor.spinUntil = now + Config.Spin.Windup
	actor.pendingSpin = {
		id = string.format("%s-%d", actor.id, math.floor(now * 1000)),
		reels = nil,
		outcome = nil,
		revealAt = now + Config.Spin.Windup,
		rerollUntil = now + Config.Spin.Windup + Config.Spin.RerollWindow,
		buffRefs = {},
		applied = false,
		starWeight = starWeight,
	}

	local outcome
	if forcedFirst or pity then
		local reels = SpinTable.jackpotReels(rng)
		outcome = SpinTable.evaluate(reels)
		outcome.reels = reels
	else
		outcome = SpinTable.roll(rng, starWeight)
	end
	local pending = actor.pendingSpin
	pending.reels = outcome.reels
	pending.outcome = outcome

	local isJackpot = outcome.kind == "jackpot" or outcome.kind == "mega"
	if forcedFirst then
		actor.firstSpinDone = true
		-- 첫 판에서 천장이 또 터지는 이중 잭팟 방지
		actor.pityCount = Config.Spin.LowPityMaxPerMatch
		actor.nonJackpotSpins = 0
		if actor.onboardStep ~= nil then
			actor.onboardStep = "survive"
		end
		local seconds = now - actor.onboardStartedAt
		Telemetry.record("onboarding_spin_time", {
			userId = actor.player and actor.player.UserId or 0,
			seconds = math.floor(seconds * 10 + 0.5) / 10,
			withinTarget = seconds <= Config.Onboarding.SurvivePhaseAt,
		}, actor.player)
	elseif pity then
		actor.pityCount = actor.pityCount + 1
		actor.nonJackpotSpins = 0
		-- 토스트는 릴 결과가 나올 때(applyOutcome) 보낸다. 미리 보내면 잭팟이 먼저 드러난다.
		pending.pityToast = true
	elseif isJackpot then
		actor.nonJackpotSpins = 0
	else
		actor.nonJackpotSpins = actor.nonJackpotSpins + 1
	end

	Telemetry.record("spin_result_rank", {
		userId = actor.player and actor.player.UserId or 0,
		isBot = actor.isBot,
		tier = tier,
		rank = effectiveRank,
		kind = outcome.kind,
		symbol = outcome.symbol or "none",
		pity = pity,
		forcedFirst = forcedFirst,
	}, actor.player)

	SpinService.pushState(actor)
	return true, outcome
end

function SpinService.reroll(actor, reelIndex)
	local pending = actor and actor.pendingSpin
	local now = Roster.now()
	if not pending then
		return false, "no spin"
	end
	if now > pending.rerollUntil then
		return false, "window"
	end
	if actor.tokens <= 0 then
		return false, "tokens"
	end
	reelIndex = tonumber(reelIndex)
	if not reelIndex or reelIndex < 1 or reelIndex > 3 then
		return false, "reel"
	end

	clearApplied(actor)
	actor.tokens = math.max(0, actor.tokens - 1)

	local newReel = SpinTable.rollReel(rng, pending.starWeight)
	pending.reels[reelIndex] = newReel
	pending.outcome = SpinTable.evaluate(pending.reels)
	pending.applied = false
	if pending.outcome.kind == "jackpot" or pending.outcome.kind == "mega" then
		actor.nonJackpotSpins = 0
	end
	pending.rerollUntil = now + math.min(Config.Spin.RerollWindow, 3)

	applyOutcome(actor, pending.outcome)
	SpinService.pushState(actor)
	return true, pending.outcome
end

function SpinService.grantToken(actor, reason)
	if not actor then
		return false
	end
	if actor.tokens >= Config.Spin.MaxTokens then
		return false
	end
	actor.tokens = actor.tokens + 1
	Net.fire(actor.player, "Fx", { kind = "token", reason = reason or "guard", tokens = actor.tokens })
	return true
end

function SpinService.update(dt)
	local now = Roster.now()

	for _, actor in ipairs(Roster.all()) do
		-- 시간 경과 충전
		if actor.alive then
			SpinService.charge(actor, Config.Spin.Charge.perSecond * dt)
		end

		local pending = actor.pendingSpin
		if pending then
			if not pending.applied and now >= pending.revealAt then
				applyOutcome(actor, pending.outcome)
			end
			if now > pending.rerollUntil then
				actor.pendingSpin = nil
			end
		end
	end
end

function SpinService.reset()
	for _, actor in ipairs(Roster.all()) do
		actor.pendingSpin = nil
	end
end

return SpinService
