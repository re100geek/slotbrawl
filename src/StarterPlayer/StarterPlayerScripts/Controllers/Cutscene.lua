--[[
	SLOTBRAWL · 궁극기 액션 컷씬 (클라이언트, V2 Step 1: 대표 5키트)

	서버가 Cutscene 이벤트(kitId/casterId/victimId/origin/look/duration/impactTime/beats)를 보내면
	3비트로 재생한다. 대미지·넉백·KO 는 서버가 impactTime 에 확정하므로, 여기서 지연/스킵돼도 판정은 같다.
	  Beat 1 기 모으기 클로즈업 → Beat 2 키트 시그니처 액션 → Beat 3 임팩트(히트스톱·쉐이크·크레이터)

	카메라를 쓰는 건 시전자와 그랩 피격자(= 로컬 플레이어가 관여한 경우)뿐이다.
	주변 관전자는 월드 VFX 와 거리 감쇠 쉐이크만 보고, 카메라 조작권은 그대로 유지한다.

	TSB 컷씬 문법(시전자·그랩 피격자의 화면에서만, 키트 무관 공통 레이어 — 신규 키트도 같은 문법을 받는다):
	  ① 암전 컷        진입 순간 검은 화면 0.12초 → 페이드 인
	  ② 시네마틱 레터박스 상·하 검은 띠(Config.Fx.Cut.Letterbox)가 슬라이드 인
	  ③ 배경 어둡게     ColorCorrectionEffect(밝기·채도↓)를 컷씬 동안만 붙인다
	  ④ 굵은 임팩트 타이포 궁 이름이 비트2에서 찍히고, 임팩트에서 흰색으로 한 번 더 터진다
	  ⑤ 슬로모션 줌     임팩트 직전 SlowWindow 동안 월드 VFX·카메라·내 애니메이션이 SlowScale 배로 느려지며 FOV 가 좁아진다
	  ⑥ 임팩트 프레임   임팩트 순간 흑백 → 반전 섬광 2프레임 + 흰 플래시 + 화면 여진
	  ⑦ 잔해 지속·카메라 복귀 임팩트 뒤 연기가 남고, 카메라는 추적 시점으로 ReturnBlend 초 동안 부드럽게 돌아온다

	카메라 고착 방지: 정상 종료 / 중단(abort) / 사망·리스폰 / duration + 0.5초 타임아웃 4경로가
	모두 restore() 로 모인다. restore() 는 pcall 로 CameraType.Custom, 레터박스·타이포·암전·색보정·시간 배율을 보장한다.
	정상 종료만 ReturnBlend 동안 부드럽게 복귀하고(실패 대비 failsafe 타이머 포함), 나머지 3경로는 즉시 복원한다.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local KitTable = require(Shared:WaitForChild("KitTable"))

local Cutscene = {}

local UP = Vector3.new(0, 1, 0)
local CUT = Config.Fx.Cut
local LETTERBOX = CUT.Letterbox
local SAFETY_PAD = 0.5
local IMPACT_HOLD = Config.Fx.ImpactHold

local function toVec(arr, fallback)
	if type(arr) == "table" and arr[1] then
		return Vector3.new(arr[1], arr[2], arr[3])
	end
	return fallback
end

local function smooth(u)
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

-- 카메라 키프레임: 비트마다 시작/끝 오프셋(시전자 기준 f=앞 r=오른쪽 h=위), 시선 대상, FOV, 손떨림
-- focus: caster / victim / mid / sky
local SHOTS = {
	elastic_brawler = {
		{ from = { f = 5.0, r = -1.4, h = 1.2 }, to = { f = 3.4, r = -0.9, h = 1.9 }, focus = "caster", fov = { 62, 50 }, shake = 0.05 },
		{ from = { f = 3.0, r = 7.5, h = 3.4 }, to = { f = 7.0, r = 6.0, h = 3.0 }, focus = "mid", fov = { 70, 74 }, shake = 0.30 },
		{ from = { f = -3.0, r = 4.0, h = 2.0 }, to = { f = -1.0, r = 5.0, h = 6.5 }, focus = "victim", fov = { 68, 80 }, shake = 0.40 },
	},
	nitro_striker = {
		{ from = { f = 6.0, r = 2.0, h = 5.5 }, to = { f = 4.0, r = -2.0, h = 8.0 }, focus = "caster", fov = { 66, 58 }, shake = 0.10 },
		{ from = { f = 10.0, r = 0.0, h = 3.0 }, to = { f = 8.0, r = 0.0, h = 9.0 }, focus = "victim", fov = { 74, 68 }, shake = 0.30 },
		{ from = { f = -8.0, r = 9.0, h = 3.0 }, to = { f = -10.0, r = 12.0, h = 7.0 }, focus = "victim", fov = { 72, 84 }, shake = 0.50 },
	},
	thunder_flash = {
		{ from = { f = 4.2, r = 1.0, h = 0.7 }, to = { f = 3.2, r = 0.6, h = 1.0 }, focus = "caster", fov = { 58, 46 }, shake = 0.04 },
		{ from = { f = 3.0, r = 0.0, h = 16.0 }, to = { f = 4.0, r = 3.0, h = 19.0 }, focus = "victim", fov = { 72, 66 }, shake = 0.20 },
		{ from = { f = -4.0, r = 8.0, h = 2.4 }, to = { f = -5.0, r = 10.0, h = 3.4 }, focus = "victim", fov = { 64, 78 }, shake = 0.45 },
	},
	saw_fiend = {
		{ from = { f = 3.6, r = 0.0, h = 1.6 }, to = { f = 2.6, r = 0.0, h = 1.8 }, focus = "caster", fov = { 64, 54 }, shake = 0.35 },
		{ from = { f = 5.0, r = 4.5, h = 2.4 }, to = { f = 4.0, r = -4.5, h = 2.8 }, focus = "victim", fov = { 76, 72 }, shake = 0.85 },
		{ from = { f = -2.0, r = 6.0, h = 7.5 }, to = { f = -2.0, r = 8.0, h = 3.0 }, focus = "victim", fov = { 70, 82 }, shake = 0.55 },
	},
	infinite_void = {
		{ from = { f = 4.0, r = 0.0, h = 1.8 }, to = { f = 3.0, r = 0.0, h = 2.0 }, focus = "caster", fov = { 60, 48 }, shake = 0.05 },
		{ from = { f = 9.0, r = 7.0, h = 3.6 }, to = { f = 12.0, r = 9.0, h = 5.0 }, focus = "sky", fov = { 72, 70 }, shake = 0.25 },
		{ from = { f = -6.0, r = 10.0, h = 4.0 }, to = { f = 18.0, r = 14.0, h = 6.0 }, focus = "mid", fov = { 70, 86 }, shake = 0.60 },
	},
}

-- SHOTS 에 없는 키트(Step 2 신규 10키트)도 같은 3비트 카메라를 받는다
local DEFAULT_SHOTS = {
	{ from = { f = 4.5, r = 0.0, h = 1.6 }, to = { f = 3.0, r = 0.0, h = 1.9 }, focus = "caster", fov = { 62, 50 }, shake = 0.06 },
	{ from = { f = 8.0, r = 6.0, h = 3.2 }, to = { f = 6.0, r = 5.0, h = 3.6 }, focus = "mid", fov = { 70, 72 }, shake = 0.30 },
	{ from = { f = -3.0, r = 6.0, h = 2.5 }, to = { f = -1.0, r = 7.0, h = 5.5 }, focus = "victim", fov = { 68, 80 }, shake = 0.45 },
}

local function frameOffset(frame, o)
	return frame.C + frame.F * o.f + frame.R * o.r + Vector3.new(0, o.h, 0)
end

local function focusPoint(frame, name)
	if name == "caster" then
		return frame.C + Vector3.new(0, 1.2, 0)
	elseif name == "victim" then
		return frame.V + Vector3.new(0, 1.0, 0)
	elseif name == "sky" then
		return frame.C + frame.F * 14 + Vector3.new(0, 16, 0)
	end
	return (frame.C + frame.V) / 2 + Vector3.new(0, 1.2, 0)
end

----------------------------------------------------------------- 월드 VFX 타임라인
-- 각 키트는 {t, fn} 이벤트 목록을 만든다. fn(ctx) 에서 Fx 프리미티브를 쓴다.
local function orb(fx, pos, radius, color, life, grow)
	fx.spawn("spark", {
		Shape = Enum.PartType.Ball,
		Material = Enum.Material.Neon,
		Color = color,
		Transparency = 0.25,
		Size = Vector3.new(1, 1, 1),
		CFrame = CFrame.new(pos),
	}, life, function(part, t)
		local d = radius * (grow and (0.25 + 0.75 * t) or 1) * (1 - 0.15 * t)
		part.Size = Vector3.new(d, d, d)
		part.Transparency = 0.25 + 0.75 * (t * t)
	end)
end

local function movingOrb(fx, from, to, radius, color, life)
	fx.spawn("spark", {
		Shape = Enum.PartType.Ball,
		Material = Enum.Material.Neon,
		Color = color,
		Transparency = 0.15,
		Size = Vector3.new(radius, radius, radius),
		CFrame = CFrame.new(from),
	}, life, function(part, t)
		part.CFrame = CFrame.new(from:Lerp(to, t))
		part.Transparency = 0.15 + 0.6 * t * t
	end)
end

local function starLines(fx, pos, color, count, length, phase)
	for i = 1, count do
		local angle = phase + (i - 1) * (math.pi * 2 * 2 / count) -- 별 모양으로 건너뛰는 각도
		local dir = Vector3.new(math.cos(angle), 0.0, math.sin(angle))
		fx.trail(pos + Vector3.new(0, 1, 0) - dir * (length / 2), dir, length, color)
	end
end

local function repeating(events, from, to, count, fn)
	for i = 0, count - 1 do
		local t = from + (to - from) * i / math.max(1, count - 1)
		table.insert(events, { t = t, fn = function(ctx)
			fn(ctx, i)
		end })
	end
end

local TIMELINES = {}

TIMELINES.elastic_brawler = function(events, p)
	local red, white = Color3.fromRGB(235, 72, 72), Color3.fromRGB(245, 245, 250)
	table.insert(events, { t = 0, fn = function(c)
		orb(c.fx, c.frame.C + c.frame.F * 1.6 + Vector3.new(0, 1.5, 0), 7, white, p.b1, true)
		c.fx.dust(c.frame.C - Vector3.new(0, 2.8, 0), 6)
	end })
	repeating(events, p.b1, p.b2, 14, function(c, i)
		local at = c.frame.V + Vector3.new((i % 3 - 1) * 1.2, 0.6 + (i % 4) * 0.5, 0)
		c.fx.sparks(at, red, 4)
		c.fx.hitstop(0.02)
		c.shake(0.35)
	end)
	table.insert(events, { t = p.b2, fn = function(c)
		c.fx.trail(c.frame.V - Vector3.new(0, 1.5, 0), UP, 10, red)
	end })
end

TIMELINES.nitro_striker = function(events, p)
	local orange, smoke = Color3.fromRGB(255, 132, 36), Color3.fromRGB(70, 66, 72)
	repeating(events, 0, p.b1, 4, function(c, i)
		c.fx.ring(c.frame.C + Vector3.new(0, 1 + i * 1.4, 0), orange, 6 + i)
		c.fx.dust(c.frame.C + Vector3.new(0, i * 1.4 - 1.8, 0), 3)
	end)
	repeating(events, p.b1, p.b2, 8, function(c, i)
		local angle = i * 0.9
		local ring = c.frame.V + Vector3.new(math.cos(angle) * 3, 8 - i * 0.9, math.sin(angle) * 3)
		c.fx.sparks(ring, orange, 5)
		orb(c.fx, ring, 2.4, smoke, 0.35, false)
	end)
end

TIMELINES.thunder_flash = function(events, p)
	local yellow, white = Color3.fromRGB(255, 224, 56), Color3.fromRGB(240, 248, 255)
	table.insert(events, { t = 0, fn = function(c)
		c.flash(Color3.fromRGB(10, 12, 24), 0.45)
		c.fx.ring(c.frame.C - Vector3.new(0, 2.7, 0), yellow, 7)
	end })
	repeating(events, p.b1, p.b2, 6, function(c, i)
		starLines(c.fx, c.frame.V, yellow, 1, 15, i * 1.2566)
		c.fx.sparks(c.frame.V + Vector3.new(0, 1, 0), white, 3)
		c.shake(0.3)
	end)
end

TIMELINES.saw_fiend = function(events, p)
	local orange, red, steel = Color3.fromRGB(255, 92, 34), Color3.fromRGB(236, 42, 62), Color3.fromRGB(164, 170, 182)
	table.insert(events, { t = 0, fn = function(c)
		orb(c.fx, c.frame.C + Vector3.new(0, 1.2, 0) + c.frame.F * 1.2, 6, orange, p.b1, true)
		c.fx.sparks(c.frame.C + Vector3.new(0, 1.4, 0), steel, 6)
	end })
	repeating(events, p.b1, p.b2, 8, function(c, i)
		local angle = i * 2.4
		local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
		c.fx.trail(c.frame.V + Vector3.new(0, 1.2, 0) - dir * 4, dir, 8, red)
		c.fx.sparks(c.frame.V + Vector3.new(0, 1.2, 0), orange, 5)
		c.shake(0.55)
	end)
	table.insert(events, { t = p.b2, fn = function(c)
		c.fx.trail(c.frame.V - Vector3.new(0, 2.6, 0) - c.frame.F * 6, c.frame.F, 14, red)
	end })
end

TIMELINES.infinite_void = function(events, p)
	local violet, cyan, crimson = Color3.fromRGB(164, 72, 255), Color3.fromRGB(64, 210, 255), Color3.fromRGB(255, 58, 92)
	table.insert(events, { t = 0, fn = function(c)
		c.flash(Color3.fromRGB(6, 4, 18), 0.6)
		orb(c.fx, c.frame.C + Vector3.new(0, 14, 0), 10, violet, p.b1, true)
	end })
	local front = function(c)
		return c.frame.C + c.frame.F * 10 + Vector3.new(0, 3, 0)
	end
	table.insert(events, { t = p.b1, fn = function(c)
		local at = front(c)
		movingOrb(c.fx, at - c.frame.R * 6, at, 3, cyan, p.b2 - p.b1)
		movingOrb(c.fx, at + c.frame.R * 6, at, 3, crimson, p.b2 - p.b1)
	end })
	table.insert(events, { t = p.b2, fn = function(c)
		orb(c.fx, front(c), 12, violet, p.impact - p.b2, true)
		c.fx.ring(c.frame.C + c.frame.F * 10 - Vector3.new(0, 2.7, 0), violet, 10)
	end })
end

-- TIMELINES 에 없는 키트: 키트 대표색 오브 충전 → 피격자에게 스파크 연타 → 임팩트
TIMELINES.default = function(events, p)
	table.insert(events, { t = 0, fn = function(c)
		orb(c.fx, c.frame.C + c.frame.F * 1.4 + Vector3.new(0, 1.4, 0), 6, c.color, p.b1, true)
		c.fx.ring(c.frame.C - Vector3.new(0, 2.7, 0), c.color, 7)
	end })
	repeating(events, p.b1, p.b2, 6, function(c, i)
		local at = c.frame.V + Vector3.new((i % 3 - 1) * 1.2, 0.8 + (i % 3) * 0.5, 0)
		c.fx.sparks(at, c.color, 4)
		c.shake(0.3)
	end)
end

-- 비트3 공통(임팩트 시점): 키트 대표색 폭발 + 크레이터 + 링
local function impactEvent(events, p, kitId)
	table.insert(events, { t = p.impact, fn = function(c)
		local ground = c.frame.V - Vector3.new(0, 2.8, 0)
		if kitId == "infinite_void" then
			-- 빔형: 소멸 구체가 전장을 가로지른다
			local from = c.frame.C + c.frame.F * 8 + Vector3.new(0, 3, 0)
			local to = c.frame.C + c.frame.F * p.range + Vector3.new(0, 3, 0)
			movingOrb(c.fx, from, to, 12, c.color, math.max(0.3, p.duration - p.impact))
			c.fx.trail(c.frame.C + Vector3.new(0, 3, 0), c.frame.F, p.range, c.color)
			-- 링/크레이터는 바닥 높이에: to 는 이미 공중(+3)이라 ground 의 Y 를 쓴다
			local landing = Vector3.new(to.X, ground.Y, to.Z)
			c.fx.ring(landing, c.color, 14)
			c.fx.crater(landing, 12, nil)
		else
			c.fx.crater(ground, 12, nil)
			c.fx.ring(ground, c.color, 16)
			c.fx.ring(ground, Color3.fromRGB(255, 255, 255), 10)
			orb(c.fx, c.frame.V + Vector3.new(0, 1, 0), 9, c.color, 0.5, true)
		end
		c.fx.dust(ground, 6)
		-- 임팩트 연출: 흰 화면 플래시 + 반구 돔 + 핵 폭발 + 스파크 폭죽 + 효과음, 카메라는 본진동 뒤 여진이 한 번 더 온다
		c.flash(Color3.fromRGB(255, 255, 255), 0.4)
		c.fx.dome(ground + Vector3.new(0, 0.5, 0), c.color, 13, 0.55)
		c.fx.flare(c.frame.V + Vector3.new(0, 1.5, 0), c.color, 9)
		c.fx.sparks(c.frame.V + Vector3.new(0, 1.5, 0), c.color, 12)
		c.sfx("ultImpact", c.frame.V)
		-- ⑥ 임팩트 프레임(흑백→반전 2프레임) + 타이포 터짐 + 색보정 섬광, ⑦ 컷씬이 끝난 뒤에도 남는 연기 덩어리
		c.impactFrame()
		c.titlePunch()
		c.gradeFlash()
		for i = 1, 3 do
			local at = c.frame.V + Vector3.new((i - 2) * 2.2, 0.5, (i % 2) * 1.6)
			c.fx.spawn("dust", {
				Shape = Enum.PartType.Ball,
				Color = Color3.fromRGB(88, 84, 92),
				Transparency = 0.45,
				Size = Vector3.new(3, 3, 3),
				CFrame = CFrame.new(at),
			}, 1.8, function(part, t)
				local s = 3 + 4 * t
				part.Size = Vector3.new(s, s, s)
				part.Transparency = 0.45 + 0.55 * t
				part.CFrame = CFrame.new(at + Vector3.new(0, 3.2 * t, 0))
			end)
		end
		c.fx.hitstop(Config.Fx.Hitstop.ult)
		c.shake(Config.Fx.Shake.ult, Config.Fx.FovPunch.ult)
		task.delay(0.22, function()
			c.shake(Config.Fx.Shake.ult * 0.45, Config.Fx.FovPunch.ult * 0.3)
		end)
		c.hold(IMPACT_HOLD)
	end })
end

----------------------------------------------------------------- 컨트롤러
-- 복귀 시선 보간. 시작/목표 시선이 정반대면 u≈0.5 에서 Lerp 결과가 영벡터가 되고,
-- CFrame.new(pos, pos + 0) 은 NaN 카메라를 만든다. 영벡터 근처면 목표 시선으로 대체하고,
-- 값이 깨졌으면(NaN) nil 을 돌려 호출부가 이번 프레임 갱신을 건너뛰게 한다. 항상 단위벡터 또는 nil.
function Cutscene.blendLook(fromLook, toLook, u)
	local dir = fromLook:Lerp(toLook, u)
	if dir.X ~= dir.X or dir.Y ~= dir.Y or dir.Z ~= dir.Z then
		return nil
	end
	if dir.Magnitude < 0.01 then
		dir = toLook
	end
	if dir.Magnitude < 0.001 then
		return nil
	end
	return dir.Unit
end

function Cutscene.new(playerGui, fx)
	local self = {}
	local player = Players.LocalPlayer
	local localId = player and ("P:" .. tostring(player.UserId)) or nil
	local clock = 0
	local runs = {}
	local cameraRun = nil
	local returning = nil
	local grade = nil
	local slowOn = false
	local titleToken = 0
	local barsToken = 0
	self.restores = 0

	-- 화면 UI: 레터박스 상/하 띠 · 암전 · 궁 이름 타이포 ------------------------------------
	local gui = Instance.new("ScreenGui")
	gui.Name = "SLOTBRAWL_CUTSCENE"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 20
	gui.Parent = playerGui

	local blackout = Instance.new("Frame")
	blackout.Name = "Blackout"
	blackout.Size = UDim2.fromScale(1, 1)
	blackout.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	blackout.BackgroundTransparency = 1
	blackout.BorderSizePixel = 0
	blackout.Active = false
	blackout.Visible = false
	blackout.ZIndex = 1
	blackout.Parent = gui
	self.blackout = blackout

	local title = Instance.new("TextLabel")
	title.Name = "UltTitle"
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	title.Position = UDim2.fromScale(0.5, 0.74)
	title.Size = UDim2.fromScale(0.92, 0.16)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBlack
	title.TextScaled = true
	title.TextColor3 = Color3.fromRGB(255, 255, 255)
	title.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	title.TextStrokeTransparency = 1
	title.TextTransparency = 1
	title.Text = ""
	title.Visible = false
	title.ZIndex = 5
	title.Parent = gui
	local titleScale = Instance.new("UIScale")
	titleScale.Parent = title
	self.title = title

	local function bar(name, anchorY)
		local frame = Instance.new("Frame")
		frame.Name = name
		frame.AnchorPoint = Vector2.new(0, anchorY)
		frame.Position = UDim2.fromScale(0, anchorY)
		frame.Size = UDim2.fromScale(1, LETTERBOX)
		frame.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
		frame.BorderSizePixel = 0
		frame.Visible = false
		frame.ZIndex = 8
		frame.Parent = gui
		return frame
	end
	self.top = bar("LetterboxTop", 0)
	self.bottom = bar("LetterboxBottom", 1)
	self.gui = gui

	local function setLetterbox(visible)
		barsToken = barsToken + 1
		self.top.Visible = visible
		self.bottom.Visible = visible
		if visible then
			self.top.Size = UDim2.fromScale(1, 0)
			self.bottom.Size = UDim2.fromScale(1, 0)
			local info = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			TweenService:Create(self.top, info, { Size = UDim2.fromScale(1, LETTERBOX) }):Play()
			TweenService:Create(self.bottom, info, { Size = UDim2.fromScale(1, LETTERBOX) }):Play()
		end
	end

	-- 정상 종료: 띠가 부드럽게 접힌다(그 사이 새 컷씬이 시작되면 barsToken 이 달라져 건드리지 않는다)
	local function foldLetterbox()
		barsToken = barsToken + 1
		local token = barsToken
		local info = TweenInfo.new(CUT.ReturnBlend, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		TweenService:Create(self.top, info, { Size = UDim2.fromScale(1, 0) }):Play()
		TweenService:Create(self.bottom, info, { Size = UDim2.fromScale(1, 0) }):Play()
		task.delay(CUT.ReturnBlend + 0.05, function()
			if barsToken == token then
				pcall(function()
					self.top.Visible = false
					self.bottom.Visible = false
				end)
			end
		end)
	end

	-- ③ 배경 어둡게: 컷씬 동안만 ColorCorrectionEffect 를 붙인다(멱등, endEffects 에서 반드시 제거)
	local function setGrade(on, brightness)
		if on then
			if not grade then
				local ok, effect = pcall(function()
					local cc = Instance.new("ColorCorrectionEffect")
					cc.Name = "SB_CutsceneGrade"
					cc.Parent = Lighting
					return cc
				end)
				grade = ok and effect or nil
			end
			if grade then
				pcall(function()
					grade.Brightness = brightness or CUT.DimBrightness
					grade.Saturation = CUT.DimSaturation
					grade.Contrast = CUT.DimContrast
				end)
			end
		elseif grade then
			pcall(function()
				grade:Destroy()
			end)
			grade = nil
		end
	end

	-- ④ 굵은 임팩트 타이포: 찍히듯 커졌다가 안착, 임팩트에서 흰색으로 터지고, TitleLife 뒤 사라진다
	local function showTitle(text, color)
		titleToken = titleToken + 1
		local token = titleToken
		title.Text = text
		title.TextColor3 = color
		title.Visible = true
		title.TextTransparency = 1
		title.TextStrokeTransparency = 1
		titleScale.Scale = 1.8
		TweenService:Create(titleScale, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		TweenService:Create(title, TweenInfo.new(0.1), { TextTransparency = 0, TextStrokeTransparency = 0 }):Play()
		task.delay(CUT.TitleLife, function()
			if titleToken == token then
				TweenService:Create(title, TweenInfo.new(0.2), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
				task.delay(0.22, function()
					if titleToken == token then
						title.Visible = false
					end
				end)
			end
		end)
	end

	local function hideTitle()
		titleToken = titleToken + 1
		pcall(function()
			title.Visible = false
			title.TextTransparency = 1
			title.TextStrokeTransparency = 1
		end)
	end

	-- ⑤ 슬로모션 해제(멱등): 월드 VFX 시간 배율 1, 내 애니메이션 속도 1
	local function setSlow(on)
		if on == slowOn then
			return
		end
		slowOn = on
		if fx then
			if fx.setTimeScale then
				fx.setTimeScale(on and CUT.SlowScale or 1)
			end
			if fx.setAnimSpeed then
				fx.setAnimSpeed(on and CUT.SlowScale or 1)
			end
		end
	end

	-- 카메라와 무관한 화면 효과를 전부 정리(어느 종료 경로든 먼저 부른다)
	local function endEffects()
		setSlow(false)
		setGrade(false)
		hideTitle()
		pcall(function()
			blackout.Visible = false
			blackout.BackgroundTransparency = 1
		end)
	end

	-- 어떤 경로로 끝나든 여기로 모인다: 카메라 Custom 복귀 + 레터박스 숨김 + FOV 복귀 + 화면 효과 정리
	function self.restore()
		self.restores = self.restores + 1
		cameraRun = nil
		returning = nil
		endEffects()
		pcall(function()
			local camera = workspace.CurrentCamera
			if camera then
				camera.CameraType = Enum.CameraType.Custom
				camera.FieldOfView = Config.Fx.BaseFov
				local character = player and player.Character
				local humanoid = character and character:FindFirstChildOfClass("Humanoid")
				if humanoid then
					camera.CameraSubject = humanoid
				end
			end
		end)
		barsToken = barsToken + 1
		pcall(function()
			self.top.Visible = false
			self.bottom.Visible = false
		end)
	end

	function self.isActive()
		return cameraRun ~= nil or returning ~= nil
	end

	function self.isReturning()
		return returning ~= nil
	end

	function self.gradeActive()
		return grade ~= nil
	end

	function self.runCount()
		return #runs
	end

	-- 사망/리스폰/서버 중단 신호: 진행 중인 컷씬을 전부 끊고 카메라를 즉시 돌려준다
	function self.abort()
		runs = {}
		self.restore()
	end

	-- 컷씬 종료 후 카메라가 돌아갈 추적 시점(기본 3인칭 카메라와 비슷한 뒤·위)
	local function followCf()
		local character = player and player.Character
		local hrp = character and character:FindFirstChild("HumanoidRootPart")
		if not hrp then
			return nil
		end
		local ok, cf = pcall(function()
			local head = hrp.Position + Vector3.new(0, 2, 0)
			local back = -hrp.CFrame.LookVector
			return CFrame.new(head + back * 11 + Vector3.new(0, 4, 0), head)
		end)
		return ok and cf or nil
	end

	-- ⑦ 정상 종료: 카메라는 Scriptable 로 둔 채 ReturnBlend 동안 추적 시점으로 보간한 뒤 restore() 한다
	local function beginReturn(run)
		cameraRun = nil
		endEffects()
		foldLetterbox()
		local mine = { t = 0, from = run.lastCf, fromFov = run.lastFov or Config.Fx.BaseFov }
		returning = mine
		-- step 이 멈춘 경우에도 카메라가 갇히지 않게 하는 보험
		task.delay(CUT.ReturnBlend + SAFETY_PAD, function()
			if returning == mine then
				self.restore()
			end
		end)
	end

	-- hard=true(타임아웃)이면 보간 없이 즉시 복원
	local function finish(run, hard)
		for i, other in ipairs(runs) do
			if other == run then
				table.remove(runs, i)
				break
			end
		end
		if run.camera and cameraRun == run then
			if hard or not run.lastCf then
				self.restore()
			else
				beginReturn(run)
			end
		end
	end

	function self.play(payload)
		if not payload then
			return
		end
		if payload.abort then
			-- 시전자가 컷씬 중 사망: 내가 그 컷씬을 보고 있었다면 즉시 복원
			-- 시전자·그랩 상대 어느 쪽이 죽거나 나가도(서버는 항상 시전자 id 를 보냄) 같은 컷씬이면 복원
			local watching = cameraRun
			if watching and (payload.casterId == watching.casterId
				or (payload.victimId ~= nil and payload.victimId == watching.victimId)) then
				self.abort()
			end
			return
		end
		local kit = KitTable.get(payload.kitId)
		if not kit then
			return
		end
		local origin = toVec(payload.origin, Vector3.new(0, 3, 0))
		local look = toVec(payload.look, Vector3.new(0, 0, 1))
		look = Vector3.new(look.X, 0, look.Z)
		look = look.Magnitude > 0.01 and look.Unit or Vector3.new(0, 0, 1)
		local ult = kit.ult
		local victimPos = toVec(payload.victimPos, nil) or (origin + look * (ult.range * 0.5))
		local frame = {
			C = origin,
			F = look,
			R = look:Cross(UP),
			V = victimPos,
		}
		local duration = payload.duration or ult.duration
		local impact = payload.impactTime or ult.impactTime
		local beats = payload.beats or ult.beats
		local involved = localId ~= nil and (payload.casterId == localId or payload.victimId == localId)

		local run = {
			t = 0,
			camT = 0,
			zoom = 0,
			fovKick = 0,
			duration = duration,
			impact = impact,
			b1 = beats[1],
			b2 = beats[2],
			kitId = kit.id,
			casterId = payload.casterId,
			victimId = payload.victimId,
			frame = frame,
			events = {},
			camera = involved,
			holdUntil = 0,
			lastCf = nil,
			lastFov = nil,
			shots = SHOTS[kit.id] or DEFAULT_SHOTS,
		}
		local p = { b1 = run.b1, b2 = run.b2, impact = impact, duration = duration, range = ult.range }
		local build = TIMELINES[kit.id] or TIMELINES.default
		build(run.events, p)
		impactEvent(run.events, p, kit.id)
		if involved then
			-- ① 암전 컷 → 페이드 인, ④ 비트2 시작에 궁 이름 타이포, ③ 어둡게는 암전이 걷힐 때 본 밝기로
			table.insert(run.events, { t = 0, fn = function(c)
				c.blackout(true)
			end })
			table.insert(run.events, { t = CUT.BlackoutTime, fn = function(c)
				c.blackout(false)
				c.dim()
			end })
			table.insert(run.events, { t = run.b1, fn = function(c)
				c.title(ult.name or kit.name, kit.color)
			end })
		end
		table.sort(run.events, function(a, b)
			return a.t < b.t
		end)
		run.next = 1
		run.ctx = {
			fx = fx,
			frame = frame,
			color = kit.color,
			flash = function(color, strength)
				if involved then
					fx.flashColor(color, strength)
				end
			end,
			shake = function(amount, fov)
				local weight = fx.relevance(payload.casterId, payload.victimId, victimPos)
				if weight > 0 then
					fx.shake(amount * weight, fov and fov * weight or nil)
				end
			end,
			hold = function(seconds)
				run.holdUntil = run.t + seconds
				if involved then
					run.fovKick = Config.Fx.FovPunch.ult
				end
			end,
			sfx = function(name, position)
				fx.sfx(name, position, fx.relevance(payload.casterId, payload.victimId, victimPos))
			end,
			-- 시전자·그랩 피격자 화면에서만 쓰는 문법 레이어
			blackout = function(on)
				if not involved then
					return
				end
				if on then
					blackout.Visible = true
					blackout.BackgroundTransparency = 0
				else
					TweenService:Create(blackout, TweenInfo.new(0.1), { BackgroundTransparency = 1 }):Play()
					task.delay(0.12, function()
						if cameraRun == run then
							blackout.Visible = false
						end
					end)
				end
			end,
			dim = function()
				if involved and cameraRun == run then
					setGrade(true)
				end
			end,
			gradeFlash = function()
				if involved and cameraRun == run and grade then
					setGrade(true, 0.45)
					task.delay(0.08, function()
						if cameraRun == run then
							setGrade(true)
						end
					end)
				end
			end,
			title = function(text, color)
				if involved and cameraRun == run then
					showTitle(text, color)
				end
			end,
			titlePunch = function()
				if involved and cameraRun == run and title.Visible then
					title.TextColor3 = Color3.fromRGB(255, 255, 255)
					titleScale.Scale = 1.3
					TweenService:Create(titleScale, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 }):Play()
				end
			end,
			impactFrame = function()
				if involved and fx.impactFrame then
					fx.impactFrame()
				end
			end,
		}
		-- 관여하지 않은 쪽의 히트스톱은 막는다(남의 컷씬에 내 애니메이션이 멈추면 어색하다)
		if not involved then
			run.ctx.fx = setmetatable({ hitstop = function() end }, { __index = fx })
		end

		if involved then
			-- 이미 다른 컷씬을 잡고 있었다면 그것부터 정리, 복귀 중이던 보간도 끊는다
			if cameraRun then
				finish(cameraRun, true)
			end
			returning = nil
			cameraRun = run
			pcall(function()
				local camera = workspace.CurrentCamera
				if camera then
					camera.CameraType = Enum.CameraType.Scriptable
				end
			end)
			setLetterbox(true)
			-- ① 첫 프레임부터 검게: 이벤트(t=0)가 step 에서 처리되기 전에 엿보이지 않게 즉시 덮는다
			blackout.Visible = true
			blackout.BackgroundTransparency = 0
			setGrade(true, -0.9)
		end
		table.insert(runs, run)
		-- 시전 시작음(기 모으기): 시전자 위치에서
		run.ctx.sfx("ultCharge", origin)

		-- 안전장치 ③: 타임아웃. 어떤 이유로 step 이 멈춰도 카메라는 돌아온다(보간 없이 즉시)
		task.delay(duration + SAFETY_PAD, function()
			finish(run, true)
		end)
		return run
	end

	local function cameraFor(run)
		local shots = run.shots
		if not shots then
			return nil
		end
		local t = run.camT
		local index, u
		if t < run.b1 then
			index, u = 1, t / run.b1
		elseif t < run.b2 then
			index, u = 2, (t - run.b1) / math.max(0.01, run.b2 - run.b1)
		else
			index, u = 3, (t - run.b2) / math.max(0.01, run.duration - run.b2)
		end
		local shot = shots[index]
		local k = smooth(u)
		local from, to = shot.from, shot.to
		local offset = {
			f = from.f + (to.f - from.f) * k,
			r = from.r + (to.r - from.r) * k,
			h = from.h + (to.h - from.h) * k,
		}
		local position = frameOffset(run.frame, offset)
		local focus = focusPoint(run.frame, shot.focus)
		local cf = CFrame.new(position, focus)
		local fov = shot.fov[1] + (shot.fov[2] - shot.fov[1]) * k
		return cf, fov, shot.shake
	end

	function self.step(dt)
		clock = clock + dt

		-- ⑦ 부드러운 카메라 복귀
		if returning then
			returning.t = returning.t + dt
			local u = smooth(returning.t / CUT.ReturnBlend)
			local target = followCf()
			local camera = workspace.CurrentCamera
			if camera and returning.from and target then
				pcall(function()
					local from = returning.from
					local pos = from.Position:Lerp(target.Position, u)
					local dir = Cutscene.blendLook(from.LookVector, target.LookVector, u)
					if pos.X == pos.X and dir then
						camera.CFrame = CFrame.new(pos, pos + dir)
					end
					camera.FieldOfView = returning.fromFov + (Config.Fx.BaseFov - returning.fromFov) * u
				end)
			end
			if returning.t >= CUT.ReturnBlend then
				self.restore()
			end
		end

		for i = #runs, 1, -1 do
			local run = runs[i]
			run.t = run.t + dt
			-- ⑤ 임팩트 직전 슬로모션: 카메라(camT)·월드 VFX·내 애니메이션이 SlowScale 배로, FOV 는 좁아진다
			local slowing = run.camera and cameraRun == run and run.t >= run.impact - CUT.SlowWindow and run.t < run.impact
			if run.camera and cameraRun == run then
				setSlow(slowing)
				local rate = slowing and CUT.SlowScale or (run.camT < run.t and 2.0 or 1)
				run.camT = math.min(run.t, run.camT + dt * rate)
				if slowing then
					run.zoom = CUT.SlowZoom * smooth((run.t - (run.impact - CUT.SlowWindow)) / CUT.SlowWindow)
				else
					run.zoom = run.zoom * math.max(0, 1 - dt * 9)
				end
				run.fovKick = run.fovKick * math.max(0, 1 - dt * 7)
			else
				run.camT = run.t
			end
			-- 월드 VFX 이벤트
			while run.events[run.next] and run.events[run.next].t <= run.t do
				local event = run.events[run.next]
				run.next = run.next + 1
				pcall(event.fn, run.ctx)
			end
			-- 카메라
			if run.camera and cameraRun == run then
				local camera = workspace.CurrentCamera
				if camera and run.t < run.holdUntil and run.lastCf then
					pcall(function()
						camera.CFrame = run.lastCf
					end)
				elseif camera then
					local cf, fov, shake = cameraFor(run)
					if cf then
						local amp = (shake or 0) * 0.25
						if amp > 0 then
							cf = cf * CFrame.new((math.random() - 0.5) * amp, (math.random() - 0.5) * amp, 0)
						end
						fov = fov - run.zoom + run.fovKick
						run.lastCf = cf
						run.lastFov = fov
						pcall(function()
							camera.CFrame = cf
							camera.FieldOfView = fov
						end)
					end
				end
			end
			if run.t >= run.duration then
				finish(run)
			end
		end
	end

	if fx and fx.setCameraLock then
		fx.setCameraLock(self.isActive)
	end

	return self
end

return Cutscene
