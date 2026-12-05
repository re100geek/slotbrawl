--[[
	SLOTBRAWL · 코인 (기획안 3장)

	필드 코인 생성·줍기·중앙 머신 점령 보너스·피격 시 떨구기.
	줍는 판정은 서버에서 한다(클라이언트는 표시만).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

local Roster = require(script.Parent:WaitForChild("Roster"))
local ArenaBuilder = require(script.Parent:WaitForChild("ArenaBuilder"))

local CoinService = {}

CoinService.coins = {}
CoinService.root = nil
CoinService.spawnClock = 0
CoinService.lastSpawnCount = 0

local function ensureRoot()
	if CoinService.root and CoinService.root.Parent then
		return CoinService.root
	end
	local folder = workspace:FindFirstChild("SLOTBRAWL_Coins")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "SLOTBRAWL_Coins"
		folder.Parent = workspace
	end
	CoinService.root = folder
	return folder
end

local function makeCoin(position, value, lifetime, kind)
	local part = Instance.new("Part")
	part.Name = "Coin"
	part.Shape = Enum.PartType.Cylinder
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Material = Enum.Material.Neon
	part.Color = Color3.fromRGB(255, 214, 84)
	part.Size = Vector3.new(0.4, 1.9, 1.9)
	if value >= 10 then
		part.Size = Vector3.new(0.6, 4.2, 4.2)
		part.Color = Color3.fromRGB(255, 246, 190)
	end
	part.CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90))
	part.Parent = ensureRoot()
	local entry = {
		part = part,
		value = value or Config.Coin.Value,
		base = position,
		expireAt = Roster.now() + (lifetime or 999),
		phase = math.random() * math.pi * 2,
		kind = kind or "field",
	}
	table.insert(CoinService.coins, entry)
	return entry
end

function CoinService.spawnAt(position, value, lifetime, kind)
	return makeCoin(position, value, lifetime, kind)
end

function CoinService.reset()
	for _, entry in ipairs(CoinService.coins) do
		if entry.part then
			entry.part:Destroy()
		end
	end
	CoinService.coins = {}
	CoinService.spawnClock = 0
end

local function randomFieldPosition()
	local radius = math.max(6, ArenaBuilder.radius - 4)
	local angle = math.random() * math.pi * 2
	local distance = math.sqrt(math.random()) * radius
	return Vector3.new(math.cos(angle) * distance, Config.Arena.FloorY + 1.6, math.sin(angle) * distance)
end

function CoinService.spawnField(count)
	for _ = 1, count do
		makeCoin(randomFieldPosition(), Config.Coin.Value, 999, "field")
	end
end

-- 피격당한 쪽이 떨군 코인 (히트한 지점 주변에 흩뿌린다)
function CoinService.drop(position, count)
	local dropped = 0
	for i = 1, count do
		if #CoinService.coins >= Config.Coin.MaxFieldCoins + Config.Coin.MaxDropCoins then
			break
		end
		local angle = math.random() * math.pi * 2
		local distance = 2.5 + math.random() * 4
		local pos = position + Vector3.new(math.cos(angle) * distance, 1.4, math.sin(angle) * distance)
		makeCoin(pos, 1, Config.Coin.DropLifetime, "drop")
		dropped = dropped + 1
	end
	return dropped
end

function CoinService.count()
	return #CoinService.coins
end

local function pickupRadiusFor(actor)
	local stats = Roster.effective(actor)
	local magnet = stats.magnet > 0 and stats.magnet or 1
	return Config.Coin.PickupRadius * magnet
end

function CoinService.update(dt)
	local now = Roster.now()
	local actors = Roster.aliveActors()
	local keep = {}

	for _, entry in ipairs(CoinService.coins) do
		local alive = entry.expireAt > now
		if alive then
			entry.phase = entry.phase + dt * 3.4
			local lift = math.sin(entry.phase) * 0.28
			if entry.part and entry.part.Parent then
				entry.part.CFrame = CFrame.new(entry.base + Vector3.new(0, lift, 0))
					* CFrame.Angles(0, entry.phase * 0.6, math.rad(90))
			else
				alive = false
			end
		end
		if alive then
			local taken = false
			for _, actor in ipairs(actors) do
				local distance = (Roster.position(actor) - entry.base).Magnitude
				if distance <= pickupRadiusFor(actor) then
					Roster.gain(actor, entry.value, "pickup")
					actor.gauge = math.min(Config.Spin.GaugeMax, actor.gauge + Config.Coin.SpinChargeOnPickup)
					if entry.part then
						entry.part:Destroy()
					end
					taken = true
					break
				end
			end
			if not taken then
				table.insert(keep, entry)
			end
		elseif entry.part then
			entry.part:Destroy()
		end
	end

	CoinService.coins = keep

	-- 중앙 머신 점령 보너스
	local machinePos = Vector3.new(0, Config.Arena.FloorY + 2, 0)
	for _, actor in ipairs(actors) do
		local distance = (Roster.position(actor) - machinePos).Magnitude
		if distance <= Config.Coin.MachineRadius then
			actor.machineTime = actor.machineTime + dt
			while actor.machineTime >= 1 do
				actor.machineTime = actor.machineTime - 1
				Roster.gain(actor, Config.Coin.MachineRate, "machine")
			end
		else
			actor.machineTime = 0
		end
	end

	-- 자동 스폰
	if #CoinService.coins < Config.Coin.MaxFieldCoins then
		CoinService.spawnClock = CoinService.spawnClock + dt
		if CoinService.spawnClock >= Config.Coin.SpawnInterval then
			CoinService.spawnClock = 0
			local want = math.min(3, Config.Coin.MaxFieldCoins - #CoinService.coins)
			for _ = 1, want do
				makeCoin(randomFieldPosition(), Config.Coin.Value, 999, "field")
			end
		end
	end
end

return CoinService
