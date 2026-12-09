--[[
	SLOTBRAWL · HUD (모바일 우선)

	왼쪽 위: 코인·내 순위·생존자 보드
	가운데 위: 라운드 타이머 / 이벤트 배너
	오른쪽 위: 스핀 팝(3릴·게이지·토큰)
	오른쪽 아래: 공격·스핀·가드·대시 (Roblox 점프 버튼 자리는 비워 둔다)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local SpinTable = require(Shared:WaitForChild("SpinTable"))

local Hud = {}

Hud.LAYOUT = {
	coin = { anchor = { 0, 0 }, pos = { 0, 10, 0, 8 }, size = { 112, 50 } },
	rank = { anchor = { 0, 0 }, pos = { 0, 10, 0, 62 }, size = { 112, 24 } },
	board = { anchor = { 0, 0 }, pos = { 0, 10, 0, 94 }, size = { 138, 172 } },
	timer = { anchor = { 0.5, 0 }, pos = { 0.5, 0, 0, 8 }, size = { 108, 48 } },
	event = { anchor = { 0.5, 0 }, pos = { 0.5, 0, 0, 60 }, size = { 200, 24 } },
	spin = { anchor = { 1, 0 }, pos = { 1, -10, 0, 64 }, size = { 202, 112 } },
	attack = { anchor = { 1, 1 }, pos = { 1, -16, 1, -120 }, size = { 96, 96 } },
	spinBtn = { anchor = { 1, 1 }, pos = { 1, -120, 1, -120 }, size = { 96, 96 } },
	guard = { anchor = { 1, 1 }, pos = { 1, -16, 1, -224 }, size = { 76, 76 } },
	dash = { anchor = { 1, 1 }, pos = { 1, -100, 1, -224 }, size = { 76, 76 } },
	-- 가드/대시 버튼(맨 위 y = 화면 높이 - 300) 바로 위에 둔다
	banner = { anchor = { 0.5, 1 }, pos = { 0.5, 0, 1, -310 }, size = { 320, 46 } },
}

-- 가로 모드(높이 < 520): 중앙 문구(centerInfo)와 토스트 사이 빈 띠에 둔다
Hud.BANNER_SHORT = { anchor = { 0.5, 0 }, pos = { 0.5, 0, 0, 158 }, size = { 320, 40 } }
Hud.BUTTONS = {
	attack = { anchor = { 1, 1 }, pos = { 1, -16, 1, -120 }, size = { 96, 96 } },
	spinBtn = { anchor = { 1, 1 }, pos = { 1, -120, 1, -120 }, size = { 96, 96 } },
	guard = { anchor = { 1, 1 }, pos = { 1, -16, 1, -224 }, size = { 76, 76 } },
	dash = { anchor = { 1, 1 }, pos = { 1, -100, 1, -224 }, size = { 76, 76 } },
}

-- 화면 높이가 낮은 가로 모드에서는 네 버튼을 한 줄로 내린다
Hud.BUTTONS_SHORT = {
	attack = { anchor = { 1, 1 }, pos = { 1, -110, 1, -16 }, size = { 96, 96 } },
	spinBtn = { anchor = { 1, 1 }, pos = { 1, -214, 1, -16 }, size = { 96, 96 } },
	guard = { anchor = { 1, 1 }, pos = { 1, -318, 1, -16 }, size = { 76, 76 } },
	dash = { anchor = { 1, 1 }, pos = { 1, -402, 1, -16 }, size = { 76, 76 } },
}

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
}
Hud.COLORS = COLORS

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
	label.Text = ""
	apply(label, props)
	label.Parent = parent
	return label
end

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

	local refs = { gui = gui, root = root }

	-- 코인 칩 ----------------------------------------------------------
	local coinChip = rect(Hud.LAYOUT.coin, root, "Frame", { BackgroundColor3 = COLORS.paper })
	corner(coinChip, 14)
	stroke(coinChip, 3, COLORS.ink)
	local coinIcon = textLabel(coinChip, {
		Size = UDim2.fromOffset(34, 50),
		Position = UDim2.fromOffset(8, 0),
		Font = Enum.Font.FredokaOne,
		Text = "◉",
		TextColor3 = COLORS.yellow,
		TextScaled = true,
	})
	local coinValue = textLabel(coinChip, {
		Size = UDim2.new(1, -48, 1, 0),
		Position = UDim2.fromOffset(44, 0),
		Font = Enum.Font.FredokaOne,
		Text = "0",
		TextColor3 = COLORS.ink,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextScaled = true,
	})
	refs.coinIcon = coinIcon
	refs.coinValue = coinValue

	-- 내 순위 칩 -------------------------------------------------------
	local rankChip = rect(Hud.LAYOUT.rank, root, "Frame", { BackgroundColor3 = COLORS.turquoise })
	corner(rankChip, 10)
	stroke(rankChip, 2, COLORS.ink)
	local rankLabel = textLabel(rankChip, {
		Size = UDim2.fromScale(1, 1),
		Font = Enum.Font.GothamBold,
		Text = "3 / 8",
		TextColor3 = COLORS.ink,
		TextScaled = true,
	})
	refs.rankChip = rankChip
	refs.rankLabel = rankLabel

	-- 생존자 보드 ------------------------------------------------------
	local board = rect(Hud.LAYOUT.board, root, "Frame", { BackgroundColor3 = COLORS.panel, BackgroundTransparency = 0.15 })
	corner(board, 10)
	stroke(board, 2, COLORS.ink)
	local boardTitle = textLabel(board, {
		Size = UDim2.new(1, -12, 0, 18),
		Position = UDim2.fromOffset(6, 2),
		Font = Enum.Font.GothamBold,
		Text = "COINS",
		TextColor3 = COLORS.cream,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextSize = 11,
	})
	board.ClipsDescendants = true
	refs.board = board
	refs.boardTitle = boardTitle
	refs.boardRows = {}
	for i = 1, Config.Match.MaxActors do
		local row = textLabel(board, {
			Size = UDim2.new(1, -10, 0, 18),
			Position = UDim2.fromOffset(5, 18 + (i - 1) * 19),
			Font = Enum.Font.GothamBold,
			Text = "",
			TextColor3 = COLORS.paper,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextSize = 12,
		})
		-- 긴 닉네임이 보드 밖으로 새지 않게 끝을 줄인다
		row.TextTruncate = Enum.TextTruncate.AtEnd
		refs.boardRows[i] = row
	end

	-- 타이머 -----------------------------------------------------------
	local timer = rect(Hud.LAYOUT.timer, root, "Frame", { BackgroundColor3 = COLORS.cream })
	corner(timer, 12)
	stroke(timer, 3, COLORS.ink)
	local timerLabel = textLabel(timer, {
		Size = UDim2.fromScale(1, 1),
		Font = Enum.Font.FredokaOne,
		Text = "0:00",
		TextColor3 = COLORS.ink,
		TextScaled = true,
	})
	refs.timer = timer
	refs.timerLabel = timerLabel

	local eventChip = rect(Hud.LAYOUT.event, root, "Frame", {
		BackgroundColor3 = COLORS.red,
		BackgroundTransparency = 1,
		Visible = false,
	})
	corner(eventChip, 8)
	local eventLabel = textLabel(eventChip, {
		Size = UDim2.fromScale(1, 1),
		Font = Enum.Font.GothamBold,
		Text = "",
		TextColor3 = COLORS.cream,
		TextSize = 12,
	})
	eventLabel.TextStrokeTransparency = 0.2
	refs.eventChip = eventChip
	refs.eventLabel = eventLabel

	-- 스핀 팝 패널 -----------------------------------------------------
	local spinPanel = rect(Hud.LAYOUT.spin, root, "Frame", { BackgroundColor3 = COLORS.panel, BackgroundTransparency = 0.1 })
	corner(spinPanel, 12)
	stroke(spinPanel, 3, COLORS.ink)
	local spinTitle = textLabel(spinPanel, {
		Size = UDim2.new(1, -16, 0, 16),
		Position = UDim2.fromOffset(8, 4),
		Font = Enum.Font.GothamBold,
		Text = "SPIN POP",
		TextColor3 = COLORS.cream,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextSize = 12,
	})
	refs.spinPanel = spinPanel
	refs.spinTitle = spinTitle

	refs.reels = {}
	for i = 1, 3 do
		local reel = rect({
			anchor = { 0, 0 },
			pos = { 0, 10 + (i - 1) * 62, 0, 24 },
			size = { 58, 56 },
		}, spinPanel, "Frame", { BackgroundColor3 = COLORS.paper })
		corner(reel, 8)
		stroke(reel, 2, COLORS.ink)
		local glyph = textLabel(reel, {
			Size = UDim2.fromScale(1, 1),
			Font = Enum.Font.FredokaOne,
			Text = "?",
			TextColor3 = COLORS.ink,
			TextScaled = true,
		})
		refs.reels[i] = { frame = reel, glyph = glyph }
	end

	local gaugeBack = rect({
		anchor = { 0, 0 },
		pos = { 0, 10, 0, 86 },
		size = { 134, 14 },
	}, spinPanel, "Frame", { BackgroundColor3 = COLORS.ink })
	corner(gaugeBack, 7)
	local gaugeFill = Instance.new("Frame")
	gaugeFill.Name = "Fill"
	gaugeFill.Size = UDim2.fromScale(0, 1)
	gaugeFill.BackgroundColor3 = COLORS.turquoise
	gaugeFill.BorderSizePixel = 0
	gaugeFill.Parent = gaugeBack
	corner(gaugeFill, 7)
	local gaugeText = textLabel(gaugeBack, {
		Size = UDim2.fromScale(1, 1),
		Font = Enum.Font.GothamBold,
		Text = "0%",
		TextColor3 = COLORS.paper,
		TextSize = 10,
	})
	refs.gaugeBack = gaugeBack
	refs.gaugeFill = gaugeFill
	refs.gaugeText = gaugeText

	local tokenLabel = textLabel(spinPanel, {
		Size = UDim2.fromOffset(46, 14),
		Position = UDim2.fromOffset(148, 86),
		Font = Enum.Font.GothamBold,
		Text = "◆ 0",
		TextColor3 = COLORS.gold,
		TextSize = 12,
	})
	refs.tokenLabel = tokenLabel

	local resultLabel = textLabel(spinPanel, {
		Size = UDim2.fromOffset(84, 34),
		Position = UDim2.fromOffset(148, 24),
		Font = Enum.Font.GothamBold,
		Text = "",
		TextColor3 = COLORS.cream,
		TextSize = 10,
		TextWrapped = true,
	})
	refs.resultLabel = resultLabel

	refs.rerollRow = Instance.new("Frame")
	refs.rerollRow.Name = "RerollRow"
	refs.rerollRow.BackgroundTransparency = 1
	refs.rerollRow.Size = UDim2.fromOffset(84, 22)
	refs.rerollRow.Position = UDim2.fromOffset(148, 64)
	refs.rerollRow.Visible = false
	refs.rerollRow.Parent = spinPanel
	refs.rerollButtons = {}
	for i = 1, 3 do
		local button = rect({
			anchor = { 0, 0 },
			pos = { 0, (i - 1) * 28, 0, 0 },
			size = { 26, 22 },
		}, refs.rerollRow, "TextButton", { BackgroundColor3 = COLORS.gold, Text = tostring(i) })
		corner(button, 6)
		stroke(button, 2, COLORS.ink)
		button.Font = Enum.Font.GothamBold
		button.TextColor3 = COLORS.ink
		button.TextSize = 12
		refs.rerollButtons[i] = button
	end

	-- 액션 버튼 --------------------------------------------------------
	local function actionButton(spec, text, color)
		local button = rect(spec, root, "TextButton", { BackgroundColor3 = color })
		corner(button, 18)
		local outline = stroke(button, 3, COLORS.ink)
		button.Font = Enum.Font.FredokaOne
		button.Text = text
		button.TextColor3 = COLORS.ink
		button.TextSize = 18
		button.AutoButtonColor = true
		return button, outline
	end

	refs.attackButton = actionButton(Hud.LAYOUT.attack, "PUNCH", COLORS.red)
	-- 온보딩 발광용으로 스핀 버튼 테두리를 따로 쥐고 있는다(크기·위치는 그대로)
	refs.spinButton, refs.spinStroke = actionButton(Hud.LAYOUT.spinBtn, "SPIN", COLORS.turquoise)
	refs.guardButton = actionButton(Hud.LAYOUT.guard, "GUARD", COLORS.blue)
	refs.dashButton = actionButton(Hud.LAYOUT.dash, "DASH", COLORS.cream)

	-- 중앙 배너 --------------------------------------------------------
	local banner = rect(Hud.LAYOUT.banner, root, "Frame", { BackgroundColor3 = COLORS.ink, BackgroundTransparency = 0.15, Visible = false })
	corner(banner, 12)
	stroke(banner, 2, COLORS.cream)
	local bannerText = textLabel(banner, {
		Size = UDim2.new(1, -12, 1, 0),
		Position = UDim2.fromOffset(6, 0),
		Font = Enum.Font.FredokaOne,
		Text = "",
		TextColor3 = COLORS.cream,
		TextScaled = true,
	})
	bannerText.TextWrapped = true
	refs.banner = banner
	refs.bannerText = bannerText

	-- 중앙 상태 문구 (정산 카운트다운) ---------------------------------
	local centerInfo = textLabel(root, {
		Size = UDim2.fromOffset(280, 40),
		Position = UDim2.new(0.5, -140, 0.5, -80),
		Font = Enum.Font.FredokaOne,
		Text = "",
		TextColor3 = COLORS.cream,
		TextScaled = true,
	})
	centerInfo.TextStrokeTransparency = 0.25
	refs.centerInfo = centerInfo

	return refs
end

local function formatCoins(value)
	return tostring(math.floor(value or 0))
end

-- 화면 크기에 맞춰 버튼 배치를 다시 잡는다 (가로 모드 대응)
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
	local specs = height < 520 and Hud.BUTTONS_SHORT or Hud.BUTTONS
	local bannerSpec = height < 520 and Hud.BANNER_SHORT or Hud.LAYOUT.banner
	if refs.banner then
		refs.banner.AnchorPoint = Vector2.new(bannerSpec.anchor[1], bannerSpec.anchor[2])
		refs.banner.Position = UDim2.new(bannerSpec.pos[1], bannerSpec.pos[2], bannerSpec.pos[3], bannerSpec.pos[4])
		refs.banner.Size = UDim2.fromOffset(bannerSpec.size[1], bannerSpec.size[2])
	end
	local refNames = { attack = "attackButton", spinBtn = "spinButton", guard = "guardButton", dash = "dashButton" }
	for key, spec in pairs(specs) do
		local obj = refs[refNames[key] or key]
		if obj then
			obj.AnchorPoint = Vector2.new(spec.anchor[1], spec.anchor[2])
			obj.Position = UDim2.new(spec.pos[1], spec.pos[2], spec.pos[3], spec.pos[4])
			obj.Size = UDim2.fromOffset(spec.size[1], spec.size[2])
		end
	end
end

function Hud.update(refs, state)
	if not refs or not state then
		return
	end
	local me = state.me
	-- 라운드마다 탈락 인원이 달라서 서버가 보내는 dangerCount 를 따른다(없으면 기존 값 2)
	local danger = state.dangerCount or 2
	local aliveCount = state.aliveCount or 0
	local onboardStep = state.phase == "round" and me and me.onboardStep or nil
	if me then
		refs.coinValue.Text = formatCoins(me.coin)
		refs.rankLabel.Text = string.format("%d / %d", me.rank, state.aliveCount)
		refs.rankChip.BackgroundColor3 = (danger > 0 and aliveCount > 2 and me.rank > aliveCount - danger)
			and COLORS.red
			or COLORS.turquoise
		refs.gaugeFill.Size = UDim2.fromScale(math.clamp(me.gauge / Config.Spin.GaugeMax, 0, 1), 1)
		refs.gaugeText.Text = string.format("%d%%", me.gauge)
		refs.gaugeFill.BackgroundColor3 = me.gauge >= Config.Spin.GaugeMax and COLORS.gold or COLORS.turquoise
		refs.tokenLabel.Text = string.format("◆ %d", me.tokens)
		refs.spinButton.Text = me.gauge >= Config.Spin.GaugeMax and "SPIN!" or "SPIN"
		refs.spinButton.BackgroundColor3 = me.gauge >= Config.Spin.GaugeMax and COLORS.yellow or COLORS.turquoise
		-- 온보딩 10~25초: 스핀 버튼을 골드로 발광시킨다
		-- 배경은 금색, 테두리는 어두운 색을 굵게 둬서 버튼 경계가 묻히지 않게 한다
		local glow = onboardStep == "spin" and me.gauge >= Config.Spin.GaugeMax
		if glow then
			refs.spinButton.BackgroundColor3 = COLORS.gold
		end
		if refs.spinStroke then
			refs.spinStroke.Thickness = glow and 5 or 3
		end
		if me.golden then
			refs.coinIcon.TextColor3 = COLORS.gold
		else
			refs.coinIcon.TextColor3 = COLORS.yellow
		end
	end

	refs.timerLabel.Text = string.format("0:%02d", math.max(0, math.ceil(state.timeLeft or 0)))
	refs.boardTitle.Text = string.format("%s · %d LEFT", state.roundLabel or "LOBBY", state.aliveCount or 0)

	for i, row in ipairs(refs.boardRows) do
		local entry = state.board and state.board[i]
		if entry then
			local inDanger = danger > 0 and aliveCount > 2 and entry.rank > aliveCount - danger
			local tag = (entry.isMe and "▸" or "") .. (inDanger and "▼" or "")
			if tag ~= "" then
				tag = tag .. " "
			end
			row.Text = string.format("%s%d. %s  %d", tag, entry.rank, entry.name, entry.coin)
			if inDanger then
				row.TextColor3 = COLORS.red
			else
				row.TextColor3 = entry.isMe and COLORS.gold or COLORS.paper
			end
			row.Visible = true
		else
			row.Text = ""
			row.Visible = false
		end
	end

	if state.event then
		refs.eventChip.Visible = true
		refs.eventChip.BackgroundTransparency = 0
		refs.eventLabel.Text = state.event.warning and state.event.label or ("EVENT · " .. state.event.label)
	else
		refs.eventChip.Visible = false
	end

	if state.phase == "settle" then
		refs.centerInfo.Text = string.format("FLOOR OPENS IN %d", math.ceil(state.timeLeft or 0))
		refs.centerInfo.TextColor3 = COLORS.red
	elseif state.phase == "lobby" then
		refs.centerInfo.Text = "GET READY"
		refs.centerInfo.TextColor3 = COLORS.cream
	elseif state.phase == "results" then
		refs.centerInfo.Text = "MATCH OVER"
		refs.centerInfo.TextColor3 = COLORS.gold
	elseif onboardStep == "coins" and me.coin < Config.Onboarding.StarterCoins then
		refs.centerInfo.Text = "GRAB COINS"
		refs.centerInfo.TextColor3 = COLORS.gold
	elseif onboardStep == "spin" then
		refs.centerInfo.Text = "SPIN NOW!"
		refs.centerInfo.TextColor3 = COLORS.gold
	else
		refs.centerInfo.Text = ""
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
