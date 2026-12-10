--[[
	SLOTBRAWL · 궁극기 액션 컷씬 (클라이언트, V2 Step 1: 대표 5키트)

	서버가 Cutscene 이벤트(kitId/casterId/victimId/origin/look/duration/impactTime/beats)를 보내면
	3비트로 재생한다. 대미지·넉백·KO 는 서버가 impactTime 에 확정하므로, 여기서 지연/스킵돼도 판정은 같다.
	  Beat 1 기 모으기 클로즈업 → Beat 2 키트 시그니처 액션 → Beat 3 임팩트(히트스톱·쉐이크·크레이터)

	카메라를 쓰는 건 시전자와 그랩 피격자(= 로컬 플레이어가 관여한 경우)뿐이다.
	주변 관전자는 월드 VFX 와 거리 감쇠 쉐이크만 보고, 카메라 조작권은 그대로 유지한다.

	카메라 고착 방지: 정상 종료 / 중단(abort) / 사망·리스폰 / duration + 0.5초 타임아웃 4경로가
	모두 restore() 로 모인다. restore() 는 pcall 로 CameraType.Custom 과 레터박스 숨김을 보장한다.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local KitTable = require(Shared:WaitForChild("KitTable"))

local Cutscene = {}

local UP = Vector3.new(0, 1, 0)
local LETTERBOX = 0.10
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
		c.fx.hitstop(Config.Fx.Hitstop.ult)
		c.shake(Config.Fx.Shake.ult, Config.Fx.FovPunch.ult)
		task.delay(0.22, function()
			c.shake(Config.Fx.Shake.ult * 0.45, Config.Fx.FovPunch.ult * 0.3)
		end)
		c.hold(IMPACT_HOLD)
	end })
end

----------------------------------------------------------------- 컨트롤러
function Cutscene.new(playerGui, fx)
	local self = {}
	local player = Players.LocalPlayer
	local localId = player and ("P:" .. tostring(player.UserId)) or nil
	local clock = 0
	local runs = {}
	local cameraRun = nil
	self.restores = 0

	-- 레터박스(상/하 10% 검은 띠)
	local gui = Instance.new("ScreenGui")
	gui.Name = "SLOTBRAWL_CUTSCENE"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 20
	gui.Parent = playerGui
	local function bar(name, anchorY)
		local frame = Instance.new("Frame")
		frame.Name = name
		frame.AnchorPoint = Vector2.new(0, anchorY)
		frame.Position = UDim2.fromScale(0, anchorY)
		frame.Size = UDim2.fromScale(1, LETTERBOX)
		frame.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
		frame.BorderSizePixel = 0
		frame.Visible = false
		frame.Parent = gui
		return frame
	end
	self.top = bar("LetterboxTop", 0)
	self.bottom = bar("LetterboxBottom", 1)
	self.gui = gui

	local function setLetterbox(visible)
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

	-- 어떤 경로로 끝나든 여기로 모인다: 카메라 Custom 복귀 + 레터박스 숨김 + FOV 복귀
	function self.restore()
		self.restores = self.restores + 1
		cameraRun = nil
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
		pcall(function()
			self.top.Visible = false
			self.bottom.Visible = false
		end)
	end

	function self.isActive()
		return cameraRun ~= nil
	end

	function self.runCount()
		return #runs
	end

	-- 사망/리스폰/서버 중단 신호: 진행 중인 컷씬을 전부 끊고 카메라를 돌려준다
	function self.abort()
		runs = {}
		self.restore()
	end

	local function finish(run)
		for i, other in ipairs(runs) do
			if other == run then
				table.remove(runs, i)
				break
			end
		end
		if run.camera and cameraRun == run then
			self.restore()
		end
	end

	function self.play(payload)
		if not payload then
			return
		end
		if payload.abort then
			-- 시전자가 컷씬 중 사망: 내가 그 컷씬을 보고 있었다면 즉시 복원
			-- 시전자·그랩 상대 어느 쪽이 죽거나 나가도(서버는 항상 시전자 id 를 보냄) 같은 컷씬이면 복원
			if cameraRun and (payload.casterId == cameraRun.casterId
				or (payload.victimId ~= nil and payload.victimId == cameraRun.victimId)) then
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
			shots = SHOTS[kit.id],
		}
		local p = { b1 = run.b1, b2 = run.b2, impact = impact, duration = duration, range = ult.range }
		local build = TIMELINES[kit.id]
		if build then
			build(run.events, p)
		end
		impactEvent(run.events, p, kit.id)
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
			end,
			sfx = function(name, position)
				fx.sfx(name, position, fx.relevance(payload.casterId, payload.victimId, victimPos))
			end,
			}
		-- 관여하지 않은 쪽의 히트스톱은 막는다(남의 컷씬에 내 애니메이션이 멈추면 어색하다)
		if not involved then
			run.ctx.fx = setmetatable({ hitstop = function() end }, { __index = fx })
		end

		if involved then
			-- 이미 다른 컷씬을 잡고 있었다면 그것부터 정리
			if cameraRun then
				finish(cameraRun)
			end
			cameraRun = run
			pcall(function()
				local camera = workspace.CurrentCamera
				if camera then
					camera.CameraType = Enum.CameraType.Scriptable
				end
			end)
			setLetterbox(true)
		end
		table.insert(runs, run)
		-- 시전 시작음(기 모으기): 시전자 위치에서
		run.ctx.sfx("ultCharge", origin)

		-- 안전장치 ③: 타임아웃. 어떤 이유로 step 이 멈춰도 카메라는 돌아온다
		task.delay(duration + SAFETY_PAD, function()
			finish(run)
		end)
		return run
	end

	local function cameraFor(run)
		local shots = run.shots
		if not shots then
			return nil
		end
		local t = run.t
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
		for i = #runs, 1, -1 do
			local run = runs[i]
			run.t = run.t + dt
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
						run.lastCf = cf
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
