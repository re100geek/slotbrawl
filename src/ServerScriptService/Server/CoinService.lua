--[[
	SLOTBRAWL · 코인 (기획안 3장)

	필드 코인 생성·줍기·중앙 머신 점령 보너스·온보딩 스타터 코인.
	보급은 중앙 머신 주변 고리에서만 한다. 줍는 판정은 서버에서 한다(클라이언트는 표시만).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

local Roster = require(script.Parent:WaitForChild("Roster"))
local Net = require(script.Parent:WaitForChild("Net"))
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

-- 스타터 코인 배치(스펙 3.3): 패드 전방 1개는 2스터드 앞, 나머지는 5스터드 좌우
local STARTER_AHEAD = 2
local STARTER_SIDE = 5

-- 중앙 머신 주변 고리. 줄어든 바닥 밖으로 나가지 않도록 바깥 반경을 클램프한다.
function CoinService.machineDropPosition()
	local minR = Config.Coin.MachineDropMinRadius
	local maxR = math.max(minR, math.min(Config.Coin.MachineDropMaxRadius, ArenaBuilder.radius - 3))
	local angle = math.random() * math.pi * 2
	-- 면적 균등 분포
	local distance = math.sqrt(minR * minR + math.random() * (maxR * maxR - minR * minR))
	return Vector3.new(math.cos(angle) * distance, Config.Arena.FloorY + 1.6, math.sin(angle) * distance)
end

-- 필드 코인 수가 MaxFieldCoins 를 넘지 않는 범위에서만 보급한다.
function CoinService.spawnField(count)
	local spawned = 0
	for _ = 1, count do
		if #CoinService.coins >= Config.Coin.MaxFieldCoins then
			break
		end
		makeCoin(CoinService.machineDropPosition(), Config.Coin.Value, 999, "field")
		spawned = spawned + 1
	end
	return spawned
end

-- 온보딩 플레이어 앞(중앙 방향)에 스타터 코인을 놓는다. 최대 StarterCoins 개.
function CoinService.spawnStarter(actor)
	local pos = Roster.position(actor)
	local toCenter = Vector3.new(-pos.X, 0, -pos.Z)
	local forward = toCenter.Magnitude > 0.01 and toCenter.Unit or Vector3.new(0, 0, 1)
	local side = Vector3.new(-forward.Z, 0, forward.X)
	local y = Config.Arena.FloorY + 1.6
	local base = Vector3.new(pos.X, y, pos.Z)
	local offsets = {
		forward * STARTER_AHEAD,
		forward * STARTER_AHEAD + side * STARTER_SIDE,
		forward * STARTER_AHEAD - side * STARTER_SIDE,
	}
	local placed = 0
	for i = 1, math.min(Config.Onboarding.StarterCoins, #offsets) do
		makeCoin(base + offsets[i], Config.Coin.Value, 999, "starter")
		placed = placed + 1
	end
	return placed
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

-- 온보딩 구간(R1 시작 직후 AutoPickupDuration 초)인지
local function inOnboardWindow(actor, now)
	return Config.Onboarding.Enabled
		and actor.onboard
		and Roster.phase == "round"
		and Roster.roundIndex == 1
		and now - Roster.roundStartedAt <= Config.Onboarding.AutoPickupDuration
end

local function pickupRadiusFor(actor, now)
	local stats = Roster.effective(actor)
	local magnet = stats.magnet > 0 and stats.magnet or 1
	local radius = Config.Coin.PickupRadius * magnet
	if inOnboardWindow(actor, now) then
		radius = math.max(radius, Config.Onboarding.AutoPickupRadius)
	end
	return radius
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
				if distance <= pickupRadiusFor(actor, now) then
					local gained = Roster.gain(actor, entry.value, "pickup")
					actor.gauge = math.min(Config.Spin.GaugeMax, actor.gauge + Config.Coin.SpinChargeOnPickup)
					if inOnboardWindow(actor, now) and not actor.onboardCoinFx then
						actor.onboardCoinFx = true
						Net.fire(actor.player, "Fx", { kind = "onboard_coin", amount = gained })
					end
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

	-- 중앙 머신 점령 보너스: 생존자가 정확히 1명일 때만 지급(경합 중에는 발행 중단)
	local machinePos = Vector3.new(0, Config.Arena.FloorY + 2, 0)
	local onMachine = {}
	for _, actor in ipairs(actors) do
		local distance = (Roster.position(actor) - machinePos).Magnitude
		if distance <= Config.Coin.MachineRadius then
			table.insert(onMachine, actor)
		else
			actor.machineTime = 0
		end
	end
	local contested = Config.Coin.MachineContestedBlocks and #onMachine >= 2
	for _, actor in ipairs(onMachine) do
		if contested then
			actor.machineTime = 0
		else
			actor.machineTime = actor.machineTime + dt
			while actor.machineTime >= 1 do
				actor.machineTime = actor.machineTime - 1
				Roster.gain(actor, Config.Coin.MachineRate, "machine")
			end
		end
	end

	-- 자동 스폰
	if #CoinService.coins < Config.Coin.MaxFieldCoins then
		CoinService.spawnClock = CoinService.spawnClock + dt
		if CoinService.spawnClock >= Config.Coin.SpawnInterval then
			CoinService.spawnClock = 0
			CoinService.spawnField(Config.Coin.SpawnBatch)
		end
	end
end

return CoinService
