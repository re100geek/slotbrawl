--[[
	SLOTBRAWL · 클라이언트 진입점 (V2)

	Remote 를 받아 HUD · 타격감(Fx) · 궁극기 컷씬 · 입력을 연결한다. 게임 판정은 전부 서버.
	Fx.step / Cutscene.step 은 카메라 갱신 직후(Camera 우선순위 + 1)에 돌려 쉐이크가 덮어써지지 않게 한다.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local actionRemote = remotes:WaitForChild("Action")
local stateRemote = remotes:WaitForChild("State")
local fxRemote = remotes:WaitForChild("Fx")
local announceRemote = remotes:WaitForChild("Announce")
local cutsceneRemote = remotes:WaitForChild("Cutscene")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

local Controllers = script.Parent:WaitForChild("Controllers")
local Hud = require(Controllers:WaitForChild("Hud"))
local Input = require(Controllers:WaitForChild("Input"))
local Fx = require(Controllers:WaitForChild("Fx"))
local Cutscene = require(Controllers:WaitForChild("Cutscene"))

local refs = Hud.build(playerGui)
local fx = Fx.new(refs)
local cutscene = Cutscene.new(playerGui, fx)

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

fxRemote.OnClientEvent:Connect(function(payload)
	fx.handle(payload)
	-- KO 는 Humanoid 를 죽이지 않으므로 Died 가 오지 않는다: 내가 KO 되면 여기서 카메라를 돌려준다
	if payload and payload.kind == "ko" and payload.victim == ("P:" .. tostring(player.UserId)) then
		cutscene.abort()
	end
end)

announceRemote.OnClientEvent:Connect(function(payload)
	fx.announce(payload)
end)

cutsceneRemote.OnClientEvent:Connect(function(payload)
	cutscene.play(payload)
end)

-- 카메라: 기본 FOV 와 HUD 배치
local function setupCamera()
	local camera = workspace.CurrentCamera
	if camera then
		pcall(function()
			camera.FieldOfView = Config.Fx.BaseFov
		end)
		Hud.applyLayout(refs, camera.ViewportSize)
	end
end

-- 사망/리스폰 때 컷씬이 카메라를 쥔 채 남지 않도록 즉시 복원한다(안전장치 ②)
local function watchCharacter(character)
	local humanoid = character:WaitForChild("Humanoid", 5)
	if humanoid then
		humanoid.Died:Connect(function()
			cutscene.abort()
		end)
	end
end

player.CharacterAdded:Connect(function(character)
	cutscene.abort()
	task.wait(0.2)
	setupCamera()
	watchCharacter(character)
end)
if player.Character then
	watchCharacter(player.Character)
end
setupCamera()

-- 화면 크기·회전·카메라 교체·입력 방식(터치 ↔ 키보드)이 바뀌면 HUD 를 즉시 다시 계산한다
local viewportConn = nil
local function relayout()
	local cam = workspace.CurrentCamera
	if cam then
		Hud.applyLayout(refs, cam.ViewportSize)
	end
end
local function watchViewport()
	if viewportConn then
		viewportConn:Disconnect()
		viewportConn = nil
	end
	local cam = workspace.CurrentCamera
	if cam then
		viewportConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(relayout)
		relayout()
	end
end
watchViewport()
pcall(function()
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchViewport)
	game:GetService("UserInputService"):GetPropertyChangedSignal("TouchEnabled"):Connect(relayout)
	game:GetService("GuiService"):GetPropertyChangedSignal("TopbarInset"):Connect(relayout)
end)

local function step(dt)
	fx.step(dt)
	cutscene.step(dt)
end

local bound = pcall(function()
	RunService:BindToRenderStep("SLOTBRAWL_Fx", Enum.RenderPriority.Camera.Value + 1, step)
end)
if not bound then
	RunService.RenderStepped:Connect(step)
end

print("[SLOTBRAWL] client ready " .. Config.Version)
