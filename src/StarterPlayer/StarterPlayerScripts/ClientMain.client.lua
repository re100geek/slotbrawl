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
-- ⚙ 키 설정 패널: 리바인드 결과는 PC 핫바 키캡 배지에 즉시 반영된다
Hud.bindSettings(refs, Input)

stateRemote.OnClientEvent:Connect(function(state)
	Hud.update(refs, state)
end)

fxRemote.OnClientEvent:Connect(function(payload)
	fx.handle(payload)
	-- KO 는 Humanoid 를 죽이지 않으므로 Died 가 오지 않는다: 내가 KO 되면 여기서 카메라를 돌려준다
	if payload and payload.kind == "ko" and payload.victim == ("P:" .. tostring(player.UserId)) then
		cutscene.abort()
		Hud.cancelRoll(refs) -- 롤 연출 중 KO: 트윈·빛줄기·잔상 정리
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

-- 본인 머리 위 이름표/HP바는 숨긴다(서버가 PlayerToHideFrom 으로 이미 가리지만, 구버전 엔진 대비 이중 안전장치)
local function hideOwnTag(character)
	local hrp = character:WaitForChild("HumanoidRootPart", 5)
	if not hrp then
		return
	end
	local function hide(child)
		if child.Name == "SB_Tag" then
			pcall(function()
				child.Enabled = false
			end)
		end
	end
	for _, child in ipairs(hrp:GetChildren()) do
		hide(child)
	end
	hrp.ChildAdded:Connect(hide)
end

-- 사망/리스폰 때 컷씬이 카메라를 쥔 채 남지 않도록 즉시 복원한다(안전장치 ②)
local function watchCharacter(character)
	local humanoid = character:WaitForChild("Humanoid", 5)
	if humanoid then
		humanoid.Died:Connect(function()
			cutscene.abort()
			Hud.cancelRoll(refs)
		end)
	end
	task.spawn(hideOwnTag, character)
end

player.CharacterAdded:Connect(function(character)
	cutscene.abort()
	Hud.cancelRoll(refs)
	Hud.cancelKillcam(refs)
	fx.cancelKillCam()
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
	local uis = game:GetService("UserInputService")
	uis:GetPropertyChangedSignal("TouchEnabled"):Connect(relayout)
	-- 마지막 입력 장치가 바뀌면(마우스 ↔ 터치) PC 핫바 / 모바일 버튼을 즉시 바꾼다
	uis.LastInputTypeChanged:Connect(function()
		Hud.refreshInputMode(refs)
	end)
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
