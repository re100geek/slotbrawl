--[[
	SLOTBRAWL · V2 Step 1 서버 시나리오 (Roblox 없이 실행)

	실제 서버 모듈을 모형 런타임에서 돌려 검증한다. 시간은 GAME.step 으로 가상 진행.
	  A. 부트 · 본인 아바타 · 봇 백필 · 전장
	  B. 30초 자동 3슬롯 롤 · 확률 · 천장 · 시너지 · 슬롯 전환/쿨다운
	  C. 전투 기본기 · 대표 5키트(M1 4연타 · 스킬 아키타입 · 가드 · 퍼펙트 · 대시)
	  D. 궁극기 컷씬 · impactTime 지연 판정 · 롤 예약
	  E. KO · 회복 · 리스폰 · 계측 · Step 3 보존 모듈
]]

local G = _G
local GAME = G.GAME

local RS = GAME.ReplicatedStorage
local SS = GAME.ServerScriptService
local ServerFolder = SS:WaitForChild("Server")

local Config = require(RS.Shared.Config)
local KitTable = require(RS.Shared.KitTable)
local Roster = require(ServerFolder.Roster)
local Net = require(ServerFolder.Net)
local ArenaBuilder = require(ServerFolder.ArenaBuilder)
local SlotService = require(ServerFolder.SlotService)
local CombatService = require(ServerFolder.CombatService)
local BotService = require(ServerFolder.BotService)
local FfaService = require(ServerFolder.FfaService)
local Telemetry = require(ServerFolder.Telemetry)

local passed, failed = 0, 0
local function check(name, condition, detail)
	if condition then
		passed = passed + 1
		print(string.format("PASS  %s", name))
	else
		failed = failed + 1
		print(string.format("FAIL  %s   %s", name, tostring(detail or "")))
	end
end

local function near(a, b, tol)
	return math.abs(a - b) <= (tol or 0.01)
end

local function fireCount(name, filter)
	local n = 0
	for _, entry in ipairs(G.FIRE_LOG or {}) do
		if entry.remote == name and (not filter or filter(entry.args[1])) then
			n = n + 1
		end
	end
	return n
end

local function lastFire(name, filter)
	for i = #(G.FIRE_LOG or {}), 1, -1 do
		local entry = G.FIRE_LOG[i]
		if entry.remote == name and (not filter or filter(entry.args[1])) then
			return entry.args[1], entry
		end
	end
	return nil
end

local function advance(seconds, stepSize)
	local step = stepSize or 0.1
	local left = seconds
	while left > 1e-9 do
		local dt = math.min(step, left)
		GAME.step(dt)
		FfaService.update(dt)
		left = left - dt
	end
end

local function hrpOf(player)
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart")
end

local function place(player, position, lookAt)
	local hrp = hrpOf(player)
	hrp.Anchored = false
	hrp.CFrame = CFrame.new(position, lookAt or (position + Vector3.new(0, 0, 10)))
	hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
end

local function countBots()
	local n = 0
	for _, actor in ipairs(Roster.all()) do
		if actor.isBot then
			n = n + 1
		end
	end
	return n
end

local function setSlots(actor, a, b, c)
	actor.slots = { a, b, c }
	actor.slotRarities = { KitTable.get(a).rarity, KitTable.get(b).rarity, KitTable.get(c).rarity }
	actor.synergy = KitTable.synergy(actor.slots)
	actor.activeSlot = 1
end

-- 같은 값을 순환해 돌려주는 RNG(결정적 롤). 슬롯 하나당 [희귀도, 키트] 두 값을 쓴다.
local function scripted(values)
	local i = 0
	return function()
		i = i + 1
		return values[(i - 1) % #values + 1]
	end
end

local function resetActor(actor)
	actor.alive = true
	actor.hp = actor.maxHp
	actor.stunUntil = 0
	actor.invulnUntil = 0
	actor.castUntil = 0
	actor.cutsceneUntil = 0
	actor.guardUntil = 0
	actor.combo = 0
	actor.comboAt = 0
	actor.attackReadyAt = 0
	actor.dashReadyAt = 0
	actor.skillReadyAt = { 0, 0, 0 }
	actor.slotSwapReadyAt = 0
	actor.ultGauge = 0
	actor.lastHitBy = nil
	actor.pendingRoll = nil
	actor.pendingUlt = nil
	actor.activeSlot = 1
end

local function fightReset(...)
	CombatService.reset()
	for _, actor in ipairs({ ... }) do
		resetActor(actor)
	end
end

local function hrpPos(player)
	return hrpOf(player).Position
end

print("=== SLOTBRAWL V2 Step 1 boot ===")
GAME.runMain()
GAME.step(0.2)
GAME.step(0.2)

------------------------------------------------------------------ A. 부트 · 아바타 · 봇
local arena = workspace:FindFirstChild("SLOTBRAWL_Arena")
check("A1 FFA 즉시 부트(모드·버전·아레나)", Config.DefaultMode == "ffa" and Config.Version == "v2.0.0-step1"
	and arena ~= nil and arena:FindFirstChild("Floor") ~= nil and ArenaBuilder.radius == 160 and Config.Arena.FfaRadius == 160,
	tostring(ArenaBuilder.radius))

local botNames, partsOk = {}, true
local botModels = workspace:FindFirstChild("SLOTBRAWL_Bots")
local sixParts = { Head = true, Torso = true, LeftArm = true, RightArm = true, LeftLeg = true, RightLeg = true }
if botModels then
	for _, model in ipairs(botModels:GetChildren()) do
		table.insert(botNames, model.Name)
		local seen = 0
		for _, child in ipairs(model:GetChildren()) do
			if child.IsA and child:IsA("BasePart") then
				if sixParts[child.Name] then
					seen = seen + 1
				else
					partsOk = false
				end
			end
		end
		if seen ~= 6 then
			partsOk = false
		end
	end
end
check("A2 인원 0명이어도 아바타 봇 6명 백필", countBots() == Config.FFA.MinActors and #botNames == 6 and partsOk,
	string.format("bots=%d models=%d", countBots(), #botNames))

local toyNames = { "Sparky", "Bolt", "Cog", "Zapp", "Tinny", "Fizz", "Gizmo" }
local toyFound = false
for _, inst in ipairs(workspace:GetDescendants()) do
	if inst.Name == "Visor" or inst.Name == "Body" then
		toyFound = true
	end
	for _, toy in ipairs(toyNames) do
		if string.find(inst.Name, toy, 1, true) then
			toyFound = true
		end
	end
end
local neutralNames = true
for _, name in ipairs(Config.Bot.Names) do
	if not string.match(name, "^Brawler_0%d$") then
		neutralNames = false
	end
end
check("A3 장난감 로봇 이름/바이저 부재 + 중립 봇명", not toyFound and neutralNames and botNames[1] == "Brawler_01",
	tostring(botNames[1]))

local P1 = G.ADD_PLAYER("Tester1", 1001)
advance(0.4)
local actor1 = Roster.actorForPlayer(P1)
local hrp1 = hrpOf(P1)
local planar1 = Vector3.new(hrp1.Position.X, 0, hrp1.Position.Z).Magnitude
local function onPadRing(radius)
	return near(radius, Config.Arena.SpawnInnerRadius, 0.5) or near(radius, Config.Arena.SpawnOuterRadius, 0.5)
end
check("A4 접속 즉시 스폰: 안전 패드 + 초기 3슬롯 + 스폰 무적 + 본인 아바타 유지",
	onPadRing(planar1)
		and #actor1.slots == 3 and actor1.invulnUntil > Roster.now()
		and P1.Character ~= nil and P1.Character:FindFirstChild("Humanoid") ~= nil and hrp1 ~= nil,
	string.format("r=%.2f slots=%d", planar1, #actor1.slots))
check("A5 인간 입장 시 봇 축소(총원 6 유지)", countBots() == Config.FFA.MinActors - 1 and #Roster.all() == 6, countBots())

local P2 = G.ADD_PLAYER("Tester2", 1002)
advance(0.4)
check("A6 두 번째 인간 입장 시 봇 추가 축소", countBots() == Config.FFA.MinActors - 2 and #Roster.all() == 6, countBots())

local padCount, trees, benches, pillars, rocks, walls = 0, 0, 0, 0, 0, 0
for _, child in ipairs(arena:GetChildren()) do
	if string.sub(child.Name, 1, 3) == "Pad" then
		padCount = padCount + 1
	elseif string.sub(child.Name, 1, 4) == "Wall" then
		walls = walls + 1
	end
end
local props = arena:FindFirstChild("Props")
if props then
	for _, child in ipairs(props:GetChildren()) do
		if string.sub(child.Name, 1, 4) == "Tree" then
			trees = trees + 1
		elseif string.sub(child.Name, 1, 5) == "Bench" then
			benches = benches + 1
		elseif string.sub(child.Name, 1, 6) == "Pillar" then
			pillars = pillars + 1
		elseif string.sub(child.Name, 1, 4) == "Rock" then
			rocks = rocks + 1
		end
	end
end
check("A7 전장(반지름 160): 스폰 패드 24 · 나무 12~16/벤치12/기둥4/바위 8~12 · 담장 개방 구간",
	padCount == 24 and trees >= 12 and trees <= 16 and benches == 12 and pillars == 4 and rocks >= 8 and rocks <= 12
		and walls < 56 and walls > 36
		and ArenaBuilder.inCliffGap(0, 160) and not ArenaBuilder.inCliffGap(160, 0),
	string.format("pads=%d trees=%d benches=%d pillars=%d rocks=%d walls=%d", padCount, trees, benches, pillars, rocks, walls))

-- A7c~A7e: V3 전장(도시형 아레나) 구조 · 스폰 여유 · 라이팅
do
local c = { stageStep = 0, barrier = 0, crate = 0, lane = 0, ring = 0, rimPad = 0, topWall = 0, flood = 0, stage = 0 }
local colliders = {}
local exempt = { Floor = true, Plaza = true, CenterStage = true, SpawnLocation = true }
for _, inst in ipairs(arena:GetDescendants()) do
	local n = inst.Name
	if inst:IsA("BasePart") then
		if string.match(n, "^StageStep%d+_%d+$") then
			c.stageStep = c.stageStep + 1
		elseif string.match(n, "^Barrier%d+$") then
			c.barrier = c.barrier + 1
		elseif string.match(n, "^Crate%d+$") then
			c.crate = c.crate + 1
		elseif string.match(n, "^Lane%d+$") then
			c.lane = c.lane + 1
		elseif string.match(n, "^RingMark%d+_%d+$") then
			c.ring = c.ring + 1
		elseif string.match(n, "^RimPad%d+$") then
			c.rimPad = c.rimPad + 1
		elseif string.match(n, "^TopWall%d+$") then
			c.topWall = c.topWall + 1
		elseif string.match(n, "^FloodHead%d+$") then
			c.flood = c.flood + 1
		elseif n == "CenterStage" then
			c.stage = c.stage + 1
		end
		local isPad = string.match(n, "^Pad%d+$") ~= nil
		local isMark = string.match(n, "^RingMark") ~= nil or string.match(n, "^Lane") ~= nil
		if inst.CanCollide ~= false and not exempt[n] and not isPad and not isMark
			and string.sub(n, 1, 4) ~= "Wall" and string.sub(n, 1, 4) ~= "GapM" then
			table.insert(colliders, inst)
		end
	end
end
check("A7c 전장 구조물: 중앙 단상+계단8 · 배리어12 · 크레이트8 · 레인8 · 링마킹168 · 패드 테두리 없음",
	c.stage == 1 and c.stageStep == 8 and c.barrier == 12 and c.crate == 8 and c.lane == 8
		and c.ring == 168 and c.rimPad == 0 and c.topWall == walls and c.flood == 4,
	string.format("stage=%d step=%d barrier=%d crate=%d lane=%d ring=%d rim=%d top=%d flood=%d",
		c.stage, c.stageStep, c.barrier, c.crate, c.lane, c.ring, c.rimPad, c.topWall, c.flood))

local blocked = nil
for i = 1, Config.Arena.SpawnPads do
	local pad = ArenaBuilder.ffaPadPosition(i)
	for _, prop in ipairs(colliders) do
		local pos = prop.CFrame.Position
		local d = Vector3.new(pos.X - pad.X, 0, pos.Z - pad.Z).Magnitude
		if d < 8 then
			blocked = string.format("pad%d x %s d=%.1f", i, prop.Name, d)
		end
	end
end
check("A7d 스폰 패드 24곳 반경 8스터드 안에 충돌 프롭 없음(스폰 갇힘 방지)", blocked == nil, blocked)

-- A7f: 외곽 랜드마크(기둥·벤치·엄폐)가 실제로 있고 광장 안쪽(담장 안)에 놓인다
do
	local landmarks, outside = 0, nil
	for _, inst in ipairs(props:GetDescendants()) do
		if inst:IsA("BasePart") and string.sub(inst.Name, 1, 8) == "Landmark" then
			landmarks = landmarks + 1
			local p3 = inst.CFrame.Position
			if Vector3.new(p3.X, 0, p3.Z).Magnitude > Config.Arena.FfaRadius - 4 then
				outside = inst.Name
			end
		end
	end
	-- 군락 중심(기둥) 6개가 모두 절벽 구간(여유 15도 포함) 밖
	local inGap, pillarsN = nil, 0
	for _, inst in ipairs(props:GetDescendants()) do
		if string.match(inst.Name, "^LandmarkPillar%d+$") then
			pillarsN = pillarsN + 1
			local q = inst.CFrame.Position
			if ArenaBuilder.inCliffGap(q.X, q.Z, 15) then
				inGap = inst.Name
			end
		end
	end
	check("A7f2 외곽 랜드마크 6군락 전부 절벽 구간(+15도) 밖", pillarsN == 6 and inGap == nil, tostring(inGap))
	local legs = 0
	for _, inst in ipairs(props:GetDescendants()) do
		if inst.Parent and string.sub(inst.Parent.Name, 1, 13) == "LandmarkBench" and inst.Name == "Leg" then
			legs = legs + 1
		end
	end
	check("A7f3 외곽 벤치 6개 모두 다리 2개씩", legs == 12, tostring(legs))
	check("A7f 외곽 랜드마크 6군락(기둥·캡·배리어2·크레이트2 = 6파트 + 벤치) 담장 안쪽", landmarks == 36 and outside == nil,
		string.format("landmarks=%d outside=%s", landmarks, tostring(outside)))
end

-- A7g: 스폰 패드는 좌표 데이터만 남기고 눈에 보이지 않는다
do
	local visible, collide, n = 0, 0, 0
	for _, pad in ipairs(arena:GetChildren()) do
		if string.match(pad.Name, "^Pad%d+$") then
			n = n + 1
			if pad.Transparency ~= 1 then
				visible = visible + 1
			end
			if pad.CanCollide ~= false then
				collide = collide + 1
			end
		end
	end
	check("A7g 스폰 패드 24개 전부 Transparency=1 · CanCollide=false(좌표만 유지)", n == 24 and visible == 0 and collide == 0,
		string.format("n=%d visible=%d collide=%d", n, visible, collide))
end

local lighting = game:GetService("Lighting")
local atmosphere = lighting:FindFirstChild("SB_Atmosphere")
local bloom = lighting:FindFirstChild("SB_Bloom")
local cc = lighting:FindFirstChild("SB_ColorCorrection")
check("A7e 라이팅 프리셋: Atmosphere·Bloom·ColorCorrection + 안개/그림자",
	atmosphere ~= nil and bloom ~= nil and cc ~= nil
		and lighting.ClockTime == 16.2 and lighting.GlobalShadows == true and lighting.FogEnd == 760,
	string.format("atmo=%s bloom=%s cc=%s clock=%s", tostring(atmosphere ~= nil), tostring(bloom ~= nil),
		tostring(cc ~= nil), tostring(lighting.ClockTime)))
end

-- 이후 전투 검증은 봇 없이(결정적으로) 진행한다
Config.FFA.MinActors = 0
BotService.sync(2)
check("A8 MinActors 0 이면 봇이 전부 퇴장", countBots() == 0 and #Roster.all() == 2, countBots())

local actor2 = Roster.actorForPlayer(P2)
advance(2.0)
SlotService.nextRollAt = Roster.now() + 1e6

------------------------------------------------------------------ B. 슬롯 롤
-- B1: 30초 경과 시 전체 자동 롤(결정적 RNG: 3슬롯 = mythic / uncommon / common)
SlotService.rng = scripted({ 0.99, 0.0, 0.5, 0.0, 0.1, 0.0 })
local rollsBefore = Telemetry.count("slot_roll")
SlotService.nextRollAt = Roster.now() + Config.SlotRoll.Interval
actor1.pityRolls, actor2.pityRolls = 0, 0
local oldSlots = { table.unpack(actor1.slots) }
advance(Config.SlotRoll.Interval - 0.5)
check("B1a 30초 이전에는 롤이 일어나지 않는다", Telemetry.count("slot_roll") == rollsBefore)
advance(1.0)
local expectKits = { "infinite_void", "nitro_striker", "elastic_brawler" }
check("B1b 30초 경과: 모든 전투원 3슬롯 서버 자동 재추첨 + slot_roll 계측",
	actor1.slots[1] == expectKits[1] and actor1.slots[2] == expectKits[2] and actor1.slots[3] == expectKits[3]
		and actor2.slots[1] == expectKits[1] and Telemetry.count("slot_roll") == rollsBefore + 2
		and lastFire("Announce", function(p) return p.kind == "slot_roll" end) ~= nil,
	table.concat(actor1.slots, ","))

-- B2: 5초 미만 남았을 때 스폰한 플레이어는 첫 틱을 건너뛴다
SlotService.rng = scripted({ 0.1, 0.0, 0.1, 0.0, 0.1, 0.0 })
SlotService.nextRollAt = Roster.now() + 3
local P3 = G.ADD_PLAYER("Tester3", 1003)
advance(0.3)
local actor3 = Roster.actorForPlayer(P3)
local joinSlots = table.concat(actor3.slots, ",")
local flagged = actor3.skipNextRoll
advance(3.0)
check("B2 글로벌 롤 5초 미만 잔여 스폰은 첫 틱 유예(기존 인원은 롤, 신규는 유지)",
	flagged == true and table.concat(actor3.slots, ",") == joinSlots and actor1.slots[1] == "elastic_brawler"
		and actor3.skipNextRoll == false,
	joinSlots .. " -> " .. table.concat(actor3.slots, ","))
Config.FFA.MinActors = 0
G.REMOVE_PLAYER(P3)
BotService.sync(2)
SlotService.rng = nil
SlotService.nextRollAt = Roster.now() + 1e6

-- B3: 20,000회 희귀도 분포
local counts = { common = 0, uncommon = 0, rare = 0, epic = 0, mythic = 0 }
local N = 20000
for _ = 1, N do
	local _, rarity = KitTable.rollSlot()
	counts[rarity] = counts[rarity] + 1
end
local function pct(id)
	return counts[id] / N * 100
end
check("B3 20,000회 롤 분포 44/28/16/9/3% (±1.5%p, Mythic ±0.6%p)",
	math.abs(pct("common") - 44) <= 1.5 and math.abs(pct("uncommon") - 28) <= 1.5
		and math.abs(pct("rare") - 16) <= 1.5 and math.abs(pct("epic") - 9) <= 1.5
		and math.abs(pct("mythic") - 3) <= 0.6,
	string.format("%.2f/%.2f/%.2f/%.2f/%.2f", pct("common"), pct("uncommon"), pct("rare"), pct("epic"), pct("mythic")))

local weightSum = 0
for _, w in pairs(Config.SlotRoll.Weights) do
	weightSum = weightSum + w
end
check("B3b 가중치 합 100 · Mythic ≥1 확률 8.73%", weightSum == 100
	and near((1 - (1 - Config.SlotRoll.Weights.mythic / 100) ^ 3) * 100, 8.73, 0.01))

-- B4: 10연속 비-Epic+ 후 다음 롤 3번 슬롯 Epic+ 확정
actor1.pityRolls = 0
local noEpic = scripted({ 0.1, 0.0 }) -- 항상 common
SlotService.rng = noEpic
for _ = 1, Config.SlotRoll.PityRolls do
	SlotService.rollActor(actor1, "test")
end
local pityBefore = actor1.pityRolls
SlotService.rng = scripted({ 0.1, 0.0, 0.1, 0.0, 0.5, 0.0 })
local pityTelemetry = Telemetry.count("slot_roll")
SlotService.rollActor(actor1, "test")
local pityEntry = Telemetry.last("slot_roll")
local epicOrMythic = actor1.slotRarities[3] == "epic" or actor1.slotRarities[3] == "mythic"
local allPity = true
for _ = 1, 500 do
	local _, rarities, triggered = KitTable.rollSlots(Config.SlotRoll.PityRolls)
	if not (triggered and (rarities[3] == "epic" or rarities[3] == "mythic")) then
		allPity = false
	end
end
check("B4 10롤 연속 비-Epic+ → 11번째 롤 3번 슬롯 Epic/Mythic 확정(천장) 후 카운터 리셋",
	pityBefore == 10 and epicOrMythic and pityEntry.data.pityTriggered == true and actor1.pityRolls == 0
		and allPity and Telemetry.count("slot_roll") == pityTelemetry + 1,
	string.format("pity=%d slot3=%s", pityBefore, tostring(actor1.slotRarities[3])))
SlotService.rng = nil

-- B5/B6: 페어 / 트리플 시너지
local pairDmg, pairCd = KitTable.modsFor({ "elastic_brawler", "elastic_brawler", "nitro_striker" }, "elastic_brawler")
local plainDmg, plainCd = KitTable.modsFor({ "elastic_brawler", "nitro_striker", "thunder_flash" }, "elastic_brawler")
local tripDmg, tripCd = KitTable.modsFor({ "elastic_brawler", "elastic_brawler", "elastic_brawler" }, "elastic_brawler")
place(P1, Vector3.new(0, 3, 0), Vector3.new(0, 3, 10))
place(P2, Vector3.new(0, 3, 6), Vector3.new(0, 3, 0))

fightReset(actor1, actor2)
setSlots(actor1, "elastic_brawler", "elastic_brawler", "nitro_striker")
CombatService.attack(actor1)
local pairHit = 100 - actor2.hp
CombatService.skill(actor1)
local pairSkillCd = actor1.skillReadyAt[1] - Roster.now()
advance(0.5)
check("B5 페어(x2): 대미지 +15% (M1 5→6) · 스킬 쿨다운 -15% (7.0→5.95)",
	near(pairDmg, 1.15) and near(pairCd, 0.85) and plainDmg == 1 and plainCd == 1 and pairHit == 6
		and near(pairSkillCd, 7.0 * 0.85, 0.02) and actor1.synergy.kind == "pair",
	string.format("hit=%d cd=%.2f", pairHit, pairSkillCd))

fightReset(actor1, actor2)
SlotService.rng = scripted({ 0.1, 0.0 }) -- 3슬롯 모두 common → elastic_brawler
local jackpotAnnounces = fireCount("Announce", function(p) return p.kind == "jackpot" end)
SlotService.rollActor(actor1, "test")
SlotService.rng = nil
CombatService.attack(actor1)
local tripleHit = 100 - actor2.hp
check("B6 트리플(x3 JACKPOT): 대미지 +30% · CD -25% · 즉시 궁 100 · 전체 배너",
	near(tripDmg, 1.30) and near(tripCd, 0.75) and actor1.synergy.kind == "triple" and actor1.ultGauge >= 100
		and fireCount("Announce", function(p) return p.kind == "jackpot" end) == jackpotAnnounces + 1
		and tripleHit == 7,
	string.format("gauge=%.1f hit=%d", actor1.ultGauge, tripleHit))

-- B7: 슬롯 전환 + 스왑 쿨다운
fightReset(actor1, actor2)
setSlots(actor1, "elastic_brawler", "nitro_striker", "thunder_flash")
local ok2 = SlotService.switchSlot(actor1, 2)
local okFast, reasonFast = SlotService.switchSlot(actor1, 3)
local okBad = SlotService.switchSlot(actor1, 4)
advance(0.2)
local ok3 = SlotService.switchSlot(actor1, 3)
SlotService.switchSlot(actor1, 1)
advance(0.2)
G.SET_LOCAL_PLAYER(P1)
Net.get("Action"):FireServer("slot", 2)
check("B7 슬롯 1/2/3 전환 · 0.15초 스왑 쿨다운 · 범위 밖 거부 · Action(slot) 라우팅",
	ok2 == true and okFast == false and reasonFast == "cooldown" and okBad == false
		and ok3 == true and actor1.activeSlot == 2,
	string.format("active=%s", tostring(actor1.activeSlot)))

-- B7b: 슬롯 잠금 — 1칸만, 다음 롤 한 번만 유지, 서버가 판정(토글 쿨다운·범위·사망 거부)
do
fightReset(actor1, actor2)
setSlots(actor1, "elastic_brawler", "nitro_striker", "thunder_flash")
actor1.pityRolls = 0
actor1.lockSlot, actor1.lockReadyAt, actor1.lockBlockUntil, actor1.pendingRoll = nil, 0, 0, nil
advance(0.3)
local lockOn, lockOnWhy = SlotService.toggleLock(actor1, 3)
local lockFast, lockFastWhy = SlotService.toggleLock(actor1, 1)
advance(0.3)
local lockMove = SlotService.toggleLock(actor1, 1) -- 다른 칸을 누르면 잠금이 옮겨 간다(최대 1칸)
local movedTo = actor1.lockSlot
advance(0.3)
local lockOff, lockOffWhy = SlotService.toggleLock(actor1, 1)
local clearedAfterOff = actor1.lockSlot == nil
advance(0.3)
local badOk = {}
for _, bad in ipairs({ 0, 4, 2.5, "x" }) do
	advance(0.3)
	badOk[#badOk + 1] = SlotService.toggleLock(actor1, bad)
end
advance(0.3)
SlotService.toggleLock(actor1, 3)
local snapMe = Roster.ffaSnapshot(P1, Roster.ffaRanking()).me
local snapLock = snapMe and snapMe.lockSlot
SlotService.rng = scripted({ 0.99, 0.0, 0.5, 0.0, 0.1, 0.0 }) -- infinite_void, nitro_striker, elastic_brawler
actor1.skillReadyAt = { Roster.now() + 5, 0, Roster.now() + 8 } -- 잠긴 3번의 쿨타임은 유지, 1번은 새 키트라 0
local keptAnnounces = fireCount("Announce", function(p) return p.kind == "slot_roll" and p.lockKept == 3 end)
SlotService.rollActor(actor1, "tick")
local keptAnnounced = fireCount("Announce", function(p) return p.kind == "slot_roll" and p.lockKept == 3 end) == keptAnnounces + 1
local cdKept = actor1.skillReadyAt[3] > Roster.now() + 6 and actor1.skillReadyAt[1] == 0
local graceOk, graceWhy = SlotService.toggleLock(actor1, 1) -- 롤 직후 연출 중에는 거부
local keptSlots = table.concat(actor1.slots, ",")
local keptRarity = actor1.slotRarities[3]
local consumed = actor1.lockSlot == nil
SlotService.rng = scripted({ 0.99, 0.0, 0.5, 0.0, 0.1, 0.0 })
SlotService.rollActor(actor1, "tick")
local freeSlots = table.concat(actor1.slots, ",")
SlotService.rng = nil
-- 컷씬 중 롤은 예약(pendingRoll)된다 → 예약 중에는 토글 거부
actor1.lockBlockUntil = 0
actor1.cutsceneUntil = Roster.now() + 5
SlotService.rollActor(actor1, "tick")
local pendingOk, pendingWhy = SlotService.toggleLock(actor1, 1)
actor1.cutsceneUntil = 0
advance(0.3) -- 컷씬이 끝나 예약 롤이 적용되고 유예가 시작된다
local appliedGrace, appliedWhy = SlotService.toggleLock(actor1, 1)
advance(Config.SlotRoll.LockRollGrace + 0.1)
G.SET_LOCAL_PLAYER(P1)
Net.get("Action"):FireServer("lock", 2)
local routed = actor1.lockSlot == 2
Roster.resetMatch()
local resetCleared = actor1.lockSlot == nil and actor1.lockReadyAt == 0 and actor1.lockBlockUntil == 0
advance(0.3)
actor1.alive = false
local deadOk, deadWhy = SlotService.toggleLock(actor1, 1)
actor1.alive = true
actor1.lockSlot = nil
check("B7b 슬롯 잠금: 토글 on/off · 연타 0.25초 거부 · 다른 칸은 잠금 이동(최대 1칸) · 범위 밖·사망 거부 · 스냅샷 lockSlot · Action(lock) 라우팅",
	lockOn == true and lockOnWhy == "on" and lockFast == false and lockFastWhy == "cooldown"
		and lockMove == true and movedTo == 1 and lockOff == true and lockOffWhy == "off" and clearedAfterOff
		and badOk[1] == false and badOk[2] == false and badOk[3] == false and badOk[4] == false
		and snapLock == 3 and routed and deadOk == false and deadWhy == "dead" and resetCleared,
	string.format("on=%s fast=%s/%s moved=%s snap=%s routed=%s", tostring(lockOn), tostring(lockFast), tostring(lockFastWhy),
		tostring(movedTo), tostring(snapLock), tostring(routed)))
check("B7c 잠금 3번 슬롯: 다음 롤에서 thunder_flash 유지(1·2번만 새로 뽑힘) · 등급 유지 · 롤 한 번에 해제 · 다음 롤은 평소처럼 전부 교체",
	keptSlots == "infinite_void,nitro_striker,thunder_flash" and keptRarity == KitTable.get("thunder_flash").rarity and consumed
		and freeSlots == "infinite_void,nitro_striker,elastic_brawler",
	keptSlots .. " | " .. freeSlots)
check("B7d 재잠금 역전 차단: 롤 적용 직후 유예(roll_grace) · 컷씬 예약 중(roll_pending) 거부 · 유예가 끝나면 허용 · 잠긴 칸 쿨타임 유지(새 칸은 0) · Announce.lockKept=3 · resetMatch 가 잠금 초기화",
	graceOk == false and graceWhy == "roll_grace" and pendingOk == false and pendingWhy == "roll_pending"
		and appliedGrace == false and appliedWhy == "roll_grace" and routed and cdKept and keptAnnounced and resetCleared,
	string.format("grace=%s pending=%s/%s applied=%s cd=%s ann=%s reset=%s", tostring(graceWhy), tostring(pendingOk), tostring(pendingWhy),
		tostring(appliedWhy), tostring(cdKept), tostring(keptAnnounced), tostring(resetCleared)))
end

-- B8: 슬롯별 독립 스킬 쿨다운
fightReset(actor1, actor2)
setSlots(actor1, "elastic_brawler", "nitro_striker", "thunder_flash")
place(P2, Vector3.new(0, 3, 12), Vector3.new(0, 3, 0))
local used1 = CombatService.skill(actor1)
local again1 = CombatService.skill(actor1)
advance(0.2)
SlotService.switchSlot(actor1, 2)
local used2 = CombatService.skill(actor1)
check("B8 슬롯1 스킬 쿨다운 중에도 슬롯2 스킬은 독립 쿨다운으로 즉시 사용",
	used1 == true and again1 == false and used2 == true
		and actor1.skillReadyAt[1] > Roster.now() and actor1.skillReadyAt[2] > Roster.now() and actor1.skillReadyAt[3] == 0)
advance(1.0)

------------------------------------------------------------------ C. 전투 기본기 · 5키트
local KITS = { "elastic_brawler", "nitro_striker", "thunder_flash", "saw_fiend", "infinite_void" }
local OTHER = {
	elastic_brawler = { "nitro_striker", "thunder_flash" },
	nitro_striker = { "elastic_brawler", "thunder_flash" },
	thunder_flash = { "elastic_brawler", "nitro_striker" },
	saw_fiend = { "elastic_brawler", "nitro_striker" },
	infinite_void = { "elastic_brawler", "nitro_striker" },
}
local function equip(actor, kitId)
	setSlots(actor, kitId, OTHER[kitId][1], OTHER[kitId][2])
end

local function setup(kitId, distance)
	fightReset(actor1, actor2)
	equip(actor1, kitId)
	place(P1, Vector3.new(0, 3, 0), Vector3.new(0, 3, 10))
	place(P2, Vector3.new(0, 3, distance or 6), Vector3.new(0, 3, 0))
end

-- C1: M1 4연타 + 4타 넉백
setup("elastic_brawler", 6)
local hpSeq = {}
for i = 1, 4 do
	CombatService.attack(actor1)
	table.insert(hpSeq, actor2.hp)
	advance(0.35)
end
local finisherFx = lastFire("Fx", function(p) return p.kind == "hit" and p.finisher == true end)
local victimVel = hrpOf(P2).AssemblyLinearVelocity
check("C1 M1 4연타 5/5/6/10(총 26) + 4타 피니셔 넉백 52",
	hpSeq[1] == 95 and hpSeq[2] == 90 and hpSeq[3] == 84 and hpSeq[4] == 74
		and finisherFx ~= nil and finisherFx.tier == "heavy" and near(victimVel.Z, 52, 0.5),
	table.concat(hpSeq, ","))
advance(1.0)

-- C2: M1 키트별 총 대미지
local m1Totals, m1Ok = {}, true
local expectTotal = { elastic_brawler = 26, nitro_striker = 28, thunder_flash = 30, saw_fiend = 32, infinite_void = 35 }
for _, kitId in ipairs(KITS) do
	setup(kitId, 6)
	for _ = 1, 4 do
		CombatService.attack(actor1)
		advance(0.35)
	end
	local dealt = 100 - actor2.hp
	m1Totals[kitId] = dealt
	if dealt ~= expectTotal[kitId] then
		m1Ok = false
	end
end
check("C2 대표 5키트 M1 4타 합계 26/28/30/32/35", m1Ok,
	string.format("%s", table.concat((function()
		local out = {}
		for _, k in ipairs(KITS) do
			table.insert(out, k .. "=" .. tostring(m1Totals[k]))
		end
		return out
	end)(), " ")))

-- C3: 일반 가드 85% 경감 (퍼펙트 창 이후)
setup("elastic_brawler", 6)
CombatService.guard(actor2, true)
advance(0.5)
CombatService.attack(actor1)
local guardedLoss = 100 - actor2.hp
check("C3 일반 가드: 정면 M1 피해 85% 경감(5 → 1)", guardedLoss == 1 and Config.Combat.GuardDamageMul == 0.15, guardedLoss)
advance(0.5)

-- C4: 퍼펙트 블록
setup("elastic_brawler", 6)
local gaugeBefore = actor2.ultGauge
CombatService.guard(actor2, true)
local nowPerfect = Roster.now()
CombatService.attack(actor1)
check("C4 퍼펙트 블록(0.25초 이내): 피해 0 · 공격자 0.7초 경직 · 방어자 궁 +18",
	actor2.hp == 100 and near(actor1.stunUntil - nowPerfect, 0.7, 0.02)
		and near(actor2.ultGauge - gaugeBefore, 18, 0.1)
		and lastFire("Fx", function(p) return p.kind == "perfect" end) ~= nil,
	string.format("hp=%d stun=%.2f gauge=%.1f", actor2.hp, actor1.stunUntil - nowPerfect, actor2.ultGauge - gaugeBefore))
advance(1.0)

-- C5: 대시 0.25초 무적 + 2.5초 쿨다운
setup("elastic_brawler", 6)
local nowDash = Roster.now()
local dashOk = CombatService.dash(actor1, { 0, 0, 1 })
local invulnLeft = actor1.invulnUntil - nowDash
local dashAgain = CombatService.dash(actor1, { 0, 0, 1 })
local dashDamage = CombatService.damage(actor2, actor1, 10, { kind = "m1" })
advance(2.6)
local dashLater = CombatService.dash(actor1, { 0, 0, 1 })
check("C5 방향 대시: 0.25초 무적(피격 miss) · 2.5초 쿨다운 · 쿨 후 재사용",
	dashOk == true and near(invulnLeft, 0.25, 0.02) and dashAgain == false and dashDamage == "miss"
		and actor1.hp == 100 and dashLater == true and near(Config.Combat.DashCooldown, 2.5))

-- C6: elastic_brawler WHIP SHOT (원거리 펀치 22)
setup("elastic_brawler", 18)
CombatService.skill(actor1)
advance(0.3)
local whipHit = 100 - actor2.hp
local whipCd = actor1.skillReadyAt[1] - Roster.now()
local whipAgain = CombatService.skill(actor1)
setup("elastic_brawler", 25)
CombatService.skill(actor1)
advance(0.3)
check("C6 elastic_brawler WHIP SHOT: 18스터드 적중 18 · CD 7.0 · 쿨 중 재사용 거부 · 22 밖은 빗나감",
	whipHit == 18 and whipCd > 6.5 and whipAgain == false and actor2.hp == 100,
	string.format("hit=%d cd=%.2f", whipHit, whipCd))

-- C7: nitro_striker JET DETONATION (돌진 폭파 + 가드 브레이크)
setup("nitro_striker", 22)
CombatService.guard(actor2, true)
advance(0.4)
CombatService.skill(actor1)
advance(0.9)
local nitroLoss = 100 - actor2.hp
check("C7 nitro_striker JET DETONATION: 폭발 반경 9 적중 20 · 가드 브레이크(가드 해제 + 경감 없음)",
	nitroLoss == 20 and actor2.guardUntil == 0 and lastFire("Fx", function(p) return p.kind == "blast" end) ~= nil,
	nitroLoss)

-- C8: thunder_flash BOLT DRAW (28스터드 직선 베기)
setup("thunder_flash", 25)
CombatService.skill(actor1)
advance(0.4)
local boltLoss = 100 - actor2.hp
local boltPos = hrpPos(P1)
check("C8 thunder_flash BOLT DRAW: 25스터드 직선 적중 22 · 시전자는 끝점(28)으로 이동",
	boltLoss == 22 and near(boltPos.Z, 28, 0.5), string.format("loss=%d z=%.2f", boltLoss, boltPos.Z))

-- C9: saw_fiend RIPCORD HOOK (끌기 + 가드 브레이크)
setup("saw_fiend", 18)
CombatService.guard(actor2, true)
advance(0.4)
CombatService.skill(actor1)
advance(0.4)
local sawLoss = 100 - actor2.hp
local pulledZ = hrpPos(P2).Z
check("C9 saw_fiend RIPCORD HOOK: 18스터드 대상을 눈앞(4)으로 끌어옴 · 24 · 가드 브레이크",
	sawLoss == 24 and near(pulledZ, 4, 0.5) and actor2.guardUntil == 0, string.format("loss=%d z=%.2f", sawLoss, pulledZ))

-- C10: infinite_void CRIMSON REPULSE (반발탄 + 가드 브레이크)
setup("infinite_void", 20)
CombatService.guard(actor2, true)
advance(0.4)
CombatService.skill(actor1)
advance(0.5)
local voidLoss = 100 - actor2.hp
local voidVel = hrpOf(P2).AssemblyLinearVelocity
check("C10 infinite_void CRIMSON REPULSE: 20스터드 적중 26 · 가드 브레이크 · 넉백 58",
	voidLoss == 26 and actor2.guardUntil == 0 and near(voidVel.Z, 58, 0.5),
	string.format("loss=%d vz=%.1f", voidLoss, voidVel.Z))

-- C11: 스킬 CD 5종 + 가드 브레이크 속성
local cdOk = true
local expectCd = { elastic_brawler = 7.0, nitro_striker = 7.5, thunder_flash = 7.5, saw_fiend = 8.0, infinite_void = 8.5 }
local expectGb = { elastic_brawler = false, nitro_striker = true, thunder_flash = false, saw_fiend = true, infinite_void = true }
for _, kitId in ipairs(KITS) do
	local skill = KitTable.get(kitId).skill
	if skill.cd ~= expectCd[kitId] or skill.guardBreak ~= expectGb[kitId] then
		cdOk = false
	end
end
check("C11 5키트 스킬 CD 7.0/7.5/7.5/8.0/8.5 · GB false/true/false/true/true", cdOk)

------------------------------------------------------------------ D. 궁극기 컷씬
-- D1: 게이지 100 미만 거부
setup("elastic_brawler", 8)
actor1.ultGauge = 99
local before = fireCount("Cutscene")
local rejected, rejectReason = CombatService.ult(actor1)
check("D1 궁극기 게이지 100 미만 거부(컷씬 미발행)", rejected == false and rejectReason == "gauge"
	and fireCount("Cutscene") == before and actor1.ultGauge == 99)

-- D2: 포착 대상 없음 → 게이지 유지
setup("elastic_brawler", 40)
actor1.ultGauge = 100
local noTarget, noTargetReason = CombatService.ult(actor1)
check("D2 그랩형 궁극기 포착 대상 없음 → 거부, 게이지 보존", noTarget == false and noTargetReason == "no_target"
	and actor1.ultGauge == 100)

-- D3: 5키트 각각 궁극기 시전 + Cutscene 이벤트
local expectUlt = {
	elastic_brawler = { damage = 46, duration = 2.2, impact = 1.85 },
	nitro_striker = { damage = 50, duration = 2.3, impact = 1.95 },
	thunder_flash = { damage = 54, duration = 2.4, impact = 2.05 },
	saw_fiend = { damage = 58, duration = 2.5, impact = 2.10 },
	infinite_void = { damage = 62, duration = 2.8, impact = 2.30 },
}
local castOk, impactOk, early = true, true, true
local castDetail = ""
for _, kitId in ipairs(KITS) do
	setup(kitId, 8)
	actor1.ultGauge = 100
	local cutscenes = fireCount("Cutscene")
	local startedAt = Roster.now()
	local ok = CombatService.ult(actor1)
	local payload = lastFire("Cutscene", function(p) return p.kitId == kitId end)
	local want = expectUlt[kitId]
	if not (ok and fireCount("Cutscene") == cutscenes + 1 and payload and near(payload.duration, want.duration)
		and near(payload.impactTime, want.impact) and actor1.ultGauge == 0
		and near(actor1.cutsceneUntil - startedAt, want.duration, 0.02)) then
		castOk = false
		castDetail = castDetail .. kitId .. " "
	end
	-- impactTime 전: 피해 0
	advance(want.impact - 0.2)
	if actor2.hp ~= 100 then
		early = false
	end
	advance(0.4)
	if 100 - actor2.hp ~= want.damage then
		impactOk = false
		castDetail = castDetail .. string.format("%s dmg=%d ", kitId, 100 - actor2.hp)
	end
	advance(want.duration - want.impact + 0.5)
end
check("D3 5키트 궁극기 시전: 게이지 소모 · Cutscene 발행(duration/impactTime) · 컷씬 잠금", castOk, castDetail)
check("D4 impactTime 도달 전 피해 0", early)
check("D5 impactTime 이후 정확히 ult.damage(46/50/54/58/62) 적용(서버 권위)", impactOk, castDetail)

-- D6: 컷씬 중 외부 타격 무적 + 슬롯 전환 차단
setup("thunder_flash", 8)
local P3b = G.ADD_PLAYER("Tester3", 1003)
advance(2.0)
local actor3b = Roster.actorForPlayer(P3b)
resetActor(actor3b)
place(P3b, Vector3.new(0, 3, -6), Vector3.new(0, 3, 0))
actor1.ultGauge = 100
CombatService.ult(actor1)
advance(0.3)
local outsider = CombatService.attack(actor3b)
local hpAfterOutsider = actor1.hp
local victimHit = CombatService.damage(actor3b, actor2, 10, { kind = "m1" })
local switched, switchReason = SlotService.switchSlot(actor1, 2)
check("D6 컷씬 중 시전자/그랩 피격자 외부 타격 무적 + 슬롯 전환 차단",
	outsider ~= nil and hpAfterOutsider == 100 and victimHit == "miss" and actor2.hp == 100
		and switched == false and switchReason == "cutscene" and CombatService.canAct(actor1) == false)
advance(3.0)

-- D7: 컷씬 중 30초 롤 → pendingRoll 예약 후 종료 시 반영
setup("elastic_brawler", 8)
actor1.ultGauge = 100
CombatService.ult(actor1)
local slotsBeforeRoll = table.concat(actor1.slots, ",")
SlotService.rng = scripted({ 0.99, 0.0, 0.99, 0.0, 0.99, 0.0 }) -- 3슬롯 모두 mythic
SlotService.nextRollAt = Roster.now() + 0.3
advance(0.8)
local reserved = actor1.pendingRoll ~= nil and table.concat(actor1.slots, ",") == slotsBeforeRoll
advance(2.2)
SlotService.rng = nil
SlotService.nextRollAt = Roster.now() + 1e6
check("D7 컷씬 중 30초 롤은 pendingRoll 로 예약, 컷씬 종료 후 반영",
	reserved and actor1.pendingRoll == nil and actor1.slots[1] == "infinite_void" and actor1.synergy.kind == "triple",
	table.concat(actor1.slots, ","))
advance(1.0)

-- D8: 빔형 궁극기 다중 적중 + 계측
setup("infinite_void", 15)
place(P3b, Vector3.new(0, 3, 26), Vector3.new(0, 3, 0))
resetActor(actor3b)
actor1.ultGauge = 100
local ultTelemetry = Telemetry.count("ult_cast")
CombatService.ult(actor1)
advance(2.5)
local ultEntry = Telemetry.last("ult_cast")
check("D8 infinite_void 빔: 직선상 2명 모두 62 · ult_cast(hitCount=2) 계측",
	actor2.hp == 38 and actor3b.hp == 38 and Telemetry.count("ult_cast") == ultTelemetry + 1
		and ultEntry.data.hitCount == 2 and ultEntry.data.kitId == "infinite_void" and ultEntry.data.userId == 1001,
	string.format("%d %d", actor2.hp, actor3b.hp))
advance(2.0)
G.REMOVE_PLAYER(P3b)
BotService.sync(2)

------------------------------------------------------------------ E. KO · 리스폰 · 계측 · 보존
-- E1: HP 0 KO 보상
setup("elastic_brawler", 6)
actor1.hp = 60
actor1.ultGauge = 0
actor2.hp = 3
actor2.streak = 4
local koBefore = actor1.ko
actor1.streak = 0
CombatService.attack(actor1)
check("E1 HP 0 KO: 어태커 ko+1 · streak+1 · HP+25 · 궁 +25 / 피해자 streak 0",
	actor2.alive == false and actor1.ko == koBefore + 1 and actor1.streak == 1 and actor1.hp == 85
		and actor1.ultGauge >= 25 and actor2.streak == 0 and actor2.hp == 0
		and lastFire("Fx", function(p) return p.kind == "ko" end) ~= nil,
	string.format("ko=%d hp=%d gauge=%.1f", actor1.ko, actor1.hp, actor1.ultGauge))

-- E2: 2.5초 후 가장 먼 패드로 리스폰 + 무적 + 슬롯/궁 유지
local slotsAtKo = table.concat(actor2.slots, ",")
local gaugeAtKo = actor2.ultGauge
advance(2.0)
local stillDead = actor2.alive == false
advance(0.7)
local respawnPos = hrpPos(P2)
local aPos = hrpPos(P1)
local bestPadDist = 0
for i = 1, Config.Arena.SpawnPads do
	local pad = ArenaBuilder.ffaPadPosition(i)
	bestPadDist = math.max(bestPadDist, Vector3.new(pad.X - aPos.X, 0, pad.Z - aPos.Z).Magnitude)
end
local respawnDist = Vector3.new(respawnPos.X - aPos.X, 0, respawnPos.Z - aPos.Z).Magnitude
check("E2 KO 2.5초 후 가장 먼 안전 패드 리스폰: HP 100 · 1.5초 무적",
	stillDead and actor2.alive and actor2.hp == 100 and actor2.invulnUntil > Roster.now()
		and respawnDist >= bestPadDist - 0.5 and onPadRing(Vector3.new(respawnPos.X, 0, respawnPos.Z).Magnitude),
	string.format("dist=%.1f best=%.1f", respawnDist, bestPadDist))
check("E3 리스폰 후 3슬롯과 궁극기 게이지 유지(30초 롤 주기에만 슬롯 교체)",
	table.concat(actor2.slots, ",") == slotsAtKo and actor2.ultGauge >= gaugeAtKo - 0.01)
local spawnProtected = CombatService.damage(actor1, actor2, 10, { kind = "m1" })
check("E4 리스폰 직후 스폰 무적: 피격 miss", spawnProtected == "miss" and actor2.hp == 100)
advance(2.0)

-- E5: 낙하(VoidY) KO + 마지막 타격자 귀속(6초 창)
fightReset(actor1, actor2)
actor1.ko, actor1.streak = 0, 0
place(P1, Vector3.new(0, 3, 0), Vector3.new(0, 3, 10))
place(P2, Vector3.new(0, 3, 6), Vector3.new(0, 3, 0))
equip(actor1, "elastic_brawler")
CombatService.attack(actor1)
advance(0.3)
hrpOf(P2).CFrame = CFrame.new(70, Config.Arena.VoidY - 10, 0)
advance(0.3)
local voidKillerCredit = actor1.ko == 1 and actor1.streak == 1 and actor2.alive == false
local koEntry = Telemetry.last("ko_event")
advance(3.0)
-- 6초가 지난 낙하는 귀속 없음
fightReset(actor1, actor2)
actor1.ko = 0
actor2.lastHitBy = actor1.id
actor2.lastHitAt = Roster.now() - (Config.FFA.KoAssistWindow + 1)
place(P2, Vector3.new(0, 3, 6), Vector3.new(0, 3, 0))
hrpOf(P2).CFrame = CFrame.new(70, Config.Arena.VoidY - 10, 0)
advance(0.3)
check("E5 낙하(VoidY=-30) KO: 6초 이내 마지막 타격자에게 귀속, 이후엔 귀속 없음",
	voidKillerCredit and koEntry.data.reason == "void" and actor1.ko == 0 and actor2.alive == false,
	string.format("credit=%s ko=%d", tostring(voidKillerCredit), actor1.ko))
advance(3.0)

-- E6: 컷씬 도중 사망 → Cutscene abort 발행 · 임팩트 판정 취소
setup("elastic_brawler", 8)
resetActor(actor2)
actor1.ultGauge = 100
CombatService.ult(actor1)
local hpBeforeAbort = actor2.hp
local abortsBefore = fireCount("Cutscene", function(p) return p.abort == true and p.casterId == actor1.id end)
advance(0.3)
hrpOf(P1).CFrame = CFrame.new(70, Config.Arena.VoidY - 10, 0)
advance(0.3)
advance(2.5)
check("E6 컷씬 도중 시전자 사망: Cutscene abort 발행 · 예약 임팩트 판정 취소",
	fireCount("Cutscene", function(p) return p.abort == true and p.casterId == actor1.id end) == abortsBefore + 1
		and actor2.hp == hpBeforeAbort and actor1.pendingUlt == nil)
advance(3.0)

-- E6b: 그랩 컷씬 중 피격자 사망 → releaseCutscene 이 시전자 pendingUlt 를 비워 예약된 각성이 뒤늦게 켜지지 않는다
setup("elastic_brawler", 8)
resetActor(actor2)
actor1.ultGauge = 100
CombatService.ult(actor1)
local victimAbortsBefore = fireCount("Cutscene", function(p) return p.abort == true and p.casterId == actor1.id end)
local awakenFxBefore = fireCount("Fx", function(p) return p.kind == "awaken" and p.id == actor1.id end)
advance(0.3)
hrpOf(P2).CFrame = CFrame.new(70, Config.Arena.VoidY - 10, 0)
advance(0.3)
local pendingAfterAbort = actor1.pendingUlt
advance(2.5)
check("E6b 그랩 컷씬 중 피격자 사망: pendingUlt 취소 · 각성(awakenUntil/Fx) 안 켜짐",
	fireCount("Cutscene", function(p) return p.abort == true and p.casterId == actor1.id end) == victimAbortsBefore + 1
		and pendingAfterAbort == nil and actor1.awakenUntil == 0
		and fireCount("Fx", function(p) return p.kind == "awaken" and p.id == actor1.id end) == awakenFxBefore,
	string.format("pending=%s awaken=%s", tostring(pendingAfterAbort), tostring(actor1.awakenUntil)))
advance(3.0)

-- E7: HUD 스냅샷(5Hz State)
fightReset(actor1, actor2)
actor1.alive = true
place(P1, Vector3.new(0, 3, 0), Vector3.new(0, 3, 10))
G.FIRE_LOG = {}
advance(1.0)
local state = lastFire("State", function(p) return p.me ~= nil end)
local stateCount = fireCount("State")
check("E7 5Hz HUD 스냅샷: HP/궁/슬롯/쿨다운/KO/롤 타이머 포함",
	state ~= nil and state.me.hp ~= nil and state.me.ultGauge ~= nil and #state.me.slots == 3
		and #state.me.skillCd == 3 and state.me.ko ~= nil and state.rollIn ~= nil and state.mode == "ffa"
		and stateCount >= 8 and stateCount <= 12,
	string.format("states=%d", stateCount))

-- E8: 계측 4종
check("E8 텔레메트리 4종 기록(ffa_join / slot_roll / ult_cast / ko_event)",
	Telemetry.count("ffa_join") >= 3 and Telemetry.count("slot_roll") >= 1 and Telemetry.count("ult_cast") >= 1
		and Telemetry.count("ko_event") >= 1 and Telemetry.last("ffa_join").data.userId ~= nil
		and Telemetry.last("ko_event").data.victimId ~= nil)

-- E8b: ko_event 는 UserId 대신 비식별 별칭(A1, A2 ...)만 기록한다
do
local koAll = Telemetry.list("ko_event")
local koAnon = #koAll >= 1
for _, entry in ipairs(koAll) do
	for _, name in ipairs({ "killerId", "victimId" }) do
		local text = tostring(entry.data[name])
		if text ~= "none" and not text:match("^A%d+$") then
			koAnon = false
		end
		if name == "victimId" and not text:match("^A%d+$") then
			koAnon = false
		end
	end
end
local botActor = { id = "B:1", isBot = true }
local botAlias = Telemetry.anonId(botActor)
check("E8b ko_event killerId/victimId 에 UserId 없음(별칭 A<n> 또는 none) · 같은 actor 는 같은 별칭",
	koAnon and Telemetry.anonId(actor1) == Telemetry.anonId(actor1)
		and Telemetry.anonId(actor1) ~= Telemetry.anonId(actor2)
		and not tostring(Telemetry.anonId(actor1)):find("1001", 1, true),
	string.format("ko_events=%d", #koAll))
check("E8c anonId 방어: nil/{}/비테이블 → none · 봇 별칭 A<n>(P:/B: id 미노출) · 같은 봇 재호출 동일",
	Telemetry.anonId(nil) == "none" and Telemetry.anonId({}) == "none" and Telemetry.anonId("x") == "none"
		and botAlias:match("^A%d+$") ~= nil and Telemetry.anonId(botActor) == botAlias
		and not botAlias:find("B:", 1, true))
end

-- E9: Step 3 보존 모듈 + Net 원격
local preserved = { "MatchService", "CoinService", "EventService", "SpinService" }
local preservedOk, preservedDetail = true, ""
for _, name in ipairs(preserved) do
	local ok, module = pcall(require, ServerFolder[name])
	if not ok or type(module) ~= "table" then
		preservedOk = false
		preservedDetail = preservedDetail .. name .. " "
	end
end
local spinTableOk = pcall(require, RS.Shared.SpinTable)
local remotesFolder = RS:FindFirstChild("Remotes")
local allRemotes = true
for _, name in ipairs({ "Action", "State", "Spin", "Fx", "Announce", "Cutscene" }) do
	if not (remotesFolder and remotesFolder:FindFirstChild(name)) then
		allRemotes = false
	end
end
check("E9 Step 3 서바이벌 모듈 require 무손상 + 원격 이벤트 6종(Cutscene 포함)",
	preservedOk and spinTableOk and allRemotes and #Net.NAMES == 6, preservedDetail)

-- E10: 클라이언트 입력은 요청일 뿐 — 서버 검증 통과 못 하면 효과 없음
fightReset(actor1, actor2)
place(P1, Vector3.new(0, 3, 0), Vector3.new(0, 3, 10))
place(P2, Vector3.new(0, 3, 6), Vector3.new(0, 3, 0))
equip(actor1, "elastic_brawler")
G.SET_LOCAL_PLAYER(P1)
local hpBeforeRemote = actor2.hp
advance(0.1)
Net.get("Action"):FireServer("attack")
advance(0.1)
Net.get("Action"):FireServer("ult") -- 게이지 0: 서버가 거부
Net.get("Action"):FireServer("coins", 9999) -- 알 수 없는 동작: 무시
advance(0.1)
check("E10 Action 라우팅: attack 은 서버 판정으로 적중, 게이지 없는 ult/미정의 동작은 무효",
	actor2.hp == hpBeforeRemote - 5 and actor1.cutsceneUntil <= Roster.now())

------------------------------------------------------------------ F. 블라인드 리뷰 수정 회귀
G.SET_LOCAL_PLAYER(P1)
-- F1: 가드 스팸으로 퍼펙트 창을 유지할 수 없다
setup("elastic_brawler", 6)
CombatService.guard(actor2, true)
local firstStart = actor2.guardStart
advance(0.4)
local againOk = CombatService.guard(actor2, true)
local startKept = actor2.guardStart == firstStart
CombatService.attack(actor1)
local spamLoss = 100 - actor2.hp
check("F1 이미 가드 중 재입력은 guardStart 를 갱신하지 않음 → 0.25초 이후엔 퍼펙트 아님(5 → 1 경감)",
	againOk == true and startKept and spamLoss == 1 and actor1.stunUntil <= Roster.now(), string.format("loss=%d", spamLoss))
advance(0.6)

-- F2: 가드를 놓은 직후 재가드는 GuardCooldown 동안 서버가 거부
setup("elastic_brawler", 6)
CombatService.guard(actor2, true)
advance(0.1)
CombatService.guard(actor2, false)
local reOk, reReason = CombatService.guard(actor2, true)
advance(Config.Combat.GuardCooldown + 0.05)
local laterOk = CombatService.guard(actor2, true)
check("F2 가드 해제 직후 재가드 거부(cooldown) · GuardCooldown 이후 허용 · Config 값 존재",
	reOk == false and reReason == "cooldown" and laterOk == true and Config.Combat.GuardCooldown > 0.3)
advance(0.5)

-- F3: 그랩 컷씬 양방향 해제(시전자 사망 → 피격자 해제)
setup("elastic_brawler", 8)
hrpOf(P2).AssemblyLinearVelocity = Vector3.new(60, 0, 0)
hrpOf(P1).AssemblyLinearVelocity = Vector3.new(-40, 0, 0)
actor1.ultGauge = 100
CombatService.ult(actor1)
local frozen = hrpOf(P2).AssemblyLinearVelocity.Magnitude < 0.01 and hrpOf(P1).AssemblyLinearVelocity.Magnitude < 0.01
local linked = actor1.cutscenePartner == actor2 and actor2.cutscenePartner == actor1
advance(0.3)
local abortCount = fireCount("Cutscene", function(p) return p.abort == true end)
CombatService.ko(actor1, nil, "test")
local released = actor2.cutsceneUntil == 0 and actor2.invulnUntil <= Roster.now() and actor2.cutscenePartner == nil
local abortPayload = lastFire("Cutscene", function(p) return p.abort == true end)
check("F3 컷씬 진입 시 양쪽 속도 0 고정 + 파트너 양방향 연결",
	frozen and linked)
check("F4 시전자 사망: 그랩 피격자 cutsceneUntil/invulnUntil 즉시 해제 + abort(casterId=시전자, victimId=피격자)",
	released and fireCount("Cutscene", function(p) return p.abort == true end) == abortCount + 1
		and abortPayload.casterId == actor1.id and abortPayload.victimId == actor2.id)
advance(3.0)

-- F5: 그랩 피격자 사망 → 시전자 해제 + abort 가 시전자 id 로 발행
setup("elastic_brawler", 8)
actor1.ultGauge = 100
CombatService.ult(actor1)
advance(0.3)
CombatService.ko(actor2, nil, "test")
local casterFreed = actor1.cutsceneUntil == 0 and actor1.invulnUntil <= Roster.now()
local abort2 = lastFire("Cutscene", function(p) return p.abort == true end)
check("F5 피격자 사망: 시전자 컷씬/무적 해제 · abort.casterId 는 시전자 id(시전자 클라 카메라 복원)",
	casterFreed and abort2.casterId == actor1.id and abort2.victimId == actor2.id)
advance(3.0)

-- F6: 컷씬 중 퇴장 → 상대 해제 + abort
local P4 = G.ADD_PLAYER("Tester4", 1004)
advance(0.5)
local actor4 = Roster.actorForPlayer(P4)
setup("elastic_brawler", 8)
resetActor(actor4)
place(P4, Vector3.new(0, 3, -40), Vector3.new(0, 3, 0))
actor1.ultGauge = 100
CombatService.ult(actor1)
advance(0.2)
local abortsBeforeLeave = fireCount("Cutscene", function(p) return p.abort == true end)
G.REMOVE_PLAYER(P1)
local freedOnLeave = actor2.cutsceneUntil == 0
check("F6 시전자 컷씬 중 퇴장: 상대 즉시 해제 + abort 발행", freedOnLeave
	and fireCount("Cutscene", function(p) return p.abort == true end) == abortsBeforeLeave + 1)
G.REMOVE_PLAYER(P4)
Config.FFA.MinActors = 0
BotService.sync(1)
P1 = G.ADD_PLAYER("Tester1", 1001)
advance(0.5)
actor1 = Roster.actorForPlayer(P1)
G.SET_LOCAL_PLAYER(P1)
SlotService.nextRollAt = Roster.now() + 1e6
place(P1, Vector3.new(0, 3, 0), Vector3.new(0, 3, 10))

-- F7: Reset Character (Humanoid.Died) → KO 귀속
setup("elastic_brawler", 6)
actor2.lastHitBy = actor1.id
actor2.lastHitAt = Roster.now()
actor1.ko, actor1.streak = 0, 0
local humanoid2 = P2.Character:FindFirstChild("Humanoid")
humanoid2.Died:Fire()
check("F7 Humanoid.Died(Reset Character) 서버 훅: 최근 타격자에게 KO·스트릭 귀속, 사망자 streak 0",
	actor2.alive == false and actor1.ko == 1 and actor1.streak == 1 and actor2.streak == 0
		and Telemetry.last("ko_event").data.reason == "reset")
check("G3 Reset KO 는 서버 타이머가 되살리지 않음(respawnAt=huge) · Players.RespawnTime = Config.FFA.RespawnTime",
	actor2.respawnAt == math.huge and G.GAME.Players.RespawnTime == Config.FFA.RespawnTime)
G.RESPAWN_PLAYER(P2)
advance(0.4)
check("F8 새 캐릭터(리스폰) 시 lastHitBy 초기화", actor2.lastHitBy == nil and actor2.alive == true)
advance(1.5)

-- F9: swing / skill_cast 페이로드
setup("thunder_flash", 6)
CombatService.attack(actor1)
local swing = lastFire("Fx", function(p) return p.kind == "swing" end)
check("F9 swing Fx 에 direction 포함 · 베기형 키트는 swingStyle=slash",
	swing ~= nil and swing.direction ~= nil and swing.kitId == "thunder_flash"
		and KitTable.get("thunder_flash").swingStyle == "slash" and KitTable.get("saw_fiend").swingStyle == "slash"
		and KitTable.get("elastic_brawler").swingStyle == nil)
advance(1.0)
setup("nitro_striker", 22)
CombatService.skill(actor1)
local cast = lastFire("Fx", function(p) return p.kind == "skill_cast" end)
check("F10 skill_cast Fx 에 windup · 위치 · 방향 포함", cast ~= nil and cast.windup == 0.28 and cast.position ~= nil and cast.direction ~= nil)

-- F11: 선딜 중 스턴/컷씬이면 예약 스킬 취소
actor1.stunUntil = Roster.now() + 1.0
advance(0.6)
check("F11 선딜(0.28초) 중 스턴 걸리면 스킬 발동 취소(대상 피해 0 · castUntil 해제)",
	actor2.hp == 100 and actor1.castUntil <= Roster.now())
advance(1.5)

-- F12: 무적 대상이 선을 가려도 뒤의 적을 맞힘
local P5 = G.ADD_PLAYER("Tester5", 1005)
advance(0.5)
local actor5 = Roster.actorForPlayer(P5)
setup("elastic_brawler", 14)
resetActor(actor5)
place(P5, Vector3.new(0, 3, 6), Vector3.new(0, 3, 0))
actor5.invulnUntil = Roster.now() + 5
CombatService.skill(actor1)
advance(0.4)
check("F12 무적 대상이 앞을 가려도 firstHitProjectile 이 뒤의 적(14스터드)을 적중 18",
	100 - actor2.hp == 18 and actor5.hp == 100, string.format("hp=%d", actor2.hp))
G.REMOVE_PLAYER(P5)
BotService.sync(2)

-- F13: dash NaN 방어
setup("elastic_brawler", 6)
local nan = 0 / 0
CombatService.dash(actor1, { nan, 0, nan })
local v = hrpOf(P1).AssemblyLinearVelocity
check("F13 dash NaN 방향 입력이 NaN 속도로 들어가지 않음", v.X == v.X and v.Z == v.Z and v.Y == v.Y)
advance(3.0)

-- F14: KO 대기 중 30초 롤 → 예약 후 리스폰 시 적용
setup("elastic_brawler", 6)
CombatService.ko(actor2, nil, "test")
local before = table.concat(actor2.slots, ",")
SlotService.rng = scripted({ 0.99, 0.0, 0.99, 0.0, 0.99, 0.0 })
SlotService.globalRoll()
SlotService.rng = nil
local reserved = actor2.pendingRoll ~= nil and table.concat(actor2.slots, ",") == before
advance(Config.FFA.RespawnTime + 0.5)
check("F14 KO 대기 중 롤: 즉시 적용하지 않고 pendingRoll 예약 → 리스폰 후 반영",
	reserved and actor2.alive and actor2.pendingRoll == nil and actor2.slots[1] == "infinite_void")
SlotService.nextRollAt = Roster.now() + 1e6

-- F15: 희귀도 nil 이어도 상태 동기화 루프가 죽지 않음
actor1.slotRarities = {}
local okVisual = pcall(function()
	advance(0.5)
end)
check("F15 slotRarities 비어도(nil) FfaService 갱신 루프 예외 없음", okVisual)

-- F16: 톱날 원형 Cylinder, 다른 키트는 직육면체
setup("saw_fiend", 6)
advance(0.5)
local sawProp = P1.Character:FindFirstChild("SB_Prop")
local sawRound = sawProp ~= nil and sawProp.Shape == Enum.PartType.Cylinder
setup("elastic_brawler", 6)
advance(0.5)
local boxProp = P1.Character:FindFirstChild("SB_Prop")
check("F16 saw_fiend prop.round → SB_Prop Shape=Cylinder (다른 키트는 Cylinder 아님)",
	sawRound and (boxProp == nil or boxProp.Shape ~= Enum.PartType.Cylinder))

-- F17: 하드코딩 제거(밸런스 수치는 Config/KitTable 로)
local function readFile(path)
	local fh = io.open(path, "rb")
	if not fh then
		return ""
	end
	local text = fh:read("*a")
	fh:close()
	return text
end
local botSource = readFile("src/ServerScriptService/Server/BotService.lua")
local combatSource = readFile("src/ServerScriptService/Server/CombatService.lua")
check("F17 BotService 의 GuardChance 임의 배율(0.35) 제거 · CombatService 의 travel 0.30/가드 이속 0.6 하드코딩 제거",
	not string.find(botSource, "0.35", 1, true) and not string.find(combatSource, "local travel = 0.30", 1, true)
		and not string.find(combatSource, "speed * 0.6", 1, true)
		and Config.Combat.BlastTravel == 0.30 and Config.Combat.GuardWalkMul == 0.6 and Config.Bot.GuardChance == 0.20
		and Config.Fx.ImpactHold == 0.14 and Config.Fx.SpectatorRange == 80 and Config.Fx.SparkCap == 48)

;(function()
-- G1: 공격/스킬/대시로 가드를 풀어도 GuardCooldown 이 걸린다(퍼펙트 창 우회 차단)
setup("elastic_brawler", 6)
CombatService.guard(actor2, true)
advance(0.1)
CombatService.attack(actor2)
local bypassOk, bypassReason = CombatService.guard(actor2, true)
advance(Config.Combat.GuardCooldown + 0.05)
local afterOk = CombatService.guard(actor2, true)
check("G1 attack 으로 가드 해제 후 즉시 재가드 거부(cooldown) · 쿨다운 뒤 허용",
	bypassOk == false and bypassReason == "cooldown" and afterOk == true)
advance(0.6)
-- G1b: GuardMaxHold 자연 만료 뒤 즉시 재가드도 쿨다운
setup("elastic_brawler", 6)
CombatService.guard(actor2, true)
advance(Config.Combat.GuardMaxHold + 0.01)
local expireOk = CombatService.guard(actor2, true)
check("G1b GuardMaxHold 만료 직후 재가드는 쿨다운으로 거부", expireOk == false)
advance(0.6)

-- G4: onCharacterAdded 가 두 번 불려도 이름표(SB_Tag)는 하나만 남는다
setup("elastic_brawler", 6)
FfaService.onCharacterAdded(P2)
FfaService.onCharacterAdded(P2)
local tagCount = 0
for _, d in ipairs(P2.Character.HumanoidRootPart:GetChildren()) do
	if d.Name == "SB_Tag" then
		tagCount = tagCount + 1
	end
end
check("G4 onCharacterAdded 중복 호출에도 SB_Tag 1개만 존재", tagCount == 1, tostring(tagCount))

-- G2: 초과 봇 제거 시 컷씬 파트너 해제
setup("elastic_brawler", 6)
local oldMin = Config.FFA.MinActors
local extraBot = BotService.addBot()
extraBot.cutsceneUntil = Roster.now() + 2
extraBot.cutscenePartner = actor2
extraBot.cutsceneCasterId = extraBot.id
actor2.cutsceneUntil = Roster.now() + 2
actor2.cutscenePartner = extraBot
actor2.cutsceneCasterId = extraBot.id
local abortsBeforeBot = fireCount("Cutscene", function(p) return p.abort == true end)
BotService.removeBot(extraBot)
check("G2 컷씬 중 봇 제거: 상대 cutsceneUntil 즉시 해제 + abort 발행",
	actor2.cutsceneUntil == 0 and actor2.cutscenePartner == nil
		and fireCount("Cutscene", function(p) return p.abort == true end) == abortsBeforeBot + 1)
Config.FFA.MinActors = oldMin
end)()

-- H: 16~24인 서버 대응 ---------------------------------------------------------
;(function()
-- H1: 스폰 좌표 24개: 서로 충분히 떨어져 있고 담장·절벽에서 멀다
local minPair, farthestFromCenter = math.huge, 0
for i = 1, Config.Arena.SpawnPads do
	local a = ArenaBuilder.ffaPadPosition(i)
	farthestFromCenter = math.max(farthestFromCenter, Vector3.new(a.X, 0, a.Z).Magnitude)
	for j = i + 1, Config.Arena.SpawnPads do
		local b = ArenaBuilder.ffaPadPosition(j)
		minPair = math.min(minPair, Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude)
	end
end
check("H1 스폰 좌표 24개: 서로 20스터드 이상 · 담장에서 30 이상 안쪽(안쪽/바깥 링 분산)",
	Config.Arena.SpawnPads == 24 and minPair >= 20 and farthestFromCenter <= Config.Arena.FfaRadius - 30,
	string.format("minPair=%.1f far=%.1f", minPair, farthestFromCenter))

-- H2: farthestPad 는 다른 전투원과의 최소 거리를 최대화한다(20곳이 차 있으면 남은 4곳 중에서)
local taken = {}
for i = 1, 20 do
	taken[i] = ArenaBuilder.ffaPadPosition(i)
end
local pickIndex, _, pickScore = ArenaBuilder.farthestPad(taken)
local bestScore = -1
for i = 1, Config.Arena.SpawnPads do
	local pad = ArenaBuilder.ffaPadPosition(i)
	local nearest = math.huge
	for _, other in ipairs(taken) do
		nearest = math.min(nearest, Vector3.new(pad.X - other.X, 0, pad.Z - other.Z).Magnitude)
	end
	bestScore = math.max(bestScore, nearest)
end
check("H2 farthestPad: 점유된 20곳을 피해 최대 안전 거리 지점 선택(스폰킬 방지)",
	pickIndex >= 21 and near(pickScore, bestScore, 0.001) and pickScore > 20,
	string.format("pick=%d score=%.1f best=%.1f", pickIndex, pickScore, bestScore))

-- H3: 정원 24: 사람이 24명까지 차면 봇은 0, 25번째 사람은 거부된다
local humans = {}
for _, a in ipairs(Roster.all()) do
	if not a.isBot then
		table.insert(humans, a)
	end
end
local startHumans = #humans
local joined = {}
for i = 1, Config.FFA.MaxPlayers - startHumans do
	local p = G.ADD_PLAYER("Cap" .. i, 5000 + i)
	table.insert(joined, p)
	advance(0.2)
end
local function humanTotal()
	local n = 0
	for _, a in ipairs(Roster.all()) do
		if not a.isBot then
			n = n + 1
		end
	end
	return n
end
local fullHumans, fullBots, fullTotal = humanTotal(), countBots(), #Roster.all()
local overflow = G.ADD_PLAYER("Overflow", 5999)
advance(0.3)
check("H3 정원 24: 사람 24 · 봇 0 · 총원 24, 25번째 입장은 거부(Kick)·로스터 제외",
	fullHumans == 24 and fullBots == 0 and fullTotal == 24
		and Roster.actorForPlayer(overflow) == nil and overflow.KickMessage ~= nil and #Roster.all() == 24,
	string.format("humans=%d bots=%d total=%d kick=%s", fullHumans, fullBots, fullTotal, tostring(overflow.KickMessage)))
G.REMOVE_PLAYER(overflow)

-- H4: 24명이 전부 살아 있을 때 KO 된 한 명은 가장 먼 안전 지점에 리스폰한다
local victim = Roster.actorForPlayer(joined[#joined])
local others = {}
for _, a in ipairs(Roster.aliveActors()) do
	if a ~= victim then
		table.insert(others, Roster.position(a))
	end
end
CombatService.ko(victim, nil, "test")
advance(Config.FFA.RespawnTime + 0.4)
local vpos = Roster.position(victim)
local nearestOther, bestPad = math.huge, -1
for _, o in ipairs(others) do
	nearestOther = math.min(nearestOther, Vector3.new(vpos.X - o.X, 0, vpos.Z - o.Z).Magnitude)
end
for i = 1, Config.Arena.SpawnPads do
	local pad = ArenaBuilder.ffaPadPosition(i)
	local nearest = math.huge
	for _, o in ipairs(others) do
		nearest = math.min(nearest, Vector3.new(pad.X - o.X, 0, pad.Z - o.Z).Magnitude)
	end
	bestPad = math.max(bestPad, nearest)
end
check("H4 24인 리스폰: 살아 있는 나머지 23명과 가장 먼 지점(스폰킬 방지) · 패드 링 위",
	victim.alive and onPadRing(Vector3.new(vpos.X, 0, vpos.Z).Magnitude) and nearestOther >= bestPad - 0.6,
	string.format("alive=%s near=%.1f best=%.1f", tostring(victim.alive), nearestOther, bestPad))

-- H5: 순위표는 상위 5명 + 내 순위 요약(24명이어도 행 수 고정)
for i, a in ipairs(Roster.all()) do
	a.ko = i
	a.streak = 0
end
local lowest = Roster.all()[1]
local snap = Roster.ffaSnapshot(lowest.player)
local meInBoard = false
for _, row in ipairs(snap.board) do
	meInBoard = meInBoard or row.isMe
end
local top = snap.board[1]
check("H5 순위표 스냅샷: 상위 5행 · count 24 · 내 순위 24(밖) · 1위 KO 24",
	#snap.board == Config.FFA.BoardRows and snap.count == 24 and snap.me.rank == 24 and not meInBoard and top.ko == 24,
	string.format("rows=%d count=%d rank=%s", #snap.board, snap.count, tostring(snap.me and snap.me.rank)))
local ranking = Roster.ffaRanking()
local snapShared = Roster.ffaSnapshot(lowest.player, ranking)
check("H5b 미리 정렬한 순위를 넘기면 같은 스냅샷(정렬 1회 공유)", snapShared.me.rank == 24 and #snapShared.board == 5)

-- H6: 본인 머리 위 이름표/HP바는 본인에게만 숨긴다(봇·타인에게는 보임)
local humanTag = joined[1].Character and joined[1].Character:FindFirstChild("HumanoidRootPart")
local ownTag = humanTag and humanTag:FindFirstChild("SB_Tag")
check("H6 SB_Tag: 사람 이름표는 PlayerToHideFrom=본인", ownTag ~= nil and ownTag.PlayerToHideFrom == joined[1],
	tostring(ownTag and ownTag.PlayerToHideFrom))

-- 정리: 임시 입장자 제거
for _, p in ipairs(joined) do
	G.REMOVE_PLAYER(p)
end
advance(0.3)
end)()

------------------------------------------------------------------ I. Step 1.5 연출 페이로드 · 기상 대시 · 각성
-- 메인 청크의 지역 변수 200개 한도를 피하려고 함수로 감싼다
;(function()
	local function hitsOf(fn)
		local out = {}
		for _, entry in ipairs(G.FIRE_LOG or {}) do
			local p = entry.args[1]
			if entry.remote == "Fx" and p and p.kind == "hit" and fn(p) then
				table.insert(out, p)
			end
		end
		return out
	end
	local function comboHits(victimHp)
		fightReset(actor1, actor2)
		setSlots(actor1, "elastic_brawler", "nitro_striker", "thunder_flash")
		actor2.hp = victimHp or actor2.maxHp
		G.FIRE_LOG = {}
		for _ = 1, 4 do
			CombatService.attack(actor1)
			advance(0.35)
		end
		return hitsOf(function(p) return p.victim == actor2.id end)
	end

	-- I1: hit 페이로드 v=2 · hitIndex 1..4 · down 은 4타만 · HP 가 높으면 grab 없음
	place(P1, Vector3.new(0, 3, 0), Vector3.new(0, 3, 10))
	place(P2, Vector3.new(0, 3, 6), Vector3.new(0, 3, 0))
	local hits = comboHits()
	local seqOk = #hits == 4
	for i, p in ipairs(hits) do
		seqOk = seqOk and p.v == 2 and p.hitIndex == i and (p.down == (i == 4)) and p.grab == false and p.wallPin == false
	end
	check("I1 M1 4연타 hit 페이로드: v=2 · hitIndex 1~4 · down 은 4타만 · 만피 grab=false · 광장 중앙 wallPin=false", seqOk,
		#hits .. " hits")
	advance(1.0)

	-- I2: 4타가 대상 HP 를 25% 이하로 만들면 grab(피니셔) · KO 여도 grab · 1~3타는 hitIndex≠4 라 grab 없음
	place(P2, Vector3.new(0, 3, 6), Vector3.new(0, 3, 0))
	local healthy = comboHits(60) -- 60-26 = 34%
	check("I2 HP 60 → 4타 뒤 34%: grab=false", #healthy == 4 and healthy[4].grab == false)
	advance(1.0)
	place(P2, Vector3.new(0, 3, 6), Vector3.new(0, 3, 0))
	local weak = comboHits(46) -- 46-26 = 20%
	check("I2b HP 46 → 4타 뒤 20%: 4타만 grab=true(1~3타는 false)",
		#weak == 4 and weak[4].hitIndex == 4 and weak[4].grab == true and not weak[1].grab and not weak[2].grab and not weak[3].grab)
	advance(1.0)
	place(P2, Vector3.new(0, 3, 6), Vector3.new(0, 3, 0))
	local dying = comboHits(20) -- 3타째 이후 HP 4, 4타(10)로 KO
	local koHit = dying[#dying]
	check("I2c 4타로 KO 되는 타격도 grab=true(킬 확정 연출)", koHit ~= nil and koHit.hitIndex == 4 and koHit.grab == true and not actor2.alive)
	advance(Config.FFA.RespawnTime + 0.5)

	-- I3: 벽 핀: 담장 안쪽 6스터드 이내만 true · 절벽 개구부(담장 없음)는 false · 대미지 불변
	local R = Config.Arena.FfaRadius
	local function wallProbe(x, z)
		fightReset(actor1, actor2)
		setSlots(actor1, "elastic_brawler", "nitro_striker", "thunder_flash")
		place(P1, Vector3.new(x, 3, z - 6), Vector3.new(x, 3, z))
		place(P2, Vector3.new(x, 3, z), Vector3.new(x, 3, z - 6))
		G.FIRE_LOG = {}
		local before = actor2.hp
		CombatService.attack(actor1)
		local p = hitsOf(function(h) return h.victim == actor2.id end)[1]
		local lost = before - actor2.hp
		advance(1.2)
		return p, lost
	end
	local pinned, lostPinned = wallProbe(-(R - 4), 0)
	local openSide, lostOpen = wallProbe(0, 20)
	local gap, lostGap = wallProbe(0, R - 4) -- 각도 90° = CliffGaps[1] 중심
	check("I3 wallPin: 담장 4스터드 앞 true · 광장 안쪽 false · 절벽 개구부 false · 3곳 대미지 동일(연출 전용)",
		pinned and pinned.wallPin == true and openSide and openSide.wallPin == false and gap and gap.wallPin == false
			and lostPinned == lostOpen and lostOpen == lostGap and lostPinned == 5,
		string.format("%s/%s/%s lost=%s/%s/%s", tostring(pinned and pinned.wallPin), tostring(openSide and openSide.wallPin),
			tostring(gap and gap.wallPin), tostring(lostPinned), tostring(lostOpen), tostring(lostGap)))

	-- I4: 기상 대시 창 0.15~0.35초
	local function downVictim()
		fightReset(actor1, actor2)
		setSlots(actor2, "elastic_brawler", "nitro_striker", "thunder_flash")
		place(P1, Vector3.new(0, 3, 0), Vector3.new(0, 3, 10))
		place(P2, Vector3.new(0, 3, 6), Vector3.new(0, 3, 0))
		G.FIRE_LOG = {}
		CombatService.damage(actor1, actor2, 5, { kind = "m1", tier = "heavy", finisher = true, hitIndex = 4, down = true, knock = 10 })
		return Roster.now()
	end
	downVictim()
	advance(0.05)
	local tooEarly, earlyReason = CombatService.dash(actor2, { 0, 0, 1 })
	downVictim()
	advance(0.20)
	local stunBefore = actor2.stunUntil - Roster.now()
	local woke, wokeReason = CombatService.dash(actor2, { 0, 0, -1 })
	local stunAfter = actor2.stunUntil - Roster.now()
	local wakeFx = lastFire("Fx", function(p) return p.kind == "dash" and p.wake == true and p.id == actor2.id end)
	local invulnWake = actor2.invulnUntil - Roster.now()
	downVictim()
	advance(0.45)
	local tooLate, lateReason = CombatService.dash(actor2, { 0, 0, 1 })
	check("I4 기상 대시 창: 0.05초 거부(stun) · 0.20초 허용(다운 0.55→0.2초로 단축 · wake Fx · 무적 없음) · 0.45초 거부",
		tooEarly == false and earlyReason == "stun" and woke == true and wokeReason == nil
			and stunBefore > 0.3 and stunAfter <= Config.Combat.WakeDash.Recover + 0.01 and wakeFx ~= nil
			and invulnWake <= 0.01 and tooLate == false and lateReason == "stun",
		string.format("early=%s/%s woke=%s stun %.2f->%.2f invuln=%.2f late=%s/%s", tostring(tooEarly), tostring(earlyReason),
			tostring(woke), stunBefore, stunAfter, invulnWake, tostring(tooLate), tostring(lateReason)))

	-- I4b: 일반 스턴(1~3타)은 기상 대시 대상이 아니다 · 쿨다운 중이면 창 안에서도 거부
	fightReset(actor1, actor2)
	place(P2, Vector3.new(0, 3, 6), Vector3.new(0, 3, 0))
	CombatService.damage(actor1, actor2, 5, { kind = "m1", tier = "light", hitIndex = 1 })
	advance(0.2)
	local lightDash, lightReason = CombatService.dash(actor2, { 0, 0, 1 })
	downVictim()
	actor2.dashReadyAt = Roster.now() + 2
	advance(0.2)
	local cdDash, cdReason = CombatService.dash(actor2, { 0, 0, 1 })
	check("I4b 1~3타 경직은 기상 대시 불가(stun) · 대시 쿨다운 중이면 창 안에서도 cooldown",
		lightDash == false and lightReason == "stun" and cdDash == false and cdReason == "cooldown",
		tostring(lightReason) .. "/" .. tostring(cdReason))
	advance(1.0)

	-- I5: 궁 임팩트 뒤 각성: Fx awaken · 스냅샷 awaken 초 · KO 시 해제
	fightReset(actor1, actor2)
	setSlots(actor1, "elastic_brawler", "nitro_striker", "thunder_flash")
	place(P1, Vector3.new(0, 3, 0), Vector3.new(0, 3, 10))
	place(P2, Vector3.new(0, 3, 8), Vector3.new(0, 3, 0))
	actor1.ultGauge = 100
	G.FIRE_LOG = {}
	CombatService.ult(actor1)
	advance(1.0)
	local beforeAwake = Roster.ffaSnapshot(P1).me.awaken
	advance(1.0)
	local snapAwake = Roster.ffaSnapshot(P1).me
	local awakenFx = lastFire("Fx", function(p) return p.kind == "awaken" and p.id == actor1.id end)
	check("I5 궁 임팩트 뒤 각성: 임팩트 전 0 · 후 Config.Awaken.Duration 근처 · awaken Fx · 스냅샷 awakenKitId",
		beforeAwake == 0 and snapAwake.awaken > Config.Awaken.Duration - 1.5 and snapAwake.awaken <= Config.Awaken.Duration
			and awakenFx ~= nil and awakenFx.kitId == "elastic_brawler" and snapAwake.awakenKitId == "elastic_brawler",
		string.format("before=%.2f after=%.2f", beforeAwake, snapAwake.awaken))
	advance(Config.Awaken.Duration + 0.5)
	local expired = Roster.ffaSnapshot(P1).me.awaken
	actor1.awakenUntil = Roster.now() + 5
	CombatService.ko(actor1, actor2, "test")
	check("I5b 각성은 시간이 지나면 0 · KO 되면 즉시 해제", expired == 0 and actor1.awakenUntil == 0)
	advance(Config.FFA.RespawnTime + 0.5)

	-- I6: 각성 버프: 대미지 +15%(M1·스킬·궁 공통) · 걷기 속도 +12%(가드 배율과 곱) · 만료/KO/리셋 시 원래대로
	local function m1Loss(index)
		-- fightReset 은 각성도 해제하므로(reset 검사) 측정 중에는 직전 값을 되돌려 놓는다
		local keep = actor1.awakenUntil
		fightReset(actor1, actor2)
		actor1.awakenUntil = keep
		setSlots(actor1, "elastic_brawler", "nitro_striker", "thunder_flash")
		place(P1, Vector3.new(0, 3, 0), Vector3.new(0, 3, 10))
		place(P2, Vector3.new(0, 3, 6), Vector3.new(0, 3, 0))
		actor1.combo = index - 1
		actor1.comboAt = Roster.now()
		local before = actor2.hp
		CombatService.attack(actor1)
		local loss = before - actor2.hp
		advance(1.2)
		return loss
	end
	local walk = function(actor)
		local humanoid = actor.player.Character:FindFirstChild("Humanoid")
		return humanoid.WalkSpeed
	end
	local base1, base4 = m1Loss(1), m1Loss(4)
	actor1.awakenUntil = Roster.now() + 30
	local buff1, buff4 = m1Loss(1), m1Loss(4)
	actor1.awakenUntil = Roster.now() + 30
	setSlots(actor1, "elastic_brawler", "nitro_striker", "thunder_flash")
	place(P2, Vector3.new(0, 3, 12), Vector3.new(0, 3, 0))
	local hpBeforeSkill = actor2.hp
	CombatService.skill(actor1)
	advance(1.0)
	local skillBuffed = hpBeforeSkill - actor2.hp
	actor1.awakenUntil = 0
	fightReset(actor1, actor2)
	place(P2, Vector3.new(0, 3, 12), Vector3.new(0, 3, 0))
	actor1.skillReadyAt = { 0, 0, 0 }
	local hpBeforeBase = actor2.hp
	CombatService.skill(actor1)
	advance(1.0)
	local skillBase = hpBeforeBase - actor2.hp
	check("I6 각성 대미지 +15%: M1 1타 5→6 · 4타 10→12 · 스킬 18→21(반올림, 서버 계산)",
		base1 == 5 and buff1 == 6 and base4 == 10 and buff4 == 12 and skillBase == 18 and skillBuffed == 21,
		string.format("m1 %d/%d %d/%d skill %d/%d", base1, buff1, base4, buff4, skillBase, skillBuffed))

	fightReset(actor1, actor2)
	advance(0.3)
	local normalSpeed = walk(actor1)
	actor1.awakenUntil = Roster.now() + 5
	advance(0.3)
	local fastSpeed = walk(actor1)
	CombatService.guard(actor1, true)
	advance(0.3)
	local guardFast = walk(actor1)
	CombatService.guard(actor1, false)
	actor1.awakenUntil = Roster.now() + 0.4
	advance(1.0)
	local expiredSpeed = walk(actor1)
	check("I6b 각성 이동속도 +12%(16→17.92) · 가드 중 ×0.6 과 곱 · 만료되면 자동으로 16",
		near(normalSpeed, Config.Bot.WalkSpeed) and near(fastSpeed, Config.Bot.WalkSpeed * 1.12, 0.01)
			and near(guardFast, Config.Bot.WalkSpeed * 1.12 * Config.Combat.GuardWalkMul, 0.01) and near(expiredSpeed, Config.Bot.WalkSpeed),
		string.format("%.2f/%.2f/%.2f/%.2f", normalSpeed, fastSpeed, guardFast, expiredSpeed))

	-- 사망: 각성 해제 + 죽은 동안 버프 판정 false · 리셋: 해제
	fightReset(actor1, actor2)
	actor1.awakenUntil = Roster.now() + 30
	local alive = Roster.awakened(actor1)
	CombatService.ko(actor1, actor2, "test")
	local deadOff = not Roster.awakened(actor1) and actor1.awakenUntil == 0
	advance(Config.FFA.RespawnTime + 0.6)
	local respawnSpeed = walk(actor1)
	local respawnMul = Roster.awakenSpeedMul(actor1)
	actor2.awakenUntil = Roster.now() + 30
	CombatService.reset()
	check("I6c 각성 중 KO → 즉시 해제 · 리스폰 뒤 속도 16/배율 1 · CombatService.reset() 도 해제",
		alive and deadOff and near(respawnSpeed, Config.Bot.WalkSpeed) and respawnMul == 1 and actor2.awakenUntil == 0,
		string.format("speed=%.2f mul=%s", respawnSpeed, tostring(respawnMul)))

	-- 실전 경로: 궁 임팩트 → 각성 10초 동안 M1 +15% → 끝나면 원래 대미지
	fightReset(actor1, actor2)
	setSlots(actor1, "elastic_brawler", "nitro_striker", "thunder_flash")
	place(P1, Vector3.new(0, 3, 0), Vector3.new(0, 3, 10))
	place(P2, Vector3.new(0, 3, 8), Vector3.new(0, 3, 0))
	actor1.ultGauge = 100
	CombatService.ult(actor1)
	advance(KitTable.get("elastic_brawler").ult.duration + 0.5)
	local during = m1Loss(1)
	advance(Config.Awaken.Duration + 0.5)
	local after = m1Loss(1)
	check("I6d 궁 사용 → 각성 중 M1 6 · Config.Awaken.Duration 뒤 5로 복구", during == 6 and after == 5, during .. "/" .. after)
end)()

print("------------------------------------------------------------")
print(string.format("SLOTBRAWL V2 Step 1 sim: %d passed, %d failed", passed, failed))
if failed > 0 then
	error(string.format("%d checks failed", failed))
end
