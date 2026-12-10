--[[
	SLOTBRAWL · 아레나

	V2: buildFfa() = 로우 폴리 FFA 광장(Zone A, 반지름 160 = 초기 80 의 2배). 기본 프리미티브 + 기본 재질만 쓴다.
	  중앙 콘크리트 광장(r104) + 외곽 + 석재 담장(낙하 절벽 2곳 개방) + 정적 프롭/외곽 랜드마크 + 스폰 좌표 24개(투명).
	V1: build() = 회색 박스 서바이벌 아레나. Step 3(8인 서바이벌)에서 재사용하므로 보존한다.
	바닥 밖으로 떨어지면 Config.Arena.VoidY 아래로 가서 낙하 KO 판정이 난다.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

local ArenaBuilder = {}

ArenaBuilder.radius = Config.Arena.Radius
ArenaBuilder.root = nil
ArenaBuilder.floor = nil
ArenaBuilder.machine = nil
ArenaBuilder.pads = {}
ArenaBuilder.spectator = nil
ArenaBuilder.rim = nil

local COLORS = {
	floor = Color3.fromRGB(96, 104, 122),
	floorAlt = Color3.fromRGB(74, 82, 98),
	rim = Color3.fromRGB(54, 60, 74),
	machine = Color3.fromRGB(255, 206, 84),
	pad = Color3.fromRGB(92, 220, 196),
	spectator = Color3.fromRGB(56, 60, 70),
	neon = Color3.fromRGB(120, 232, 214),
}

local function part(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for key, value in pairs(props) do
		p[key] = value
	end
	return p
end

local function ensureRoot()
	if ArenaBuilder.root and ArenaBuilder.root.Parent then
		return ArenaBuilder.root
	end
	local root = workspace:FindFirstChild("SLOTBRAWL_Arena")
	if not root then
		root = Instance.new("Folder")
		root.Name = "SLOTBRAWL_Arena"
		root.Parent = workspace
	end
	ArenaBuilder.root = root
	return root
end

local function buildFloor(radius)
	local root = ensureRoot()
	if ArenaBuilder.floor then
		ArenaBuilder.floor:Destroy()
	end
	local floor = part({
		Name = "Floor",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Concrete,
		Color = COLORS.floor,
		Size = Vector3.new(Config.Arena.FloorThickness, radius * 2, radius * 2),
		CFrame = CFrame.new(0, Config.Arena.FloorY - Config.Arena.FloorThickness / 2, 0)
			* CFrame.Angles(0, 0, math.rad(90)),
	})
	floor.Parent = root
	ArenaBuilder.floor = floor

	if ArenaBuilder.rim then
		ArenaBuilder.rim:Destroy()
	end
	local rim = part({
		Name = "Rim",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		Color = COLORS.neon,
		Size = Vector3.new(0.4, radius * 2.06, radius * 2.06),
		CFrame = CFrame.new(0, Config.Arena.FloorY - 0.6, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Transparency = 0.35,
		CanCollide = false,
	})
	rim.Parent = root
	ArenaBuilder.rim = rim
	ArenaBuilder.radius = radius
	return floor
end

local function buildMachine()
	local root = ensureRoot()
	if ArenaBuilder.machine then
		ArenaBuilder.machine:Destroy()
	end
	local machine = Instance.new("Model")
	machine.Name = "CoinMachine"
	machine.Parent = root

	local base = part({
		Name = "Base",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		Color = COLORS.machine,
		Size = Vector3.new(0.6, Config.Arena.CenterRadius * 2, Config.Arena.CenterRadius * 2),
		CFrame = CFrame.new(0, Config.Arena.FloorY + 0.05, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Transparency = 0.55,
		CanCollide = false,
	})
	base.Parent = machine

	local pillar = part({
		Name = "Pillar",
		Material = Enum.Material.SmoothPlastic,
		Color = COLORS.machine,
		Size = Vector3.new(2.4, 9, 2.4),
		CFrame = CFrame.new(0, Config.Arena.FloorY + 4.5, 0),
	})
	pillar.Parent = machine

	local coin = part({
		Name = "Coin",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		Color = Color3.fromRGB(255, 232, 120),
		Size = Vector3.new(0.5, 6, 6),
		CFrame = CFrame.new(0, Config.Arena.FloorY + 11, 0) * CFrame.Angles(0, 0, math.rad(90)),
	})
	coin.Parent = machine

	local sign = Instance.new("BillboardGui")
	sign.Name = "Sign"
	sign.Size = UDim2.fromOffset(220, 54)
	sign.StudsOffset = Vector3.new(0, 6, 0)
	sign.AlwaysOnTop = true
	sign.Parent = coin
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = Color3.fromRGB(255, 246, 208)
	label.TextStrokeTransparency = 0.35
	label.Text = "COIN MACHINE · +1/s"
	label.TextScaled = true
	label.Parent = sign

	ArenaBuilder.machine = machine
	return machine
end

local function buildSpectator()
	local root = ensureRoot()
	if ArenaBuilder.spectator then
		ArenaBuilder.spectator:Destroy()
	end
	local pad = part({
		Name = "Spectator",
		Material = Enum.Material.SmoothPlastic,
		Color = COLORS.spectator,
		Size = Vector3.new(70, 2, 34),
		CFrame = CFrame.new(0, 26, -Config.Arena.Radius - 34),
	})
	pad.Parent = root
	ArenaBuilder.spectator = pad
	return pad
end

function ArenaBuilder.padPosition(index, total)
	local count = total or Config.Match.MaxActors
	local angle = (index - 1) / count * math.pi * 2
	return Vector3.new(
		math.cos(angle) * Config.Arena.SurvivalSpawnRadius,
		Config.Arena.FloorY + 3.6,
		math.sin(angle) * Config.Arena.SurvivalSpawnRadius
	)
end

local function buildPads()
	local root = ensureRoot()
	for _, pad in ipairs(ArenaBuilder.pads) do
		pad:Destroy()
	end
	ArenaBuilder.pads = {}
	for i = 1, Config.Match.MaxActors do
		local pad = part({
			Name = "Pad" .. i,
			Material = Enum.Material.Neon,
			Color = COLORS.pad,
			Size = Vector3.new(6, 0.3, 6),
			Transparency = 0.45,
			CanCollide = false,
			CFrame = CFrame.new(ArenaBuilder.padPosition(i)),
		})
		pad.Parent = root
		table.insert(ArenaBuilder.pads, pad)
	end
end

function ArenaBuilder.build()
	ensureRoot()
	buildFloor(Config.Arena.Radius)
	buildMachine()
	buildPads()
	buildSpectator()

	-- 스폰: 기본 캐릭터가 아레나 위에서 시작하도록
	local existing = workspace:FindFirstChild("SpawnLocation")
	if existing then
		existing:Destroy()
	end
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "SpawnLocation"
	spawn.Anchored = true
	spawn.CanCollide = false
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Size = Vector3.new(6, 0.4, 6)
	spawn.CFrame = CFrame.new(ArenaBuilder.padPosition(1))
	spawn.Parent = workspace

	local lighting = game:GetService("Lighting")
	local ok = pcall(function()
		lighting.Ambient = Color3.fromRGB(70, 74, 92)
		lighting.OutdoorAmbient = Color3.fromRGB(90, 96, 118)
		lighting.Brightness = 2.2
		lighting.ClockTime = 15.2
		lighting.FogEnd = 900
	end)
	return ok
end

function ArenaBuilder.setRoundRadius(roundIndex)
	local shrink = math.min(Config.Arena.TileOpenPerRound * (roundIndex - 1), Config.Arena.Radius * 0.28)
	local radius = math.max(Config.Arena.Radius * 0.62, Config.Arena.Radius - shrink)
	if math.abs(radius - ArenaBuilder.radius) < 0.01 then
		return radius
	end
	buildFloor(radius)
	return radius
end

function ArenaBuilder.spawnPosition(index)
	return ArenaBuilder.padPosition(index)
end

function ArenaBuilder.spectatorPosition(index)
	local offset = (index - 1) * 6 - 12
	return Vector3.new(offset, 28, -Config.Arena.Radius - 34)
end

----------------------------------------------------------------- V2 FFA 광장
local FFA_COLORS = {
	grass = Color3.fromRGB(104, 162, 84),
	concrete = Color3.fromRGB(176, 178, 186),
	crack = Color3.fromRGB(120, 122, 132),
	stone = Color3.fromRGB(150, 146, 140),
	stoneDark = Color3.fromRGB(112, 108, 104),
	bark = Color3.fromRGB(126, 92, 62),
	leaf = Color3.fromRGB(72, 146, 74),
	wood = Color3.fromRGB(168, 124, 78),
	pad = Color3.fromRGB(255, 214, 96),
	-- V3 전장(도시형 아레나) 팔레트
	asphalt = Color3.fromRGB(84, 86, 94),
	concreteLight = Color3.fromRGB(198, 200, 206),
	line = Color3.fromRGB(238, 238, 232),
	stage = Color3.fromRGB(164, 166, 174),
	neon = Color3.fromRGB(96, 226, 214),
	steel = Color3.fromRGB(196, 202, 212),
	steelDark = Color3.fromRGB(96, 102, 114),
	barrier = Color3.fromRGB(186, 178, 160),
	barrierAlt = Color3.fromRGB(150, 146, 138),
	crate = Color3.fromRGB(158, 116, 74),
	crateAlt = Color3.fromRGB(138, 100, 64),
	leafLight = Color3.fromRGB(94, 170, 90),
}

ArenaBuilder.ffaRadius = Config.Arena.FfaRadius
ArenaBuilder.props = nil

local function cylinderY(props)
	-- Roblox Cylinder 는 X 축이 길이 방향이라 세워서 쓰려면 Z 로 90도 돌린다.
	local height, diameter, center = props.height, props.diameter, props.center
	local p = part({
		Name = props.Name,
		Shape = Enum.PartType.Cylinder,
		Material = props.Material or Enum.Material.SmoothPlastic,
		Color = props.Color,
		Size = Vector3.new(height, diameter, diameter),
		CFrame = CFrame.new(center) * CFrame.Angles(0, 0, math.rad(90)),
		CanCollide = props.CanCollide ~= false,
	})
	return p
end

-- 담장이 열린 낙하 절벽 구간인가 (x, z 는 월드 좌표)
function ArenaBuilder.inCliffGap(x, z, extraDeg)
	-- Luau 의 math.atan 은 인자 1개라, 사분면은 직접 보정한다(Lua 5.4 하네스에서도 같은 값)
	local safeX = (x == 0) and 1e-9 or x
	local radians = math.atan(z / safeX)
	if x < 0 then
		radians = radians + math.pi
	end
	local angle = math.deg(radians) % 360
	for _, gap in ipairs(Config.Arena.CliffGaps) do
		local diff = math.abs((angle - gap.center + 180) % 360 - 180)
		if diff <= gap.width / 2 + (extraDeg or 0) then
			return true
		end
	end
	return false
end

-- 스폰 좌표 24개: 안쪽 링(SpawnInnerCount) + 바깥 링(나머지). 두 링의 각도를 어긋나게 둬서 서로 겹치지 않는다.
function ArenaBuilder.ffaPadPosition(index)
	local total = Config.Arena.SpawnPads
	local innerCount = math.min(Config.Arena.SpawnInnerCount, total)
	local radius, angle
	if index <= innerCount then
		radius = Config.Arena.SpawnInnerRadius
		angle = (index - 1) / innerCount * math.pi * 2 + math.pi / innerCount
	else
		local outerCount = math.max(1, total - innerCount)
		radius = Config.Arena.SpawnOuterRadius
		angle = (index - innerCount - 1) / outerCount * math.pi * 2
	end
	return Vector3.new(math.cos(angle) * radius, Config.Arena.FloorY + 3.6, math.sin(angle) * radius)
end

-- 이 지점에서 다른 전투원까지의 최단 평면 거리
local function nearestOther(pad, positions)
	local nearest = math.huge
	for _, other in ipairs(positions or {}) do
		local d = Vector3.new(pad.X - other.X, 0, pad.Z - other.Z).Magnitude
		if d < nearest then
			nearest = d
		end
	end
	return nearest
end

-- 다른 전투원들과 가장 먼 안전 지점 번호(리스폰/입장용, 스폰킬 방지).
-- 점수 = 가장 가까운 상대까지의 거리(최대화). 24명이 꽉 차도 항상 가장 덜 위험한 지점이 선택된다.
function ArenaBuilder.farthestPad(positions)
	local bestIndex, bestScore = 1, -1
	local list = positions or {}
	for i = 1, Config.Arena.SpawnPads do
		local pad = ArenaBuilder.ffaPadPosition(i)
		local score = nearestOther(pad, list)
		if #list == 0 then
			score = 1000 - i
		end
		if score > bestScore + 0.001 then
			bestScore, bestIndex = score, i
		end
	end
	return bestIndex, ArenaBuilder.ffaPadPosition(bestIndex), bestScore
end

-- KO 된 사람이 내려다보는 대기 위치(낙하 KO 후 바닥 아래에 묻히지 않게)
function ArenaBuilder.koSpot()
	return Vector3.new(0, Config.Arena.FloorY + 46, 0)
end

--[[
	전장(Zone A) 구성 — TSB 벤치마크 반영

	  바닥: 아스팔트 기반 + 콘크리트 광장(타일 이음선·링 마킹·레인 라인) + 중앙 단상(낮은 링 + 사방 계단)
	  엄폐: 콘크리트 배리어 12 · 크레이트 8 · 석재 기둥 4(캡)
	  외곽: 석재 담장 28조각(낙하 절벽 2곳 개방) + 스틸 상단 캡 + 가로등(PointLight) + 플러드라이트 4
	  스폰: 좌표 24개(안쪽 링 r76 · 바깥 링 r124). 프롭은 스폰에서 8스터드 이상 띄워 스폰이 갇히지 않는다.
	  반지름 160(초기 80 의 2배): 거리 값은 SC(=FfaRadius/80)로 비례 확대하고, 외곽 랜드마크를 더해 휑하지 않게 한다.
	외부 에셋 없이 기본 프리미티브 + 기본 재질만 쓴다.
]]

local FFA_R = Config.Arena.FfaRadius
local SC = FFA_R / 80 -- 초기 반지름(80) 대비 배율

local function flatPart(props, parent)
	local p = part(props)
	p.Parent = parent
	return p
end

-- 반지름 r, 도 단위 각도의 위치
local function polar(deg, r, y)
	local rad = math.rad(deg)
	return Vector3.new(math.cos(rad) * r, y or Config.Arena.FloorY, math.sin(rad) * r)
end

local function buildFfaGround(root)
	local floorY = Config.Arena.FloorY

	-- 1) 아스팔트 바닥(전장을 받치는 기단)
	local base = cylinderY({
		Name = "Floor",
		height = 2,
		diameter = FFA_R * 2,
		center = Vector3.new(0, floorY - 1, 0),
		Color = FFA_COLORS.asphalt,
		Material = Enum.Material.Asphalt,
	})
	base.Parent = root
	ArenaBuilder.floor = base

	-- 2) 콘크리트 광장(중앙부, 바닥보다 살짝 높은 턱)
	local plaza = cylinderY({
		Name = "Plaza",
		height = 0.7,
		diameter = 104 * SC,
		center = Vector3.new(0, floorY, 0),
		Color = FFA_COLORS.concrete,
		Material = Enum.Material.Concrete,
	})
	plaza.Parent = root

	-- 3) 타일 이음선(십자 격자): 콘크리트 판 느낌
	for i = 1, 4 do
		local offset = (i - 2.5) * 18 * SC
		flatPart({
			Name = "TileSeam" .. i,
			Color = FFA_COLORS.crack,
			Material = Enum.Material.Concrete,
			Size = Vector3.new(0.35, 0.06, 100 * SC),
			CanCollide = false,
			CFrame = CFrame.new(offset, floorY + 0.38, 0),
		}, root)
		flatPart({
			Name = "TileSeamZ" .. i,
			Color = FFA_COLORS.crack,
			Material = Enum.Material.Concrete,
			Size = Vector3.new(100 * SC, 0.06, 0.35),
			CanCollide = false,
			CFrame = CFrame.new(0, floorY + 0.38, offset),
		}, root)
	end

	-- 4) 링 마킹: 대시 타일로 그리는 동심원 3겹
	local rings = {
		{ r = 18 * SC, count = 20 * SC, width = 1.4, length = 3.2 },
		{ r = 34 * SC, count = 28 * SC, width = 1.3, length = 3.6 },
		{ r = 50 * SC, count = 36 * SC, width = 1.2, length = 3.0 },
	}
	for idx, ring in ipairs(rings) do
		for i = 1, ring.count do
			local deg = (i - 1) / ring.count * 360
			local pos = polar(deg, ring.r, floorY + 0.4)
			local dir = Vector3.new(math.cos(math.rad(deg)), 0, math.sin(math.rad(deg)))
			flatPart({
				Name = string.format("RingMark%d_%d", idx, i),
				Color = FFA_COLORS.line,
				Material = Enum.Material.SmoothPlastic,
				Size = Vector3.new(ring.length, 0.05, ring.width),
				CanCollide = false,
				CFrame = CFrame.new(pos, pos + dir),
			}, root)
		end
	end

	-- 5) 스폰 진입로: 패드에서 중앙으로 이어지는 흰 레인 라인
	-- (스폰 좌표는 이제 보이지 않으므로 레인은 8방향 장식으로 고정)
	for i = 1, 8 do
		local deg = (i - 1) / 8 * 360 + 360 / 16
		local inner = polar(deg, 30 * SC, floorY + 0.4)
		local outer = polar(deg, 58 * SC, floorY + 0.4)
		local mid = (inner + outer) / 2
		flatPart({
			Name = "Lane" .. i,
			Color = FFA_COLORS.line,
			Material = Enum.Material.SmoothPlastic,
			Size = Vector3.new(0.9, 0.05, (outer - inner).Magnitude),
			CanCollide = false,
			CFrame = CFrame.new(mid, outer),
		}, root)
	end

	-- 6) 잔디 패치 4곳(아스팔트 위, 광장 바깥): 회색 일색인 바닥에 색 대비를 준다
	for i = 1, 4 do
		local deg = (i - 1) * 90
		local patch = cylinderY({
			Name = "GrassPatch" .. i,
			height = 0.5,
			diameter = 22 * SC,
			center = polar(deg, 66 * SC, floorY - 0.15),
			Color = FFA_COLORS.grass,
			Material = Enum.Material.Grass,
			CanCollide = false,
		})
		patch.Parent = root
	end

	-- 7) 중앙 단상: 낮은 링 바닥(0.9) + 네온 테두리 + 사방 2단 계단
	local stage = cylinderY({
		Name = "CenterStage",
		height = 0.9,
		diameter = 28,
		center = Vector3.new(0, floorY + 0.45, 0),
		Color = FFA_COLORS.stage,
		Material = Enum.Material.Concrete,
	})
	stage.Parent = root

	-- 단상 테두리: 원판을 덮지 않고 24개의 네온 틱으로 링만 그린다(발밑이 온통 네온이 되지 않게)
	for i = 1, 24 do
		local deg = (i - 1) / 24 * 360
		local pos = polar(deg, 14.4, floorY + 0.92)
		local dir = Vector3.new(math.cos(math.rad(deg)), 0, math.sin(math.rad(deg)))
		flatPart({
			Name = string.format("StageTick%d", i),
			Color = FFA_COLORS.neon,
			Material = Enum.Material.Neon,
			Size = Vector3.new(2.6, 0.08, 0.5),
			CanCollide = false,
			CFrame = CFrame.new(pos, pos + dir),
		}, root)
	end

	for i = 1, 4 do
		local deg = (i - 1) * 90
		for stepIndex = 1, 2 do
			local dist = 14 + stepIndex * 2.3
			local height = (stepIndex == 1) and 0.9 or 0.45
			flatPart({
				Name = string.format("StageStep%d_%d", i, stepIndex),
				Color = FFA_COLORS.concreteLight,
				Material = Enum.Material.Concrete,
				Size = Vector3.new(4.6, height, 9),
				CFrame = CFrame.new(polar(deg, dist, floorY + height / 2)) * CFrame.Angles(0, math.rad(-deg), 0),
			}, root)
		end
	end
end

local function buildFfaWall(root)
	local floorY = Config.Arena.FloorY
	local segments = math.floor(28 * SC + 0.5)
	local chord = 2 * math.pi * FFA_R / segments
	for i = 1, segments do
		local angle = (i - 0.5) / segments * math.pi * 2
		local x, z = math.cos(angle) * FFA_R, math.sin(angle) * FFA_R
		if not ArenaBuilder.inCliffGap(x, z, 3) then
			flatPart({
				Name = "Wall" .. i,
				Color = (i % 2 == 0) and FFA_COLORS.stone or FFA_COLORS.stoneDark,
				Material = Enum.Material.Concrete,
				Size = Vector3.new(3, 7, chord + 0.6),
				CFrame = CFrame.new(x, floorY + 3.5, z) * CFrame.Angles(0, -angle, 0),
			}, root)

			-- 상단 캡(스틸) + 하단 걸레받이: 벽의 밋밋한 윗면/아랫면을 정리
			flatPart({
				Name = "TopWall" .. i,
				Color = FFA_COLORS.steel,
				Material = Enum.Material.Metal,
				Size = Vector3.new(3.6, 0.5, chord + 1.0),
				CFrame = CFrame.new(x, floorY + 7.25, z) * CFrame.Angles(0, -angle, 0),
			}, root)
			flatPart({
				Name = "FootWall" .. i,
				Color = FFA_COLORS.stoneDark,
				Material = Enum.Material.Concrete,
				Size = Vector3.new(3.4, 0.9, chord + 0.8),
				CFrame = CFrame.new(x, floorY + 0.45, z) * CFrame.Angles(0, -angle, 0),
			}, root)

			if i % 7 == 0 then -- 세그먼트 수가 늘어난 만큼 가로등도 비례해 늘어난다
				local post = flatPart({
					Name = "LampPost" .. i,
					Color = FFA_COLORS.steel,
					Material = Enum.Material.Metal,
					Size = Vector3.new(0.6, 6, 0.6),
					CFrame = CFrame.new(x * 0.97, floorY + 10, z * 0.97),
				}, root)
				pcall(function()
					local light = Instance.new("PointLight")
					light.Brightness = 1.4
					light.Range = 34
					light.Color = Color3.fromRGB(255, 214, 150)
					light.Shadows = true
					light.Parent = post
				end)
			end
		else
			-- 낙하 절벽 표시: 바닥 끝 경고 스트라이프
			for stripe = -1, 1 do
				local side = angle + stripe * 0.09
				flatPart({
					Name = string.format("GapMark%d_%d", i, stripe + 2),
					Color = Color3.fromRGB(255, 196, 64),
					Material = Enum.Material.Neon,
					Size = Vector3.new(0.8, 0.06, 5),
					CanCollide = false,
					CFrame = CFrame.new(math.cos(side) * (FFA_R - 2), floorY + 0.42, math.sin(side) * (FFA_R - 2))
						* CFrame.Angles(0, -side, 0),
				}, root)
			end
		end
	end
end

-- 외곽 랜드마크(반지름 160 광장이 휑하지 않게): 6곳 군락 = 기둥 1 + 배리어 2(ㄱ자 엄폐) + 크레이트 2단 + 벤치 1.
-- 군락 반지름 100 은 스폰 링(76 · 124)에서 24스터드 떨어져 있어 스폰을 막지 않는다.
local function buildOuterLandmarks(folder)
	local floorY = Config.Arena.FloorY
	for i = 1, 6 do
		local deg = (i - 1) * 60 + 30
		local base = polar(deg, 100, floorY)
		-- 군락이 절벽 구간(폭 34도) 안이나 가장자리에 걸리지 않게, 군락 폭(약 14도)+여유만큼 벗어날 때까지 돌린다
		local guard = 0
		while ArenaBuilder.inCliffGap(base.X, base.Z, 18) and guard < 30 do
			deg = deg + 3
			base = polar(deg, 100, floorY)
			guard = guard + 1
		end
		local rot = CFrame.new(base) * CFrame.Angles(0, -math.rad(deg) + math.pi / 2, 0)
		local pillar = cylinderY({
			Name = "LandmarkPillar" .. i, height = 14, diameter = 4.2,
			center = (rot * CFrame.new(0, 7, 0)).Position, Color = FFA_COLORS.stone, Material = Enum.Material.Concrete,
		})
		pillar.Parent = folder
		local cap = cylinderY({
			Name = "LandmarkCap" .. i, height = 0.6, diameter = 5.2,
			center = (rot * CFrame.new(0, 14.3, 0)).Position, Color = FFA_COLORS.steel, Material = Enum.Material.Metal,
		})
		cap.Parent = folder
		-- ㄱ자 엄폐 배리어 2
		flatPart({
			Name = "LandmarkBarrier" .. i .. "a", Color = FFA_COLORS.barrier, Material = Enum.Material.Concrete,
			Size = Vector3.new(9, 3.4, 1.2), CFrame = rot * CFrame.new(-8, 1.7, 0),
		}, folder)
		flatPart({
			Name = "LandmarkBarrier" .. i .. "b", Color = FFA_COLORS.barrierAlt, Material = Enum.Material.Concrete,
			Size = Vector3.new(1.2, 3.4, 9), CFrame = rot * CFrame.new(-12.4, 1.7, 4.4),
		}, folder)
		-- 크레이트 2단
		flatPart({
			Name = "LandmarkCrate" .. i .. "a", Color = FFA_COLORS.crate, Material = Enum.Material.WoodPlanks,
			Size = Vector3.new(3.6, 3.6, 3.6), CFrame = rot * CFrame.new(7, 1.8, -2),
		}, folder)
		flatPart({
			Name = "LandmarkCrate" .. i .. "b", Color = FFA_COLORS.crateAlt, Material = Enum.Material.WoodPlanks,
			Size = Vector3.new(3.0, 3.0, 3.0), CFrame = rot * CFrame.new(7.4, 5.1, -2.2) * CFrame.Angles(0, 0.4, 0),
		}, folder)
		-- 벤치 1(방향은 군락 안쪽)
		local bench = Instance.new("Model")
		bench.Name = "LandmarkBench" .. i
		bench.Parent = folder
		local brot = rot * CFrame.new(0, 0, 8)
		flatPart({
			Name = "Seat", Color = FFA_COLORS.wood, Material = Enum.Material.WoodPlanks,
			Size = Vector3.new(7, 0.5, 2), CFrame = brot * CFrame.new(0, 1.7, 0),
		}, bench)
		flatPart({
			Name = "Back", Color = FFA_COLORS.wood, Material = Enum.Material.WoodPlanks,
			Size = Vector3.new(7, 1.6, 0.4), CFrame = brot * CFrame.new(0, 2.7, -0.9),
		}, bench)
		for _, side in ipairs({ -1, 1 }) do
			flatPart({
				Name = "Leg", Color = FFA_COLORS.steel, Material = Enum.Material.Metal,
				Size = Vector3.new(0.4, 1.5, 1.8), CFrame = brot * CFrame.new(side * 2.9, 0.75, 0),
			}, bench)
		end
	end
end

local function buildFfaProps(root)
	if ArenaBuilder.props then
		ArenaBuilder.props:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Props"
	folder.Parent = root
	ArenaBuilder.props = folder
	local floorY = Config.Arena.FloorY

	-- 나무 16 (외곽 링, 담장 안쪽). 낙하 절벽 앞은 시야를 위해 비워 둔다.
	for i = 1, 16 do
		local deg = (i - 1) * 22.5 + 11.25
		local dist = 140 + (i % 3) * 4
		local pos = polar(deg, dist, floorY)
		if not ArenaBuilder.inCliffGap(pos.X, pos.Z, 8) then
			local tree = Instance.new("Model")
			tree.Name = "Tree" .. i
			tree.Parent = folder
			local trunk = cylinderY({
				Name = "Trunk", height = 7, diameter = 1.7,
				center = pos + Vector3.new(0, 3.5, 0), Color = FFA_COLORS.bark, Material = Enum.Material.WoodPlanks,
			})
			trunk.Parent = tree
			flatPart({
				Name = "Crown", Shape = Enum.PartType.Ball, Color = FFA_COLORS.leaf,
				Material = Enum.Material.SmoothPlastic,
				Size = Vector3.new(8.4, 7.2, 8.4),
				CFrame = CFrame.new(pos + Vector3.new(0, 9.4, 0)),
			}, tree)
			local crown2 = flatPart({
				Name = "Crown2", Shape = Enum.PartType.Ball, Color = FFA_COLORS.leafLight,
				Material = Enum.Material.SmoothPlastic,
				Size = Vector3.new(5.6, 5.2, 5.6),
				CFrame = CFrame.new(pos + Vector3.new(1.4, 12.2, -1.2)),
			}, tree)
			crown2.CanCollide = false
		end
	end

	-- 벤치 12 (광장 바깥 링)
	for i = 1, 12 do
		local deg = (i - 1) * 30 + 40
		local pos = polar(deg, 114, floorY)
		local bench = Instance.new("Model")
		bench.Name = "Bench" .. i
		bench.Parent = folder
		local rot = CFrame.new(pos) * CFrame.Angles(0, -math.rad(deg) + math.pi / 2, 0)
		flatPart({
			Name = "Seat", Color = FFA_COLORS.wood, Material = Enum.Material.WoodPlanks,
			Size = Vector3.new(7, 0.5, 2), CFrame = rot * CFrame.new(0, 1.7, 0),
		}, bench)
		flatPart({
			Name = "Back", Color = FFA_COLORS.wood, Material = Enum.Material.WoodPlanks,
			Size = Vector3.new(7, 1.6, 0.4), CFrame = rot * CFrame.new(0, 2.7, -0.9),
		}, bench)
		for _, side in ipairs({ -1, 1 }) do
			flatPart({
				Name = "Leg", Color = FFA_COLORS.steel, Material = Enum.Material.Metal,
				Size = Vector3.new(0.4, 1.5, 1.8), CFrame = rot * CFrame.new(side * 2.9, 0.75, 0),
			}, bench)
		end
	end

	-- 석재 기둥 4 (엄폐 겸 시야 분할)
	for i = 1, 4 do
		local deg = (i - 1) * 90 + 45
		local pos = polar(deg, 40 * SC, floorY)
		local pillar = cylinderY({
			Name = "Pillar" .. i, height = 11, diameter = 3.6,
			center = pos + Vector3.new(0, 5.5, 0), Color = FFA_COLORS.stone, Material = Enum.Material.Concrete,
		})
		pillar.Parent = folder
		local cap = cylinderY({
			Name = "Cap" .. i, height = 0.5, diameter = 4.4,
			center = pos + Vector3.new(0, 11.2, 0), Color = FFA_COLORS.steel, Material = Enum.Material.Metal,
		})
		cap.Parent = folder
	end

	-- 바위 12 (외곽). 담장(158.5) 안쪽에 들어오도록 반지름 150 이내
	for i = 1, 12 do
		local deg = (i - 1) * 30 + 8
		local dist = 146 + (i % 2) * 3
		local size = 4 + (i % 3)
		local at = polar(deg, dist)
		if not ArenaBuilder.inCliffGap(at.X, at.Z, 8) then
			flatPart({
				Name = "Rock" .. i, Shape = Enum.PartType.Ball, Color = FFA_COLORS.stoneDark,
				Material = Enum.Material.Slate, Size = Vector3.new(size * 1.3, size, size),
				CFrame = CFrame.new(polar(deg, dist, floorY + size * 0.32)) * CFrame.Angles(0, math.rad(deg), 0),
			}, folder)
		end
	end

	-- 콘크리트 배리어 12 (전투 엄폐물)
	for i = 1, 12 do
		local deg = (i - 1) * 30 + 15
		local pos = polar(deg, 33 * SC, floorY)
		local rot = CFrame.new(pos) * CFrame.Angles(0, -math.rad(deg) + math.pi / 2, 0)
		flatPart({
			Name = "Barrier" .. i,
			Color = (i % 2 == 0) and FFA_COLORS.barrier or FFA_COLORS.barrierAlt,
			Material = Enum.Material.Concrete,
			Size = Vector3.new(8, 3.4, 1.2),
			CFrame = rot * CFrame.new(0, 1.7, 0),
		}, folder)
		flatPart({
			Name = "BarrierTop" .. i,
			Color = FFA_COLORS.line,
			Material = Enum.Material.SmoothPlastic,
			Size = Vector3.new(8.2, 0.28, 1.5),
			CFrame = rot * CFrame.new(0, 3.5, 0),
		}, folder)
	end

	-- 크레이트 8 (단상 주변, 일부 2단)
	for i = 1, 8 do
		local deg = (i - 1) * 45 + 30
		local pos = polar(deg, 24 * SC, floorY)
		local rot = CFrame.new(pos) * CFrame.Angles(0, math.rad(deg * 1.7), 0)
		flatPart({
			Name = "Crate" .. i,
			Color = FFA_COLORS.crate,
			Material = Enum.Material.WoodPlanks,
			Size = Vector3.new(3.6, 3.6, 3.6),
			CFrame = rot * CFrame.new(0, 1.8, 0),
		}, folder)
		if i % 2 == 0 then
			flatPart({
				Name = "CrateTop" .. i,
				Color = FFA_COLORS.crateAlt,
				Material = Enum.Material.WoodPlanks,
				Size = Vector3.new(3.0, 3.0, 3.0),
				CFrame = rot * CFrame.new(0.6, 5.1, 0.2),
			}, folder)
		end
	end

	-- 광장 플러드라이트 4 (중앙 단상 사방)
	for i = 1, 4 do
		local deg = (i - 1) * 90 + 135
		local pos = polar(deg, 48 * SC, floorY)
		flatPart({
			Name = "FloodLight" .. i,
			Color = FFA_COLORS.steel,
			Material = Enum.Material.Metal,
			Size = Vector3.new(0.5, 9, 0.5),
			CFrame = CFrame.new(pos + Vector3.new(0, 4.5, 0)),
		}, folder)
		local head = flatPart({
			Name = "FloodHead" .. i,
			Color = Color3.fromRGB(255, 244, 214),
			Material = Enum.Material.Neon,
			Size = Vector3.new(2.6, 0.7, 1.6),
			CFrame = CFrame.new(pos + Vector3.new(0, 9.2, 0)) * CFrame.Angles(0, math.rad(deg), 0),
		}, folder)
		head.CanCollide = false
		pcall(function()
			local light = Instance.new("SpotLight")
			light.Brightness = 1.6
			light.Range = 40
			light.Angle = 80
			light.Color = Color3.fromRGB(255, 240, 210)
			light.Face = Enum.NormalId.Bottom
			light.Parent = head
		end)
	end

	buildOuterLandmarks(folder)
end

-- 스폰 좌표 24개. 바닥에 보이면 안 되므로 시각 파트는 완전 투명 + 충돌 없음으로 두고,
-- 좌표 데이터(Pad 파트 위치 · ffaPadPosition)만 유지한다. 테두리(RimPad)도 두지 않는다.
local function buildFfaPads(root)
	for _, pad in ipairs(ArenaBuilder.pads) do
		pad:Destroy()
	end
	ArenaBuilder.pads = {}
	for i = 1, Config.Arena.SpawnPads do
		local position = ArenaBuilder.ffaPadPosition(i)
		local pad = flatPart({
			Name = "Pad" .. i,
			Material = Enum.Material.SmoothPlastic,
			Color = FFA_COLORS.pad,
			Size = Vector3.new(7, 0.3, 7),
			Transparency = 1,
			CanCollide = false,
			CFrame = CFrame.new(position.X, Config.Arena.FloorY + 0.55, position.Z),
		}, root)
		pcall(function()
			pad.CanQuery = false
			pad.CanTouch = false
			pad.CastShadow = false
		end)
		table.insert(ArenaBuilder.pads, pad)
	end
end

----------------------------------------------------------------- 라이팅
-- 네온 스킬 VFX와 캐릭터 실루엣이 살아나도록 대비·안개·블룸을 잡는다.
-- 헤드리스 하네스에는 후처리 클래스가 없을 수 있어 생성부는 pcall 로 감싼다.
function ArenaBuilder.applyLighting()
	local ok = pcall(function()
		local lighting = game:GetService("Lighting")
		for _, name in ipairs({ "SB_Atmosphere", "SB_Bloom", "SB_ColorCorrection", "SB_SunRays" }) do
			local old = lighting:FindFirstChild(name)
			if old then
				old:Destroy()
			end
		end

		lighting.ClockTime = 16.2
		lighting.Brightness = 2.35
		lighting.Ambient = Color3.fromRGB(74, 82, 100)
		lighting.OutdoorAmbient = Color3.fromRGB(126, 136, 156)
		lighting.GlobalShadows = true
		lighting.ShadowSoftness = 0.32
		lighting.EnvironmentDiffuseScale = 0.55
		lighting.EnvironmentSpecularScale = 0.65
		lighting.FogColor = Color3.fromRGB(158, 172, 194)
		lighting.FogStart = 130
		lighting.FogEnd = 760

		local atmosphere = Instance.new("Atmosphere")
		atmosphere.Name = "SB_Atmosphere"
		atmosphere.Density = 0.32
		atmosphere.Offset = 0.15
		atmosphere.Color = Color3.fromRGB(188, 198, 216)
		atmosphere.Decay = Color3.fromRGB(104, 112, 128)
		atmosphere.Glare = 0.18
		atmosphere.Haze = 1.8
		atmosphere.Parent = lighting

		local bloom = Instance.new("BloomEffect")
		bloom.Name = "SB_Bloom"
		bloom.Intensity = 0.85
		bloom.Size = 24
		bloom.Threshold = 1.05
		bloom.Parent = lighting

		local color = Instance.new("ColorCorrectionEffect")
		color.Name = "SB_ColorCorrection"
		color.Brightness = 0.02
		color.Contrast = 0.14
		color.Saturation = 0.08
		color.TintColor = Color3.fromRGB(255, 247, 235)
		color.Parent = lighting

		local rays = Instance.new("SunRaysEffect")
		rays.Name = "SB_SunRays"
		rays.Intensity = 0.08
		rays.Spread = 0.35
		rays.Parent = lighting
	end)
	return ok
end

function ArenaBuilder.buildFfa()
	local root = ensureRoot()
	root:ClearAllChildren()
	ArenaBuilder.pads = {}
	ArenaBuilder.machine, ArenaBuilder.rim, ArenaBuilder.spectator = nil, nil, nil
	buildFfaGround(root)
	buildFfaWall(root)
	buildFfaProps(root)
	buildFfaPads(root)
	ArenaBuilder.radius = Config.Arena.FfaRadius

	local existing = workspace:FindFirstChild("SpawnLocation")
	if existing then
		existing:Destroy()
	end
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "SpawnLocation"
	spawn.Anchored = true
	spawn.CanCollide = false
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Transparency = 1
	spawn.Size = Vector3.new(7, 0.4, 7)
	local first = ArenaBuilder.ffaPadPosition(1)
	spawn.CFrame = CFrame.new(first.X, Config.Arena.FloorY + 0.55, first.Z)
	spawn.Parent = workspace

	ArenaBuilder.applyLighting()
	return root
end

return ArenaBuilder
