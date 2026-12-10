--[[
	SLOTBRAWL · 자유 난전(FFA) 서비스 (V2)

	접속 즉시 참전: 로비 카운트다운 없이 안전 패드에 본인 아바타로 스폰하고 초기 3슬롯을 지급한다.
	KO 보상(KO/스트릭/HP 회복/궁 게이지), 2.5초 뒤 가장 먼 패드 리스폰, 5Hz HUD 스냅샷,
	아바타 위에 붙이는 최소 장식(발밑 희귀도 링 · HP 이름표 · 키트 소품)만 담당한다.
	본인 아바타의 신체/의상/액세서리는 지우거나 교체하지 않는다.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local KitTable = require(Shared:WaitForChild("KitTable"))

local Roster = require(script.Parent:WaitForChild("Roster"))
local ArenaBuilder = require(script.Parent:WaitForChild("ArenaBuilder"))
local Net = require(script.Parent:WaitForChild("Net"))
local Telemetry = require(script.Parent:WaitForChild("Telemetry"))
local SlotService = require(script.Parent:WaitForChild("SlotService"))
local CombatService = require(script.Parent:WaitForChild("CombatService"))
local BotService = require(script.Parent:WaitForChild("BotService"))

local FfaService = {}

local hudTimer = 0

local function humanCount()
	local n = 0
	for _, actor in ipairs(Roster.all()) do
		if not actor.isBot then
			n = n + 1
		end
	end
	return n
end

local function hrpOf(actor)
	local character = actor.player and actor.player.Character
	return character and character:FindFirstChild("HumanoidRootPart"), character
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

-- 다른 전투원들과 가장 먼 패드에 세운다(사람/봇 공용)
local function placeAtFarthestPad(actor)
	local _, pad = ArenaBuilder.farthestPad(otherPositions(actor))
	if actor.isBot then
		BotService.respawn(actor, pad)
		return
	end
	local hrp = hrpOf(actor)
	if hrp then
		pcall(function()
			hrp.CFrame = CFrame.new(pad, Vector3.new(0, pad.Y, 0))
			hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
		end)
	end
end

----------------------------------------------------------------- 장식(최소)
-- 로블록스 기본 이름표·체력바는 우리 태그와 겹쳐 글자가 뭉개진다(실화면 결함 5).
-- 캐릭터 머리 위에는 우리 SB_Tag 하나만 남긴다.
local function quietHumanoid(character)
	if not character then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid") or character:FindFirstChild("Humanoid")
	if not humanoid then
		return
	end
	pcall(function()
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		humanoid.NameDisplayDistance = 0
		humanoid.HealthDisplayDistance = 0
	end)
end

local function ensureTag(actor)
	local refs = actor.tagRefs
	if refs and refs.gui and refs.gui.Parent then
		return refs
	end
	local adornee
	if actor.isBot then
		adornee = actor.bot and actor.bot.parts and actor.bot.parts.Head
	else
		adornee = hrpOf(actor)
	end
	if not adornee then
		return nil
	end
	-- onCharacterAdded 가 연달아 불려도 이름표가 겹쳐 쌓이지 않게, 남아 있는 이전 이름표는 지우고 새로 만든다
	for _, old in ipairs(adornee:GetChildren()) do
		if old.Name == "SB_Tag" then
			old:Destroy()
		end
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "SB_Tag"
	gui.Size = UDim2.fromOffset(120, 34)
	gui.StudsOffset = Vector3.new(0, actor.isBot and 2.3 or 3.2, 0)
	-- 벽 뒤에서는 가려지게(AlwaysOnTop=false) 두고, 멀리서는 자동으로 숨긴다
	gui.AlwaysOnTop = false
	pcall(function()
		gui.MaxDistance = 140
		gui.LightInfluence = 0
	end)
	-- 본인 머리 위에는 이름/HP바를 띄우지 않는다(HUD 에 이미 있고 카메라를 가린다). 상대에게만 보인다.
	if actor.player then
		pcall(function()
			gui.PlayerToHideFrom = actor.player
		end)
	end
	gui.Parent = adornee

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "Name"
	nameLabel.Size = UDim2.new(1, 0, 0, 15)
	nameLabel.Position = UDim2.fromOffset(0, 0)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.TextSize = 12
	nameLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	nameLabel.TextStrokeTransparency = 0.25
	nameLabel.TextStrokeColor3 = Color3.fromRGB(12, 14, 20)
	nameLabel.Text = actor.name
	nameLabel.Parent = gui

	local back = Instance.new("Frame")
	back.Name = "HpBack"
	back.AnchorPoint = Vector2.new(0.5, 0)
	back.Position = UDim2.new(0.5, 0, 0, 16)
	back.Size = UDim2.fromOffset(84, 7)
	back.BackgroundColor3 = Color3.fromRGB(16, 18, 26)
	back.BorderSizePixel = 0
	back.Parent = gui
	pcall(function()
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(1, 0)
		c.Parent = back
		local s = Instance.new("UIStroke")
		s.Thickness = 1
		s.Color = Color3.fromRGB(10, 12, 18)
		s.Transparency = 0.35
		s.Parent = back
	end)

	local fill = Instance.new("Frame")
	fill.Name = "HpFill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(96, 220, 120)
	fill.BorderSizePixel = 0
	fill.Parent = back
	pcall(function()
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(1, 0)
		c.Parent = fill
	end)

	-- 가드 중 표시(파란 테) : 피격 경감 상태를 이름표에서 바로 읽는다
	local guard = Instance.new("Frame")
	guard.Name = "Guard"
	guard.AnchorPoint = Vector2.new(0.5, 0)
	guard.Position = UDim2.new(0.5, 0, 0, 25)
	guard.Size = UDim2.fromOffset(84, 3)
	guard.BackgroundColor3 = Color3.fromRGB(88, 176, 255)
	guard.BackgroundTransparency = 0.2
	guard.BorderSizePixel = 0
	guard.Visible = false
	guard.Parent = gui

	local badge = Instance.new("TextLabel")
	badge.Name = "Badge"
	badge.AnchorPoint = Vector2.new(0.5, 0)
	badge.Position = UDim2.new(0.5, 0, 0, 25)
	badge.Size = UDim2.fromOffset(110, 10)
	badge.BackgroundTransparency = 1
	badge.Font = Enum.Font.GothamBold
	badge.TextSize = 9
	badge.TextColor3 = Color3.fromRGB(255, 255, 255)
	badge.TextStrokeTransparency = 0.35
	badge.TextStrokeColor3 = Color3.fromRGB(12, 14, 20)
	badge.Text = ""
	badge.Parent = gui

	refs = { gui = gui, name = nameLabel, fill = fill, badge = badge, guard = guard }
	actor.tagRefs = refs
	return refs
end

local function ensureRing(actor)
	if actor.isBot then
		return nil
	end
	local hrp, character = hrpOf(actor)
	if not hrp or not character then
		return nil
	end
	local ring = character:FindFirstChild("SB_Ring")
	if ring then
		return ring
	end
	ring = Instance.new("Part")
	ring.Name = "SB_Ring"
	ring.Shape = Enum.PartType.Cylinder
	ring.Material = Enum.Material.Neon
	ring.Transparency = 0.45
	ring.CanCollide = false
	ring.CanQuery = false
	ring.Massless = true
	ring.Size = Vector3.new(0.2, 5.4, 5.4)
	pcall(function()
		ring.CFrame = hrp.CFrame * CFrame.new(0, -2.9, 0) * CFrame.Angles(0, 0, math.rad(90))
	end)
	ring.Parent = character
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = hrp
	weld.Part1 = ring
	weld.Parent = ring
	return ring
end

-- 활성 키트 소품(검/톱날). 슬롯 전환·롤·사망 때 바로 정리한다.
local function syncProp(actor)
	if actor.isBot then
		return
	end
	local hrp, character = hrpOf(actor)
	if not hrp or not character then
		return
	end
	local kit = actor.alive and SlotService.activeKit(actor) or nil
	local want = kit and kit.prop or nil
	local existing = character:FindFirstChild("SB_Prop")
	if existing and (not want or existing:GetAttribute("kit") ~= kit.id) then
		existing:Destroy()
		existing = nil
	end
	if want and not existing then
		local grip = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm") or hrp
		local prop = Instance.new("Part")
		prop.Name = "SB_Prop"
		prop.Material = Enum.Material.Neon
		prop.Color = want.color
		prop.Size = Vector3.new(want.size[1], want.size[2], want.size[3])
		local rotation = CFrame.new()
		if want.round then
			-- 톱날: 원형 Cylinder(축이 X 라서 두께를 X 로, 원반 면이 Z 를 보게 90도 돌려 붙인다)
			pcall(function()
				prop.Shape = Enum.PartType.Cylinder
				prop.Size = Vector3.new(want.size[3], want.size[1], want.size[2])
				rotation = CFrame.Angles(0, math.rad(90), 0)
			end)
		end
		prop.CanCollide = false
		prop.CanQuery = false
		prop.Massless = true
		prop:SetAttribute("kit", kit.id)
		pcall(function()
			prop.CFrame = grip.CFrame * CFrame.new(0, -0.4, -1.8) * rotation
		end)
		prop.Parent = character
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = grip
		weld.Part1 = prop
		weld.Parent = prop
	end
end

local function syncVisuals(actor)
	local kit = SlotService.activeKit(actor)
	local rarityId = SlotService.activeRarity(actor)
	local color = KitTable.rarityColor(rarityId)

	local tag = ensureTag(actor)
	if tag then
		tag.name.Text = actor.name
		local ratio = math.clamp(actor.hp / actor.maxHp, 0, 1)
		tag.fill.Size = UDim2.fromScale(ratio, 1)
		tag.fill.BackgroundColor3 = ratio > 0.5 and Color3.fromRGB(96, 220, 120)
			or (ratio > 0.25 and Color3.fromRGB(255, 200, 84) or Color3.fromRGB(236, 78, 92))
		local guarding = (actor.guardUntil or 0) > Roster.now()
		if tag.guard then
			tag.guard.Visible = guarding
		end
		local rarityInfo = KitTable.Rarities[rarityId or (kit and kit.rarity)]
		tag.badge.Text = (kit and rarityInfo) and string.format("%s", kit.short) or ""
		tag.badge.TextColor3 = color
	end

	local ring = ensureRing(actor)
	if ring then
		ring.Color = color
	end

	if not actor.isBot then
		local _, character = hrpOf(actor)
		local humanoid = character and character:FindFirstChild("Humanoid")
		if humanoid then
			pcall(function()
				humanoid.MaxHealth = actor.maxHp
				humanoid.Health = math.max(1, actor.hp)
			end)
		end
		syncProp(actor)
	end
end

----------------------------------------------------------------- KO / 리스폰
local function freezeHuman(actor, reason)
	local hrp, character = hrpOf(actor)
	if not hrp then
		return
	end
	local humanoid = character and character:FindFirstChild("Humanoid")
	pcall(function()
		if reason == "void" or hrp.Position.Y < Config.Arena.FloorY - 4 then
			hrp.CFrame = CFrame.new(ArenaBuilder.koSpot())
		end
		hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
		hrp.Anchored = true
		if humanoid then
			humanoid.PlatformStand = true
		end
	end)
	local prop = character and character:FindFirstChild("SB_Prop")
	if prop then
		prop:Destroy()
	end
end

local function onKo(victim, killer, reason)
	victim.streak = 0
	if killer and killer ~= victim and killer.alive then
		killer.ko = killer.ko + 1
		killer.streak = killer.streak + 1
		killer.hp = math.min(killer.maxHp, killer.hp + Config.FFA.KoHeal)
		CombatService.addUlt(killer, Config.FFA.KoUltCharge)
		if killer.player then
			Net.fire(killer.player, "Announce", {
				kind = "ko_feed",
				text = string.format("KO  %s", victim.name),
				streak = killer.streak,
			})
		end
	end
	local kit = killer and SlotService.activeKit(killer) or nil
	Telemetry.record("ko_event", {
		killerId = killer and killer.player and killer.player.UserId or 0,
		victimId = victim.player and victim.player.UserId or 0,
		kitId = kit and kit.id or "none",
		streak = killer and killer.streak or 0,
		reason = reason,
	}, (killer and killer.player) or victim.player)

	if victim.isBot then
		BotService.setActorVisible(victim, false)
	else
		freezeHuman(victim, reason)
	end
end

local function respawn(actor)
	local now = Roster.now()
	actor.alive = true
	actor.hp = actor.maxHp
	actor.stunUntil = 0
	actor.guardUntil = 0
	actor.castUntil = 0
	actor.cutsceneUntil = 0
	actor.combo = 0
	actor.lastHitBy = nil
	actor.lastHitAt = 0
	actor.cutscenePartner = nil
	actor.cutsceneCasterId = nil
	actor.invulnUntil = now + Config.FFA.SpawnProtection
	if actor.isBot then
		BotService.setActorVisible(actor, true)
	else
		local hrp, character = hrpOf(actor)
		quietHumanoid(character)
		local humanoid = character and character:FindFirstChild("Humanoid")
		pcall(function()
			if hrp then
				hrp.Anchored = false
			end
			if humanoid then
				humanoid.PlatformStand = false
			end
		end)
	end
	placeAtFarthestPad(actor)
end

----------------------------------------------------------------- 진입점
function FfaService.start()
	SlotService.start()
	CombatService.onKo = onKo
	BotService.sync(humanCount())
end

function FfaService.onPlayerAdded(player)
	-- 정원 초과(사람 MaxPlayers 명)는 입장 거부. 봇은 항상 사람에게 자리를 비켜 준다(BotService.sync).
	if not Roster.actorForPlayer(player) and humanCount() >= Config.FFA.MaxPlayers then
		pcall(function()
			player:Kick("Server is full")
		end)
		return nil
	end
	local actor = Roster.addPlayer(player)
	if #actor.slots == 0 then
		SlotService.onJoin(actor)
		Telemetry.record("ffa_join", {
			userId = player.UserId,
			initialKits = table.concat(actor.slots, ","),
		}, player)
	end
	BotService.sync(humanCount())
	return actor
end

function FfaService.onPlayerRemoving(player)
	local leaving = Roster.actorForPlayer(player)
	if leaving and leaving.cutsceneUntil > Roster.now() then
		-- 컷씬 중 퇴장: 상대 파트너를 풀고 양쪽 카메라를 되돌린다
		CombatService.releaseCutscene(leaving)
	end
	if leaving and leaving.diedConn then
		pcall(function()
			leaving.diedConn:Disconnect()
		end)
		leaving.diedConn = nil
	end
	local actor = Roster.removePlayer(player)
	BotService.sync(humanCount())
	return actor
end

-- 캐릭터가 생길 때마다(첫 스폰/리셋): 본인 아바타 그대로 안전 패드에 세우고 스폰 무적을 준다.
function FfaService.onCharacterAdded(player)
	local actor = Roster.actorForPlayer(player)
	if not actor then
		return
	end
	actor.alive = true
	actor.hp = actor.maxHp
	actor.stunUntil = 0
	actor.guardUntil = 0
	actor.castUntil = 0
	actor.cutsceneUntil = 0
	actor.combo = 0
	actor.lastHitBy = nil
	actor.lastHitAt = 0
	actor.cutscenePartner = nil
	actor.cutsceneCasterId = nil
	actor.invulnUntil = Roster.now() + Config.FFA.SpawnProtection
	actor.tagRefs = nil
	placeAtFarthestPad(actor)
	syncVisuals(actor)

	-- Reset Character(컴뱃 로깅) 방지: 서버가 Humanoid.Died 를 직접 듣고 KO 로 귀속한다
	if actor.diedConn then
		pcall(function()
			actor.diedConn:Disconnect()
		end)
		actor.diedConn = nil
	end
	local character = player.Character
	quietHumanoid(character)
	local humanoid = character and character:FindFirstChild("Humanoid")
	if humanoid and humanoid.Died then
		local ok, conn = pcall(function()
			return humanoid.Died:Connect(function()
				if actor.alive and Roster.actors[actor.id] == actor then
					CombatService.ko(actor, CombatService.recentAttacker(actor), "reset")
					-- 죽은 캐릭터를 서버가 되살리지 않는다. 리스폰은 Roblox 재생성(CharacterAdded)에만 맡긴다
					actor.respawnAt = math.huge
				end
			end)
		end)
		if ok then
			actor.diedConn = conn
		end
	end
end

local function sendStates()
	-- 순위는 틱당 한 번만 정렬하고 모든 시청자 스냅샷이 공유한다(24명 × 5Hz 에서도 정렬 1회)
	local ranking = Roster.ffaRanking()
	for _, actor in ipairs(Roster.all()) do
		if actor.player then
			local snapshot = Roster.ffaSnapshot(actor.player, ranking)
			snapshot.rollIn = SlotService.timeToRoll()
			snapshot.rollInterval = Config.SlotRoll.Interval
			Net.fire(actor.player, "State", snapshot)
		end
	end
end

function FfaService.update(dt)
	local now = Roster.now()
	SlotService.update(dt)
	CombatService.update(dt)
	BotService.update(dt)

	for _, actor in ipairs(Roster.all()) do
		if actor.alive then
			if now >= actor.cutsceneUntil then
				CombatService.addUlt(actor, Config.Combat.UltCharge.perSecond * dt)
			end
		elseif now >= actor.respawnAt then
			respawn(actor)
		end
	end

	hudTimer = hudTimer + dt
	if hudTimer >= 1 / Config.FFA.HudHz then
		hudTimer = 0
		for _, actor in ipairs(Roster.all()) do
			syncVisuals(actor)
		end
		sendStates()
	end
end

return FfaService
