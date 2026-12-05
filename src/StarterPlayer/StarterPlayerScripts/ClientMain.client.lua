--[[
	SLOTBRAWL · 클라이언트 진입점

	Remote 를 받아 HUD·릴·연출·입력을 연결한다. 게임 판정은 전부 서버.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local actionRemote = remotes:WaitForChild("Action")
local stateRemote = remotes:WaitForChild("State")
local spinRemote = remotes:WaitForChild("Spin")
local fxRemote = remotes:WaitForChild("Fx")
local announceRemote = remotes:WaitForChild("Announce")

local Controllers = script.Parent:WaitForChild("Controllers")
local Hud = require(Controllers:WaitForChild("Hud"))
local Input = require(Controllers:WaitForChild("Input"))
local Reels = require(Controllers:WaitForChild("Reels"))
local Fx = require(Controllers:WaitForChild("Fx"))

local refs = Hud.build(playerGui)
local reels = Reels.new(refs, actionRemote)
local fx = Fx.new(refs)

local function moveDirection()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		local move = humanoid.MoveDirection
		return { move.X, 0, move.Z }
	end
	return { 0, 0, 0 }
end

Input.new(refs, actionRemote, moveDirection)

stateRemote.OnClientEvent:Connect(function(state)
	Hud.update(refs, state)
end)

spinRemote.OnClientEvent:Connect(function(payload)
	if payload and payload.applied then
		reels.onRerollResult(payload)
		return
	end
	reels.onSpin(payload)
end)

fxRemote.OnClientEvent:Connect(function(payload)
	fx.handle(payload)
end)

announceRemote.OnClientEvent:Connect(function(payload)
	if payload and (payload.kind == "lobby" or payload.kind == "results") then
		reels.clear()
	end
	fx.announce(payload)
end)

-- 카메라: 약간 높은 3인칭 (아레나 전체가 보이게)
local function setupCamera()
	local camera = workspace.CurrentCamera
	if camera then
		pcall(function()
			camera.FieldOfView = 78
		end)
		Hud.applyLayout(refs, camera.ViewportSize)
	end
end

player.CharacterAdded:Connect(function()
	task.wait(0.2)
	setupCamera()
end)
setupCamera()

RunService.RenderStepped:Connect(function()
	-- HUD 는 State 이벤트(초당 5회)로 갱신되므로 여기서는 하는 일이 없다.
end)

print("[SLOTBRAWL] client ready")
