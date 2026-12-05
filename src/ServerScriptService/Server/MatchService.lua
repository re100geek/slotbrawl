--[[
	SLOTBRAWL · 매치 진행 (M0 정산 + M1 스핀 연동)

	로비 → R1 → 정산(하위 2명 추락) → R2 → 정산 → R3 → 정산 → 결승 → 결과 → 로비 …
	코인 순위가 곧 생존. 정산 카운트다운 5초 후 바닥이 열린다.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

local Roster = require(script.Parent:WaitForChild("Roster"))
local Net = require(script.Parent:WaitForChild("Net"))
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

local function rounds()
	return Config.Match.Rounds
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
	end
	CoinService.spawnField(8)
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
	for i, actor in ipairs(alive) do
		teleport(actor, ArenaBuilder.spawnPosition(i))
	end
	CoinService.spawnField(6)

	Net.fireAll("Announce", {
		kind = "round",
		text = cfg.label,
		sub = string.format("%ds · %d PLAYERS", cfg.duration, #alive),
	})
end

function MatchService.startSettle()
	MatchService.phase = "settle"
	MatchService.phaseEndsAt = Roster.now() + Config.Match.SettleTime
	local ranked = Roster.ranks(true)
	local doomed = {}
	if #ranked > 2 then
		for i = #ranked, #ranked - Config.Match.EliminatePerRound + 1, -1 do
			if ranked[i] then
				table.insert(doomed, ranked[i])
			end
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
	Net.fireAll("Announce", { kind = "lobby", text = "SLOTBRAWL", sub = "MATCH STARTING" })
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
