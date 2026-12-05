--[[
	SLOTBRAWL · 봇 (기획안 9장 "봇 AI 최소 사양")

	가장 가까운 코인 → 코인 많은 적 추격 → 확률적 가드 → 게이지 차면 스핀.
	프로토타입에서는 휴머노이드 리그 대신 앵커드 파트 + 빌보드로 표현한다
	(서버가 위치를 직접 계산 → 판정이 단순하고 모바일에서도 가볍다).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

local Roster = require(script.Parent:WaitForChild("Roster"))
local CombatService = require(script.Parent:WaitForChild("CombatService"))
local CoinService = require(script.Parent:WaitForChild("CoinService"))
local SpinService = require(script.Parent:WaitForChild("SpinService"))
local ArenaBuilder = require(script.Parent:WaitForChild("ArenaBuilder"))

local BotService = {}

BotService.root = nil

local BOT_COLORS = {
	Color3.fromRGB(255, 128, 128),
	Color3.fromRGB(128, 200, 255),
	Color3.fromRGB(180, 255, 150),
	Color3.fromRGB(255, 200, 120),
	Color3.fromRGB(220, 160, 255),
	Color3.fromRGB(120, 240, 220),
	Color3.fromRGB(255, 160, 210),
}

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

local function buildModel(actor, index)
	local model = Instance.new("Model")
	model.Name = "Bot_" .. actor.name
	model.Parent = ensureRoot()

	local body = Instance.new("Part")
	body.Name = "Body"
	body.Anchored = true
	body.CanCollide = false
	body.CanQuery = false
	body.Material = Enum.Material.SmoothPlastic
	body.Color = BOT_COLORS[(index - 1) % #BOT_COLORS + 1]
	body.Size = Vector3.new(3, 3.6, 2)
	body.CFrame = CFrame.new(actor.bot.pos)
	body.Parent = model

	local visor = Instance.new("Part")
	visor.Name = "Visor"
	visor.Anchored = true
	visor.CanCollide = false
	visor.CanQuery = false
	visor.Material = Enum.Material.Neon
	visor.Color = Color3.fromRGB(24, 28, 36)
	visor.Size = Vector3.new(2.2, 0.7, 0.2)
	visor.CFrame = CFrame.new(actor.bot.pos + Vector3.new(0, 0.4, -1.05))
	visor.Parent = model

	local tag = Instance.new("BillboardGui")
	tag.Name = "Tag"
	tag.Size = UDim2.fromOffset(150, 44)
	tag.StudsOffset = Vector3.new(0, 3.2, 0)
	tag.AlwaysOnTop = true
	tag.Parent = body

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextStrokeTransparency = 0.4
	label.TextScaled = true
	label.Text = actor.name
	label.Parent = tag

	actor.bot.model = model
	actor.bot.body = body
	actor.bot.visor = visor
	actor.bot.label = label
end

function BotService.spawnBots(count)
	Roster.clearBots()
	local total = math.min(count or Config.Bot.Count, Config.Match.MaxActors)
	for i = 1, total do
		local name = Config.Bot.Names[(i - 1) % #Config.Bot.Names + 1]
		local actor = Roster.addBot(name .. " (BOT)")
		actor.bot.look = Vector3.new(0, 0, 1)
		actor.bot.pos = ArenaBuilder.spawnPosition(i + 1) + Vector3.new(0, -2.2, 0)
		buildModel(actor, i)
	end
	return total
end

local function nearestCoin(pos)
	local best, bestDist = nil, math.huge
	for _, entry in ipairs(CoinService.coins) do
		local dist = (entry.base - pos).Magnitude
		if dist < bestDist then
			best, bestDist = entry, dist
		end
	end
	return best, bestDist
end

local function nearestEnemy(actor, pos)
	local best, bestDist = nil, math.huge
	for _, other in ipairs(Roster.aliveActors()) do
		if other ~= actor then
			local dist = (Roster.position(other) - pos).Magnitude
			if dist < bestDist then
				best, bestDist = other, dist
			end
		end
	end
	return best, bestDist
end

local function think(actor, now)
	local bot = actor.bot
	local pos = bot.pos

	if SpinService.ready(actor) and actor.gauge >= Config.Bot.SpinAtGauge then
		SpinService.spin(actor)
	end

	local coin, coinDist = nearestCoin(pos)
	local enemy, enemyDist = nearestEnemy(actor, pos)
	local chaseEnemy = enemy and enemyDist and enemyDist < 14 and (coinDist or 99) > 7

	if chaseEnemy then
		bot.targetId = enemy.id
		local aim = (Roster.position(enemy) - pos)
		if aim.Magnitude > 0.01 then
			bot.look = aim.Unit
		end
		if enemyDist <= Config.Bot.AttackRange and now >= bot.nextAttack then
			bot.nextAttack = now + Config.Bot.AttackCooldown
			CombatService.attack(actor)
		end
		if enemyDist < 9 and math.random() < Config.Bot.GuardChance * 0.35 then
			CombatService.guard(actor, true)
			bot.guardUntil = now + 0.45
		end
	elseif coin then
		bot.targetId = nil
		local aim = (coin.base - pos)
		if aim.Magnitude > 0.01 then
			bot.look = aim.Unit
		end
	else
		bot.targetId = nil
	end

	if bot.guardUntil and now > bot.guardUntil then
		bot.guardUntil = nil
		CombatService.guard(actor, false)
	end
end

local function move(actor, dt)
	local bot = actor.bot
	local pos = bot.pos
	local speed = Config.Bot.Speed * (1 + Roster.effective(actor).speed)
	local step = Vector3.new(0, 0, 0)

	if bot.targetId then
		local target = Roster.byId(bot.targetId)
		if target and target.alive then
			local delta = Roster.position(target) - pos
			if delta.Magnitude > 3.2 then
				step = delta.Unit * speed * dt
			end
		end
	elseif bot.look and bot.look.Magnitude > 0.05 then
		step = bot.look * speed * dt
	end

	pos = pos + step + bot.vel * dt
	bot.vel = bot.vel * math.max(0, 1 - 6 * dt)

	local limit = math.max(6, ArenaBuilder.radius - 2)
	local flat = Vector3.new(pos.X, 0, pos.Z)
	if flat.Magnitude > limit then
		flat = flat.Unit * limit
		pos = Vector3.new(flat.X, pos.Y, flat.Z)
	end
	if pos.Y < Config.Arena.FloorY - 2 then
		pos = Vector3.new(pos.X, Config.Arena.FloorY + 1.6, pos.Z)
		bot.vel = Vector3.new(0, 0, 0)
	end
	bot.pos = pos

	if bot.body and bot.body.Parent then
		bot.body.CFrame = CFrame.new(pos)
		if bot.visor and bot.visor.Parent then
			local look = bot.look.Magnitude > 0.05 and bot.look.Unit or Vector3.new(0, 0, 1)
			bot.visor.CFrame = CFrame.new(pos + look * 1.05 + Vector3.new(0, 0.45, 0), pos + look * 4 + Vector3.new(0, 0.45, 0))
		end
	end
	if bot.label and bot.label.Parent then
		bot.label.Text = string.format("%s  %d", actor.name, actor.coin)
	end
end

function BotService.update(dt, active)
	local now = Roster.now()
	for _, actor in ipairs(Roster.all()) do
		if actor.isBot and actor.alive then
			actor.bot.nextThink = actor.bot.nextThink or 0
			if active then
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

function BotService.setVisible(visible)
	for _, actor in ipairs(Roster.all()) do
		if actor.isBot and actor.bot and actor.bot.model then
			actor.bot.model.Parent = visible and ensureRoot() or nil
		end
	end
end

function BotService.reset()
	for _, actor in ipairs(Roster.all()) do
		if actor.isBot then
			actor.bot.pos = Vector3.new(0, Config.Arena.FloorY + 1.6, 0)
			actor.bot.vel = Vector3.new(0, 0, 0)
			actor.bot.targetId = nil
			actor.bot.guardUntil = nil
		end
	end
end

return BotService
