--[[
	SLOTBRAWL · 서버 부트스트랩 (V2)

	아레나(FFA 광장) 생성 → 원격 이벤트 → 참가자 연결 → Heartbeat 로 FFA 진행.
	접속 즉시 참전한다. 모든 판정(공격/스킬/궁극기/슬롯 롤/KO)은 이 서버 코드에서 확정된다.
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
local SlotService = require(ServerFolder:WaitForChild("SlotService"))
local CombatService = require(ServerFolder:WaitForChild("CombatService"))
local FfaService = require(ServerFolder:WaitForChild("FfaService"))

-- Reset Character 리스폰도 Config.FFA.RespawnTime 과 같은 템포로 맞춘다(기본 5초와 불일치 방지)
Players.RespawnTime = Config.FFA.RespawnTime

Net.setup()
ArenaBuilder.buildFfa()
FfaService.start()

print(string.format("[SLOTBRAWL] server boot %s · mode %s · arena r%d", Config.Version, Config.DefaultMode, ArenaBuilder.radius))

local lastActionAt = {}

local function attachCharacter(player)
	player.CharacterAdded:Connect(function()
		task.delay(0.15, function()
			FfaService.onCharacterAdded(player)
		end)
	end)
	if player.Character then
		task.delay(0.15, function()
			FfaService.onCharacterAdded(player)
		end)
	end
end

local function onPlayerAdded(player)
	if not FfaService.onPlayerAdded(player) then
		return -- 정원 초과로 거부됨
	end
	attachCharacter(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in ipairs(Players:GetPlayers()) do
	onPlayerAdded(player)
end

Players.PlayerRemoving:Connect(function(player)
	FfaService.onPlayerRemoving(player)
	lastActionAt[player] = nil
end)

-- 클라이언트 입력은 "요청"일 뿐이다. 가능 여부와 결과는 서버 서비스가 정한다.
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
	elseif action == "skill" then
		CombatService.skill(actor)
	elseif action == "ult" then
		CombatService.ult(actor)
	elseif action == "slot" then
		SlotService.switchSlot(actor, arg)
	elseif action == "lock" then
		SlotService.toggleLock(actor, arg)
	elseif action == "guard" then
		CombatService.guard(actor, true)
	elseif action == "guard_off" then
		CombatService.guard(actor, false)
	elseif action == "dash" then
		CombatService.dash(actor, arg)
	end
end)

RunService.Heartbeat:Connect(function(dt)
	FfaService.update(math.min(dt, 0.1))
end)
