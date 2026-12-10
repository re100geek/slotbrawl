--[[
	SLOTBRAWL · 아바타 봇 (V2 FFA)

	장난감 로봇을 폐기하고, 표준 로블록스 비율의 블록형 휴머노이드 더미(머리·몸통·양팔·양다리 6파트)로 만든다.
	서버가 위치를 직접 계산하는 앵커드 파트라 판정이 단순하고 모바일에서도 가볍다.
	인간이 MinActors 미만이면 부족한 인원만큼 백필하고, 인간이 늘면 초과 봇부터 퇴장한다.
	봇도 사람과 똑같이 SlotService 의 3슬롯과 CombatService 의 M1/스킬/궁(컷씬)/가드를 쓴다.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

local Roster = require(script.Parent:WaitForChild("Roster"))
local SlotService = require(script.Parent:WaitForChild("SlotService"))
local CombatService = require(script.Parent:WaitForChild("CombatService"))
local ArenaBuilder = require(script.Parent:WaitForChild("ArenaBuilder"))

local BotService = {}

BotService.root = nil

local SKIN = Color3.fromRGB(246, 212, 168)
local SHIRTS = {
	Color3.fromRGB(214, 96, 96),
	Color3.fromRGB(96, 150, 214),
	Color3.fromRGB(110, 184, 110),
	Color3.fromRGB(222, 170, 80),
	Color3.fromRGB(160, 120, 204),
	Color3.fromRGB(90, 188, 176),
	Color3.fromRGB(214, 120, 170),
}
local PANTS = Color3.fromRGB(58, 64, 86)

-- 서 있을 때 몸통 중심(= HumanoidRootPart 높이)이 바닥 위 3스터드
local STAND_HEIGHT = 3
local GRAVITY = 90

local function ensureRoot()
	if BotService.root and BotService.root.Parent then
		return BotService.root
	end
	local folder = workspace:FindFirstChild("SLOTBRAWL_Bots")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "SLOTBRAWL_Bots"
		folder.Parent = workspace
	end
	BotService.root = folder
	return folder
end

local function newPart(model, name, size, color)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.Material = Enum.Material.SmoothPlastic
	p.Color = color
	p.Size = size
	p.Parent = model
	return p
end

-- 6파트: Head / Torso / LeftArm / RightArm / LeftLeg / RightLeg (+ 이름표)
local function buildModel(actor, shirtIndex)
	local model = Instance.new("Model")
	model.Name = actor.name
	model.Parent = ensureRoot()
	local shirt = SHIRTS[(shirtIndex - 1) % #SHIRTS + 1]
	local parts = {
		Head = newPart(model, "Head", Vector3.new(2, 1, 1), SKIN),
		Torso = newPart(model, "Torso", Vector3.new(2, 2, 1), shirt),
		LeftArm = newPart(model, "LeftArm", Vector3.new(1, 2, 1), SKIN),
		RightArm = newPart(model, "RightArm", Vector3.new(1, 2, 1), SKIN),
		LeftLeg = newPart(model, "LeftLeg", Vector3.new(1, 2, 1), PANTS),
		RightLeg = newPart(model, "RightLeg", Vector3.new(1, 2, 1), PANTS),
	}
	actor.bot.model = model
	actor.bot.parts = parts
	actor.bot.shirtIndex = shirtIndex
	return model
end

local function flatLookToCenter(pos)
	local toCenter = Vector3.new(-pos.X, 0, -pos.Z)
	if toCenter.Magnitude < 0.01 then
		return Vector3.new(0, 0, 1)
	end
	return toCenter.Unit
end

local function botNameFor(index)
	local names = Config.Bot.Names
	return names[index] or string.format("Brawler_%02d", index)
end

local function usedIndexes()
	local used = {}
	for _, actor in ipairs(Roster.all()) do
		if actor.isBot and actor.botIndex then
			used[actor.botIndex] = true
		end
	end
	return used
end

local function botCount()
	local n = 0
	for _, actor in ipairs(Roster.all()) do
		if actor.isBot then
			n = n + 1
		end
	end
	return n
end

local function otherPositions(except)
	local out = {}
	for _, other in ipairs(Roster.aliveActors()) do
		if other ~= except then
			table.insert(out, Roster.position(other))
		end
	end
	return out
end

function BotService.addBot()
	local used = usedIndexes()
	local index = 1
	while used[index] do
		index = index + 1
	end
	local actor = Roster.addBot(botNameFor(index))
	actor.botIndex = index
	local _, pad = ArenaBuilder.farthestPad(otherPositions(actor))
	actor.bot.pos = Vector3.new(pad.X, Config.Arena.FloorY + STAND_HEIGHT, pad.Z)
	actor.bot.look = flatLookToCenter(actor.bot.pos)
	buildModel(actor, index)
	SlotService.onJoin(actor)
	actor.invulnUntil = Roster.now() + Config.FFA.SpawnProtection
	return actor
end

function BotService.removeBot(actor)
	-- 컷씬 도중 퇴장하면 상대 파트너와 양쪽 카메라를 즉시 푼다
	if actor.cutsceneUntil and actor.cutsceneUntil > Roster.now() then
		CombatService.releaseCutscene(actor)
	end
	if actor.bot and actor.bot.model then
		actor.bot.model:Destroy()
	end
	for i, id in ipairs(Roster.order) do
		if id == actor.id then
			table.remove(Roster.order, i)
			break
		end
	end
	Roster.actors[actor.id] = nil
end

-- 인간 수에 맞춰 봇을 채우거나 줄인다. 목표 총원 = Config.FFA.MinActors.
function BotService.sync(humanCount)
	-- 총원(사람+봇)은 MaxActors 를 넘지 않는다: 사람이 늘면 봇이 먼저 자리를 비운다
	local want = math.max(0, math.min(Config.FFA.MinActors, Config.FFA.MaxActors) - humanCount)
	while botCount() < want do
		BotService.addBot()
	end
	if botCount() > want then
		-- 번호가 큰 봇부터 퇴장(교전 중이 아닌 봇을 우선)
		local bots = {}
		for _, actor in ipairs(Roster.all()) do
			if actor.isBot then
				table.insert(bots, actor)
			end
		end
		table.sort(bots, function(a, b)
			return (a.botIndex or 0) > (b.botIndex or 0)
		end)
		for _, actor in ipairs(bots) do
			if botCount() <= want then
				break
			end
			BotService.removeBot(actor)
		end
	end
	return botCount()
end

----------------------------------------------------------------- AI
local function nearestEnemy(actor, pos)
	local best, bestDist = nil, math.huge
	for _, other in ipairs(Roster.aliveActors()) do
		if other ~= actor then
			local dist = Vector3.new(Roster.position(other).X - pos.X, 0, Roster.position(other).Z - pos.Z).Magnitude
			if dist < bestDist then
				best, bestDist = other, dist
			end
		end
	end
	return best, bestDist
end

-- 스킬이 준비된 슬롯이 있으면 그 슬롯으로 바꾼다(슬롯별 독립 쿨다운 활용)
local function pickSlot(actor)
	if SlotService.skillRemaining(actor, actor.activeSlot) <= 0 then
		return
	end
	for slot = 1, Config.SlotRoll.SlotCount do
		if SlotService.skillRemaining(actor, slot) <= 0 then
			SlotService.switchSlot(actor, slot)
			return
		end
	end
end

local function think(actor, now)
	local bot = actor.bot
	pickSlot(actor)
	local enemy, dist = nearestEnemy(actor, bot.pos)
	if not enemy then
		bot.targetId = nil
		return
	end
	bot.targetId = enemy.id
	local aim = Roster.position(enemy) - bot.pos
	aim = Vector3.new(aim.X, 0, aim.Z)
	if aim.Magnitude > 0.01 then
		bot.look = aim.Unit
	end

	local kit = SlotService.activeKit(actor)
	if not kit then
		return
	end

	if bot.guardUntil and now > bot.guardUntil then
		bot.guardUntil = nil
		CombatService.guard(actor, false)
	end

	if actor.ultGauge >= Config.Combat.UltGaugeMax and dist <= kit.ult.range and math.random() < Config.Bot.UltChance then
		CombatService.ult(actor)
		return
	end
	if dist <= kit.skill.range and SlotService.skillRemaining(actor) <= 0 and math.random() < Config.Bot.SkillChance then
		CombatService.skill(actor)
		return
	end
	if dist <= kit.m1.range * Config.Bot.AttackRangeMul then
		CombatService.attack(actor)
		if dist < Config.Bot.GuardRange and not bot.guardUntil and math.random() < Config.Bot.GuardChance then
			CombatService.guard(actor, true)
			bot.guardUntil = now + Config.Bot.GuardHold
		end
	end
end

local function move(actor, dt)
	local bot = actor.bot
	local now = Roster.now()
	local pos = bot.pos
	local R = Config.Arena.FfaRadius
	local floorTop = Config.Arena.FloorY + STAND_HEIGHT

	local locked = now < actor.stunUntil or now < actor.cutsceneUntil or now < actor.castUntil
	local step = Vector3.new(0, 0, 0)
	local moving = false
	if not locked and bot.targetId then
		local target = Roster.byId(bot.targetId)
		if target and target.alive then
			local delta = Roster.position(target) - pos
			delta = Vector3.new(delta.X, 0, delta.Z)
			local kit = SlotService.activeKit(actor)
			local keep = kit and kit.m1.range * Config.Bot.KeepRangeMul or 4
			if delta.Magnitude > keep then
				step = delta.Unit * Config.Bot.WalkSpeed * Roster.awakenSpeedMul(actor) * dt
				moving = true
			end
		end
	end

	local planar = Vector3.new(pos.X + step.X + bot.vel.X * dt, 0, pos.Z + step.Z + bot.vel.Z * dt)
	local x, z = planar.X, planar.Z
	local r = math.sqrt(x * x + z * z)
	local gap = ArenaBuilder.inCliffGap(x, z)
	if r > R - 2 and not gap then
		-- 담장에 튕김
		local k = (R - 2) / r
		x, z = x * k, z * k
		bot.vel = Vector3.new(0, 0, 0)
	elseif gap and moving and r > R - 6 then
		-- 스스로 절벽으로 걸어 나가지는 않는다(넉백으로만 떨어짐)
		local k = (R - 6) / r
		x, z = x * k, z * k
	end
	bot.vel = bot.vel * math.max(0, 1 - 6 * dt)

	local y = pos.Y
	local overFloor = math.sqrt(x * x + z * z) <= R
	bot.vy = (bot.vy or 0)
	if overFloor and y <= floorTop + 0.05 and bot.vy <= 0 then
		y = floorTop
		bot.vy = 0
	else
		bot.vy = bot.vy - GRAVITY * dt
		y = y + bot.vy * dt
		if overFloor and y < floorTop then
			y = floorTop
			bot.vy = 0
		end
	end
	bot.pos = Vector3.new(x, y, z)

	if bot.parts then
		local look = bot.look
		if look.Magnitude < 0.05 then
			look = Vector3.new(0, 0, 1)
		end
		local base = CFrame.new(bot.pos, bot.pos + look)
		local swing = moving and math.sin(now * 10) * 0.5 or 0
		local function place(name, offset, angle)
			local part = bot.parts[name]
			if part and part.Parent then
				local cf = base * CFrame.new(offset)
				if angle and angle ~= 0 then
					cf = cf * CFrame.Angles(angle, 0, 0)
				end
				part.CFrame = cf
			end
		end
		place("Head", Vector3.new(0, 1.5, 0), 0)
		place("Torso", Vector3.new(0, 0, 0), 0)
		place("LeftArm", Vector3.new(-1.5, 0, 0), -swing)
		place("RightArm", Vector3.new(1.5, 0, 0), swing)
		place("LeftLeg", Vector3.new(-0.5, -2, 0), swing)
		place("RightLeg", Vector3.new(0.5, -2, 0), -swing)
	end
end

function BotService.update(dt, active)
	local now = Roster.now()
	for _, actor in ipairs(Roster.all()) do
		if actor.isBot and actor.alive then
			actor.bot.nextThink = actor.bot.nextThink or 0
			if active ~= false then
				if now >= actor.bot.nextThink then
					actor.bot.nextThink = now + Config.Bot.ThinkInterval
					think(actor, now)
				end
				move(actor, dt)
			else
				move(actor, 0)
			end
		end
	end
end

-- KO 된 봇은 모델을 숨기고, 리스폰 때 다시 보이게 한다
function BotService.setActorVisible(actor, visible)
	if actor.bot and actor.bot.model then
		actor.bot.model.Parent = visible and ensureRoot() or nil
	end
end

function BotService.setVisible(visible)
	for _, actor in ipairs(Roster.all()) do
		if actor.isBot then
			BotService.setActorVisible(actor, visible)
		end
	end
end

function BotService.respawn(actor, position)
	actor.bot.pos = Vector3.new(position.X, Config.Arena.FloorY + STAND_HEIGHT, position.Z)
	actor.bot.vel = Vector3.new(0, 0, 0)
	actor.bot.vy = 0
	actor.bot.look = flatLookToCenter(actor.bot.pos)
	actor.bot.targetId = nil
	actor.bot.guardUntil = nil
end

-- 서바이벌(Step 3) 호환용: 봇을 모두 지우고 count 명을 새로 채운다
function BotService.spawnBots(count)
	for _, actor in ipairs(Roster.all()) do
		if actor.isBot then
			BotService.removeBot(actor)
		end
	end
	for _ = 1, math.min(count or 0, Config.Match.MaxActors) do
		BotService.addBot()
	end
	return botCount()
end

function BotService.reset()
	for _, actor in ipairs(Roster.all()) do
		if actor.isBot then
			BotService.respawn(actor, actor.bot.pos)
		end
	end
end

return BotService
