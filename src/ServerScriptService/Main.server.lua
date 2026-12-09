--[[
	SLOTBRAWL · 서버 부트스트랩

	아레나 생성 → 원격 이벤트 → 참가자 연결 → Heartbeat 로 매치 진행.
	모든 판정(공격/코인/스핀)은 이 서버 코드에서 확정된다.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

local ServerFolder = script.Parent:WaitForChild("Server")
local Net = require(ServerFolder:WaitForChild("Net"))
local Roster = require(ServerFolder:WaitForChild("Roster"))
local ArenaBuilder = require(ServerFolder:WaitForChild("ArenaBuilder"))
local CombatService = require(ServerFolder:WaitForChild("CombatService"))
local SpinService = require(ServerFolder:WaitForChild("SpinService"))
local MatchService = require(ServerFolder:WaitForChild("MatchService"))
local Telemetry = require(ServerFolder:WaitForChild("Telemetry"))

Net.setup()
ArenaBuilder.build()
MatchService.startLobby()

print(string.format("[SLOTBRAWL] server boot %s · arena r%d", Config.Version, ArenaBuilder.radius))

local lastActionAt = {}

local function attachCharacter(player)
	local connection
	connection = player.CharacterAdded:Connect(function()
		task.delay(0.15, function()
			MatchService.onCharacterAdded(player)
		end)
	end)
	if player.Character then
		task.delay(0.15, function()
			MatchService.onCharacterAdded(player)
		end)
	end
	return connection
end

local function onPlayerAdded(player)
	MatchService.onPlayerAdded(player)
	attachCharacter(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in ipairs(Players:GetPlayers()) do
	onPlayerAdded(player)
end

Players.PlayerRemoving:Connect(function(player)
	local actor = Roster.removePlayer(player)
	-- 탈락(낙하) 후 라운드/정산 중에 나가면 이탈 계측. 늦게 들어온 관전자(eliminatedAt = 0)는 제외.
	if actor and not actor.alive and actor.eliminatedAt > 0
		and (Roster.phase == "round" or Roster.phase == "settle") then
		Telemetry.record("elimination_quit", {
			userId = player.UserId,
			roundIndex = Roster.roundIndex,
			secondsAfterElim = math.floor((Roster.now() - actor.eliminatedAt) * 10 + 0.5) / 10,
		}, player)
	end
	lastActionAt[player] = nil
end)

local actionRemote = Net.get("Action")
actionRemote.OnServerEvent:Connect(function(player, action, arg)
	if type(action) ~= "string" then
		return
	end
	local now = os.clock()
	local last = lastActionAt[player] or 0
	if now - last < 0.02 then
		return
	end
	lastActionAt[player] = now

	local actor = Roster.actorForPlayer(player)
	if not actor then
		return
	end

	if action == "attack" then
		CombatService.attack(actor)
	elseif action == "guard" then
		CombatService.guard(actor, true)
	elseif action == "guard_off" then
		CombatService.guard(actor, false)
	elseif action == "dash" then
		CombatService.dash(actor, arg)
	elseif action == "spin" then
		SpinService.spin(actor)
	elseif action == "reroll" then
		SpinService.reroll(actor, arg)
	end
end)

RunService.Heartbeat:Connect(function(dt)
	MatchService.update(math.min(dt, 0.1))
end)
