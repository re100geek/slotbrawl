--[[
	SLOTBRAWL · 매치 진행 (M0 정산 + M1 스핀 연동)

	로비 → R1 → 정산(하위 1명) → R2 → 정산(2명) → R3 → 정산(3명) → 결승 → 결과 → 로비 …
	라운드별 탈락 인원은 Config.Match.Rounds[].eliminate. 코인 순위가 곧 생존.
	정산 카운트다운 5초 후 바닥이 열린다. 세션 첫 매치 R1 은 온보딩 타임라인을 겸한다.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

local Roster = require(script.Parent:WaitForChild("Roster"))
local Net = require(script.Parent:WaitForChild("Net"))
local Telemetry = require(script.Parent:WaitForChild("Telemetry"))
local ArenaBuilder = require(script.Parent:WaitForChild("ArenaBuilder"))
local CoinService = require(script.Parent:WaitForChild("CoinService"))
local CombatService = require(script.Parent:WaitForChild("CombatService"))
local SpinService = require(script.Parent:WaitForChild("SpinService"))
local BotService = require(script.Parent:WaitForChild("BotService"))
local EventService = require(script.Parent:WaitForChild("EventService"))

local MatchService = {}

MatchService.phase = "lobby"
MatchService.phaseEndsAt = 0
MatchService.roundIndex = 0
MatchService.winner = nil
MatchService.pendingElimination = {}
MatchService.hudAccum = 0
MatchService.round1Humans = {}

local function rounds()
	return Config.Match.Rounds
end

-- 라운드 탈락 인원(설정값). 결승 인원 2명을 보장하도록 생존자 수로 클램프한다.
local function eliminateCount(index, aliveCount)
	local cfg = rounds()[index]
	local want = cfg and cfg.eliminate or Config.Match.EliminatePerRound
	return math.min(want, math.max(0, aliveCount - 2))
end

-- SpinService/CoinService 가 MatchService 를 require 하지 않고 읽는 공유 상태
local function syncRoster(roundStartedAt)
	Roster.phase = MatchService.phase
	Roster.roundIndex = MatchService.roundIndex
	if roundStartedAt then
		Roster.roundStartedAt = roundStartedAt
	end
end

local function userIdOf(actor)
	return actor.player and actor.player.UserId or 0
end

function MatchService.timeLeft()
	return math.max(0, MatchService.phaseEndsAt - Roster.now())
end

function MatchService.roundLabel()
	local list = rounds()
	local cfg = list[MatchService.roundIndex]
	return cfg and cfg.label or "LOBBY"
end

function MatchService.isActive()
	return MatchService.phase == "round"
end

local function teleport(actor, position)
	if not actor then
		return
	end
	if actor.isBot then
		actor.bot.pos = position
		actor.bot.vel = Vector3.new(0, 0, 0)
		if actor.bot.body then
			actor.bot.body.CFrame = CFrame.new(position)
		end
		return
	end
	local character = actor.player and actor.player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if hrp then
		pcall(function()
			hrp.CFrame = CFrame.new(position)
			hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
		end)
	end
end

MatchService.teleport = teleport

local function playerCount()
	local count = 0
	for _, actor in ipairs(Roster.all()) do
		if not actor.isBot then
			count = count + 1
		end
	end
	return count
end

function MatchService.beginMatch()
	Roster.resetMatch()
	CoinService.reset()
	EventService.reset()
	BotService.reset()
	CombatService.reset()
	SpinService.reset()

	local bots = 0
	if Config.Match.FillWithBots then
		bots = math.max(0, Config.Match.MaxActors - playerCount())
	end
	BotService.spawnBots(bots)

	local alive = Roster.all()
	for index, actor in ipairs(alive) do
		actor.spawnIndex = index
		teleport(actor, ArenaBuilder.spawnPosition(index))
		if not actor.isBot then
			actor.matchesPlayed = actor.matchesPlayed + 1
			if actor.matchesPlayed == 3 then
				Telemetry.record("match3_retained", {
					userId = userIdOf(actor),
					matchesPlayed = actor.matchesPlayed,
				}, actor.player)
			end
		end
	end
	MatchService.roundIndex = 0
	MatchService.startRound(1)
end

function MatchService.startRound(index)
	local list = rounds()
	local cfg = list[index]
	if not cfg then
		MatchService.startResults()
		return
	end
	MatchService.roundIndex = index
	MatchService.phase = "round"
	MatchService.phaseEndsAt = Roster.now() + cfg.duration
	MatchService.pendingElimination = {}
	ArenaBuilder.setRoundRadius(index)

	local alive = Roster.aliveActors()
	local pads = {}
	for i, actor in ipairs(alive) do
		pads[actor] = ArenaBuilder.spawnPosition(i)
		teleport(actor, pads[actor])
	end
	Roster.dangerCount = eliminateCount(index, #alive)
	syncRoster(Roster.now())

	-- 라운드 시작 보급: 온보딩 플레이어 앞 스타터 코인이 예산(RoundStartCoins)에서 먼저 나간다.
	local starters = 0
	if index == 1 then
		MatchService.round1Humans = {}
		for _, actor in ipairs(alive) do
			if not actor.isBot then
				table.insert(MatchService.round1Humans, actor)
				if Config.Onboarding.Enabled and actor.matchesPlayed == 1 and not actor.firstSpinDone then
					actor.onboard = true
					actor.onboardStep = "coins"
					actor.onboardStartedAt = Roster.now()
					starters = starters + CoinService.spawnStarter(actor, pads[actor])
				end
			end
		end
	end
	CoinService.spawnField(math.max(0, Config.Coin.RoundStartCoins - starters))

	Net.fireAll("Announce", {
		kind = "round",
		text = cfg.label,
		sub = string.format("%ds · %d PLAYERS", cfg.duration, #alive),
	})
end

function MatchService.startSettle()
	MatchService.phase = "settle"
	MatchService.phaseEndsAt = Roster.now() + Config.Match.SettleTime
	syncRoster()
	local ranked = Roster.ranks(true)
	local doomed = {}
	local count = eliminateCount(MatchService.roundIndex, #ranked)
	for i = #ranked, #ranked - count + 1, -1 do
		if ranked[i] then
			table.insert(doomed, ranked[i])
		end
	end
	MatchService.pendingElimination = doomed

	local names = {}
	for _, actor in ipairs(doomed) do
		table.insert(names, actor.name)
	end
	Net.fireAll("Announce", {
		kind = "settle",
		text = "FLOOR OPENING",
		sub = #names > 0 and ("OUT: " .. table.concat(names, " · ")) or "NO ONE FALLS",
	})
end

local function eliminate(actor)
	actor.alive = false
	actor.eliminatedAt = Roster.now()
	actor.rankAtEnd = actor.rank
	teleport(actor, ArenaBuilder.spectatorPosition(actor.rank or 1))
	Net.fireAll("Fx", { kind = "eliminated", id = actor.id, name = actor.name })
end

function MatchService.applyElimination()
	local doomed = MatchService.pendingElimination
	MatchService.pendingElimination = {}
	local list = rounds()

	local doomedSet = {}
	for _, actor in ipairs(doomed) do
		doomedSet[actor] = true
	end
	-- R1 정산 직후 계측: 탈락 처리 전 순위로 인간 플레이어별 기록
	local round1 = MatchService.roundIndex == 1
	if round1 then
		Roster.ranks(true)
		-- 정산 중 이탈로 이미 줄었을 수 있으니, 실제로 살아 있고 탈락 대상이 아닌 인원만 센다
		local survivors = 0
		for _, other in ipairs(Roster.aliveActors()) do
			if not doomedSet[other] then
				survivors = survivors + 1
			end
		end
		for _, actor in ipairs(MatchService.round1Humans) do
			if Roster.actors[actor.id] == actor then
				Telemetry.record("round1_complete", {
					userId = userIdOf(actor),
					survived = not doomedSet[actor] and actor.alive,
					rank = actor.rank,
					coin = actor.coin,
					aliveCount = survivors,
				}, actor.player)
			end
			-- 온보딩은 R1 한정: 이후 라운드에서 확정 잭팟이 새지 않게 끈다
			actor.onboard = false
			actor.onboardStep = nil
		end
	end

	for _, actor in ipairs(doomed) do
		if actor.alive then
			eliminate(actor)
		end
	end

	if MatchService.roundIndex >= #list then
		MatchService.startResults()
		return
	end

	if Roster.aliveCount() <= 2 then
		MatchService.startRound(#list)
	else
		MatchService.startRound(MatchService.roundIndex + 1)
	end
end

function MatchService.startResults()
	MatchService.phase = "results"
	MatchService.phaseEndsAt = Roster.now() + Config.Match.ResultsTime
	Roster.dangerCount = 0
	syncRoster()
	for _, actor in ipairs(Roster.all()) do
		actor.onboardStep = nil
		if not actor.isBot and actor.matchesPlayed >= 1 then
			Telemetry.record("perfect_guard_count", {
				userId = userIdOf(actor),
				count = actor.perfectGuards,
			}, actor.player)
		end
	end
	local ranked = Roster.ranks(true)
	local winner = ranked[1]
	MatchService.winner = winner
	Net.fireAll("Announce", {
		kind = "results",
		text = "WINNER",
		sub = winner and string.format("%s · %d COINS", winner.name, winner.coin) or "NO ONE",
	})
end

function MatchService.startLobby()
	MatchService.phase = "lobby"
	MatchService.phaseEndsAt = Roster.now() + Config.Match.LobbyTime
	MatchService.roundIndex = 0
	MatchService.winner = nil
	Roster.dangerCount = 0
	syncRoster()
	Net.fireAll("Announce", {
		kind = "lobby",
		text = "SLOTBRAWL",
		sub = "FIGHT FOR COINS. DON'T FINISH LAST.",
	})
end

-- 신규 플레이어 R1 타임라인: 10초 게이지 보충 → 25초 생존 구간 전환 (전부 서버 판정)
local function updateOnboarding()
	if Roster.phase ~= "round" or Roster.roundIndex ~= 1 or not Config.Onboarding.Enabled then
		return
	end
	local elapsed = Roster.now() - Roster.roundStartedAt
	for _, actor in ipairs(Roster.all()) do
		if actor.onboard and actor.alive and actor.onboardStep then
			if actor.onboardStep == "coins" and elapsed >= Config.Onboarding.SpinReadyAt then
				if actor.firstSpinDone then
					actor.onboardStep = "survive"
				else
					actor.gauge = Config.Spin.GaugeMax
					actor.onboardStep = "spin"
				end
			end
			if elapsed >= Config.Onboarding.SurvivePhaseAt then
				actor.onboardStep = "survive"
				if not actor.onboardBanner then
					actor.onboardBanner = true
					Net.fire(actor.player, "Announce", { kind = "onboard", text = "STAY ABOVE THE LINE!" })
				end
			end
		end
	end
end

function MatchService.broadcast()
	for _, actor in ipairs(Roster.all()) do
		if actor.player then
			local snapshot = Roster.snapshot(actor.player)
			snapshot.phase = MatchService.phase
			snapshot.timeLeft = MatchService.timeLeft()
			snapshot.roundLabel = MatchService.roundLabel()
			snapshot.roundIndex = MatchService.roundIndex
			snapshot.event = EventService.current()
			snapshot.arenaRadius = ArenaBuilder.radius
			Net.fire(actor.player, "State", snapshot)
		end
	end
end

function MatchService.update(dt)
	local now = Roster.now()

	Roster.purgeBuffs()
	SpinService.update(dt)
	CombatService.update(dt)
	BotService.update(dt, MatchService.phase == "round")
	if MatchService.phase == "round" then
		updateOnboarding()
		CoinService.update(dt)
	end
	EventService.update(dt, MatchService.phase == "round", MatchService.roundIndex)

	if now >= MatchService.phaseEndsAt then
		local phase = MatchService.phase
		if phase == "lobby" then
			MatchService.beginMatch()
		elseif phase == "round" then
			if MatchService.roundIndex >= #rounds() then
				MatchService.startResults()
			else
				MatchService.startSettle()
			end
		elseif phase == "settle" then
			MatchService.applyElimination()
		elseif phase == "results" then
			MatchService.startLobby()
		end
	end

	MatchService.hudAccum = MatchService.hudAccum + dt
	if MatchService.hudAccum >= 1 / Config.Match.HudHz then
		MatchService.hudAccum = 0
		MatchService.broadcast()
	end
end

function MatchService.onPlayerAdded(player)
	local actor = Roster.addPlayer(player)
	actor.spawnIndex = #Roster.all()
	if MatchService.phase == "round" or MatchService.phase == "settle" then
		actor.alive = false
		teleport(actor, ArenaBuilder.spectatorPosition(#Roster.all()))
	else
		teleport(actor, ArenaBuilder.spawnPosition(math.min(#Roster.all(), Config.Match.MaxActors)))
	end
	return actor
end

function MatchService.onCharacterAdded(player)
	local actor = Roster.actorForPlayer(player)
	if not actor then
		return
	end
	local position
	if actor.alive and MatchService.phase == "round" then
		position = ArenaBuilder.spawnPosition(math.max(1, actor.spawnIndex or 1))
	elseif not actor.alive then
		position = ArenaBuilder.spectatorPosition(actor.rank or 1)
	else
		position = ArenaBuilder.spawnPosition(math.max(1, actor.spawnIndex or 1))
	end
	teleport(actor, position)
end

return MatchService
