--[[
	SLOTBRAWL · 회색 박스 아레나 (M0)

	원형 바닥 + 중앙 코인 머신 + 8개 스폰 패드 + 관전석.
	라운드마다 바닥 반지름이 줄어 "바깥이 열리는" 느낌을 낸다.
	바닥 밖으로 떨어지면 Roster.VoidY 아래로 가서 낙하 판정이 난다.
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
		math.cos(angle) * Config.Arena.SpawnRadius,
		Config.Arena.FloorY + 3.6,
		math.sin(angle) * Config.Arena.SpawnRadius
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
	spawn.Parent = ensureRoot()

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

return ArenaBuilder
