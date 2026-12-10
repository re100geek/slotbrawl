--[[
	SLOTBRAWL · HUD (V3 "TSB 벤치마크" 레이아웃, 모바일 우선)

	배치 원칙 (실화면에서 잘림/가림이 나온 뒤 다시 짠 규칙)
	  1) ScreenGui.IgnoreGuiInset = false → 로블록스 상단바(≡ · 채팅) 아래에서 시작한다.
	     상단 여백은 GuiService:GetGuiInset() 을 한 번 더 더해, 상단바가 커지는 기기에서도 가려지지 않는다.
	  2) 모든 좌표는 화면 실측(w,h)에서 계산한다(절대 픽셀 고정 금지).
	     → 360x640 · 390x844 · 844x390 · 1280x720 · 1920x1080 어디서도 화면 밖으로 나가지 않는다.
	  3) 터치 기기에서는 우하단 로블록스 점프 버튼 자리(140x140)를 UI 가 침범하지 않는다.
	  4) 겹침 0 을 테스트(client_check.lua)가 실제 사각형으로 검사한다.

	구성
	  상단 한 줄 : 상태(HP·ULT) | ROLL 타이머 | KO/STREAK  ← 항상 같은 y, 왼쪽→오른쪽 순서
	  그 아래    : 3슬롯 카드 바(가운데) + 배너/리스폰/콤보 문구
	  하단       : 데스크톱·가로 = 가운데 스킬 핫바(키캡 배지)
	               세로       = 오른쪽 아래 2열 클러스터(엄지 반경, 점프 버튼 회피)

	강조: 키캡 배지 · 쿨다운 베일/바늘 · 궁극기 차오름 · 희귀도 프레임 글로우 · x2/x3 시너지 배지
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local KitTable = require(Shared:WaitForChild("KitTable"))

local Hud = {}

local COLORS = {
	ink = Color3.fromRGB(20, 22, 30),
	ink2 = Color3.fromRGB(34, 38, 50),
	paper = Color3.fromRGB(255, 248, 232),
	cream = Color3.fromRGB(255, 232, 190),
	turquoise = Color3.fromRGB(64, 214, 196),
	turquoiseDark = Color3.fromRGB(24, 132, 122),
	red = Color3.fromRGB(236, 78, 92),
	redDark = Color3.fromRGB(150, 36, 50),
	blue = Color3.fromRGB(88, 176, 255),
	blueDark = Color3.fromRGB(40, 96, 168),
	yellow = Color3.fromRGB(255, 208, 84),
	gold = Color3.fromRGB(255, 226, 128),
	panel = Color3.fromRGB(32, 36, 48),
	green = Color3.fromRGB(96, 220, 120),
	steel = Color3.fromRGB(186, 194, 210),
}
Hud.COLORS = COLORS

-- 슬롯 프레임 색: 1번 흰색 / 2번 파란색 / 3번 금빛 노랑 (자리 색. 희귀도는 카드 안쪽 색)
Hud.SLOT_FRAME_COLORS = {
	Color3.fromRGB(246, 248, 252),
	Color3.fromRGB(64, 148, 255),
	Color3.fromRGB(255, 200, 40),
}
Hud.SLOT_FRAME_NAMES = { "white", "blue", "gold" }

-- 키캡: 데스크톱 키보드 표기(모바일에서도 같은 배지를 보여 조작을 학습시킨다)
Hud.KEYCAPS = {
	attackButton = "LMB",
	skillButton = "E",
	ultButton = "R",
	guardButton = "F",
	dashButton = "Q",
}

----------------------------------------------------------------- 유틸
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

local function stroke(parent, thickness, color, mode)
	local ui = Instance.new("UIStroke")
	ui.Thickness = thickness or 2
	ui.Color = color or COLORS.ink
	ui.ApplyStrokeMode = mode or Enum.ApplyStrokeMode.Border
	ui.Parent = parent
	return ui
end

local function vGradient(parent, top, bottom, rotation)
	local ok, g = pcall(function()
		local grad = Instance.new("UIGradient")
		grad.Rotation = rotation or 90
		grad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, top),
			ColorSequenceKeypoint.new(1, bottom),
		})
		grad.Parent = parent
		return grad
	end)
	if ok then
		return g
	end
	return nil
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

local function frame(parent, props)
	local obj = Instance.new("Frame")
	obj.BorderSizePixel = 0
	obj.BackgroundColor3 = COLORS.panel
	apply(obj, props)
	obj.Parent = parent
	return obj
end

-- 누름/호버 반응: 버튼이 실제로 반응한다는 느낌을 준다(연출만, 판정 없음)
local function pressFeel(button, existingScale)
	-- UIScale 은 한 오브젝트에 하나만 두는 게 안전하다(카드의 롤 팝 스케일을 그대로 쓴다)
	local scale = existingScale
	if not scale then
		scale = Instance.new("UIScale")
		scale.Scale = 1
		scale.Parent = button
	end
	local function tweenTo(value, time, style)
		pcall(function()
			TweenService:Create(scale, TweenInfo.new(time or 0.08, style or Enum.EasingStyle.Quad), { Scale = value }):Play()
		end)
	end
	pcall(function()
		button.InputBegan:Connect(function(input)
			local ok, isPress = pcall(function()
				return input.UserInputType == Enum.UserInputType.MouseButton1
					or input.UserInputType == Enum.UserInputType.Touch
			end)
			if ok and isPress then
				tweenTo(0.93, 0.06)
			end
		end)
	end)
	pcall(function()
		button.InputEnded:Connect(function()
			tweenTo(1, 0.12, Enum.EasingStyle.Back)
		end)
	end)
	pcall(function()
		button.MouseEnter:Connect(function()
			tweenTo(1.05, 0.1)
		end)
		button.MouseLeave:Connect(function()
			tweenTo(1, 0.1)
		end)
	end)
	return scale
end

-- 베벨: 위쪽 밝은 띠 + 아래쪽 어두운 띠로 "떠 있는 판" 느낌을 만든다.
-- (자식 그림자를 ZIndex 로 뒤에 두는 방식은 부모 배경에 가려질 수 있어 쓰지 않는다)
local function bevel(parent, radius, topAlpha, bottomAlpha)
	local top = frame(parent, {
		Name = "BevelTop",
		Size = UDim2.new(1, -10, 0, 3),
		Position = UDim2.new(0, 5, 0, 3),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BackgroundTransparency = topAlpha or 0.62,
	})
	corner(top, radius or 3)
	local bottom = frame(parent, {
		Name = "BevelBottom",
		AnchorPoint = Vector2.new(0, 1),
		Size = UDim2.new(1, -10, 0, 3),
		Position = UDim2.new(0, 5, 1, -3),
		BackgroundColor3 = Color3.fromRGB(0, 0, 0),
		BackgroundTransparency = bottomAlpha or 0.7,
	})
	corner(bottom, radius or 3)
	return top, bottom
end

local function place(inst, anchorX, anchorY, px, py, w, h)
	inst.AnchorPoint = Vector2.new(anchorX, anchorY)
	inst.Position = UDim2.new(anchorX, px, anchorY, py)
	inst.Size = UDim2.fromOffset(w, h)
end

local function clamp(v, lo, hi)
	if v < lo then
		return lo
	elseif v > hi then
		return hi
	end
	return v
end
Hud.clamp = clamp

-- 상단바 인셋(있으면). IgnoreGuiInset=false 라 중복되지 않게 더할 때만 쓴다.
function Hud.topInset()
	local ok, x, y = pcall(function()
		local a, _ = GuiService:GetGuiInset()
		return a
	end)
	if ok and x and type(x.Y) == "number" then
		return math.max(0, x.Y)
	end
	return 0
end

function Hud.isTouch()
	local ok, v = pcall(function()
		return UserInputService.TouchEnabled
	end)
	return ok and v == true
end

----------------------------------------------------------------- 레이아웃 계산
-- 화면 크기·입력 방식에서 모든 사각형을 계산한다. 테스트는 이 값을 그대로 검사한다.
--   desktop  : 비터치. 창 크기에 비례해 스케일되는 하단 중앙 핫바 + 키캡 배지
--   compact  : 터치 가로. 우하단 점프 버튼(140x140) 둘레를 감싸는 엄지 부채꼴 · 키캡 숨김
--   portrait : 터치 세로. 점프 버튼 위쪽 2열 클러스터 · 슬롯 폭 자동 축소 · 키캡 숨김
local JUMP = 140 -- 로블록스 모바일 점프 버튼 자리(우하단 정사각형)
local ARC_STEP = math.rad(22.5)

local function arcOrder()
	-- 엄지가 가장 쉽게 닿는 순서: 점프 바로 왼쪽부터 위쪽으로
	return { "attackButton", "dashButton", "skillButton", "guardButton", "ultButton" }
end

-- 부채꼴: 중심은 점프 버튼 중심. θ=0 은 왼쪽, θ=90° 는 위쪽.
local function buildArc(M, f)
	local big, small = math.floor(56 * f + 0.5), math.floor(50 * f + 0.5)
	local sizes = { big, small, small, small, small }
	local need = 0
	for i = 1, 4 do
		-- 정사각형끼리라 대각선 방향에서는 중심 거리가 더 필요하다(축 방향 간격 기준)
		local mid = (i - 0.5) * ARC_STEP
		local axis = math.max(math.abs(math.sin(mid)), math.abs(math.cos(mid)))
		local gap = math.max(sizes[i], sizes[i + 1]) + 6
		need = math.max(need, gap / (axis * 2 * math.sin(ARC_STEP / 2)))
	end
	local half = JUMP / 2
	local R = math.max(need, half + big / 2 + 10)
	local cx, cy = half, half -- 오른쪽/아래쪽 기준 거리
	local rects, items = {}, {}
	for i, key in ipairs(arcOrder()) do
		local theta = (i - 1) * ARC_STEP
		local fromRight = cx + R * math.cos(theta)
		local fromBottom = cy + R * math.sin(theta)
		local size = sizes[i]
		items[i] = { key = key, size = size, fromRight = fromRight, fromBottom = fromBottom }
		rects[i] = { x = M.w - fromRight - size / 2, y = M.h - fromBottom - size / 2, w = size, h = size }
	end
	local topEdge = math.huge
	for _, r in ipairs(rects) do
		topEdge = math.min(topEdge, r.y)
	end
	return items, rects, topEdge, small
end

function Hud.metrics(viewport, touch)
	local w = (viewport and viewport.X) or 960
	local h = (viewport and viewport.Y) or 540
	if type(w) ~= "number" or w < 200 then
		w = 960
	end
	if type(h) ~= "number" or h < 200 then
		h = 540
	end
	touch = touch == true

	-- IgnoreGuiInset=false 라 HUD 영역은 상단바 아래부터다
	local availH = math.max(160, h - Hud.topInset())

	local mode = "desktop"
	if touch then
		mode = (h > w) and "portrait" or "compact"
	end

	local M = { mode = mode, w = w, h = availH, rawH = h, touch = touch, keycaps = not touch }

	local function sc(v)
		return math.floor(v * M.scale + 0.5)
	end

	if mode == "desktop" then
		M.scale = clamp(math.min(w / 1280, availH / 700), 0.75, 1.6)
		M.side, M.top, M.bottom = sc(14), sc(10), sc(14)
		M.statusH, M.timerH, M.koH = sc(68), sc(68), sc(68)
		M.statusW, M.koW = sc(224), sc(152)
		M.cardW, M.cardH, M.cardGap = sc(150), sc(64), sc(6)
		M.btn, M.btnSmall, M.btnGap = sc(84), sc(66), sc(10)
		M.bannerH = sc(44)
		M.slotGapY = sc(8)
	elseif mode == "portrait" then
		M.scale = 1
		M.side, M.top, M.bottom = 10, 8, 12
		M.statusH, M.timerH, M.koH = 56, 56, 56
		M.statusW, M.koW = 142, 90
		M.cardH, M.cardGap = 56, 6
		M.btnGap = 8
		M.bannerH = 38
		M.slotGapY = 6
		M.cardW = 116
	else
		-- 세로 여유가 커도 부채꼴이 화면 가운데 문구 영역을 잠식하지 않도록 폭으로도 제한
		M.scale = clamp(math.min(availH / 346, (w / 2 - 60) / 250), 0.9, 1.3)
		M.side, M.top, M.bottom = 10, 6, 8
		M.statusH, M.timerH, M.koH = sc(48), sc(48), sc(48)
		M.statusW, M.koW = sc(156), sc(110)
		M.cardW, M.cardH, M.cardGap = sc(100), sc(50), 5
		M.btnGap = 7
		M.bannerH = sc(30)
		M.slotGapY = 6
	end

	-- 슬롯 폭 자동 축소: 3장 + 바 패딩이 화면 안에 들어오게
	local fitCard = math.floor((w - M.side * 2 - 8 - M.cardGap * 2) / 3)
	M.cardW = clamp(math.min(M.cardW, fitCard), 64, 400)

	-- 상단 한 줄: 상태 | 타이머 | KO (가운데는 남는 폭을 쓰되 최대 170*scale)
	local gapX = (mode == "desktop") and sc(8) or ((mode == "compact") and 6 or 8)
	M.gapX = gapX
	local timerMax = math.floor(170 * M.scale)
	local timerW = w - M.side * 2 - M.statusW - M.koW - gapX * 2
	if timerW < 78 then
		M.statusW = math.max(112, M.statusW - (78 - timerW))
		timerW = w - M.side * 2 - M.statusW - M.koW - gapX * 2
	end
	M.timerW = clamp(math.floor(timerW), 74, timerMax)
	-- 정중앙에 둘 수 있으면 중앙, 상태·KO 칩에 닿으면 둘 사이 가운데로
	local leftEdge = M.side + M.statusW + M.gapX
	local rightEdge = w - M.side - M.koW - M.gapX
	if w / 2 - M.timerW / 2 >= leftEdge and w / 2 + M.timerW / 2 <= rightEdge then
		M.timerX = w / 2
	else
		M.timerX = (leftEdge + rightEdge) / 2
	end

	-- 상단 한 줄 y, 슬롯 바 아래로 이어지는 세로 흐름
	M.topY = M.top
	M.slotY = M.topY + M.statusH + M.slotGapY
	M.slotBarW = M.cardW * 3 + M.cardGap * 2 + 8
	M.slotBarH = M.cardH + 8
	M.bannerY = M.slotY + M.slotBarH + 6
	M.centerY = M.bannerY + M.bannerH + 4
	M.comboY = M.centerY + 30
	M.flowBottom = M.comboY + 26

	-- 하단 액션
	M.buttons = {} -- key -> { size, fromRight, fromBottom } (오른쪽·아래 기준 중심 거리)
	M.btnRects = {} -- 중앙 흐름 문구가 피해야 할 버튼 사각형(HUD 좌표)
	if mode == "desktop" then
		-- 가운데 핫바. 창이 좁으면 버튼을 더 줄여 폭에 맞춘다.
		local function rowWidth(btn, small, gap)
			return small * 2 + btn * 3 + gap * 4
		end
		local avail = w - M.side * 2
		if rowWidth(M.btn, M.btnSmall, M.btnGap) > avail then
			local k = avail / rowWidth(M.btn, M.btnSmall, M.btnGap)
			M.btn = math.max(44, math.floor(M.btn * k))
			M.btnSmall = math.max(44, math.floor(M.btnSmall * k))
			M.btnGap = math.max(4, math.floor(M.btnGap * k))
		end
		M.rowW = rowWidth(M.btn, M.btnSmall, M.btnGap)
		M.rowH = M.btn
	elseif mode == "portrait" then
		-- 점프 버튼 바로 위 2열 클러스터. 위쪽은 중앙 흐름 문구 아래까지만.
		local avail = availH - (JUMP + 8) - (M.flowBottom + 8)
		local b = clamp(math.floor((avail - M.btnGap * 2 + 8) / 3), 50, 76)
		local bs = b - 6
		M.btn, M.btnSmall = b, bs
		local gap = M.btnGap
		local col0 = M.side + b / 2 -- 오른쪽 열 중심(오른쪽 기준)
		local col1 = M.side + b + gap + b / 2
		local row1 = JUMP + 8 + b / 2
		local row2 = JUMP + 8 + b + gap + bs / 2
		local row3 = JUMP + 8 + b + gap + bs + gap + (bs + 4) / 2
		M.buttons.attackButton = { size = b, fromRight = col0, fromBottom = row1 }
		M.buttons.skillButton = { size = b - 4, fromRight = col1 - 2, fromBottom = row1 }
		M.buttons.dashButton = { size = bs, fromRight = col0 - (b - bs) / 2, fromBottom = row2 }
		M.buttons.guardButton = { size = bs, fromRight = col1 - (b - bs) / 2, fromBottom = row2 }
		M.buttons.ultButton = { size = bs + 4, fromRight = col0 - (b - bs - 4) / 2, fromBottom = row3 }
		M.clusterW = b * 2 + gap
		M.clusterH = row3 + (bs + 4) / 2 - JUMP
	else
		-- 터치 가로: 부채꼴. 위쪽 KO 칩과 겹치면 버튼을 줄인다(최소 44).
		local f = M.scale
		local items, rects, topEdge, small = buildArc(M, f)
		local limit = M.topY + M.koH + 6
		while topEdge < limit and small > 44 do
			f = f - 0.03
			items, rects, topEdge, small = buildArc(M, f)
		end
		for i, it in ipairs(items) do
			M.buttons[it.key] = { size = it.size, fromRight = it.fromRight, fromBottom = it.fromBottom }
			M.btnRects[i] = rects[i]
		end
		M.btn, M.btnSmall = items[1].size, small
		-- 작은 화면: 슬롯 바가 부채꼴 버튼에 닿으면 카드 폭을 줄인다(최소 64)
		local barTop, barBottom = M.slotY, M.slotY + M.slotBarH
		local limitX = math.huge
		for _, r in ipairs(M.btnRects) do
			if r.y < barBottom + 6 and barTop < r.y + r.h + 6 and r.x > w / 2 then
				limitX = math.min(limitX, r.x)
			end
		end
		if limitX < math.huge then
			local halfBar = limitX - 8 - w / 2
			local cw = math.floor((halfBar * 2 - 8 - M.cardGap * 2) / 3)
			if cw < M.cardW then
				M.cardW = math.max(64, cw)
				M.slotBarW = M.cardW * 3 + M.cardGap * 2 + 8
			end
		end
	end
	if mode == "portrait" then
		for key, b in pairs(M.buttons) do
			M.btnRects[#M.btnRects + 1] = {
				x = w - b.fromRight - b.size / 2, y = availH - b.fromBottom - b.size / 2, w = b.size, h = b.size,
			}
		end
	end
	return M
end

----------------------------------------------------------------- 부품
local function keycap(parent, text, topRight)
	local pill = Instance.new("Frame")
	pill.Name = "Keycap"
	pill.BackgroundColor3 = Color3.fromRGB(12, 14, 20)
	pill.BackgroundTransparency = 0.18
	pill.BorderSizePixel = 0
	pill.Size = UDim2.fromOffset(28, 16)
	if topRight then
		pill.AnchorPoint = Vector2.new(1, 0)
		pill.Position = UDim2.new(1, -5, 0, 5)
	else
		pill.Position = UDim2.fromOffset(5, 5)
	end
	pill.Parent = parent
	corner(pill, 5)
	stroke(pill, 1, Color3.fromRGB(120, 130, 152))
	textLabel(pill, {
		Name = "KeyText",
		Size = UDim2.fromScale(1, 1),
		TextSize = 10,
		Font = Enum.Font.GothamBold,
		TextColor3 = Color3.fromRGB(232, 238, 250),
		Text = text,
	})
	return pill
end

----------------------------------------------------------------- 슬롯 카드
local function buildSlotCard(bar, index, M)
	local frameColor = Hud.SLOT_FRAME_COLORS[index]
	local button = Instance.new("TextButton")
	button.Name = "slotBtn" .. index
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Size = UDim2.fromOffset(M.cardW, M.cardH)
	button.Position = UDim2.fromOffset(4 + (index - 1) * (M.cardW + M.cardGap) + M.cardW / 2, 4 + M.cardH / 2)
	button.BackgroundColor3 = Color3.fromRGB(24, 28, 40)
	button.BorderSizePixel = 0
	button.AutoButtonColor = false
	button.Text = ""
	button.ClipsDescendants = false
	button.Parent = bar
	corner(button, 10)

	local body = frame(button, {
		Name = "Body",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(30, 34, 48),
		BackgroundTransparency = 0.06,
	})
	corner(body, 9)
	vGradient(body, Color3.fromRGB(46, 52, 72), Color3.fromRGB(18, 21, 32))

	local sheen = frame(button, {
		Name = "Sheen",
		Size = UDim2.new(1, 0, 0.42, 0),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BackgroundTransparency = 0.9,
	})
	corner(sheen, 9)
	pcall(function()
		local g = Instance.new("UIGradient")
		g.Rotation = 90
		g.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.72),
			NumberSequenceKeypoint.new(1, 1),
		})
		g.Parent = sheen
	end)

	bevel(button, 6)

	-- 프레임(자리 색) + 금빛은 세로 그라데이션으로 금속 느낌
	local frameStroke = stroke(button, 3, frameColor)
	frameStroke.Name = "Frame"
	if index == 3 then
		local ok, gradient = pcall(function()
			local g = Instance.new("UIGradient")
			g.Rotation = 90
			g.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 150)),
				ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 196, 28)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 222, 84)),
			})
			g.Parent = frameStroke
			return g
		end)
		if ok and gradient then
			frameStroke.Color = Color3.new(1, 1, 1)
		end
	end

	local inner = frame(button, {
		Name = "Inner",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -8, 1, -8),
		BackgroundTransparency = 1,
	})
	corner(inner, 6)
	local innerStroke = stroke(inner, 1, frameColor)
	innerStroke.Transparency = 0.6

	-- 활성 슬롯 표시: 위/아래 코너 브래킷
	local activeTop = frame(button, {
		Name = "ActiveTop",
		Size = UDim2.new(1, -14, 0, 3),
		Position = UDim2.new(0, 7, 0, -2),
		BackgroundColor3 = COLORS.paper,
		Visible = false,
	})
	corner(activeTop, 2)
	local activeBottom = frame(button, {
		Name = "ActiveBottom",
		Size = UDim2.new(1, -14, 0, 3),
		Position = UDim2.new(0, 7, 1, -1),
		BackgroundColor3 = COLORS.paper,
		Visible = false,
	})
	corner(activeBottom, 2)

	local keyPill = keycap(button, tostring(index), false)

	local name = textLabel(button, {
		Name = "KitName",
		Size = UDim2.new(1, -50, 0, 17),
		Position = UDim2.fromOffset(8, 20),
		TextSize = 14,
		Font = Enum.Font.FredokaOne,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "—",
	})
	name.TextStrokeTransparency = 0.55

	local rarity = textLabel(button, {
		Name = "Rarity",
		Size = UDim2.new(1, -16, 0, 10),
		Position = UDim2.new(0, 8, 1, -19),
		TextSize = 9,
		TextColor3 = COLORS.steel,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
	})

	local odds = textLabel(button, {
		Name = "Odds",
		AnchorPoint = Vector2.new(1, 0),
		Size = UDim2.fromOffset(52, 10),
		Position = UDim2.new(1, -7, 1, -19),
		TextSize = 9,
		TextColor3 = Color3.fromRGB(150, 158, 178),
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "",
	})

	local rarityBar = frame(button, {
		Name = "RarityBar",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -4),
		Size = UDim2.new(1, -16, 0, 4),
		BackgroundColor3 = COLORS.steel,
	})
	corner(rarityBar, 2)

	local cd = frame(button, {
		Name = "Cooldown",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromScale(1, 0),
		BackgroundColor3 = Color3.fromRGB(0, 0, 0),
		BackgroundTransparency = 0.45,
	})
	corner(cd, 9)

	local cdLabel = textLabel(button, {
		Name = "CdText",
		AnchorPoint = Vector2.new(1, 0),
		Size = UDim2.fromOffset(30, 14),
		Position = UDim2.new(1, -6, 0, 4),
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "",
		TextColor3 = COLORS.paper,
	})
	cdLabel.TextStrokeTransparency = 0.4

	-- 시너지 배지: x2 / x3 (금색 필)
	local synPill = frame(button, {
		Name = "SynergyPill",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -5, 0, 4),
		Size = UDim2.fromOffset(26, 14),
		BackgroundColor3 = COLORS.gold,
		Visible = false,
	})
	corner(synPill, 5)
	local syn = textLabel(synPill, {
		Name = "Synergy",
		Size = UDim2.fromScale(1, 1),
		TextSize = 10,
		Font = Enum.Font.FredokaOne,
		TextColor3 = COLORS.ink,
		Text = "",
		Visible = true,
	})

	local flash = frame(button, {
		Name = "Flash",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BackgroundTransparency = 1,
	})
	corner(flash, 10)

	local scale = Instance.new("UIScale")
	scale.Scale = 1
	scale.Parent = button
	pressFeel(button, scale)

	-- 키캡 자리(x2 배지)와 숫자 키캡이 겹치지 않게: 시너지가 뜨면 숫자 키캡을 숨긴다
	return {
		index = index,
		button = button,
		body = body,
		sheen = sheen,
		frameStroke = frameStroke,
		stroke = frameStroke,
		innerStroke = innerStroke,
		activeTop = activeTop,
		activeBottom = activeBottom,
		keycap = keyPill,
		scale = scale,
		name = name,
		rarity = rarity,
		odds = odds,
		rarityBar = rarityBar,
		cooldown = cd,
		cdText = cdLabel,
		synergyPill = synPill,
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
		card.odds.Text = ""
		card.rarityBar.BackgroundColor3 = Color3.fromRGB(80, 86, 104)
		return
	end
	local rid = rarityId or kit.rarity
	local color = KitTable.rarityColor(rid)
	card.name.Text = kit.short
	card.name.TextColor3 = color
	card.rarity.Text = KitTable.Rarities[rid].label
	card.rarity.TextColor3 = color
	card.rarityBar.BackgroundColor3 = color
	local weight = Config.SlotRoll.Weights[rid]
	if weight and weight > 0 then
		-- 뽑기 표기: 이 슬롯 자리에 그 희귀도가 나올 확률(단일 슬롯 기준)
		card.odds.Text = string.format("%d%%", weight)
	else
		card.odds.Text = ""
	end
end

local function setCardActive(card, active)
	card.active = active
	card.frameStroke.Thickness = active and 4 or 3
	card.innerStroke.Transparency = active and 0.15 or 0.6
	card.body.BackgroundColor3 = active and Color3.fromRGB(48, 54, 76) or Color3.fromRGB(30, 34, 48)
	card.activeTop.Visible = active
	card.activeBottom.Visible = active
end

----------------------------------------------------------------- 액션 버튼
local function buildActionButton(name, spec, text, color, textColor)
	local button = Instance.new("TextButton")
	button.Name = name
	button.AutoButtonColor = false
	button.BorderSizePixel = 0
	button.Text = ""
	button.BackgroundColor3 = color
	button.ClipsDescendants = false
	button.Parent = spec.parent
	corner(button, 18)

	local face = frame(button, {
		Name = "Face",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = color,
	})
	corner(face, 17)
	vGradient(face, Color3.new(1, 1, 1), Color3.fromRGB(120, 120, 120))
	bevel(button, 8, 0.7, 0.75)

	local ring = stroke(button, 3, COLORS.ink)
	ring.Name = "Ring"

	-- 쿨다운: 어두운 베일(아래에서 차오름) + 회전 바늘 + 초 숫자
	local veil = frame(button, {
		Name = "Veil",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromScale(1, 0),
		BackgroundColor3 = Color3.fromRGB(6, 8, 12),
		BackgroundTransparency = 0.35,
	})
	corner(veil, 17)

	local needle = frame(button, {
		Name = "Needle",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(0, 2, 0.5, 0),
		BackgroundColor3 = COLORS.paper,
		BackgroundTransparency = 0.35,
		Visible = false,
	})

	-- 궁극기 게이지: 버튼 아래에서 차오르는 금빛(글자 아래에 깔리도록 먼저 만든다)
	local charge = frame(button, {
		Name = "Charge",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromScale(1, 0),
		BackgroundColor3 = COLORS.gold,
		BackgroundTransparency = 0.45,
		Visible = false,
	})
	corner(charge, 17)

	local label = textLabel(button, {
		Name = "Label",
		Size = UDim2.new(1, -8, 0, 18),
		Position = UDim2.new(0, 4, 0.5, -6),
		Font = Enum.Font.FredokaOne,
		TextSize = (spec.textSize or 15),
		TextColor3 = textColor or COLORS.ink,
		Text = text,
	})
	label.TextStrokeTransparency = 0.65

	local cdText = textLabel(button, {
		Name = "CdText",
		Size = UDim2.new(1, -8, 0, 14),
		Position = UDim2.new(0, 4, 1, -18),
		TextSize = 12,
		TextColor3 = COLORS.paper,
		Text = "",
	})

	local key = keycap(button, Hud.KEYCAPS[name] or "", true)
	pressFeel(button)

	return {
		button = button,
		face = face,
		ring = ring,
		veil = veil,
		needle = needle,
		label = label,
		cdText = cdText,
		charge = charge,
		keycap = key,
		baseColor = color,
	}
end

----------------------------------------------------------------- 빌드
function Hud.build(parentGui)
	local gui = Instance.new("ScreenGui")
	gui.Name = "SLOTBRAWL_HUD"
	-- 상단바(≡·채팅)에 가리지 않도록 인셋 안쪽에 그린다
	gui.IgnoreGuiInset = false
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.Parent = parentGui

	local root = Instance.new("Frame")
	root.Name = "Root"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.Parent = gui

	local refs = { gui = gui, root = root, rollToken = 0, metrics = nil }

	-- 상태 패널: HP + ULT ------------------------------------------------
	local statusPanel = frame(root, {
		Name = "statusPanel",
		BackgroundColor3 = COLORS.ink2,
		BackgroundTransparency = 0.14,
	})
	corner(statusPanel, 12)
	stroke(statusPanel, 2, COLORS.ink)
	bevel(statusPanel, 4)

	local hpBack = frame(statusPanel, {
		Name = "HpBack",
		Position = UDim2.new(0, 8, 0, 8),
		Size = UDim2.new(1, -16, 0, 20),
		BackgroundColor3 = COLORS.ink,
	})
	corner(hpBack, 7)
	local hpFill = frame(hpBack, {
		Name = "HpFill",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = COLORS.green,
	})
	corner(hpFill, 7)
	vGradient(hpFill, Color3.fromRGB(180, 255, 190), Color3.fromRGB(52, 178, 84))
	local hpText = textLabel(hpBack, {
		Name = "HpText",
		Size = UDim2.fromScale(1, 1),
		TextSize = 12,
		Text = "HP 100",
	})
	hpText.TextStrokeTransparency = 0.5

	local ultBack = frame(statusPanel, {
		Name = "UltBack",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 8, 1, -8),
		Size = UDim2.new(1, -16, 0, 18),
		BackgroundColor3 = COLORS.ink,
	})
	corner(ultBack, 7)
	local ultFill = frame(ultBack, {
		Name = "UltFill",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = COLORS.yellow,
	})
	corner(ultFill, 7)
	vGradient(ultFill, Color3.fromRGB(255, 246, 190), Color3.fromRGB(255, 168, 40))
	local ultText = textLabel(ultBack, {
		Name = "UltText",
		Size = UDim2.fromScale(1, 1),
		TextSize = 11,
		Text = "ULT 0%",
	})
	ultText.TextStrokeTransparency = 0.5

	refs.statusPanel = statusPanel
	refs.hpFill, refs.hpText = hpFill, hpText
	refs.ultFill, refs.ultText = ultFill, ultText
	refs.ultBack = ultBack

	-- ROLL 타이머 ---------------------------------------------------------
	local rollTimer = frame(root, {
		Name = "rollTimer",
		BackgroundColor3 = COLORS.cream,
	})
	corner(rollTimer, 14)
	refs.rollStroke = stroke(rollTimer, 3, COLORS.ink)
	refs.rollTimer = rollTimer
	refs.rollLabel = textLabel(rollTimer, {
		Name = "RollLabel",
		Size = UDim2.new(1, 0, 1, -8),
		Position = UDim2.new(0, 0, 0, -2),
		Font = Enum.Font.FredokaOne,
		Text = "ROLL 0:30",
		TextColor3 = COLORS.ink,
		TextSize = 16,
	})
	-- 3개 슬롯 핍(남은 시간이 줄면 왼쪽부터 채워진다)
	refs.rollPips = {}
	for i = 1, 3 do
		local pip = frame(rollTimer, {
			Name = "Pip" .. i,
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 8 + (i - 1) * 12, 1, -5),
			Size = UDim2.fromOffset(9, 3),
			BackgroundColor3 = COLORS.ink,
			BackgroundTransparency = 0.55,
		})
		corner(pip, 2)
		refs.rollPips[i] = pip
	end

	-- KO 칩 ---------------------------------------------------------------
	local koChip = frame(root, {
		Name = "koChip",
		BackgroundColor3 = COLORS.paper,
	})
	corner(koChip, 14)
	stroke(koChip, 3, COLORS.ink)
	bevel(koChip, 4, 0.55, 0.78)
	refs.koChip = koChip
	refs.koLabel = textLabel(koChip, {
		Name = "KoLabel",
		Size = UDim2.new(1, -6, 1, 0),
		Font = Enum.Font.FredokaOne,
		Text = "KO 0 · 0",
		TextColor3 = COLORS.ink,
		TextSize = 15,
	})

	-- 슬롯 바 -------------------------------------------------------------
	local slotBar = frame(root, {
		Name = "slotBar",
		BackgroundTransparency = 1,
	})
	refs.slotBar = slotBar
	refs.slotCards = {}
	for i = 1, Config.SlotRoll.SlotCount do
		local card = buildSlotCard(slotBar, i, Hud.metrics(nil, false))
		refs.slotCards[i] = card
		refs["slotBtn" .. i] = card.button
	end
	setCardActive(refs.slotCards[1], true)

	-- 액션 버튼 5개 ---------------------------------------------------------
	refs.attackButton = buildActionButton("attackButton", { parent = root, textSize = 17 }, "ATK", COLORS.red, COLORS.paper)
	refs.skillButton = buildActionButton("skillButton", { parent = root, textSize = 15 }, "SKILL", COLORS.turquoise, COLORS.ink)
	refs.ultButton = buildActionButton("ultButton", { parent = root, textSize = 16 }, "ULT", Color3.fromRGB(86, 90, 110), COLORS.paper)
	refs.guardButton = buildActionButton("guardButton", { parent = root, textSize = 14 }, "BLOCK", COLORS.blue, COLORS.ink)
	refs.dashButton = buildActionButton("dashButton", { parent = root, textSize = 14 }, "DASH", COLORS.cream, COLORS.ink)
	refs.ultButton.charge.Visible = true

	-- 중앙 배너 ------------------------------------------------------------
	local banner = frame(root, {
		Name = "banner",
		BackgroundColor3 = COLORS.ink,
		BackgroundTransparency = 0.12,
		Visible = false,
	})
	corner(banner, 12)
	stroke(banner, 2, COLORS.cream)
	refs.banner = banner
	refs.bannerText = textLabel(banner, {
		Name = "BannerText",
		Size = UDim2.new(1, -12, 1, 0),
		Position = UDim2.fromOffset(6, 0),
		Font = Enum.Font.FredokaOne,
		TextColor3 = COLORS.cream,
		TextScaled = true,
	})
	refs.bannerText.TextWrapped = true

	-- 중앙 상태 문구(리스폰 등) ----------------------------------------------
	local centerInfo = textLabel(root, {
		Name = "centerInfo",
		Font = Enum.Font.FredokaOne,
		TextColor3 = COLORS.cream,
		TextScaled = true,
	})
	centerInfo.TextStrokeTransparency = 0.25
	refs.centerInfo = centerInfo

	-- 콤보 카운터 ----------------------------------------------------------
	local combo = textLabel(root, {
		Name = "comboBox",
		Font = Enum.Font.FredokaOne,
		TextColor3 = COLORS.gold,
		TextSize = 22,
		Text = "",
	})
	combo.TextStrokeTransparency = 0.2
	refs.comboBox = combo
	refs.comboCount = 0
	refs.comboUntil = 0

	return refs
end

----------------------------------------------------------------- 레이아웃 적용
function Hud.applyLayout(refs, viewport, touch)
	if not refs then
		return nil
	end
	if touch == nil then
		touch = Hud.isTouch()
	end
	local M = Hud.metrics(viewport, touch)
	refs.metrics = M
	refs.layoutName = M.mode
	refs.keycapsOn = M.keycaps

	-- 상단 한 줄
	place(refs.statusPanel, 0, 0, M.side, M.topY, M.statusW, M.statusH)
	place(refs.rollTimer, 0.5, 0, M.timerX - M.w / 2, M.topY, M.timerW, M.timerH)
	place(refs.koChip, 1, 0, -M.side, M.topY, M.koW, M.koH)

	-- 슬롯 바(상단 가운데)
	place(refs.slotBar, 0.5, 0, 0, M.slotY, M.slotBarW, M.slotBarH)
	for i, card in ipairs(refs.slotCards) do
		card.button.Size = UDim2.fromOffset(M.cardW, M.cardH)
		card.button.Position = UDim2.fromOffset(4 + (i - 1) * (M.cardW + M.cardGap) + M.cardW / 2, 4 + M.cardH / 2)
		if card.keycap then
			card.keycap.Visible = M.keycaps and not (card.synergyPill and card.synergyPill.Visible)
		end
	end

	-- 하단 액션 버튼
	local function put(key, anchorX, anchorY, px, py, size)
		local b = refs[key]
		if not b then
			return
		end
		place(b.button, anchorX, anchorY, px, py, size, size)
	end
	-- 중심 거리(오른쪽·아래 기준)로 두는 버튼: 터치 클러스터용
	local function putCenter(key, spec)
		put(key, 0.5, 0.5, -spec.fromRight + M.w * 0, -spec.fromBottom, spec.size)
		local b = refs[key]
		if b then
			b.button.AnchorPoint = Vector2.new(0.5, 0.5)
			b.button.Position = UDim2.new(1, -spec.fromRight, 1, -spec.fromBottom)
		end
	end

	if M.mode == "desktop" then
		-- 가운데 핫바: [DASH][BLOCK][ATK][SKILL][ULT]
		local order = {
			{ key = "dashButton", size = M.btnSmall },
			{ key = "guardButton", size = M.btnSmall },
			{ key = "attackButton", size = M.btn },
			{ key = "skillButton", size = M.btn },
			{ key = "ultButton", size = M.btn },
		}
		local total = 0
		for _, item in ipairs(order) do
			total = total + item.size
		end
		total = total + M.btnGap * (#order - 1)
		local x = -total / 2
		for _, item in ipairs(order) do
			put(item.key, 0.5, 1, x + item.size / 2, -M.bottom, item.size)
			x = x + item.size + M.btnGap
		end
	else
		for key, spec in pairs(M.buttons) do
			putCenter(key, spec)
		end
	end

	-- 키캡 배지: PC 만 보인다(터치에는 키보드가 없다)
	for _, key in ipairs({ "attackButton", "skillButton", "ultButton", "guardButton", "dashButton" }) do
		local b = refs[key]
		if b and b.keycap then
			b.keycap.Visible = M.keycaps
		end
	end

	-- 배너 · 리스폰 문구 · 콤보 (가운데 세로 흐름). 터치 클러스터 쪽으로 번지지 않게 폭을 줄인다.
	local function flowWidth(y, h, want)
		local limit = M.w - M.side * 2
		for _, r in ipairs(M.btnRects) do
			if r.y < y + h + 4 and y < r.y + r.h + 4 and r.x > M.w / 2 then
				limit = math.min(limit, 2 * (r.x - 8 - M.w / 2))
			end
		end
		return math.max(60, math.min(want, limit))
	end
	local bannerW = math.min(M.w - M.side * 2, M.slotBarW)
	local infoW = math.min(300, M.w - M.side * 2)
	place(refs.banner, 0.5, 0, 0, M.bannerY, flowWidth(M.bannerY, M.bannerH, bannerW), M.bannerH)
	place(refs.centerInfo, 0.5, 0, 0, M.centerY, flowWidth(M.centerY, 28, infoW), 28)
	place(refs.comboBox, 0.5, 0, 0, M.comboY, flowWidth(M.comboY, 26, infoW), 26)
	return M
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

	-- 롤 타이머: 5초 이하면 골드로 점멸 + 핍이 왼쪽부터 사라진다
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
	local pipRatio = math.clamp(rollIn / math.max(1, Config.SlotRoll.Interval), 0, 1)
	if refs.rollPips then
		local lit = math.ceil(pipRatio * 3)
		for i, pip in ipairs(refs.rollPips) do
			pip.BackgroundTransparency = (i <= lit) and 0.15 or 0.72
		end
	end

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
	refs.ultReady = ready

	local ultBtn = refs.ultButton
	ultBtn.label.Text = ready and "ULT!" or "ULT"
	ultBtn.face.BackgroundColor3 = ready and COLORS.gold or Color3.fromRGB(86, 90, 110)
	ultBtn.baseColor = ultBtn.face.BackgroundColor3
	ultBtn.label.TextColor3 = ready and COLORS.ink or COLORS.paper
	ultBtn.ring.Color = ready and COLORS.gold or COLORS.ink
	ultBtn.charge.Size = UDim2.fromScale(1, ult / gaugeMax)

	refs.koLabel.Text = string.format("KO %d · %d", me.ko or 0, me.streak or 0)

	-- 슬롯 카드
	local synergy = me.synergy or {}
	for i, card in ipairs(refs.slotCards) do
		local kitId = me.slots and me.slots[i] or nil
		if not card.spinning then
			local kit = kitId and KitTable.get(kitId) or nil
			setCardContent(card, kitId, kit and kit.rarity or nil)
			local mark = ""
			if synergy.kind and kitId and kitId == synergy.kitId then
				mark = synergy.kind == "triple" and "x3" or "x2"
			end
			card.synergy.Text = mark
			card.synergyPill.Visible = mark ~= ""
			card.keycap.Visible = refs.keycapsOn ~= false and mark == ""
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

	-- 스킬 버튼: 활성 슬롯 스킬 쿨다운(베일 + 바늘 + 초)
	local activeSlot = me.activeSlot or 1
	if activeSlot < 1 or activeSlot > #refs.slotCards then
		activeSlot = 1
	end
	local activeRemain = me.skillCd and me.skillCd[activeSlot] or 0
	local activeCard = refs.slotCards[activeSlot]
	local activeKit = activeCard and activeCard.kitId and KitTable.get(activeCard.kitId) or nil
	local activeTotal = activeKit and activeKit.skill.cd or 1
	local skillBtn = refs.skillButton
	if activeRemain > 0.05 then
		local ratio = math.clamp(activeRemain / activeTotal, 0, 1)
		skillBtn.veil.Size = UDim2.fromScale(1, ratio)
		skillBtn.needle.Visible = true
		skillBtn.needle.Rotation = 360 * ratio
		skillBtn.cdText.Text = string.format("%.1f", activeRemain)
		skillBtn.label.Text = "SKILL"
		skillBtn.face.BackgroundColor3 = COLORS.turquoiseDark
	else
		skillBtn.veil.Size = UDim2.fromScale(1, 0)
		skillBtn.needle.Visible = false
		skillBtn.needle.Rotation = 0
		skillBtn.cdText.Text = ""
		skillBtn.label.Text = "SKILL"
		skillBtn.face.BackgroundColor3 = COLORS.turquoise
	end
	skillBtn.baseColor = skillBtn.face.BackgroundColor3

	-- 콤보: 1.2초 안에 이어지면 증가
	if refs.comboCount and refs.comboCount > 0 and clock() > (refs.comboUntil or 0) then
		refs.comboCount = 0
		refs.comboBox.Text = ""
	end
	if refs.comboCount and refs.comboCount >= 2 then
		refs.comboBox.Text = string.format("COMBO x%d", refs.comboCount)
	elseif refs.comboCount == 0 and refs.comboBox then
		refs.comboBox.Text = ""
	end

	if not me.alive then
		refs.centerInfo.Text = string.format("RESPAWN %.1f", me.respawnIn or 0)
		refs.centerInfo.TextColor3 = COLORS.red
	else
		refs.centerInfo.Text = ""
	end
end

-- 내가 맞힌 타격을 콤보로 센다(연출 전용, 판정 없음)
function Hud.registerHit(refs, count)
	if not refs then
		return
	end
	refs.comboCount = (refs.comboCount or 0) + (count or 1)
	refs.comboUntil = clock() + 1.2
	if refs.comboBox then
		refs.comboBox.Text = refs.comboCount >= 2 and string.format("COMBO x%d", refs.comboCount) or ""
		local size = 22 + math.min(12, refs.comboCount)
		refs.comboBox.TextSize = size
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
	card.frameStroke.Color = color
	card.flash.BackgroundTransparency = rarityId == "mythic" and 0.05 or 0.3
	TweenService:Create(card.scale, TweenInfo.new(0.09, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Scale = big,
	}):Play()
	burst(refs, card, color)
	sparkle(refs, card, color, rarityId)
	task.delay(0.09, function()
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
			Color = card.frameColor,
		}):Play()
	end)
end

-- 서버 slot_roll 알림: 3장이 함께 돌다가 왼쪽부터 차례로 멈춘다.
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
		card.synergyPill.Visible = false
		card.synergy.Text = ""
		card.keycap.Visible = refs.keycapsOn ~= false
		card.odds.Text = ""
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
				card.synergyPill.Visible = true
				card.keycap.Visible = false
			end
			popCard(refs, card, KitTable.rarityColor(rarityId), token, rarityId)
		end)
	end
end

-- 매 프레임: 도는 중인 카드 글자 교체 + 활성 카드·궁극기 준비 글로우
function Hud.step(refs, dt)
	if not refs or not refs.slotCards then
		return
	end
	refs.spinClock = (refs.spinClock or 0) + dt
	refs.glowClock = (refs.glowClock or 0) + dt
	if refs.ultButton and refs.ultReady then
		local pulse = 0.5 + 0.5 * math.sin(refs.glowClock * 6)
		refs.ultButton.ring.Thickness = 3 + pulse * 2
	end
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
