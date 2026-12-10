--[[
	SLOTBRAWL · HUD (V2 FFA, 모바일 우선)

	상단 한 줄: 왼쪽 HP/궁 바 · 가운데 ROLL 타이머 · 오른쪽 KO/스트릭
	그 바로 아래(화면 상단 중앙): 3슬롯 카드 바. 프레임 색은 왼쪽부터 [흰색] [파란색] [금빛 노랑].
	  → 프레임 색은 "슬롯 자리"의 색이고, 키트 희귀도는 카드 안쪽(이름·막대) 색으로 따로 보여 준다.
	오른쪽 아래: ATK / SKILL / ULT / BLOCK / DASH (Roblox 점프 버튼 자리는 비워 둔다)

	30초마다 롤될 때 왼쪽 슬롯부터 하나씩 "펑" 튀어나오며 멈춘다(Hud.playRoll).
	좌표는 SPEC-V2 §6 을 따르되, 슬롯 바는 요청에 따라 가로 화면에서도 상단 중앙에 둔다.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local KitTable = require(Shared:WaitForChild("KitTable"))

local Hud = {}

local COLORS = {
	ink = Color3.fromRGB(28, 30, 40),
	paper = Color3.fromRGB(255, 248, 232),
	cream = Color3.fromRGB(255, 232, 190),
	turquoise = Color3.fromRGB(64, 214, 196),
	turquoiseDark = Color3.fromRGB(24, 132, 122),
	red = Color3.fromRGB(236, 78, 92),
	blue = Color3.fromRGB(88, 176, 255),
	yellow = Color3.fromRGB(255, 208, 84),
	gold = Color3.fromRGB(255, 226, 128),
	panel = Color3.fromRGB(32, 36, 48),
	green = Color3.fromRGB(96, 220, 120),
}
Hud.COLORS = COLORS

-- 슬롯 프레임 색: 1번 흰색 / 2번 파란색 / 3번 금빛 노랑
Hud.SLOT_FRAME_COLORS = {
	Color3.fromRGB(246, 248, 252),
	Color3.fromRGB(64, 148, 255),
	Color3.fromRGB(255, 200, 40),
}
Hud.SLOT_FRAME_NAMES = { "white", "blue", "gold" }

-- 상단 한 줄 (전 뷰포트 공통)
Hud.TOP = {
	statusPanel = { anchor = { 0, 0 }, pos = { 0, 8, 0, 8 }, size = { 120, 52 } },
	rollTimer = { anchor = { 0.5, 0 }, pos = { 0.5, 0, 0, 8 }, size = { 100, 44 } },
	koChip = { anchor = { 1, 0 }, pos = { 1, -8, 0, 8 }, size = { 96, 44 } },
}

Hud.PORTRAIT = {
	slotBar = { anchor = { 0.5, 0 }, pos = { 0.5, 0, 0, 66 }, size = { 340, 56 } },
	slotButton = { w = 108, h = 48, xs = { 4, 116, 228 }, y = 4 },
	banner = { anchor = { 0.5, 0 }, pos = { 0.5, 0, 0, 130 }, size = { 320, 40 } },
	-- 리스폰 카운트다운 등: 배너 바로 아래로 분리(두 요소가 같은 자리를 쓰지 않게)
	centerInfo = { anchor = { 0.5, 0 }, pos = { 0.5, 0, 0, 176 }, size = { 280, 40 } },
	attackButton = { anchor = { 1, 1 }, pos = { 1, -12, 1, -112 }, size = { 76, 76 } },
	skillButton = { anchor = { 1, 1 }, pos = { 1, -96, 1, -112 }, size = { 76, 76 } },
	ultButton = { anchor = { 1, 1 }, pos = { 1, -12, 1, -196 }, size = { 76, 60 } },
	guardButton = { anchor = { 1, 1 }, pos = { 1, -96, 1, -196 }, size = { 60, 60 } },
	dashButton = { anchor = { 1, 1 }, pos = { 1, -164, 1, -196 }, size = { 60, 60 } },
}

-- 가로 화면(높이 < 520). 슬롯 바는 롤 타이머 바로 아래 상단 중앙.
Hud.LANDSCAPE = {
	slotBar = { anchor = { 0.5, 0 }, pos = { 0.5, 0, 0, 58 }, size = { 264, 54 } },
	slotButton = { w = 82, h = 46, xs = { 5, 91, 177 }, y = 4 },
	banner = { anchor = { 0.5, 0 }, pos = { 0.5, 0, 0, 118 }, size = { 320, 38 } },
	centerInfo = { anchor = { 0.5, 0 }, pos = { 0.5, 0, 0, 160 }, size = { 280, 32 } },
	attackButton = { anchor = { 1, 1 }, pos = { 1, -108, 1, -12 }, size = { 68, 68 } },
	skillButton = { anchor = { 1, 1 }, pos = { 1, -184, 1, -12 }, size = { 68, 68 } },
	ultButton = { anchor = { 1, 1 }, pos = { 1, -260, 1, -12 }, size = { 68, 68 } },
	guardButton = { anchor = { 1, 1 }, pos = { 1, -108, 1, -88 }, size = { 60, 56 } },
	dashButton = { anchor = { 1, 1 }, pos = { 1, -176, 1, -88 }, size = { 60, 56 } },
}

Hud.COMBAT_BUTTONS = { "attackButton", "skillButton", "ultButton", "guardButton", "dashButton" }

local function apply(inst, props)
	for key, value in pairs(props) do
		inst[key] = value
	end
	return inst
end

local function corner(parent, radius)
	local ui = Instance.new("UICorner")
	ui.CornerRadius = UDim.new(0, radius or 10)
	ui.Parent = parent
	return ui
end

local function stroke(parent, thickness, color)
	local ui = Instance.new("UIStroke")
	ui.Thickness = thickness or 2
	ui.Color = color or COLORS.ink
	ui.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ui.Parent = parent
	return ui
end

local function rect(spec, parent, className, extra)
	local obj = Instance.new(className or "Frame")
	obj.AnchorPoint = Vector2.new(spec.anchor[1], spec.anchor[2])
	obj.Position = UDim2.new(spec.pos[1], spec.pos[2], spec.pos[3], spec.pos[4])
	obj.Size = UDim2.fromOffset(spec.size[1], spec.size[2])
	obj.BackgroundColor3 = COLORS.panel
	obj.BorderSizePixel = 0
	obj.Parent = parent
	if extra then
		apply(obj, extra)
	end
	return obj
end

local function textLabel(parent, props)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = COLORS.paper
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Text = ""
	apply(label, props)
	label.Parent = parent
	return label
end

local function placeRect(obj, spec)
	obj.AnchorPoint = Vector2.new(spec.anchor[1], spec.anchor[2])
	obj.Position = UDim2.new(spec.pos[1], spec.pos[2], spec.pos[3], spec.pos[4])
	obj.Size = UDim2.fromOffset(spec.size[1], spec.size[2])
end

----------------------------------------------------------------- 슬롯 카드
-- 카드 한 장: 흰/파랑/금 프레임 + 안쪽 얇은 선(이중 프레임) + 키 번호 + 키트명 + 희귀도 막대 + 쿨다운 막
local function buildSlotCard(bar, index)
	local frameColor = Hud.SLOT_FRAME_COLORS[index]
	local button = Instance.new("TextButton")
	button.Name = "slotBtn" .. index
	-- 중앙 기준: UIScale 팝인과 RollBurst 링의 중심이 같아진다
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Size = UDim2.fromOffset(108, 48)
	button.Position = UDim2.fromOffset(4 + (index - 1) * 112 + 54, 4 + 24)
	button.BackgroundColor3 = Color3.fromRGB(26, 30, 42)
	button.BorderSizePixel = 0
	button.AutoButtonColor = false
	button.Text = ""
	button.ClipsDescendants = true
	button.Parent = bar
	corner(button, 8)

	local frame = stroke(button, 3, frameColor)
	frame.Name = "Frame"
	if index == 3 then
		-- UIGradient 는 스트로크 색에 곱해진다. 노란 바탕에 곱하면 주황으로 죽으므로 흰색 바탕으로 둔다.
		-- 금빛 프레임은 위아래로 밝기가 다른 그라데이션으로 금속 느낌을 낸다
		local ok, gradient = pcall(function()
			local g = Instance.new("UIGradient")
			g.Rotation = 90
			g.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 150)),
				ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 196, 28)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 222, 84)),
			})
			g.Parent = frame
			return g
		end)
		if ok and gradient then
			frame.Color = Color3.new(1, 1, 1)
		end
	end

	-- 안쪽 얇은 선: 프레임이 한 겹 더 있는 느낌
	local inner = Instance.new("Frame")
	inner.Name = "Inner"
	inner.AnchorPoint = Vector2.new(0.5, 0.5)
	inner.Position = UDim2.fromScale(0.5, 0.5)
	inner.Size = UDim2.new(1, -8, 1, -8)
	inner.BackgroundTransparency = 1
	inner.BorderSizePixel = 0
	inner.Parent = button
	corner(inner, 5)
	local innerStroke = stroke(inner, 1, frameColor)
	innerStroke.Transparency = 0.55

	local key = textLabel(button, {
		Name = "Key",
		Size = UDim2.fromOffset(14, 11),
		Position = UDim2.fromOffset(6, 3),
		TextSize = 10,
		TextColor3 = frameColor,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = tostring(index),
	})
	local name = textLabel(button, {
		Name = "KitName",
		Size = UDim2.new(1, -16, 0, 16),
		Position = UDim2.fromOffset(8, 13),
		TextSize = 13,
		Font = Enum.Font.FredokaOne,
		Text = "—",
	})
	local rarity = textLabel(button, {
		Name = "Rarity",
		Size = UDim2.new(1, -16, 0, 9),
		Position = UDim2.fromOffset(8, 29),
		TextSize = 9,
		TextColor3 = Color3.fromRGB(186, 194, 210),
		Text = "",
	})
	local bar2 = Instance.new("Frame")
	bar2.Name = "RarityBar"
	bar2.AnchorPoint = Vector2.new(0.5, 1)
	bar2.Position = UDim2.new(0.5, 0, 1, -4)
	bar2.Size = UDim2.new(1, -20, 0, 3)
	bar2.BackgroundColor3 = Color3.fromRGB(186, 194, 210)
	bar2.BorderSizePixel = 0
	bar2.Parent = button
	corner(bar2, 2)

	local cd = Instance.new("Frame")
	cd.Name = "Cooldown"
	cd.AnchorPoint = Vector2.new(0, 1)
	cd.Position = UDim2.fromScale(0, 1)
	cd.Size = UDim2.fromScale(1, 0)
	cd.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	cd.BackgroundTransparency = 0.5
	cd.BorderSizePixel = 0
	cd.Parent = button
	local cdLabel = textLabel(button, {
		Name = "CdText",
		Size = UDim2.fromOffset(28, 11),
		Position = UDim2.new(1, -32, 0, 3),
		TextSize = 10,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "",
		TextColor3 = COLORS.paper,
	})
	local syn = textLabel(button, {
		Name = "Synergy",
		Size = UDim2.fromOffset(26, 11),
		Position = UDim2.fromOffset(20, 3),
		TextSize = 10,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
		TextColor3 = COLORS.gold,
		Visible = false,
	})

	local flash = Instance.new("Frame")
	flash.Name = "Flash"
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	flash.BackgroundTransparency = 1
	flash.BorderSizePixel = 0
	flash.Parent = button

	-- 롤 때 "펑" 튀어나오는 스케일 펀치용
	local scale = Instance.new("UIScale")
	scale.Scale = 1
	scale.Parent = button

	return {
		index = index,
		button = button,
		frameStroke = frame,
		stroke = frame,
		innerStroke = innerStroke,
		scale = scale,
		key = key,
		name = name,
		rarity = rarity,
		rarityBar = bar2,
		cooldown = cd,
		cdText = cdLabel,
		synergy = syn,
		flash = flash,
		frameColor = frameColor,
		spinning = false,
		active = false,
		kitId = nil,
	}
end

local function setCardContent(card, kitId, rarityId)
	local kit = kitId and KitTable.get(kitId) or nil
	card.kitId = kitId
	if not kit then
		card.name.Text = "—"
		card.name.TextColor3 = COLORS.paper
		card.rarity.Text = ""
		card.rarityBar.BackgroundColor3 = Color3.fromRGB(80, 86, 104)
		return
	end
	local color = KitTable.rarityColor(rarityId or kit.rarity)
	card.name.Text = kit.short
	card.name.TextColor3 = color
	card.rarity.Text = KitTable.Rarities[rarityId or kit.rarity].label
	card.rarity.TextColor3 = color
	card.rarityBar.BackgroundColor3 = color
end

local function setCardActive(card, active)
	card.active = active
	card.frameStroke.Thickness = active and 4 or 3
	card.innerStroke.Transparency = active and 0.15 or 0.55
	card.button.BackgroundColor3 = active and Color3.fromRGB(44, 50, 70) or Color3.fromRGB(26, 30, 42)
end

----------------------------------------------------------------- 빌드
function Hud.build(parentGui)
	local gui = Instance.new("ScreenGui")
	gui.Name = "SLOTBRAWL_HUD"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.Parent = parentGui

	local root = Instance.new("Frame")
	root.Name = "Root"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.Parent = gui

	local refs = { gui = gui, root = root, rollToken = 0 }

	-- 상태 패널: HP + ULT 바 ----------------------------------------------
	local statusPanel = rect(Hud.TOP.statusPanel, root, "Frame", { BackgroundTransparency = 0.12 })
	statusPanel.Name = "statusPanel"
	statusPanel.ClipsDescendants = true
	corner(statusPanel, 10)
	stroke(statusPanel, 2, COLORS.ink)
	local hpBack = rect({ anchor = { 0, 0 }, pos = { 0, 6, 0, 6 }, size = { 108, 18 } }, statusPanel, "Frame", {
		BackgroundColor3 = COLORS.ink,
	})
	corner(hpBack, 6)
	local hpFill = Instance.new("Frame")
	hpFill.Name = "HpFill"
	hpFill.Size = UDim2.fromScale(1, 1)
	hpFill.BackgroundColor3 = COLORS.green
	hpFill.BorderSizePixel = 0
	hpFill.Parent = hpBack
	corner(hpFill, 6)
	local hpText = textLabel(hpBack, { Size = UDim2.fromScale(1, 1), TextSize = 11, Text = "HP 100" })
	local ultBack = rect({ anchor = { 0, 0 }, pos = { 0, 6, 0, 29 }, size = { 108, 16 } }, statusPanel, "Frame", {
		BackgroundColor3 = COLORS.ink,
	})
	corner(ultBack, 6)
	local ultFill = Instance.new("Frame")
	ultFill.Name = "UltFill"
	ultFill.Size = UDim2.fromScale(0, 1)
	ultFill.BackgroundColor3 = COLORS.yellow
	ultFill.BorderSizePixel = 0
	ultFill.Parent = ultBack
	corner(ultFill, 6)
	local ultText = textLabel(ultBack, { Size = UDim2.fromScale(1, 1), TextSize = 10, Text = "ULT 0%" })
	refs.statusPanel = statusPanel
	refs.hpFill, refs.hpText = hpFill, hpText
	refs.ultFill, refs.ultText = ultFill, ultText

	-- 롤 타이머 ------------------------------------------------------------
	local rollTimer = rect(Hud.TOP.rollTimer, root, "Frame", { BackgroundColor3 = COLORS.cream })
	rollTimer.Name = "rollTimer"
	rollTimer.ClipsDescendants = true
	corner(rollTimer, 12)
	refs.rollStroke = stroke(rollTimer, 3, COLORS.ink)
	refs.rollTimer = rollTimer
	refs.rollLabel = textLabel(rollTimer, {
		Size = UDim2.fromScale(1, 1),
		Font = Enum.Font.FredokaOne,
		Text = "ROLL 0:30",
		TextColor3 = COLORS.ink,
		TextSize = 15,
	})

	-- KO 칩 ---------------------------------------------------------------
	local koChip = rect(Hud.TOP.koChip, root, "Frame", { BackgroundColor3 = COLORS.paper })
	koChip.Name = "koChip"
	koChip.ClipsDescendants = true
	corner(koChip, 12)
	stroke(koChip, 3, COLORS.ink)
	refs.koChip = koChip
	refs.koLabel = textLabel(koChip, {
		Size = UDim2.fromScale(1, 1),
		Font = Enum.Font.FredokaOne,
		Text = "KO 0 · 🔥0",
		TextColor3 = COLORS.ink,
		TextSize = 15,
	})

	-- 슬롯 바(상단 중앙) --------------------------------------------------------
	local slotBar = rect(Hud.PORTRAIT.slotBar, root, "Frame", { BackgroundTransparency = 1 })
	slotBar.Name = "slotBar"
	refs.slotBar = slotBar
	refs.slotCards = {}
	for i = 1, Config.SlotRoll.SlotCount do
		local card = buildSlotCard(slotBar, i)
		refs.slotCards[i] = card
		refs["slotBtn" .. i] = card.button
	end
	setCardActive(refs.slotCards[1], true)

	-- 전투 버튼 5개 ---------------------------------------------------------
	local function actionButton(name, spec, text, color, textColor)
		local button = rect(spec, root, "TextButton", { BackgroundColor3 = color })
		button.Name = name
		button.ClipsDescendants = true
		corner(button, 16)
		stroke(button, 3, COLORS.ink)
		button.Font = Enum.Font.FredokaOne
		button.Text = text
		button.TextColor3 = textColor or COLORS.ink
		button.TextSize = 15
		button.TextTruncate = Enum.TextTruncate.AtEnd
		button.AutoButtonColor = true
		return button
	end
	refs.attackButton = actionButton("attackButton", Hud.PORTRAIT.attackButton, "ATK", COLORS.red)
	refs.skillButton = actionButton("skillButton", Hud.PORTRAIT.skillButton, "SKILL", COLORS.turquoise)
	refs.ultButton = actionButton("ultButton", Hud.PORTRAIT.ultButton, "ULT", Color3.fromRGB(86, 90, 110), COLORS.paper)
	refs.guardButton = actionButton("guardButton", Hud.PORTRAIT.guardButton, "BLOCK", COLORS.blue)
	refs.dashButton = actionButton("dashButton", Hud.PORTRAIT.dashButton, "DASH", COLORS.cream)
	refs.ultButton.TextSize = 16

	-- 중앙 배너 ---------------------------------------------------------------
	local banner = rect(Hud.PORTRAIT.banner, root, "Frame", {
		BackgroundColor3 = COLORS.ink,
		BackgroundTransparency = 0.15,
		Visible = false,
	})
	banner.Name = "banner"
	banner.ClipsDescendants = true
	corner(banner, 12)
	stroke(banner, 2, COLORS.cream)
	refs.banner = banner
	refs.bannerText = textLabel(banner, {
		Size = UDim2.new(1, -12, 1, 0),
		Position = UDim2.fromOffset(6, 0),
		Font = Enum.Font.FredokaOne,
		TextColor3 = COLORS.cream,
		TextScaled = true,
	})
	refs.bannerText.TextWrapped = true

	-- 중앙 상태 문구(리스폰 카운트다운 등) ------------------------------------------
	local centerInfo = textLabel(root, {
		Name = "centerInfo",
		Size = UDim2.fromOffset(280, 40),
		Font = Enum.Font.FredokaOne,
		TextColor3 = COLORS.cream,
		TextScaled = true,
	})
	centerInfo.TextStrokeTransparency = 0.25
	placeRect(centerInfo, Hud.PORTRAIT.centerInfo)
	refs.centerInfo = centerInfo

	return refs
end

----------------------------------------------------------------- 레이아웃
function Hud.applyLayout(refs, viewport)
	local height = 844
	if viewport then
		local ok, y = pcall(function()
			return viewport.Y
		end)
		if ok and type(y) == "number" then
			height = y
		end
	end
	local layout = height < 520 and Hud.LANDSCAPE or Hud.PORTRAIT
	refs.layoutName = height < 520 and "landscape" or "portrait"

	placeRect(refs.slotBar, layout.slotBar)
	local cell = layout.slotButton
	for i, card in ipairs(refs.slotCards) do
		card.button.Size = UDim2.fromOffset(cell.w, cell.h)
		card.button.Position = UDim2.fromOffset(cell.xs[i] + cell.w / 2, cell.y + cell.h / 2)
	end
	placeRect(refs.banner, layout.banner)
	placeRect(refs.centerInfo, layout.centerInfo)
	for _, key in ipairs(Hud.COMBAT_BUTTONS) do
		if refs[key] then
			placeRect(refs[key], layout[key])
		end
	end
end

----------------------------------------------------------------- 갱신
local function clock()
	return os.clock()
end

local function formatRoll(seconds)
	local s = math.max(0, math.ceil(seconds or 0))
	return string.format("ROLL %d:%02d", math.floor(s / 60), s % 60)
end

function Hud.update(refs, state)
	if not refs or not state then
		return
	end
	local me = state.me

	-- 롤 타이머: 5초 이하면 골드로 점멸
	local rollIn = state.rollIn or Config.SlotRoll.Interval
	refs.rollLabel.Text = formatRoll(rollIn)
	local urgent = rollIn <= 5
	if urgent then
		local on = math.floor(clock() * 4) % 2 == 0
		refs.rollTimer.BackgroundColor3 = on and COLORS.yellow or COLORS.cream
		refs.rollStroke.Color = Hud.SLOT_FRAME_COLORS[3]
	else
		refs.rollTimer.BackgroundColor3 = COLORS.cream
		refs.rollStroke.Color = COLORS.ink
	end
	refs.rollUrgent = urgent

	if not me then
		return
	end

	local maxHp = math.max(1, me.maxHp or Config.FFA.MaxHP)
	local hpRatio = math.clamp(me.hp / maxHp, 0, 1)
	refs.hpFill.Size = UDim2.fromScale(hpRatio, 1)
	refs.hpFill.BackgroundColor3 = hpRatio > 0.5 and COLORS.green or (hpRatio > 0.25 and COLORS.yellow or COLORS.red)
	refs.hpText.Text = string.format("HP %d", me.hp)

	local gaugeMax = Config.Combat.UltGaugeMax
	local ult = math.clamp(me.ultGauge or 0, 0, gaugeMax)
	local ready = ult >= gaugeMax
	refs.ultFill.Size = UDim2.fromScale(ult / gaugeMax, 1)
	refs.ultFill.BackgroundColor3 = ready and COLORS.gold or COLORS.yellow
	refs.ultText.Text = ready and "ULT READY" or string.format("ULT %d%%", ult)
	refs.ultButton.Text = ready and "ULT!" or "ULT"
	refs.ultButton.BackgroundColor3 = ready and COLORS.gold or Color3.fromRGB(86, 90, 110)
	refs.ultButton.TextColor3 = ready and COLORS.ink or COLORS.paper

	refs.koLabel.Text = string.format("KO %d · 🔥%d", me.ko or 0, me.streak or 0)

	-- 슬롯 카드
	local synergy = me.synergy or {}
	for i, card in ipairs(refs.slotCards) do
		local kitId = me.slots and me.slots[i] or nil
		if not card.spinning then
			setCardContent(card, kitId, kitId and KitTable.get(kitId) and KitTable.get(kitId).rarity or nil)
			-- 시너지: 같은 키트가 겹친 카드에 x2 / x3 표시
			local mark = ""
			if synergy.kind and kitId and kitId == synergy.kitId then
				mark = synergy.kind == "triple" and "x3" or "x2"
			end
			card.synergy.Text = mark
			card.synergy.Visible = mark ~= ""
		end
		setCardActive(card, i == me.activeSlot)

		local kit = kitId and KitTable.get(kitId) or nil
		local remain = me.skillCd and me.skillCd[i] or 0
		local total = kit and kit.skill.cd or 1
		if remain > 0.05 and kit and not card.spinning then
			card.cooldown.Size = UDim2.fromScale(1, math.clamp(remain / total, 0, 1))
			card.cdText.Text = string.format("%d", math.ceil(remain))
		else
			card.cooldown.Size = UDim2.fromScale(1, 0)
			card.cdText.Text = ""
		end
	end

	-- 스킬 버튼: 활성 슬롯 스킬 쿨다운
	local activeRemain = me.skillCd and me.skillCd[me.activeSlot] or 0
	if activeRemain > 0.05 then
		refs.skillButton.Text = string.format("SKILL\n%d", math.ceil(activeRemain))
		refs.skillButton.BackgroundColor3 = COLORS.turquoiseDark
	else
		refs.skillButton.Text = "SKILL"
		refs.skillButton.BackgroundColor3 = COLORS.turquoise
	end

	if not me.alive then
		refs.centerInfo.Text = string.format("RESPAWN %.1f", me.respawnIn or 0)
		refs.centerInfo.TextColor3 = COLORS.red
	else
		refs.centerInfo.Text = ""
	end
end

----------------------------------------------------------------- 롤 연출
local function burst(refs, card, color)
	local ring = Instance.new("Frame")
	ring.Name = "RollBurst"
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	local size = card.button.Size
	ring.Position = UDim2.new(0, card.button.Position.X.Offset, 0, card.button.Position.Y.Offset)
	ring.Size = size
	ring.BackgroundTransparency = 1
	ring.BorderSizePixel = 0
	ring.Parent = refs.slotBar
	corner(ring, 10)
	local line = stroke(ring, 4, color)
	local w, h = size.X.Offset, size.Y.Offset
	TweenService:Create(ring, TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = UDim2.fromOffset(w * 1.7, h * 1.9),
	}):Play()
	TweenService:Create(line, TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Transparency = 1,
		Thickness = 1,
	}):Play()
	task.delay(0.45, function()
		ring:Destroy()
	end)
end

-- 당첨 팝인 별 폭죽: 희귀도가 높을수록 많이, 미식은 금색/흰색이 번갈아 튄다
local RARITY_STARS = { common = 0, uncommon = 4, rare = 7, epic = 11, mythic = 18 }
local function sparkle(refs, card, color, rarityId)
	local count = RARITY_STARS[rarityId] or 0
	local bx = card.button.Position.X.Offset
	local by = card.button.Position.Y.Offset
	for i = 1, count do
		local star = Instance.new("Frame")
		star.Name = "RollStar"
		star.AnchorPoint = Vector2.new(0.5, 0.5)
		star.Position = UDim2.fromOffset(bx, by)
		star.Size = UDim2.fromOffset(8, 8)
		star.Rotation = 45
		star.BorderSizePixel = 0
		star.BackgroundColor3 = (rarityId == "mythic" and i % 2 == 0) and Color3.fromRGB(255, 255, 255) or color
		star.ZIndex = 30
		star.Parent = refs.slotBar
		local angle = (i / count) * math.pi * 2 + math.random() * 0.5
		local reach = 34 + math.random() * 30
		local info = TweenInfo.new(0.5 + math.random() * 0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(star, info, {
			Position = UDim2.fromOffset(bx + math.cos(angle) * reach, by + math.sin(angle) * reach * 0.7 - 6),
			Size = UDim2.fromOffset(2, 2),
			Rotation = 225,
			BackgroundTransparency = 1,
		}):Play()
		task.delay(0.75, function()
			star:Destroy()
		end)
	end
end

-- 카드 한 장이 "펑": 작게 시작 → 크게 튀어나옴 → 바운스로 안착(+ 기울기 흔들림, 흰 플래시, 충격 링)
local function popCard(refs, card, color, token, rarityId)
	local big = Config.Fx.RollPopScale
	card.scale.Scale = 0.55
	card.button.Rotation = (card.index % 2 == 0) and -7 or 7
	card.frameStroke.Thickness = 8
	card.flash.BackgroundTransparency = 0.25
	TweenService:Create(card.scale, TweenInfo.new(0.09, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Scale = big,
	}):Play()
	burst(refs, card, color)
	sparkle(refs, card, color, rarityId)
	task.delay(0.09, function()
		-- 재롤이 시작됐으면 이전 롤의 안착 트윈이 새 연출을 덮지 않게 한다
		if token and refs.rollToken ~= token then
			return
		end
		TweenService:Create(card.scale, TweenInfo.new(0.34, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Scale = 1,
		}):Play()
		TweenService:Create(card.button, TweenInfo.new(0.42, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), {
			Rotation = 0,
		}):Play()
		TweenService:Create(card.flash, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			BackgroundTransparency = 1,
		}):Play()
		TweenService:Create(card.frameStroke, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Thickness = card.active and 4 or 3,
		}):Play()
	end)
end

-- 서버 slot_roll 알림을 받으면 호출: 3장이 함께 돌다가 왼쪽부터 차례로 멈춘다.
function Hud.playRoll(refs, payload)
	if not refs or not payload or not payload.slots then
		return
	end
	refs.rollToken = (refs.rollToken or 0) + 1
	local token = refs.rollToken
	for _, card in ipairs(refs.slotCards) do
		card.spinning = true
		card.cooldown.Size = UDim2.fromScale(1, 0)
		card.cdText.Text = ""
		card.synergy.Visible = false
		card.rarityBar.BackgroundColor3 = Color3.fromRGB(120, 126, 146)
		card.rarity.Text = ""
	end
	local first = Config.Fx.RollFirstStop
	local gap = Config.Fx.RollStagger
	for i, card in ipairs(refs.slotCards) do
		task.delay(first + (i - 1) * gap, function()
			if refs.rollToken ~= token then
				return
			end
			local kitId = payload.slots[i]
			local rarityId = payload.rarities and payload.rarities[i] or nil
			card.spinning = false
			setCardContent(card, kitId, rarityId)
			local synergy = payload.synergy or {}
			if synergy.kind and kitId == synergy.kitId then
				card.synergy.Text = synergy.kind == "triple" and "x3" or "x2"
				card.synergy.Visible = true
			end
			popCard(refs, card, KitTable.rarityColor(rarityId), token, rarityId)
		end)
	end
end

-- 매 프레임: 도는 중인 카드의 글자를 빠르게 바꾼다
function Hud.step(refs, dt)
	if not refs or not refs.slotCards then
		return
	end
	refs.spinClock = (refs.spinClock or 0) + dt
	if refs.spinClock < 0.05 then
		return
	end
	refs.spinClock = 0
	local order = KitTable.EnabledOrder
	for _, card in ipairs(refs.slotCards) do
		if card.spinning then
			refs.spinIndex = ((refs.spinIndex or 0) % #order) + 1
			local kit = KitTable.get(order[(refs.spinIndex + card.index) % #order + 1])
			if kit then
				card.name.Text = kit.short
				card.name.TextColor3 = KitTable.rarityColor(kit.rarity)
				-- 도는 동안: 희귀도 바가 지나가는 키트 색으로 번쩍이고 카드가 좌우로 달달 떤다
				card.rarityBar.BackgroundColor3 = KitTable.rarityColor(kit.rarity)
				card.button.Rotation = (refs.spinIndex % 2 == 0) and 2.5 or -2.5
			end
		end
	end
end

function Hud.banner(refs, text, seconds, color)
	if not refs then
		return
	end
	refs.banner.Visible = true
	refs.bannerText.Text = text
	if color then
		refs.bannerText.TextColor3 = color
	end
	local token = (refs.bannerToken or 0) + 1
	refs.bannerToken = token
	task.delay(seconds or 1.6, function()
		if refs.bannerToken == token then
			refs.banner.Visible = false
		end
	end)
end

return Hud
