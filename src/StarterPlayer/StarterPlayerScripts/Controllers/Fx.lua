--[[
	SLOTBRAWL · 타격감 엔진 (클라이언트, V2)

	서버 Fx/Announce 이벤트를 받아 연출만 만든다. 판정(대미지·KO·넉백)에는 관여하지 않는다.
	  히트스톱      : 내가 때리거나 맞을 때 애니메이션을 잠깐 정지 (약 0.04 / 강 0.08 / 궁 0.14초)
	  카메라 쉐이크 : 진폭이 빠르게 줄어드는 흔들림 + 순간 FOV 확대 후 복귀
	  먼지·스키드   : 대시/강타 발밑에 반투명 구 3~6개가 퍼지며 사라짐 (0.45초)
	  크레이터·파편: 강타/궁 지면에 기울어진 쐐기 8~12개가 솟고 작은 블록이 튐 (3.5초, 동시 40파트 상한)
	  스파크       : 키트 대표색 네온 쐐기 4~6개 (0.22초)

	Step 1.5 (TSB 전투 연출):
	  임팩트 프레임 : 4타 피니시 · 가드 브레이크 · 궁 임팩트에서 내가 관여한 타격만 2프레임(0.066초) 흑백 대비 → 반전 섬광
	  카메라 펀치   : 타격 방향으로 카메라가 밀렸다 복귀(쉐이크와 별개, 히트스톱 중엔 그대로 유지)
	  가드/기동     : 가드 적중 파란 충격파 · 가드 브레이크 8조각 큐브 파편 · 대시/기상 대시 잔상
	  다운슬램/벽콤 : 4타 다운 지면 균열 + 각진 파편 · wallPin 이면 담장 균열 · 피니셔 그랩(연기·파편·섬광·푸시인)
	모든 새 파트는 spawn() 풀을 지나므로 FlashCap/DustCap/SparkCap/MaxDebrisParts 상한과 FarVfxCut 규칙을 그대로 따른다.
	Fx.step(dt) 는 RenderStepped/BindToRenderStep 에서 매 프레임 호출한다.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")
local Lighting = game:GetService("Lighting")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local KitTable = require(Shared:WaitForChild("KitTable"))
local Hud = require(script.Parent:WaitForChild("Hud"))

local Fx = {}

local DUST_CAP = Config.Fx.DustCap
local RARITY_RANK = { common = 1, uncommon = 2, rare = 3, epic = 4, mythic = 5 }
local SPARK_CAP = Config.Fx.SparkCap

local function toVec(arr, fallback)
	if type(arr) == "table" and arr[1] then
		return Vector3.new(arr[1], arr[2], arr[3])
	end
	return fallback or Vector3.new(0, 0, 0)
end

local function flatDir(v)
	local f = Vector3.new(v.X, 0, v.Z)
	if f.Magnitude < 0.01 then
		return Vector3.new(0, 0, 1)
	end
	return f.Unit
end

function Fx.new(refs)
	local self = { refs = refs }
	local player = Players.LocalPlayer
	local localId = player and ("P:" .. tostring(player.UserId)) or nil
	self.localId = localId

	-- 화면 문구 / 플래시 -----------------------------------------------------
	local toast = Instance.new("TextLabel")
	toast.Name = "Toast"
	toast.AnchorPoint = Vector2.new(0.5, 0.5)
	toast.Position = UDim2.new(0.5, 0, 0.5, 24)
	toast.Size = UDim2.fromOffset(260, 40)
	toast.BackgroundTransparency = 1
	toast.Font = Enum.Font.FredokaOne
	toast.Text = ""
	toast.TextColor3 = Hud.COLORS.cream
	toast.TextScaled = true
	toast.TextStrokeTransparency = 0.2
	toast.Parent = refs.root
	self.toast = toast

	local flash = Instance.new("Frame")
	flash.Name = "Flash"
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = Color3.fromRGB(255, 80, 80)
	flash.BackgroundTransparency = 1
	flash.BorderSizePixel = 0
	flash.Active = false
	flash.Parent = refs.root
	self.flash = flash

	local toastToken = 0
	function self.say(text, color, seconds)
		toastToken = toastToken + 1
		local token = toastToken
		toast.Text = text
		toast.TextColor3 = color or Hud.COLORS.cream
		toast.TextTransparency = 0
		toast.TextStrokeTransparency = 0.2
		task.delay(seconds or 0.9, function()
			if toastToken ~= token then
				return
			end
			TweenService:Create(toast, TweenInfo.new(0.35), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end)
	end

	function self.flashColor(color, strength)
		flash.BackgroundColor3 = color
		flash.BackgroundTransparency = 1 - (strength or 0.25)
		TweenService:Create(flash, TweenInfo.new(0.35), { BackgroundTransparency = 1 }):Play()
	end

	-- 카메라: 쉐이크 · FOV · 히트스톱 ---------------------------------------------
	local baseFov = Config.Fx.BaseFov
	local shakeAmp = 0
	local fovPunch = 0
	local hitstopUntil = 0
	local frozenTracks = nil
	local clock = 0
	-- 컷씬 슬로모션: 월드 VFX 의 시간 배율(1 = 정상). 컷씬이 임팩트 직전에만 낮추고 반드시 1 로 되돌린다.
	local timeScale = 1
	local punchVec = Vector3.new(0, 0, 0)
	local finishCam = nil
	local killCamState = nil -- 킬캠: { age, target }
	self.stats = { shakes = 0, hitstops = 0, debrisPeak = 0, impactFrames = 0, slams = 0, shatters = 0, finishers = 0, punches = 0, wallPins = 0 }

	function self.shake(amount, fov)
		if amount > shakeAmp then
			shakeAmp = amount
		end
		if fov and fov > fovPunch then
			fovPunch = fov
		end
		self.stats.shakes = self.stats.shakes + 1
	end

	local function setTracksSpeed(speed)
		local character = player and player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
		if not animator then
			return nil
		end
		local ok, tracks = pcall(function()
			return animator:GetPlayingAnimationTracks()
		end)
		if not ok or not tracks then
			return nil
		end
		for _, track in ipairs(tracks) do
			pcall(function()
				track:AdjustSpeed(speed)
			end)
		end
		return tracks
	end

	function self.hitstop(seconds)
		if seconds <= 0 then
			return
		end
		local untilAt = clock + seconds
		if untilAt > hitstopUntil then
			hitstopUntil = untilAt
		end
		if not frozenTracks then
			frozenTracks = setTracksSpeed(0) or {}
		end
		self.stats.hitstops = self.stats.hitstops + 1
	end

	-- 이펙트 파트 풀 ------------------------------------------------------------
	local folder = Instance.new("Folder")
	folder.Name = "SB_Fx"
	folder.Parent = workspace
	local effects = {}
	local counts = { debris = 0, dust = 0, spark = 0, flash = 0 }
	local caps = { debris = Config.Fx.MaxDebrisParts, dust = DUST_CAP, spark = SPARK_CAP, flash = Config.Fx.FlashCap }

	local function spawn(group, props, life, update)
		if counts[group] >= caps[group] then
			return nil
		end
		local part = Instance.new(props.ClassName or "Part")
		props.ClassName = nil
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Material = Enum.Material.SmoothPlastic
		for key, value in pairs(props) do
			part[key] = value
		end
		part.Parent = folder
		counts[group] = counts[group] + 1
		if group == "debris" and counts.debris > self.stats.debrisPeak then
			self.stats.debrisPeak = counts.debris
		end
		table.insert(effects, { part = part, group = group, age = 0, life = life, update = update })
		return part
	end
	self.spawn = spawn

	function self.liveParts()
		return counts.debris + counts.dust + counts.spark + counts.flash
	end

	function self.dust(pos, count)
		local life = Config.Fx.DustLife
		for i = 1, count do
			local angle = (i / count) * math.pi * 2 + math.random() * 0.6
			local dir = Vector3.new(math.cos(angle), 0.25, math.sin(angle))
			spawn("dust", {
				Shape = Enum.PartType.Ball,
				Color = Color3.fromRGB(214, 208, 196),
				Transparency = 0.35,
				Size = Vector3.new(1.2, 1.2, 1.2),
				CFrame = CFrame.new(pos),
			}, life, function(part, t)
				local s = 1.2 + 2.6 * t
				part.Size = Vector3.new(s, s, s)
				part.Transparency = 0.35 + 0.65 * t
				part.CFrame = CFrame.new(pos + dir * (3.2 * t) + Vector3.new(0, 0.6 * t, 0))
			end)
		end
	end

	-- 데미지 숫자: TSB 처럼 맞은 자리에 떠오르는 숫자(연출 전용, 판정 무관) --------
	local damageFolder = Instance.new("Folder")
	damageFolder.Name = "SB_Damage"
	damageFolder.Parent = workspace
	local damageLive = 0

	function self.damageNumber(pos, amount, mine, tier)
		-- 상한에 닿아도 내 타격 숫자(mine)는 버리지 않는다(남의 숫자 대신 여유 4칸까지 허용)
		local cap = Config.Fx.DamageNumberCap + (mine and 4 or 0)
		if not amount or amount <= 0 or damageLive >= cap then
			return
		end
		damageLive = damageLive + 1
		local anchor = Instance.new("Part")
		anchor.Name = "DmgAnchor"
		anchor.Anchored = true
		anchor.CanCollide = false
		anchor.CanQuery = false
		anchor.Transparency = 1
		anchor.Size = Vector3.new(0.2, 0.2, 0.2)
		anchor.CFrame = CFrame.new(pos + Vector3.new((math.random() - 0.5) * 2.4, 1.6, (math.random() - 0.5) * 2.4))
		anchor.Parent = damageFolder

		local billboard = Instance.new("BillboardGui")
		billboard.Name = "Dmg"
		billboard.Size = UDim2.fromOffset(130, 46)
		billboard.AlwaysOnTop = true
		billboard.Parent = anchor

		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.TextStrokeTransparency = 0.25
		label.Text = tostring(math.floor((amount or 0) + 0.5))
		if mine then
			label.TextColor3 = tier == "light" and Color3.fromRGB(255, 246, 200) or Color3.fromRGB(255, 214, 96)
		elseif tier == "ult" or tier == "heavy" then
			label.TextColor3 = Color3.fromRGB(255, 96, 96)
		else
			label.TextColor3 = Color3.fromRGB(255, 255, 255)
		end
		label.Parent = billboard

		pcall(function()
			local size = (tier == "ult") and 58 or ((tier == "heavy") and 50 or 42)
			billboard.StudsOffset = Vector3.new(0, 0.2, 0)
			billboard.Size = UDim2.fromOffset(80, size)
			TweenService:Create(billboard, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				StudsOffset = Vector3.new(0, 2.6, 0),
			}):Play()
			TweenService:Create(label, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				TextTransparency = 1,
				TextStrokeTransparency = 1,
			}):Play()
		end)
		task.delay(0.6, function()
			pcall(function()
				anchor:Destroy()
			end)
			damageLive = damageLive - 1
		end)
	end

	function self.sparks(pos, color, count)
		local life = Config.Fx.SparkLife
		for i = 1, count do
			local angle = (i / count) * math.pi * 2 + math.random()
			local dir = Vector3.new(math.cos(angle), 0.5 + math.random() * 0.8, math.sin(angle)).Unit
			spawn("spark", {
				ClassName = "WedgePart",
				Material = Enum.Material.Neon,
				Color = color,
				Size = Vector3.new(0.18, 0.18, 1.3),
				CFrame = CFrame.new(pos, pos + dir),
			}, life, function(part, t)
				local at = pos + dir * (4.5 * t)
				part.CFrame = CFrame.new(at, at + dir)
				part.Transparency = t
			end)
		end
	end

	-- 지면 충격: 기울어진 쐐기가 솟아오르고 작은 블록이 튄다
	function self.crater(pos, count, color)
		local life = Config.Fx.DebrisLife
		for i = 1, count do
			local angle = (i / count) * math.pi * 2
			local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
			local base = pos + out * 4.2
			spawn("debris", {
				ClassName = "WedgePart",
				Material = Enum.Material.Concrete,
				Color = color or Color3.fromRGB(150, 146, 140),
				Size = Vector3.new(1.6, 1.8, 2.4),
				CFrame = CFrame.new(base - Vector3.new(0, 1.5, 0), base - out * 4 + Vector3.new(0, 0, 0)),
			}, life, function(part, t)
				local rise = math.min(1, t * (life / 0.25))
				local sink = math.max(0, (t - 0.8) / 0.2)
				local y = -1.5 + 2.4 * rise - 2.2 * sink
				local at = base + Vector3.new(0, y, 0)
				part.CFrame = CFrame.new(at, at - out) * CFrame.Angles(math.rad(-28), 0, 0)
			end)
		end
		for i = 1, math.max(3, math.floor(count / 2)) do
			local angle = (i / count) * math.pi * 2 + 0.4
			local vel = Vector3.new(math.cos(angle) * (7 + math.random() * 5), 11 + math.random() * 6, math.sin(angle) * (7 + math.random() * 5))
			local gravity = 55
			local size = 0.5 + math.random() * 0.5
			spawn("debris", {
				Material = Enum.Material.Concrete,
				Color = Color3.fromRGB(128, 126, 122),
				Size = Vector3.new(size, size, size),
				CFrame = CFrame.new(pos),
			}, life, function(part, t)
				local seconds = t * life
				local y = vel.Y * seconds - 0.5 * gravity * seconds * seconds
				-- 한 번 튕긴 뒤 바닥에 눕는다
				if y < 0 then
					y = math.abs(y) * 0.25
					if seconds > 1.4 then
						y = 0
					end
				end
				part.CFrame = CFrame.new(pos + Vector3.new(vel.X * math.min(seconds, 1.2) * 0.45, y, vel.Z * math.min(seconds, 1.2) * 0.45))
					* CFrame.Angles(seconds * 3, seconds * 2, 0)
				part.Transparency = math.max(0, (t - 0.85) / 0.15)
			end)
		end
	end

	-- 충격파 링
	function self.ring(pos, color, radius)
		spawn("spark", {
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Neon,
			Color = color,
			Transparency = 0.2,
			Size = Vector3.new(0.3, 2, 2),
			CFrame = CFrame.new(pos + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		}, 0.45, function(part, t)
			local d = 2 + radius * 2 * t
			part.Size = Vector3.new(0.3, d, d)
			part.Transparency = 0.2 + 0.8 * t
		end)
	end

	-- 직선 궤적 (스킬 사거리 표시)
	function self.trail(pos, direction, length, color)
		local steps = math.max(3, math.min(10, math.floor(length / 3)))
		for i = 1, steps do
			local at = pos + direction * (length * i / steps)
			spawn("spark", {
				Material = Enum.Material.Neon,
				Color = color,
				Transparency = 0.1,
				Size = Vector3.new(0.7, 0.7, 2.2),
				CFrame = CFrame.new(at, at + direction),
			}, 0.32, function(part, t)
				part.Transparency = 0.1 + 0.9 * t
				local s = 0.7 * (1 - t * 0.6)
				part.Size = Vector3.new(s, s, 2.2)
			end)
		end
	end

	-- 베기형 키트의 호형 네온 리본: 시전자 정면을 가르는 호(수명 Config.Fx.SwingLife)
	function self.ribbon(origin, direction, color, flip, big)
		local segments = 7
		local radius = big and 6.2 or 5
		local sweep = math.rad(big and 150 or 120)
		local facing = Vector3.new(direction.X, 0, direction.Z)
		facing = facing.Magnitude > 0.01 and facing.Unit or Vector3.new(0, 0, 1)
		local height = origin + Vector3.new(0, 0.6, 0)
		for i = 1, segments do
			local frac = (i - 1) / (segments - 1)
			local angle = (frac - 0.5) * sweep * (flip and -1 or 1)
			local dir = CFrame.Angles(0, angle, 0) * facing
			local at = height + dir * radius
			local tangent = CFrame.Angles(0, math.rad(90), 0) * dir
			local reveal = frac * 0.45
			spawn("spark", {
				Material = Enum.Material.Neon,
				Color = color,
				Transparency = 1,
				Size = Vector3.new(0.35, 0.35, 2.6),
				CFrame = CFrame.new(at, at + tangent),
			}, Config.Fx.SwingLife, function(part, t)
				if t < reveal then
					part.Transparency = 1
					return
				end
				local k = (t - reveal) / math.max(0.01, 1 - reveal)
				part.Transparency = 0.05 + 0.95 * k
				local s = 0.35 * (1 - k * 0.7)
				part.Size = Vector3.new(s, s, 2.6)
			end)
		end
	end

	-- 스킬 선딜 차징 오라: 바깥에서 안으로 조여드는 링 + 불꽃
	function self.charge(pos, color, windup)
		local life = math.max(0.12, windup or 0.2)
		spawn("spark", {
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Neon,
			Color = color,
			Transparency = 0.3,
			Size = Vector3.new(0.25, 7, 7),
			CFrame = CFrame.new(pos - Vector3.new(0, 2.6, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		}, life, function(part, t)
			local d = 7 * (1 - t) + 1
			part.Size = Vector3.new(0.25, d, d)
			part.Transparency = 0.3 + 0.5 * t
		end)
		self.sparks(pos, color, 3)
	end


	-- 효과음 -------------------------------------------------------------------
	-- position 이 있으면 그 자리에서 거리 감쇠로, 없으면 내 화면(UI)에서 재생한다.
	-- scale 은 relevance(0~1): 내가 관여한 타격은 1, 먼 타격은 작게/무음.
	local voices = 0
	self.stats.sfx = 0
	function self.sfx(name, position, scale, pitch)
		local cfg = Config.Sfx
		local def = cfg and cfg.Sounds[name]
		scale = scale or 1
		if not def or scale < 0.05 or voices >= cfg.MaxVoices then
			return nil
		end
		local anchor = nil
		local ok, sound = pcall(function()
			local s = Instance.new("Sound")
			s.Name = "SB_" .. name
			s.SoundId = def.id
			s.Volume = def.volume * cfg.Master * math.clamp(scale, 0, 1)
			s.PlaybackSpeed = (def.speed or 1) * (pitch or 1)
			s.RollOffMode = Enum.RollOffMode.InverseTapered
			s.RollOffMinDistance = cfg.RollOffMin
			s.RollOffMaxDistance = cfg.RollOffMax
			if position then
				anchor = Instance.new("Part")
				anchor.Name = "SB_SfxAnchor"
				anchor.Anchored = true
				anchor.CanCollide = false
				anchor.CanQuery = false
				anchor.CanTouch = false
				anchor.Transparency = 1
				anchor.Size = Vector3.new(0.2, 0.2, 0.2)
				anchor.CFrame = CFrame.new(position)
				anchor.Parent = folder
				s.Parent = anchor
			else
				s.Parent = SoundService
			end
			return s
		end)
		if not ok or not sound then
			return nil
		end
		voices = voices + 1
		self.stats.sfx = self.stats.sfx + 1
		pcall(function()
			sound:Play()
		end)
		local life = (def.maxLength or 2) / math.max(0.1, def.speed or 1) + 0.1
		task.delay(life, function()
			voices = voices - 1
			pcall(function()
				sound:Stop()
				sound:Destroy()
				if anchor then
					anchor:Destroy()
				end
			end)
		end)
		return sound
	end

	-- 히트 스파크 코어: 흰 핵 + 색 후광이 잠깐 번쩍이고, 가는 네온 줄 3개가 사방으로 번쩍인다.
	-- 후광은 캐릭터를 덮는 "노란 원판"처럼 보이지 않게 작게 시작해 크게 퍼지지 않고, life(기본 0.2초) 안에 사라진다.
	function self.flare(pos, color, size, life)
		size = size or 3
		life = life or 0.2
		spawn("flash", {
			Shape = Enum.PartType.Ball,
			Material = Enum.Material.Neon,
			Color = Color3.fromRGB(255, 255, 255),
			Transparency = 0.05,
			Size = Vector3.new(size * 0.4, size * 0.4, size * 0.4),
			CFrame = CFrame.new(pos),
		}, math.min(0.12, life), function(part, t)
			local d = size * (0.4 + 0.8 * t)
			part.Size = Vector3.new(d, d, d)
			part.Transparency = 0.05 + 0.95 * t * t
		end)
		spawn("flash", {
			Shape = Enum.PartType.Ball,
			Material = Enum.Material.Neon,
			Color = color,
			Transparency = 0.55,
			Size = Vector3.new(size * 0.35, size * 0.35, size * 0.35),
			CFrame = CFrame.new(pos),
		}, life, function(part, t)
			local d = size * (0.35 + 0.65 * t)
			part.Size = Vector3.new(d, d, d)
			part.Transparency = 0.55 + 0.45 * t
		end)
		for _ = 1, 3 do
			local orient = CFrame.new(pos) * CFrame.Angles(math.random() * 6.28, math.random() * 6.28, math.random() * 6.28)
			local length = size * (1.8 + math.random())
			spawn("flash", {
				Material = Enum.Material.Neon,
				Color = color,
				Transparency = 0,
				Size = Vector3.new(0.12, 0.12, length),
				CFrame = orient,
			}, math.min(0.16, life), function(part, t)
				part.Size = Vector3.new(0.12, 0.12, length * (1 + 0.5 * t))
				part.Transparency = t
				part.CFrame = orient
			end)
		end
	end

	-- 주먹/격투형 휘두름의 네온 트레일: 앞으로 길게 뻗은 굵은 색 띠 + 얇은 흰 심지(0.18초)
	function self.punchTrail(pos, direction, color, finisher)
		local length = finisher and 7.5 or 5
		local mid = pos + direction * (length * 0.5 + 0.6)
		local width = finisher and 0.9 or 0.55
		spawn("flash", {
			Material = Enum.Material.Neon,
			Color = color,
			Transparency = 0.15,
			Size = Vector3.new(width, width, length),
			CFrame = CFrame.new(mid, mid + direction),
		}, 0.18, function(part, t)
			local w = width * (1 - t * 0.85)
			part.Size = Vector3.new(w, w, length * (1 - 0.25 * t))
			part.Transparency = 0.15 + 0.85 * t
		end)
		spawn("flash", {
			Material = Enum.Material.Neon,
			Color = Color3.fromRGB(255, 255, 255),
			Transparency = 0.05,
			Size = Vector3.new(width * 0.3, width * 0.3, length * 0.9),
			CFrame = CFrame.new(mid, mid + direction),
		}, 0.12, function(part, t)
			part.Transparency = 0.05 + 0.95 * t
		end)
	end

	-- 퍼펙트 블록 파동: 방어자 가슴 높이에서 공격자 쪽 수직 링 2겹 + 지면 링 + 흰 코어가 터진다
	function self.guardWave(pos, color, direction)
		local facing = Vector3.new(direction.X, 0, direction.Z)
		facing = facing.Magnitude > 0.01 and facing.Unit or Vector3.new(0, 0, 1)
		local center = pos + facing * 1.6
		for i = 1, 2 do
			local reach = i == 1 and 11 or 6.5
			local base = CFrame.new(center, center + facing) * CFrame.Angles(0, math.rad(90), 0)
			spawn("flash", {
				Shape = Enum.PartType.Cylinder,
				Material = Enum.Material.Neon,
				Color = i == 1 and color or Color3.fromRGB(255, 255, 255),
				Transparency = 0.1,
				Size = Vector3.new(0.3, 2, 2),
				CFrame = base,
			}, 0.34 + 0.12 * i, function(part, t)
				local ease = 1 - (1 - t) * (1 - t)
				local d = 2 + reach * ease
				part.Size = Vector3.new(0.3 * (1 - t * 0.7), d, d)
				part.Transparency = 0.1 + 0.9 * t * t
				part.CFrame = base
			end)
		end
		self.flare(center, color, 2.6)
		self.ring(pos - Vector3.new(0, 2.8, 0), color, 8)
	end

	-- 궁극기 임팩트 돔: 반투명 네온 반구가 지면에서 부풀어 오른다
	function self.dome(pos, color, radius, life)
		life = life or 0.5
		spawn("flash", {
			Shape = Enum.PartType.Ball,
			Material = Enum.Material.Neon,
			Color = color,
			Transparency = 0.62,
			Size = Vector3.new(2, 2, 2),
			CFrame = CFrame.new(pos),
			}, life, function(part, t)
			local ease = 1 - (1 - t) * (1 - t) * (1 - t)
			local d = 2 + radius * 2 * ease
			part.Size = Vector3.new(d, d, d)
			part.Transparency = 0.62 + 0.38 * t
		end)
	end

	----------------------------------------------------------------- Step 1.5 연출 묶음
	function self.setTimeScale(scale)
		timeScale = math.clamp(scale or 1, 0.05, 1)
	end

	function self.timeScale()
		return timeScale
	end

	-- 컷씬 슬로모션 때 내 캐릭터 애니메이션도 같이 늦춘다(히트스톱이 트랙을 쥐고 있으면 건드리지 않는다)
	function self.setAnimSpeed(speed)
		if frozenTracks then
			return
		end
		setTracksSpeed(speed)
	end

	-- 방향성 카메라 펀치: 더 센 펀치가 이기고(합산 금지), 히트스톱 중에는 그대로 붙잡혀 "찍히는" 느낌을 만든다
	function self.punch(vec)
		if vec.Magnitude > punchVec.Magnitude then
			punchVec = vec
			self.stats.punches = self.stats.punches + 1
		end
	end

	-- 피니셔 그랩 카메라: 추적 카메라를 유지한 채 푸시인 + 살짝 기울기(컷씬 카메라 권한은 쓰지 않는다)
	-- 킬캠 카메라: Config.Hud.KillCam.life 초 동안 때린 쪽(target)으로 카메라를 돌린다(없으면 FOV 만 조인다)
	function self.killCam(target)
		killCamState = { age = 0, target = target }
	end

	function self.cancelKillCam()
		killCamState = nil
	end

	function self.finishCam()
		finishCam = { age = 0, side = math.random() < 0.5 and 1 or -1 }
	end

	-- 임팩트 프레임(절차적 폴백): 프레임 1 = 흰 바탕 + 검은 방사선(흑백 고대비), 프레임 2 = 검은 바탕 + 흰 방사선(반전).
	-- 둘 다 ColorCorrectionEffect(채도 -1)와 함께 나가고 ImpactFrameHold 가 지나면 UI·효과를 전부 제거한다.
	local impactGui = Instance.new("Frame")
	impactGui.Name = "ImpactFrame"
	impactGui.Size = UDim2.fromScale(1, 1)
	impactGui.BackgroundTransparency = 1
	impactGui.BorderSizePixel = 0
	impactGui.Active = false
	impactGui.Visible = false
	impactGui.ZIndex = 60
	impactGui.Parent = refs.root
	local impactBg = Instance.new("Frame")
	impactBg.Name = "Card"
	impactBg.Size = UDim2.fromScale(1, 1)
	impactBg.BorderSizePixel = 0
	impactBg.Active = false
	impactBg.ZIndex = 61
	impactBg.Parent = impactGui
	local impactSpokes = {}
	local spokeCount = Config.Fx.ImpactFrameSpokes
	for i = 1, spokeCount do
		local spoke = Instance.new("Frame")
		spoke.Name = "Spoke" .. i
		spoke.AnchorPoint = Vector2.new(0.5, 0.5)
		spoke.Position = UDim2.fromScale(0.5, 0.5)
		spoke.Size = UDim2.new(1.8, 0, 0, 3 + (i % 3) * 4)
		spoke.Rotation = (i - 1) * 180 / spokeCount
		spoke.BorderSizePixel = 0
		spoke.Active = false
		spoke.ZIndex = 62
		spoke.Parent = impactGui
		impactSpokes[i] = spoke
	end
	local impact = nil
	local impactCc = nil
	local impactReadyAt = 0
	self.impactGui = impactGui

	local function paintImpact(frameIndex)
		local white = frameIndex == 1
		impactBg.BackgroundColor3 = white and Color3.fromRGB(250, 250, 250) or Color3.fromRGB(8, 8, 10)
		impactBg.BackgroundTransparency = white and 0.12 or 0.1
		for _, spoke in ipairs(impactSpokes) do
			spoke.BackgroundColor3 = white and Color3.fromRGB(8, 8, 10) or Color3.fromRGB(250, 250, 250)
		end
		if impactCc then
			pcall(function()
				impactCc.Brightness = white and 0.25 or -0.15
				impactCc.Contrast = white and 0.5 or 0.9
			end)
		end
	end

	local function endImpact()
		impact = nil
		impactGui.Visible = false
		if impactCc then
			pcall(function()
				impactCc:Destroy()
			end)
			impactCc = nil
		end
	end

	-- 발동에 성공하면 true. 이미 진행 중이거나 쿨다운 중이면 false(연타 시 깜빡임 방지).
	function self.impactFrame()
		local cfg = Config.Fx
		if not cfg.ImpactFrameOn or impact or clock < impactReadyAt then
			return false
		end
		impactReadyAt = clock + cfg.ImpactFrameCooldown
		impact = { age = 0, frame = 1 }
		local ok, effect = pcall(function()
			local cc = Instance.new("ColorCorrectionEffect")
			cc.Name = "SB_ImpactCC"
			cc.Saturation = -1
			cc.Parent = Lighting
			return cc
		end)
		impactCc = ok and effect or nil
		paintImpact(1)
		impactGui.Visible = true
		self.stats.impactFrames = self.stats.impactFrames + 1
		return true
	end

	function self.impactActive()
		return impact ~= nil
	end

	-- 가드 적중: 파란 큐브가 한 번 번쩍이고 공격자 쪽으로 파란 충격파 링이 퍼진다
	function self.guardShock(pos, direction)
		local fxc = Config.Fx
		local blue = Color3.fromRGB(110, 190, 255)
		local facing = flatDir(direction)
		local center = pos + facing * 1.4
		spawn("flash", {
			Material = Enum.Material.Neon,
			Color = blue,
			Transparency = 0.4,
			Size = Vector3.new(3.8, 3.8, 3.8),
			CFrame = CFrame.new(pos) * CFrame.Angles(0, math.rad(25), 0),
		}, fxc.GuardCubeLife, function(part, t)
			local s = 3.8 + 1.6 * t
			part.Size = Vector3.new(s, s, s)
			part.Transparency = 0.4 + 0.6 * t
		end)
		local base = CFrame.new(center, center + facing) * CFrame.Angles(0, math.rad(90), 0)
		spawn("flash", {
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Neon,
			Color = blue,
			Transparency = 0.15,
			Size = Vector3.new(0.3, 2, 2),
			CFrame = base,
		}, fxc.GuardShockLife, function(part, t)
			local ease = 1 - (1 - t) * (1 - t)
			local d = 2 + 9 * ease
			part.Size = Vector3.new(0.3 * (1 - t * 0.7), d, d)
			part.Transparency = 0.15 + 0.85 * t * t
			part.CFrame = base
		end)
		self.ring(pos - Vector3.new(0, 2.8, 0), blue, 6)
	end

	-- 가드 브레이크: 큐브가 한 프레임 보이다가 2×2×2 옥탄트 8조각으로 쪼개져 회전하며 흩어지고 낙하한다
	function self.shatterCube(pos, color, count, speed)
		local fxc = Config.Fx
		count = math.min(count or fxc.BreakShards, 8)
		speed = speed or fxc.BreakShardSpeed
		local life = fxc.BreakShardLife
		local floorY = pos.Y - 2.6
		spawn("flash", {
			Material = Enum.Material.Neon,
			Color = color,
			Transparency = 0.3,
			Size = Vector3.new(4, 4, 4),
			CFrame = CFrame.new(pos),
		}, 0.1, function(part, t)
			local s = 4 + 1.5 * t
			part.Size = Vector3.new(s, s, s)
			part.Transparency = 0.3 + 0.7 * t
		end)
		for i = 1, count do
			local ix, iy, iz = (i - 1) % 2, math.floor((i - 1) / 2) % 2, math.floor((i - 1) / 4) % 2
			local offset = Vector3.new(ix * 2 - 1, iy * 2 - 1, iz * 2 - 1)
			local vel = (offset + Vector3.new(0, 0.5, 0)).Unit * (speed * (0.7 + math.random() * 0.5))
			local spin = Vector3.new(math.random() * 9, math.random() * 9, math.random() * 9)
			local start = pos + offset * 0.9
			local size = 1.3 + math.random() * 0.4
			spawn("debris", {
				Material = Enum.Material.Neon,
				Color = (i % 2 == 0) and color or Color3.fromRGB(235, 245, 255),
				Transparency = 0.2,
				Size = Vector3.new(size, size, size),
				CFrame = CFrame.new(start),
			}, life, function(part, t)
				local seconds = t * life
				local at = start + vel * seconds - Vector3.new(0, 0.5 * 52 * seconds * seconds, 0)
				if at.Y < floorY then
					at = Vector3.new(at.X, floorY, at.Z)
				end
				part.CFrame = CFrame.new(at) * CFrame.Angles(spin.X * seconds, spin.Y * seconds, spin.Z * seconds)
				part.Transparency = 0.2 + 0.8 * math.max(0, (t - 0.55) / 0.45)
				local s = size * (1 - 0.4 * t)
				part.Size = Vector3.new(s, s, s)
			end)
		end
		self.stats.shatters = self.stats.shatters + 1
	end

	-- 대시 잔상: 몸통+머리 2파트 × GhostCount 장이 이동 반대쪽에 시간차로 나타났다 0.15초 만에 사라진다(회수형)
	function self.ghosts(pos, direction, color, count)
		local fxc = Config.Fx
		local facing = flatDir(direction)
		count = count or fxc.GhostCount
		for i = 1, count do
			local at = pos - facing * (1.5 * i)
			local delay = (i - 1) * fxc.GhostGap
			local life = fxc.GhostLife + delay
			spawn("flash", {
				Material = Enum.Material.Neon,
				Color = color,
				Transparency = 1,
				Size = Vector3.new(2, 2, 1),
				CFrame = CFrame.new(at, at + facing),
			}, life, function(part, t)
				local age = t * life
				if age < delay then
					part.Transparency = 1
					return
				end
				part.Transparency = 0.5 + 0.5 * ((age - delay) / fxc.GhostLife)
			end)
			spawn("flash", {
				Shape = Enum.PartType.Ball,
				Material = Enum.Material.Neon,
				Color = color,
				Transparency = 1,
				Size = Vector3.new(1.2, 1.2, 1.2),
				CFrame = CFrame.new(at + Vector3.new(0, 1.6, 0)),
			}, life, function(part, t)
				local age = t * life
				if age < delay then
					part.Transparency = 1
					return
				end
				part.Transparency = 0.5 + 0.5 * ((age - delay) / fxc.GhostLife)
			end)
		end
	end

	-- 다운슬램: 4타 다운 자리의 지면이 각진 파편으로 솟고 균열 6줄이 남는다(같은 자리 SlamThrottle 초 안에는 한 번만)
	local lastSlamAt, lastSlamPos = -10, nil
	function self.slam(ground, color)
		local fxc = Config.Fx
		if lastSlamPos and clock - lastSlamAt < fxc.SlamThrottle and (ground - lastSlamPos).Magnitude < 10 then
			return false
		end
		lastSlamAt, lastSlamPos = clock, ground
		self.crater(ground, fxc.SlamShards, nil)
		self.ring(ground, color, 11)
		self.dust(ground, 6)
		for i = 1, 6 do
			local angle = (i / 6) * math.pi * 2 + 0.3
			local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
			spawn("debris", {
				Material = Enum.Material.Slate,
				Color = Color3.fromRGB(34, 32, 38),
				Size = Vector3.new(0.35, 0.08, 4.5),
				CFrame = CFrame.new(ground + out * 2.7 + Vector3.new(0, 0.1, 0), ground + out * 5 + Vector3.new(0, 0.1, 0)),
			}, 1.4, function(part, t)
				part.Transparency = math.max(0, (t - 0.65) / 0.35)
			end)
		end
		self.stats.slams = self.stats.slams + 1
		return true
	end

	-- 벽 콤보: 담장 안쪽 면에 균열 + 흰 충격 플래시 + 먼지(대미지·넉백과 무관한 연출)
	function self.wallPin(pos, color, big)
		local flatOut = Vector3.new(pos.X, 0, pos.Z)
		if flatOut.Magnitude < 1 then
			return false
		end
		local out = flatOut.Unit
		local reach = Config.Arena.FfaRadius - 1.55
		local face = Vector3.new(out.X * reach, pos.Y, out.Z * reach)
		local base = CFrame.new(face, face - out)
		local cracks = big and 6 or 3
		for i = 1, cracks do
			local angle = (i / cracks) * math.pi * 2
			local length = big and 4.2 or 2.4
			local cf = base * CFrame.Angles(0, 0, angle) * CFrame.new(0, length * 0.5 + 0.2, 0)
			spawn("debris", {
				Material = Enum.Material.Slate,
				Color = Color3.fromRGB(30, 28, 34),
				Size = Vector3.new(0.18, length, 0.1),
				CFrame = cf,
			}, Config.Fx.WallCrackLife, function(part, t)
				part.Transparency = math.max(0, (t - 0.6) / 0.4)
			end)
		end
		self.flare(face - out * 0.4, color, big and 4 or 2.6, 0.18)
		self.dust(Vector3.new(face.X, pos.Y - 2.6, face.Z) - out * 0.8, 3)
		self.stats.wallPins = self.stats.wallPins + 1
		return true
	end

	-- 피니셔 그랩(킬 확정 연출): 검은 연기 1덩어리 + 각진 파편 8 + 흰 섬광 1회. 컷은 없고 카메라만 살짝 밀고 들어간다.
	local lastFinisherAt = -10
	function self.finisherGrab(pos, direction, color, involved)
		local fxc = Config.Fx
		if not involved and clock - lastFinisherAt < 2 then
			return false
		end
		lastFinisherAt = clock
		spawn("dust", {
			Shape = Enum.PartType.Ball,
			Color = Color3.fromRGB(26, 24, 30),
			Transparency = 0.2,
			Size = Vector3.new(3, 3, 3),
			CFrame = CFrame.new(pos),
		}, 1.0, function(part, t)
			local s = 3 + 5 * t
			part.Size = Vector3.new(s, s, s)
			part.Transparency = 0.2 + 0.8 * t * t
			part.CFrame = CFrame.new(pos + Vector3.new(0, 1.5 * t, 0))
		end)
		local facing = flatDir(direction)
		for i = 1, fxc.FinisherShards do
			local angle = (i / fxc.FinisherShards) * math.pi * 2 + math.random() * 0.4
			local dir = (Vector3.new(math.cos(angle), 0.45 + math.random() * 0.5, math.sin(angle)) + facing * 0.5).Unit
			local speed = 14 + math.random() * 9
			local spin = Vector3.new(math.random() * 6, math.random() * 6, math.random() * 6)
			local size = 0.7 + math.random() * 0.7
			spawn("debris", {
				ClassName = "WedgePart",
				Material = Enum.Material.Concrete,
				Color = (i % 3 == 0) and color or Color3.fromRGB(120, 118, 126),
				Size = Vector3.new(size, size, size * 1.4),
				CFrame = CFrame.new(pos),
			}, 0.9, function(part, t)
				local seconds = t * 0.9
				local at = pos + dir * (speed * seconds) - Vector3.new(0, 0.5 * 40 * seconds * seconds, 0)
				part.CFrame = CFrame.new(at) * CFrame.Angles(spin.X * seconds, spin.Y * seconds, 0)
				part.Transparency = math.max(0, (t - 0.7) / 0.3)
			end)
		end
		self.flare(pos + Vector3.new(0, 1, 0), Color3.fromRGB(255, 255, 255), 5.5, 0.22)
		if involved then
			self.finishCam()
			self.hitstop(fxc.Hitstop.heavy)
		end
		self.stats.finishers = self.stats.finishers + 1
		return true
	end

	-- 각성(버서크) 진입 오라: 지면 링 2겹 + 위로 솟는 빛기둥 + 스파크(1회성, 지속 오라는 HUD 스킬바가 맡는다)
	function self.awakenAura(pos, color)
		local ground = pos - Vector3.new(0, 2.8, 0)
		self.ring(ground, color, 9)
		self.ring(ground, Color3.fromRGB(255, 255, 255), 5)
		spawn("flash", {
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Neon,
			Color = color,
			Transparency = 0.4,
			Size = Vector3.new(14, 4, 4),
			CFrame = CFrame.new(pos + Vector3.new(0, 6, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		}, 0.7, function(part, t)
			local d = 4 * (1 - t)
			part.Size = Vector3.new(14 + 10 * t, d, d)
			part.Transparency = 0.4 + 0.6 * t
		end)
		self.sparks(pos, color, 6)
		self.dust(ground, 4)
	end

	-- 매 프레임 ----------------------------------------------------------------
	function self.step(dt)
		clock = clock + dt
		Hud.step(refs, dt)

		-- 임팩트 프레임: 히트스톱과 무관하게 실시간으로 2프레임만 보이고 끝나면 전부 제거
		if impact then
			impact.age = impact.age + dt
			local hold = Config.Fx.ImpactFrameHold
			if impact.age >= hold then
				endImpact()
			elseif impact.frame == 1 and impact.age >= hold * 0.5 then
				impact.frame = 2
				paintImpact(2)
			end
		end

		-- 히트스톱 해제
		if frozenTracks and clock >= hitstopUntil then
			for _, track in ipairs(frozenTracks) do
				pcall(function()
					track:AdjustSpeed(1)
				end)
			end
			frozenTracks = nil
		end
		local frozen = clock < hitstopUntil

		-- 이펙트 파트 갱신
		for i = #effects, 1, -1 do
			local e = effects[i]
			if not frozen then
				e.age = e.age + dt * timeScale
			end
			local t = math.min(1, e.age / e.life)
			if e.part.Parent then
				e.update(e.part, t)
			end
			if e.age >= e.life or not e.part.Parent then
				e.part:Destroy()
				counts[e.group] = counts[e.group] - 1
				table.remove(effects, i)
			end
		end

		-- 카메라 쉐이크 + FOV 펀치(히트스톱 중에는 멈춰 있어 "찍히는" 느낌을 준다)
		local camera = workspace.CurrentCamera
		if camera then
			if not frozen then
				shakeAmp = shakeAmp * math.max(0, 1 - dt * 7)
				fovPunch = fovPunch * math.max(0, 1 - dt * 9)
				if shakeAmp < 0.01 then
					shakeAmp = 0
				end
				if fovPunch < 0.05 then
					fovPunch = 0
				end
				-- 방향성 펀치는 쉐이크보다 느리게 돌아온다(타격 방향으로 밀렸다가 복귀)
				if punchVec.Magnitude > 0 then
					punchVec = punchVec * math.max(0, 1 - dt * Config.Fx.CamPunchDecay)
					if punchVec.Magnitude < 0.02 then
						punchVec = Vector3.new(0, 0, 0)
					end
				end
				if finishCam then
					finishCam.age = finishCam.age + dt
					if finishCam.age >= Config.Fx.FinisherDuration then
						finishCam = nil
					end
				end
			end
			if killCamState then
				killCamState.age = killCamState.age + dt
				if killCamState.age >= Config.Hud.KillCam.life then
					killCamState = nil
				end
			end
			local locked = false
			pcall(function()
				locked = self.cameraLocked ~= nil and self.cameraLocked() == true
			end)
			if locked then
				-- 컷씬이 카메라를 쥐고 있는 동안은 펀치/푸시인이 남지 않게 비운다
				punchVec = Vector3.new(0, 0, 0)
				finishCam = nil
			end
			pcall(function()
				if locked then
					return
				end
				local fovOffset = fovPunch
				if finishCam then
					local u = math.min(1, finishCam.age / Config.Fx.FinisherDuration)
					local k = math.sin(math.pi * u)
					fovOffset = fovOffset - 5 * k
					camera.FieldOfView = baseFov + fovOffset
					camera.CFrame = camera.CFrame * CFrame.new(0, 0, -Config.Fx.FinisherPush * k)
						* CFrame.Angles(0, 0, math.rad(Config.Fx.FinisherTilt * k * finishCam.side))
				else
					camera.FieldOfView = baseFov + fovOffset
				end
				if killCamState then
					local K = Config.Hud.KillCam
					local u = math.min(1, killCamState.age / K.life)
					local k = math.sin(math.pi * u) -- 들어갔다 나오는 곡선(끝날 때 원래 시점)
					camera.FieldOfView = baseFov + fovOffset - K.zoom * k
					local target = killCamState.target
					if target then
						local here = camera.CFrame.Position
						-- 킬러가 카메라와 같은 자리면 lookAt 이 영벡터로 NaN 이 된다: 건너뛴다
						if (target - here).Magnitude > 1e-3 then
							camera.CFrame = camera.CFrame:Lerp(CFrame.lookAt(here, target), K.turn * k)
						end
					end
				end
				if punchVec.Magnitude > 0 then
					camera.CFrame = camera.CFrame + punchVec
				end
				if shakeAmp > 0 then
					local ox = (math.random() - 0.5) * shakeAmp * 0.5
					local oy = (math.random() - 0.5) * shakeAmp * 0.5
					local roll = (math.random() - 0.5) * shakeAmp * 0.012
					camera.CFrame = camera.CFrame * CFrame.new(ox, oy, 0) * CFrame.Angles(0, 0, roll)
				end
			end)
		end
	end

	-- 컷씬 쪽에서 카메라를 잡고 있는 동안은 쉐이크가 간섭하지 않게 한다
	function self.setCameraLock(fn)
		self.cameraLocked = fn
	end

	-- 거리 감쇠: 내가 관여한 타격은 100%, 근처는 거리만큼 줄여서
	local function relevance(attackerId, victimId, position)
		-- nil == nil 로 "내가 관여" 로 오판하지 않게 값이 있을 때만 비교한다
		if localId ~= nil and (attackerId == localId or victimId == localId) then
			return 1
		end
		local camera = workspace.CurrentCamera
		if not camera then
			return 0
		end
		local dist = (camera.CFrame.Position - position).Magnitude
		return math.clamp(1 - dist / Config.Fx.SpectatorRange, 0, 1) * 0.6
	end
	self.relevance = relevance

	local TIER = { light = "light", heavy = "heavy", ult = "ult" }

	function self.handle(payload)
		if not payload then
			return
		end
		local kind = payload.kind
		local position = toVec(payload.position)
		local fx = Config.Fx
		-- 내가 관여하지 않은 먼 교전은 모든 종류의 파티클을 생략한다(소리·내 토스트/플래시는 유지)
		local far = relevance(payload.attacker or payload.killer or payload.id, payload.victim, position) < fx.FarVfxCut

		if kind == "hit" then
			local tier = TIER[payload.tier] or "light"
			local kit = payload.kitId and KitTable.get(payload.kitId) or nil
			local color = kit and kit.color or Color3.fromRGB(255, 220, 140)
			local weight = relevance(payload.attacker, payload.victim, position)
			local ground = position - Vector3.new(0, 2.8, 0)
			-- 24명이 동시에 싸우는 서버: 내가 관여하지 않은 먼 교전은 파트를 만들지 않고 소리만 약하게 낸다
			local far = weight < fx.FarVfxCut
			local hitDir = toVec(payload.direction, Vector3.new(0, 0, 1))
			local involvedHit = localId ~= nil and (payload.attacker == localId or payload.victim == localId)
			if not far then
				self.sparks(position, color, tier == "light" and 4 or 6)
				self.flare(position, color, fx.HitFlareScale[tier], fx.HitFlareLife)
			end
			self.sfx(tier == "light" and "hitLight" or "hitHeavy", position, weight, 0.92 + math.random() * 0.16)
			if not far then
				if tier ~= "light" then
					self.dust(ground, 5)
				end
				if tier == "heavy" then
					if payload.down then
						-- 4타 다운: 일반 크레이터 대신 다운슬램(각진 파편 + 지면 균열)
						if not self.slam(ground, color) then
							self.crater(ground, 8, nil)
						end
					else
						self.crater(ground, 8, nil)
					end
				elseif tier == "ult" then
					self.crater(ground, 12, nil)
					self.ring(ground, color, 14)
				end
				if payload.wallPin then
					self.wallPin(position, color, payload.down)
					-- 벽 콤보: 잔상 2장이 공격자 쪽으로 겹쳐 남는다
					self.ghosts(position, hitDir, color, 2)
				end
				if payload.grab then
					self.finisherGrab(position, hitDir, color, involvedHit)
				end
			end
			if weight > 0 then
				self.shake(fx.Shake[tier] * weight, fx.FovPunch[tier] * weight)
				-- 방향성 카메라 펀치: 타격 방향으로 밀리고, 다운이면 아래로도 눌린다
				local push = hitDir * (fx.CamPunch[tier] * weight)
				if payload.down then
					push = push + Vector3.new(0, -fx.CamPunch[tier] * 0.5 * weight, 0)
				end
				if payload.wallPin then
					push = push + Vector3.new(0, -fx.CamPunch[tier] * 0.3 * weight, 0)
				end
				self.punch(push)
			end
			if involvedHit then
				self.hitstop(fx.Hitstop[tier])
				-- 4타 피니시: 히트스톱과 같은 순간에 2프레임 임팩트 프레임(내가 관여한 타격만)
				if payload.down and payload.hitIndex == Config.Combat.ComboHits then
					self.impactFrame()
				end
			end
			-- 맞은 자리에 숫자를 띄운다(내 타격=금색, 내가 맞으면 흰색/강타=빨강)
			local mine = payload.attacker == localId
			local involved = mine or payload.victim == localId
			local cam = workspace.CurrentCamera
			local near = cam ~= nil and (cam.CFrame.Position - position).Magnitude <= fx.DamageNumberRange
			if involved or near then
				self.damageNumber(position, payload.amount, mine, tier)
			end
			if mine then
				Hud.registerHit(refs, 1)
				Hud.hitMarker(refs) -- 내 타격: 화면 중앙 히트마커
			end
			if payload.victim == localId then
				-- 피격: 때린 쪽 화면 가장자리에 방향 호(카메라 앞을 위로 둔 각도)
				local okArc, bearing = pcall(function()
					local cam = workspace.CurrentCamera
					local dir = toVec(payload.direction, nil)
					if not cam or not dir then
						return nil
					end
					local look = cam.CFrame.LookVector
					return Hud.bearing(look.X, look.Z, -dir.X, -dir.Z)
				end)
				if okArc and bearing then
					Hud.hitArc(refs, bearing)
				end
				self.flashColor(Color3.fromRGB(255, 90, 70), tier == "light" and 0.14 or 0.3)
				if payload.amount and payload.amount > 0 then
					self.say("-" .. tostring(payload.amount), Hud.COLORS.red, 0.5)
				end
			end
		elseif kind == "swing" then
			if not far then
				local kit = payload.kitId and KitTable.get(payload.kitId) or nil
				local color = kit and kit.color or Color3.fromRGB(255, 255, 255)
				local direction = toVec(payload.direction, Vector3.new(0, 0, 1))
				if kit and kit.swingStyle == "slash" then
					self.ribbon(position, direction, color, (payload.index or 1) % 2 == 0, payload.finisher)
				else
					-- 타격형: 주먹 끝 스파크 + 네온 트레일
					self.sparks(position + direction * 3, color, payload.finisher and 4 or 2)
					self.punchTrail(position, direction, color, payload.finisher)
				end
			end
			self.sfx("swing", position, relevance(payload.attacker or payload.id, nil, position), (payload.finisher and 0.8 or 1) + math.random() * 0.1)
		elseif kind == "skill_cast" then
			local kit = payload.kitId and KitTable.get(payload.kitId) or nil
			local color = kit and kit.color or Color3.fromRGB(255, 255, 255)
			if not far then
				self.charge(position, color, payload.windup)
			end
			if localId ~= nil and payload.id == localId and kit and kit.skill then
				Hud.skillName(refs, "skillButton", kit.skill.name) -- 내 스킬: 버튼 위에 스킬명 0.8초
			end
			self.sfx("swing", position, relevance(payload.id, nil, position), 0.7)
		elseif kind == "block" then
			if payload.victim == localId or payload.attacker == localId then
				self.say("BLOCKED", Hud.COLORS.cream, 0.5)
			end
			if not far then
				self.sparks(position, Color3.fromRGB(200, 220, 255), 3)
				self.flare(position, Color3.fromRGB(200, 220, 255), 2.4)
				-- 가드 적중: 파란 큐브 번쩍임 + 공격자 쪽 파란 충격파
				self.guardShock(position, toVec(payload.direction, Vector3.new(0, 0, 1)))
			end
			if localId ~= nil and (payload.victim == localId or payload.attacker == localId) then
				self.punch(toVec(payload.direction, Vector3.new(0, 0, 1)) * fx.CamPunch.light)
			end
			self.sfx("block", position, relevance(payload.attacker, payload.victim, position))
		elseif kind == "perfect" then
			local blue = Color3.fromRGB(120, 210, 255)
			if not far then
				self.sparks(position, blue, 6)
				self.guardWave(position, blue, toVec(payload.direction, Vector3.new(0, 0, 1)))
			end
			self.sfx("perfect", position, relevance(payload.attacker, payload.victim, position))
			if payload.victim == localId then
				self.flashColor(Color3.fromRGB(120, 220, 255), 0.28)
				self.say("PERFECT BLOCK", Hud.COLORS.blue, 0.9)
				self.hitstop(fx.Hitstop.heavy)
				self.shake(fx.Shake.heavy, fx.FovPunch.heavy)
			elseif payload.attacker == localId then
				self.say("COUNTERED", Hud.COLORS.cream, 0.7)
			end
		elseif kind == "guard_break" then
			if payload.victim == localId then
				self.say("GUARD BREAK", Hud.COLORS.red, 0.8)
			end
			if not far then
				self.sparks(position, Color3.fromRGB(255, 160, 90), 5)
				self.flare(position, Color3.fromRGB(255, 160, 90), 3.4)
				-- 가드 큐브가 8조각으로 부서져 흩어진다
				self.shatterCube(position, Color3.fromRGB(150, 205, 255), fx.BreakShards)
			end
			if localId ~= nil and (payload.victim == localId or payload.attacker == localId) then
				local breakDir = toVec(payload.direction, Vector3.new(0, 0, 1))
				self.shake(fx.Shake.heavy, fx.FovPunch.heavy)
				self.punch(breakDir * fx.CamPunch.heavy)
				self.hitstop(fx.Hitstop.heavy)
				self.impactFrame()
			end
			self.sfx("guardBreak", position, relevance(payload.attacker, payload.victim, position))
		elseif kind == "dash" then
			local dashDir = toVec(payload.direction, Vector3.new(0, 0, 1))
			if not far then
				self.dust(position - Vector3.new(0, 2.8, 0), 4)
				if payload.ghost then
					-- 일반 대시는 흰색, 기상 대시는 연청색 잔상 + 바닥 링
					self.ghosts(position, dashDir, payload.wake and Color3.fromRGB(140, 215, 255) or Color3.fromRGB(235, 242, 255))
				end
				if payload.wake then
					self.ring(position - Vector3.new(0, 2.8, 0), Color3.fromRGB(140, 215, 255), 6)
				end
			end
			if payload.wake and payload.id == localId then
				self.say("RECOVER", Color3.fromRGB(140, 215, 255), 0.5)
			end
			self.sfx("dash", position, relevance(payload.id, nil, position), payload.wake and 1.25 or 1)
		elseif kind == "awaken" then
			local kit = payload.kitId and KitTable.get(payload.kitId) or nil
			local aura = kit and kit.ult.mode and kit.ult.mode.aura or (kit and kit.color) or Color3.fromRGB(255, 220, 140)
			if not far then
				self.awakenAura(position, aura)
			end
			if payload.id == localId then
				self.flashColor(aura, 0.3)
				self.say(kit and kit.ult.mode and kit.ult.mode.gauge or "AWAKEN", aura, 1.2)
			end
		elseif kind == "skill_fx" then
			local kit = payload.kitId and KitTable.get(payload.kitId) or nil
			local color = kit and kit.color or Color3.fromRGB(255, 255, 255)
			local direction = toVec(payload.direction, Vector3.new(0, 0, 1))
			if not far then
				self.trail(position, direction, payload.length or 10, color)
				self.dust(position - Vector3.new(0, 2.8, 0), 3)
			end
			if payload.id == localId then
				self.shake(fx.Shake.light, fx.FovPunch.light)
			end
		elseif kind == "blast" then
			local kit = payload.kitId and KitTable.get(payload.kitId) or nil
			local color = kit and kit.color or Color3.fromRGB(255, 160, 60)
			local ground = position - Vector3.new(0, 2.8, 0)
			if not far then
				self.ring(ground, color, payload.radius or 9)
				self.crater(ground, 10, nil)
				self.dust(ground, 6)
				self.dome(ground + Vector3.new(0, 0.5, 0), color, (payload.radius or 9) * 0.8, 0.4)
			end
			local weight = relevance(nil, nil, position)
			self.sfx("hitHeavy", position, weight, 0.75)
			if weight > 0 then
				self.shake(fx.Shake.heavy * weight, fx.FovPunch.heavy * weight)
			end
		elseif kind == "ko" then
			if not far then
				self.sparks(position, Color3.fromRGB(255, 255, 255), 6)
				self.dust(position - Vector3.new(0, 2.8, 0), 5)
			end
			if payload.victim == localId then
				self.flashColor(Color3.fromRGB(20, 20, 30), 0.55)
				self.say("KO!", Hud.COLORS.red, 1.2)
				-- 킬캠: 1.5초 동안 KILLED BY 이름·키트 + 카메라가 때린 쪽을 돌아본다
				Hud.killcam(refs, { name = payload.killerName, kitId = payload.killerKit })
				self.killCam(payload.killerPosition and toVec(payload.killerPosition, nil) or nil)
			end
		end
	end

	function self.announce(payload)
		if not payload then
			return
		end
		local kind = payload.kind
		if kind == "slot_roll" then
			if not payload.slots then
				return -- 슬롯 목록이 없는 알림은 무시(Hud.rollSchedule 등이 nil 을 받지 않게)
			end
			Hud.playRoll(refs, payload)
			-- 마지막 슬롯이 멈춘 직후에 결과 문구를 띄운다
			-- Hud 와 같은 일정표(1·2번 일치 시 3번 정지가 늦어진다)
			local sched = Hud.rollSchedule(payload.slots)
			local settle = sched.settle
			local token = refs.rollToken
			-- 효과음: 회전 틱 → 슬롯이 하나씩 멈출 때마다 음이 올라가는 정지음 → 당첨 차임
			self.sfx("slotSpin", nil, 1)
			for i = 1, Config.SlotRoll.SlotCount do
				task.delay(sched.stops[i], function()
					if refs.rollToken == token then
						self.sfx("slotStop", nil, 1, 0.9 + 0.12 * i)
						-- Epic/Mythic 가 멈춘 슬롯 주변에만 짧은 빛줄기
						local rarityId = payload.rarities and payload.rarities[i] or nil
						local card = refs.slotCards and refs.slotCards[i]
						if card and (rarityId == "epic" or rarityId == "mythic") then
							Hud.slotBeam(refs, card, KitTable.rarityColor(rarityId), rarityId)
						end
					end
				end)
			end
			-- 1·2번이 같은 작품이면 맥박 두 번(Hud 가 테두리를 번쩍인다)에 맞춰 낮은 맥박음
			for beat, at in ipairs(sched.beats) do
				task.delay(at, function()
					if refs.rollToken == token then
						self.sfx("slotSpin", nil, 0.6, 0.7 + 0.25 * (beat - 1))
					end
				end)
			end
			task.delay(settle, function()
				-- 그 사이 새 롤이 시작됐으면 이전 롤의 배너·플래시는 버린다
				if refs.rollToken ~= token then
					return
				end
				local synergy = payload.synergy or {}
				local best = 0
				for _, rarityId in ipairs(payload.rarities or {}) do
					best = math.max(best, RARITY_RANK[rarityId] or 0)
				end
				if synergy.kind == "triple" or payload.mythic then
					self.sfx("jackpot", nil, 1)
				elseif best >= RARITY_RANK.epic then
					self.sfx("winChime", nil, 1, 1.0)
				elseif best >= RARITY_RANK.rare then
					self.sfx("winChime", nil, 0.6, 0.85)
				end
				if synergy.kind == "triple" then
					Hud.banner(refs, "x3 JACKPOT!", 1.6, Hud.COLORS.gold)
					self.flashColor(Color3.fromRGB(255, 226, 128), 0.4)
				elseif synergy.kind == "pair" then
					Hud.banner(refs, "x2 OVERCLOCK", 1.3, Hud.COLORS.cream)
				end
				if payload.mythic then
					self.flashColor(KitTable.rarityColor("mythic"), 0.42)
					self.say("MYTHIC PULL!", KitTable.rarityColor("mythic"), 1.6)
					self.shake(Config.Fx.Shake.heavy, Config.Fx.FovPunch.heavy)
				end
			end)
		elseif kind == "jackpot" then
			if payload.id ~= localId then
				Hud.banner(refs, string.format("JACKPOT!  %s", payload.name or ""), 2.0, Hud.COLORS.gold)
			end
		elseif kind == "ko_feed" then
			self.say(payload.text or "KO", Hud.COLORS.gold, 0.9)
			if (payload.streak or 0) >= 3 then
				Hud.banner(refs, string.format("STREAK x%d", payload.streak), 1.4, Hud.COLORS.yellow)
			end
		end
	end

	return self
end

return Fx
