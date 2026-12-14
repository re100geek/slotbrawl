--[[
	SLOTBRAWL · 3슬롯 서비스 (V2)

	- 서버 공용 타이머가 Config.SlotRoll.Interval(30초)마다 전체 전투원의 3슬롯을 동시에 롤한다.
	- 스폰 직후 5초 미만 남았으면 첫 글로벌 틱 1회 유예(skipNextRoll).
	- 궁극기 컷씬 중 틱이 오면 결과를 pendingRoll 로 예약하고 컷씬이 끝난 직후 적용한다.
	- 10롤 연속 Epic+ 가 없으면 다음 롤 3번 슬롯을 Epic 75% / Mythic 25% 로 확정(천장).
	- 같은 키트 2개 = 페어(+15% 대미지 / -15% 쿨다운), 3개 = 트리플 잭팟(+30% / -25% / 궁극기 즉시 100).
	결과·시너지·천장은 전부 서버가 정한다. 클라이언트는 연출만 한다.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local KitTable = require(Shared:WaitForChild("KitTable"))

local Roster = require(script.Parent:WaitForChild("Roster"))
local Net = require(script.Parent:WaitForChild("Net"))
local Telemetry = require(script.Parent:WaitForChild("Telemetry"))

local SlotService = {}

SlotService.nextRollAt = nil
-- 테스트가 결정적 결과를 만들 수 있게 RNG 를 바꿔 끼울 수 있다(기본 math.random).
SlotService.rng = nil

function SlotService.timeToRoll()
	if not SlotService.nextRollAt then
		return Config.SlotRoll.Interval
	end
	return math.max(0, SlotService.nextRollAt - Roster.now())
end

local function ensureTimer()
	if not SlotService.nextRollAt then
		SlotService.nextRollAt = Roster.now() + Config.SlotRoll.Interval
	end
end

function SlotService.start()
	SlotService.nextRollAt = Roster.now() + Config.SlotRoll.Interval
end

-- 슬롯 결과를 actor 에 반영한다(롤 직접/예약 적용 공용).
local function applyResult(actor, result)
	actor.slots = result.slots
	actor.slotRarities = result.rarities
	actor.synergy = result.synergy
	-- 새 키트는 스킬이 바로 준비된 상태로 시작한다. 잠겨서 유지된 칸은 같은 키트라 쿨타임도 그대로 둔다(보너스 아님).
	for i = 1, Config.SlotRoll.SlotCount do
		if i ~= result.lockKept then
			actor.skillReadyAt[i] = 0
		end
	end
	actor.lockBlockUntil = Roster.now() + Config.SlotRoll.LockRollGrace
	if actor.activeSlot < 1 or actor.activeSlot > Config.SlotRoll.SlotCount then
		actor.activeSlot = 1
	end

	if result.synergy.kind == "triple" then
		actor.ultGauge = math.max(actor.ultGauge, Config.SlotRoll.TripleUltFill)
		Net.fireAll("Announce", { kind = "jackpot", id = actor.id, name = actor.name, kitId = result.synergy.kitId })
	end

	local mythic = false
	for _, rarityId in ipairs(result.rarities) do
		if rarityId == "mythic" then
			mythic = true
		end
	end
	local payload = {
		kind = "slot_roll",
		id = actor.id,
		slots = result.slots,
		rarities = result.rarities,
		synergy = result.synergy,
		mythic = mythic,
		lockKept = result.lockKept, -- 잠겨서 그대로 유지된 칸(없으면 nil). 롤 연출에서 그 카드를 구분한다
	}
	if actor.player then
		Net.fire(actor.player, "Announce", payload)
	end
end

-- 한 전투원의 3슬롯을 새로 추첨한다(결과만 만들고 적용은 호출자가 정한다).
local function drawResult(actor, reason)
	local slots, rarities, pityTriggered, hasEpicPlus = KitTable.rollSlots(actor.pityRolls, SlotService.rng)
	-- 잠긴 1칸은 이번 롤 결과를 버리고 지금 키트·등급을 그대로 쓴다. 잠금은 롤 한 번에 소모된다.
	local lockIndex = actor.lockSlot
	actor.lockSlot = nil
	local lockedKept = false
	if lockIndex and actor.slots and actor.slots[lockIndex] and actor.slotRarities[lockIndex] then
		slots[lockIndex] = actor.slots[lockIndex]
		rarities[lockIndex] = actor.slotRarities[lockIndex]
		lockedKept = true
		if lockIndex == Config.SlotRoll.SlotCount then
			pityTriggered = false -- 천장 슬롯을 덮어썼으니 천장은 소모되지 않는다
		end
		hasEpicPlus = false
		for _, rarityId in ipairs(rarities) do
			if KitTable.isEpicPlus(rarityId) then
				hasEpicPlus = true
			end
		end
	end
	if hasEpicPlus then
		actor.pityRolls = 0
	else
		actor.pityRolls = actor.pityRolls + 1
	end
	local synergy = KitTable.synergy(slots)
	Telemetry.record("slot_roll", {
		userId = actor.player and actor.player.UserId or 0,
		isBot = actor.isBot,
		slots = table.concat(slots, ","),
		rarities = table.concat(rarities, ","),
		synergy = synergy.kind or "none",
		pityTriggered = pityTriggered,
		lockKept = lockedKept and lockIndex or 0,
		reason = reason or "tick",
	}, actor.player)
	return { slots = slots, rarities = rarities, synergy = synergy, pityTriggered = pityTriggered, lockKept = lockedKept and lockIndex or nil }
end

-- 즉시 롤(조인 시 초기 지급, 테스트용). 컷씬 중이면 예약한다.
function SlotService.rollActor(actor, reason)
	local result = drawResult(actor, reason)
	-- 컷씬 중이거나 KO 대기 중이면 예약했다가 풀리면 적용한다
	if Roster.now() < actor.cutsceneUntil or not actor.alive then
		actor.pendingRoll = result
		return result, true
	end
	actor.pendingRoll = nil
	applyResult(actor, result)
	return result, false
end

-- 접속/입장 직후 초기 3슬롯. 글로벌 틱이 코앞이면 첫 틱을 건너뛴다.
function SlotService.onJoin(actor)
	ensureTimer()
	SlotService.rollActor(actor, "join")
	if SlotService.timeToRoll() < Config.SlotRoll.MinKeepSeconds then
		actor.skipNextRoll = true
	end
end

function SlotService.globalRoll()
	local now = Roster.now()
	local rolled = 0
	for _, actor in ipairs(Roster.all()) do
		do
			if actor.skipNextRoll then
				actor.skipNextRoll = false
			else
				SlotService.rollActor(actor, "tick")
				rolled = rolled + 1
			end
		end
	end
	return rolled, now
end

function SlotService.update(dt)
	ensureTimer()
	local now = Roster.now()
	if now >= SlotService.nextRollAt then
		-- 늦게 호출돼도 한 틱만 돈다(주기는 30초 격자를 유지)
		while SlotService.nextRollAt <= now do
			SlotService.nextRollAt = SlotService.nextRollAt + Config.SlotRoll.Interval
		end
		SlotService.globalRoll()
	end
	-- 컷씬이 끝난 전투원의 예약 롤을 적용
	for _, actor in ipairs(Roster.all()) do
		if actor.pendingRoll and actor.alive and now >= actor.cutsceneUntil then
			local result = actor.pendingRoll
			actor.pendingRoll = nil
			applyResult(actor, result)
		end
	end
end

function SlotService.activeKitId(actor)
	return actor.slots and actor.slots[actor.activeSlot]
end

function SlotService.activeKit(actor)
	local kitId = SlotService.activeKitId(actor)
	return kitId and KitTable.get(kitId) or nil
end

function SlotService.activeRarity(actor)
	return actor.slotRarities and actor.slotRarities[actor.activeSlot]
end

-- 현재 활성 키트에 붙는 시너지 배율
function SlotService.mods(actor)
	local kitId = SlotService.activeKitId(actor)
	return KitTable.modsFor(actor.slots, kitId)
end

-- 1/2/3 슬롯 전환. 컷씬·스턴 중, 스왑 쿨다운 중에는 거부한다.
function SlotService.switchSlot(actor, index)
	index = tonumber(index)
	if not index or index ~= math.floor(index) or index < 1 or index > Config.SlotRoll.SlotCount then
		return false, "bad_slot"
	end
	local now = Roster.now()
	if not actor.alive then
		return false, "dead"
	end
	if now < actor.cutsceneUntil then
		return false, "cutscene"
	end
	if now < actor.stunUntil then
		return false, "stun"
	end
	if now < actor.slotSwapReadyAt then
		return false, "cooldown"
	end
	if actor.activeSlot == index then
		return true, "same"
	end
	actor.activeSlot = index
	actor.slotSwapReadyAt = now + Config.SlotRoll.SwapCooldown
	return true
end

-- 슬롯 잠금 토글: 카드 1칸을 다음 자동 롤에서 유지한다. 다른 칸을 누르면 잠금이 그 칸으로 옮겨 간다(항상 최대 1칸).
-- 반환: ok, "on" | "off" | 거부 사유. 스턴 중에는 허용한다(롤 전에 미리 걸어 두는 용도).
function SlotService.toggleLock(actor, index)
	index = tonumber(index)
	if not index or index ~= math.floor(index) or index < 1 or index > Config.SlotRoll.SlotCount then
		return false, "bad_slot"
	end
	if not actor.alive then
		return false, "dead"
	end
	if not actor.slots or not actor.slots[index] then
		return false, "empty"
	end
	local now = Roster.now()
	-- 컷씬 등으로 롤이 예약돼 있거나, 롤이 적용된 직후 연출 중이면 거부한다(방금 쓴 잠금이 다시 걸리는 역전 방지)
	if actor.pendingRoll ~= nil then
		return false, "roll_pending"
	end
	if now < (actor.lockBlockUntil or 0) then
		return false, "roll_grace"
	end
	if now < (actor.lockReadyAt or 0) then
		return false, "cooldown"
	end
	actor.lockReadyAt = now + Config.SlotRoll.LockCooldown
	if actor.lockSlot == index then
		actor.lockSlot = nil
		return true, "off"
	end
	actor.lockSlot = index
	return true, "on"
end

function SlotService.skillRemaining(actor, slot)
	return math.max(0, (actor.skillReadyAt[slot or actor.activeSlot] or 0) - Roster.now())
end

return SlotService
