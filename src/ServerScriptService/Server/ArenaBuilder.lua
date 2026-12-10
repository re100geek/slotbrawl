--[[
	SLOTBRAWL · 아레나

	V2: buildFfa() = 로우 폴리 FFA 광장(Zone A, 반지름 80). 기본 프리미티브 + 기본 재질만 쓴다.
	  중앙 콘크리트 광장(36) + 잔디 외곽(36~80) + 석재 담장(낙하 절벽 2곳 개방) + 정적 프롭 + 스폰 패드 8개.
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

function ArenaBuilder.ffaPadPosition(index)
	local count = Config.Arena.SpawnPads
	-- 22.5도 어긋나게 둬서 절벽 구간(90/270도) 정면에 패드가 걸리지 않는다
	local angle = (index - 1) / count * math.pi * 2 + math.pi / count
	return Vector3.new(
		math.cos(angle) * Config.Arena.SpawnRadius,
		Config.Arena.FloorY + 3.6,
		math.sin(angle) * Config.Arena.SpawnRadius
	)
end

-- 다른 전투원들과 가장 먼 패드 번호 (리스폰/입장용)
function ArenaBuilder.farthestPad(positions)
	local bestIndex, bestScore = 1, -1
	for i = 1, Config.Arena.SpawnPads do
		local pad = ArenaBuilder.ffaPadPosition(i)
		local nearest = math.huge
		for _, other in ipairs(positions or {}) do
			local d = Vector3.new(pad.X - other.X, 0, pad.Z - other.Z).Magnitude
			if d < nearest then
				nearest = d
			end
		end
		if #(positions or {}) == 0 then
			nearest = 1000 - i
		end
		if nearest > bestScore then
			bestScore, bestIndex = nearest, i
		end
	end
	return bestIndex, ArenaBuilder.ffaPadPosition(bestIndex)
end

-- KO 된 사람이 내려다보는 대기 위치(낙하 KO 후 바닥 아래에 묻히지 않게)
function ArenaBuilder.koSpot()
	return Vector3.new(0, Config.Arena.FloorY + 46, 0)
end

local function buildFfaGround(root)
	local R = Config.Arena.FfaRadius
	local floorY = Config.Arena.FloorY
	local grass = cylinderY({
		Name = "Floor",
		height = 2,
		diameter = R * 2,
		center = Vector3.new(0, floorY - 1, 0),
		Color = FFA_COLORS.grass,
		Material = Enum.Material.Grass,
	})
	grass.Parent = root
	ArenaBuilder.floor = grass

	local plaza = cylinderY({
		Name = "Plaza",
		height = 0.4,
		diameter = 72,
		center = Vector3.new(0, floorY - 0.15, 0),
		Color = FFA_COLORS.concrete,
		Material = Enum.Material.Concrete,
	})
	plaza.Parent = root

	-- 바닥 균열 장식(얇은 어두운 띠)
	for i = 1, 6 do
		local angle = (i - 1) / 6 * math.pi * 2 + 0.3
		local crack = part({
			Name = "Crack" .. i,
			Color = FFA_COLORS.crack,
			Material = Enum.Material.Concrete,
			Size = Vector3.new(0.5, 0.06, 9 + (i % 3) * 3),
			CanCollide = false,
			CFrame = CFrame.new(math.cos(angle) * 22, floorY + 0.07, math.sin(angle) * 22)
				* CFrame.Angles(0, -angle + math.rad(25 * i), 0),
		})
		crack.Parent = root
	end
end

local function buildFfaWall(root)
	local R = Config.Arena.FfaRadius
	local floorY = Config.Arena.FloorY
	local segments = 28
	local chord = 2 * math.pi * R / segments
	for i = 1, segments do
		local angle = (i - 0.5) / segments * math.pi * 2
		local x, z = math.cos(angle) * R, math.sin(angle) * R
		if not ArenaBuilder.inCliffGap(x, z, 3) then
			local wall = part({
				Name = "Wall" .. i,
				Color = (i % 2 == 0) and FFA_COLORS.stone or FFA_COLORS.stoneDark,
				Material = Enum.Material.Concrete,
				Size = Vector3.new(3, 6, chord + 0.6),
				CFrame = CFrame.new(x, floorY + 3, z) * CFrame.Angles(0, -angle, 0),
			})
			wall.Parent = root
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

	-- 정적 배치(결정적). Step 2 에서 파괴/12초 리스폰을 붙인다.
	for i = 1, 8 do
		local angle = (i - 1) / 8 * math.pi * 2 + 0.2
		local dist = 58 + (i % 3) * 5
		local x, z = math.cos(angle) * dist, math.sin(angle) * dist
		local tree = Instance.new("Model")
		tree.Name = "Tree" .. i
		tree.Parent = folder
		local trunk = cylinderY({
			Name = "Trunk", height = 6, diameter = 1.6,
			center = Vector3.new(x, floorY + 3, z), Color = FFA_COLORS.bark, Material = Enum.Material.WoodPlanks,
		})
		trunk.Parent = tree
		local crown = part({
			Name = "Crown", Shape = Enum.PartType.Ball, Color = FFA_COLORS.leaf,
			Size = Vector3.new(7.5, 7.5, 7.5), CFrame = CFrame.new(x, floorY + 8.4, z),
		})
		crown.Parent = tree
	end

	for i = 1, 6 do
		local angle = (i - 1) / 6 * math.pi * 2 + 0.55
		local dist = 40 + (i % 2) * 6
		local x, z = math.cos(angle) * dist, math.sin(angle) * dist
		local bench = Instance.new("Model")
		bench.Name = "Bench" .. i
		bench.Parent = folder
		local rot = CFrame.new(x, 0, z) * CFrame.Angles(0, -angle + math.pi / 2, 0)
		local seat = part({
			Name = "Seat", Color = FFA_COLORS.wood, Material = Enum.Material.WoodPlanks,
			Size = Vector3.new(6, 0.5, 1.8), CFrame = rot * CFrame.new(0, floorY + 1.6, 0),
		})
		seat.Parent = bench
		local back = part({
			Name = "Back", Color = FFA_COLORS.wood, Material = Enum.Material.WoodPlanks,
			Size = Vector3.new(6, 1.4, 0.4), CFrame = rot * CFrame.new(0, floorY + 2.6, -0.8),
		})
		back.Parent = bench
		for side = -1, 1, 2 do
			local leg = part({
				Name = "Leg", Color = FFA_COLORS.stoneDark, Material = Enum.Material.Concrete,
				Size = Vector3.new(0.5, 1.4, 1.6), CFrame = rot * CFrame.new(side * 2.5, floorY + 0.7, 0),
			})
			leg.Parent = bench
		end
	end

	for i = 1, 4 do
		local angle = (i - 1) / 4 * math.pi * 2 + math.pi / 4
		local x, z = math.cos(angle) * 30, math.sin(angle) * 30
		local pillar = cylinderY({
			Name = "Pillar" .. i, height = 10, diameter = 3.4,
			center = Vector3.new(x, floorY + 5, z), Color = FFA_COLORS.stone, Material = Enum.Material.Concrete,
		})
		pillar.Parent = folder
	end

	for i = 1, 6 do
		local angle = (i - 1) / 6 * math.pi * 2 + 1.1
		local dist = 64 + (i % 2) * 4
		local x, z = math.cos(angle) * dist, math.sin(angle) * dist
		local size = 4 + (i % 3)
		local rock = part({
			Name = "Rock" .. i, Shape = Enum.PartType.Ball, Color = FFA_COLORS.stoneDark,
			Material = Enum.Material.Concrete, Size = Vector3.new(size * 1.3, size, size),
			CFrame = CFrame.new(x, floorY + size * 0.35, z) * CFrame.Angles(0, angle, 0),
		})
		rock.Parent = folder
	end
end

local function buildFfaPads(root)
	for _, pad in ipairs(ArenaBuilder.pads) do
		pad:Destroy()
	end
	ArenaBuilder.pads = {}
	for i = 1, Config.Arena.SpawnPads do
		local position = ArenaBuilder.ffaPadPosition(i)
		local pad = part({
			Name = "Pad" .. i,
			Material = Enum.Material.Neon,
			Color = FFA_COLORS.pad,
			Size = Vector3.new(7, 0.3, 7),
			Transparency = 0.5,
			CanCollide = false,
			CFrame = CFrame.new(position.X, Config.Arena.FloorY + 0.15, position.Z),
		})
		pad.Parent = root
		table.insert(ArenaBuilder.pads, pad)
	end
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
	spawn.CFrame = CFrame.new(first.X, Config.Arena.FloorY + 0.2, first.Z)
	spawn.Parent = workspace

	-- 선명한 오후 야외
	pcall(function()
		local lighting = game:GetService("Lighting")
		lighting.ClockTime = 14.5
		lighting.Brightness = 2.1
		lighting.Ambient = Color3.fromRGB(95, 102, 118)
		lighting.OutdoorAmbient = Color3.fromRGB(118, 126, 140)
		lighting.FogEnd = 1200
	end)
	return root
end

return ArenaBuilder
