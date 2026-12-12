--[[
	SLOTBRAWL · 능력 키트 표 (V2)

	희귀도 5단계 가중치는 Config.SlotRoll.Weights, 키트별 수치(M1/스킬/궁극기/컷씬)는 여기에 둔다.
	Step 1 은 희귀도당 1개씩 총 5키트만 활성(EnabledOrder). Step 2 에서 키트를 표에 추가하고
	EnabledOrder 에 넣으면 롤 코드는 그대로 15키트 확률로 수렴한다.

	이름·ID 는 전부 오리지널 네이밍이다(원작 고유명사 금지).
	서버 판정 값(damage/range/cd/impactTime)과 클라이언트 연출 값(color/beats)이 한 표에 같이 있다.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local KitTable = {}

KitTable.RarityOrder = { "common", "uncommon", "rare", "epic", "mythic" }

KitTable.Rarities = {
	common = { id = "common", label = "COMMON", color = Color3.fromRGB(186, 194, 210), rank = 1 },
	uncommon = { id = "uncommon", label = "UNCOMMON", color = Color3.fromRGB(86, 214, 134), rank = 2 },
	rare = { id = "rare", label = "RARE", color = Color3.fromRGB(82, 168, 255), rank = 3 },
	epic = { id = "epic", label = "EPIC", color = Color3.fromRGB(186, 102, 255), rank = 4 },
	mythic = { id = "mythic", label = "MYTHIC", color = Color3.fromRGB(255, 204, 68), rank = 5 },
}

-- skill.short: 슬롯 카드 하단 한 줄에 쓰는 스킬 약칭(한 단어, 8자 이내). 없으면 skill.name 을 쓴다.
-- ult.mode (선택): 각성 모드 표시. 없는 키트는 Hud 가 기본 이름(ATTACK/SKILL/GUARD/DASH)으로 채운다.
-- 스펙 표에 없는 구현 기본값(knock)은 이 표 안에서만 정한다: 스킬 knock / 궁극기 knock.
KitTable.Kits = {
	elastic_brawler = {
		id = "elastic_brawler",
		name = "ELASTIC BRAWLER",
		short = "ELASTIC",
		code = "ELB", -- 슬롯 카드 보조 3글자 코드
		rarity = "common",
		color = Color3.fromRGB(235, 72, 72),
		accent = Color3.fromRGB(245, 245, 250),
		m1 = { range = 8.5, dmg = { 5, 5, 6, 10 }, knock = 52 },
		skill = {
			name = "WHIP SHOT", short = "WHIP", archetype = "projectile_snap",
			range = 22, damage = 18, cd = 7.0, guardBreak = false,
			width = 3.2, knock = 46, windup = 0.12,
		},
		ult = {
			name = "COLOSSAL BARRAGE", type = "grab",
			range = 12, damage = 46, duration = 2.2, impactTime = 1.85, knock = 70,
			beats = { 0.6, 1.7 },
			-- 각성(버서크) 모드: 궁 직후 스킬바 4칸(ATK/SKILL/BLOCK/DASH)이 이 이름·오라 색으로 바뀐다(칸 이름은 표시용, 칸당 7자 이내)
			mode = { gauge = "GEAR UP", aura = Color3.fromRGB(255, 96, 96), skills = { "GATLING", "SNAPBOLT", "BOUNCE", "RECOIL" } },
		},
	},
	nitro_striker = {
		id = "nitro_striker",
		name = "NITRO STRIKER",
		short = "NITRO",
		code = "NTR", -- 슬롯 카드 보조 3글자 코드
		rarity = "uncommon",
		color = Color3.fromRGB(255, 132, 36),
		accent = Color3.fromRGB(38, 36, 42),
		m1 = { range = 7.5, dmg = { 5, 6, 6, 11 }, knock = 56 },
		skill = {
			name = "JET DETONATION", short = "JET", archetype = "dash_blast",
			range = 20, damage = 20, cd = 7.5, guardBreak = true,
			radius = 9, knock = 52, windup = 0.28, travel = 0.30,
		},
		ult = {
			name = "VORTEX DETONATOR", type = "grab",
			range = 12, damage = 50, duration = 2.3, impactTime = 1.95, knock = 74,
			beats = { 0.7, 1.7 },
			-- 각성(버서크) 모드: 궁 직후 스킬바 4칸(ATK/SKILL/BLOCK/DASH)이 이 이름·오라 색으로 바뀐다(칸 이름은 표시용, 칸당 7자 이내)
			mode = { gauge = "OVERDRIVE", aura = Color3.fromRGB(255, 160, 64), skills = { "BLITZ", "BURNER", "SHIELD", "JETSTEP" } },
		},
	},
	thunder_flash = {
		id = "thunder_flash",
		name = "THUNDER FLASH",
		short = "VOLT",
		code = "VLT", -- 슬롯 카드 보조 3글자 코드
		swingStyle = "slash",
		rarity = "rare",
		color = Color3.fromRGB(255, 224, 56),
		accent = Color3.fromRGB(240, 248, 255),
		m1 = { range = 8.0, dmg = { 6, 6, 7, 11 }, knock = 54 },
		skill = {
			name = "BOLT DRAW", short = "BOLT", archetype = "dash_slash",
			range = 28, damage = 22, cd = 7.5, guardBreak = false,
			width = 4, knock = 40, windup = 0.20,
		},
		ult = {
			name = "SEVENFOLD FLASH", type = "grab",
			range = 14, damage = 54, duration = 2.4, impactTime = 2.05, knock = 76,
			beats = { 0.7, 1.9 },
			-- 각성(버서크) 모드: 궁 직후 스킬바 4칸(ATK/SKILL/BLOCK/DASH)이 이 이름·오라 색으로 바뀐다(칸 이름은 표시용, 칸당 7자 이내)
			mode = { gauge = "STORM MODE", aura = Color3.fromRGB(255, 236, 96), skills = { "SLASH+", "ARCBOLT", "PARRY", "FLASH" } },
		},
		prop = { name = "VoltBlade", size = { 0.35, 0.35, 4.6 }, color = Color3.fromRGB(240, 248, 255) },
	},
	saw_fiend = {
		id = "saw_fiend",
		name = "RIPCORD FIEND",
		short = "RIPCORD",
		code = "RIP", -- 슬롯 카드 보조 3글자 코드
		swingStyle = "slash",
		rarity = "epic",
		color = Color3.fromRGB(255, 92, 34),
		accent = Color3.fromRGB(164, 170, 182),
		m1 = { range = 8.5, dmg = { 6, 7, 7, 12 }, knock = 56 },
		skill = {
			name = "RIPCORD HOOK", short = "HOOK", archetype = "grapple_pull",
			range = 22, damage = 24, cd = 8.0, guardBreak = true,
			width = 3.4, pullGap = 4, knock = 30, windup = 0.15,
		},
		ult = {
			name = "OVERREV SHREDDER", type = "grab",
			range = 13, damage = 58, duration = 2.5, impactTime = 2.10, knock = 78,
			beats = { 0.75, 1.95 },
			-- 각성(버서크) 모드: 궁 직후 스킬바 4칸(ATK/SKILL/BLOCK/DASH)이 이 이름·오라 색으로 바뀐다(칸 이름은 표시용, 칸당 7자 이내)
			mode = { gauge = "OVERREV", aura = Color3.fromRGB(255, 120, 70), skills = { "SHRED", "CHAIN", "GRIND", "REVSTEP" } },
		},
		prop = { name = "RipSaw", size = { 2.6, 2.6, 0.3 }, color = Color3.fromRGB(164, 170, 182), round = true },
	},
	infinite_void = {
		id = "infinite_void",
		name = "HORIZON SAGE",
		short = "HORIZON",
		code = "HRZ", -- 슬롯 카드 보조 3글자 코드
		rarity = "mythic",
		color = Color3.fromRGB(164, 72, 255),
		accent = Color3.fromRGB(64, 210, 255),
		m1 = { range = 8.5, dmg = { 7, 7, 8, 13 }, knock = 60 },
		skill = {
			name = "CRIMSON REPULSE", short = "REPULSE", archetype = "projectile_blast",
			range = 28, damage = 26, cd = 8.5, guardBreak = true,
			width = 3.4, knock = 58, windup = 0.22,
		},
		ult = {
			name = "VIOLET SINGULARITY", type = "beam",
			range = 38, width = 12, damage = 62, duration = 2.8, impactTime = 2.30, knock = 80,
			beats = { 0.85, 1.95 },
			-- 각성(버서크) 모드: 궁 직후 스킬바 4칸(ATK/SKILL/BLOCK/DASH)이 이 이름·오라 색으로 바뀐다(칸 이름은 표시용, 칸당 7자 이내)
			mode = { gauge = "SINGULAR", aura = Color3.fromRGB(190, 110, 255), skills = { "VOIDJAB", "RIFT", "WARD", "BLINK" } },
		},
	},
}

-- Step 1 활성 5키트. Step 2 에서 희귀도별 2개씩 추가한다.
KitTable.EnabledOrder = { "elastic_brawler", "nitro_striker", "thunder_flash", "saw_fiend", "infinite_void" }

function KitTable.get(kitId)
	return KitTable.Kits[kitId]
end

function KitTable.rarityColor(rarityId)
	local rarity = KitTable.Rarities[rarityId]
	return rarity and rarity.color or Color3.fromRGB(186, 194, 210)
end

function KitTable.isEpicPlus(rarityId)
	return rarityId == "epic" or rarityId == "mythic"
end

-- 희귀도 -> 활성 키트 목록
local function kitsOfRarity(rarityId)
	local out = {}
	for _, kitId in ipairs(KitTable.EnabledOrder) do
		local kit = KitTable.Kits[kitId]
		if kit and kit.rarity == rarityId then
			table.insert(out, kit.id)
		end
	end
	return out
end

local function defaultRng()
	return math.random()
end

local function pickFrom(list, rng)
	local index = math.floor(rng() * #list) + 1
	if index > #list then
		index = #list
	end
	return list[index]
end

-- 가중치 추첨으로 희귀도를 고른다(활성 키트가 없는 희귀도는 제외하고 정규화).
function KitTable.rollRarity(rng)
	rng = rng or defaultRng
	local weights = Config.SlotRoll.Weights
	local total = 0
	for _, rarityId in ipairs(KitTable.RarityOrder) do
		if #kitsOfRarity(rarityId) > 0 then
			total = total + (weights[rarityId] or 0)
		end
	end
	local roll = rng() * total
	local acc = 0
	local last = "common"
	for _, rarityId in ipairs(KitTable.RarityOrder) do
		if #kitsOfRarity(rarityId) > 0 then
			acc = acc + (weights[rarityId] or 0)
			last = rarityId
			if roll < acc then
				return rarityId
			end
		end
	end
	return last
end

-- 한 슬롯 추첨: 희귀도 -> 그 희귀도의 활성 키트 균등.
function KitTable.rollSlot(rng)
	rng = rng or defaultRng
	local rarityId = KitTable.rollRarity(rng)
	local list = kitsOfRarity(rarityId)
	return pickFrom(list, rng), rarityId
end

-- 천장 슬롯: Epic 75% / Mythic 25%.
function KitTable.rollPitySlot(rng)
	rng = rng or defaultRng
	local rarityId = rng() < Config.SlotRoll.PityMythicShare and "mythic" or "epic"
	local list = kitsOfRarity(rarityId)
	if #list == 0 then
		rarityId = rarityId == "mythic" and "epic" or "mythic"
		list = kitsOfRarity(rarityId)
	end
	if #list == 0 then
		return KitTable.rollSlot(rng)
	end
	return pickFrom(list, rng), rarityId
end

-- 3슬롯 한 번 롤. pityRolls 가 천장 이상이면 3번 슬롯을 Epic+ 로 확정한다.
-- 반환: slots(kitId x3), rarities(x3), pityTriggered, hasEpicPlus
function KitTable.rollSlots(pityRolls, rng)
	rng = rng or defaultRng
	local slots, rarities = {}, {}
	local pityTriggered = false
	for i = 1, Config.SlotRoll.SlotCount do
		local kitId, rarityId
		if i == Config.SlotRoll.SlotCount and (pityRolls or 0) >= Config.SlotRoll.PityRolls then
			kitId, rarityId = KitTable.rollPitySlot(rng)
			pityTriggered = true
		else
			kitId, rarityId = KitTable.rollSlot(rng)
		end
		slots[i] = kitId
		rarities[i] = rarityId
	end
	local hasEpicPlus = false
	for _, rarityId in ipairs(rarities) do
		if KitTable.isEpicPlus(rarityId) then
			hasEpicPlus = true
		end
	end
	return slots, rarities, pityTriggered, hasEpicPlus
end

-- 3슬롯 시너지: kind = "triple" | "pair" | nil, kitId = 겹친 키트.
function KitTable.synergy(slots)
	local counts = {}
	for _, kitId in ipairs(slots) do
		counts[kitId] = (counts[kitId] or 0) + 1
	end
	local best, bestKit = 0, nil
	for _, kitId in ipairs(slots) do
		if counts[kitId] > best then
			best, bestKit = counts[kitId], kitId
		end
	end
	if best >= 3 then
		return { kind = "triple", kitId = bestKit }
	elseif best == 2 then
		return { kind = "pair", kitId = bestKit }
	end
	return { kind = nil, kitId = nil }
end

-- 해당 키트에 적용되는 (대미지 배율, 쿨다운 배율). 겹친 키트에만 붙는다.
function KitTable.modsFor(slots, kitId)
	local count = 0
	for _, id in ipairs(slots or {}) do
		if id == kitId then
			count = count + 1
		end
	end
	local cfg = Config.SlotRoll
	if count >= 3 then
		return 1 + cfg.TripleDmgBonus, 1 - cfg.TripleCdReduce
	elseif count == 2 then
		return 1 + cfg.PairDmgBonus, 1 - cfg.PairCdReduce
	end
	return 1, 1
end

return KitTable
