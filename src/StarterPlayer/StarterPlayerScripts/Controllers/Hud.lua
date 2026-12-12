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

	키 설정/입력 감지
	  ⚙ 버튼(왼쪽, 슬롯 바 아래 줄) → PC 조작키 패널(리바인드 · 기본값 초기화 · 입력 UI 자동/PC/모바일 수동 전환).
	  입력 UI 는 UserInputService:GetLastInputType() 으로 자동 판별한다: 키보드/마우스를 쓰면 PC 하단 핫바(+키캡),
	  터치를 쓰면 모바일 우하단 버튼. 터치스크린 노트북·작은 스튜디오 창에서도 마지막 입력 기준으로 바뀐다.
	순위표: 우상단(KO 칩 아래) 상위 5명 + 내 순위 한 줄. 공간이 없으면 접고 KO 칩 안의 "#순위 / 인원"만 보인다.

	강조: 키캡 배지 · 쿨다운 베일/바늘 · 궁극기 차오름 · 희귀도 프레임 글로우 · x2/x3 시너지 배지
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local TextService = game:GetService("TextService")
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

----------------------------------------------------------------- 카드 글자 맞춤
-- 슬롯 카드 세로 구성(위→아래): 이름 칸(NAME_TOP 부터) · 스킬 줄 · 등급 줄(바닥에서 RARITY_BLOCK).
-- 이름 칸 밖에서 쓰는 세로가 NAME_RESERVE 라서, 이름 칸 높이 = cardH - NAME_RESERVE 가 최대다.
local NAME_TOP, NAME_MAX, NAME_MIN = 4, 14, 9
local NAME_RIGHT = 30 -- 이름 칸 오른쪽에 남기는 폭(쿨다운 숫자 칸 22 + 여백)
local SKILL_H, RARITY_BLOCK = 10, 18
local NAME_RESERVE = NAME_TOP + 1 + SKILL_H + 1 + RARITY_BLOCK
local SKILL_MAX, SKILL_MIN = 10, 8
-- PC 키캡(위 5px + 높이 16)이 보이면 스킬 줄이 그 아래에서 시작해야 한다: 21 + 1 + 스킬 줄 + 1 + 등급 줄 = 51
local KEYCAP_BOTTOM = 21
local KEYCAP_CARD_H = KEYCAP_BOTTOM + 1 + SKILL_H + 1 + RARITY_BLOCK
local SKILL_COLOR = Color3.fromRGB(150, 158, 178)

local widthCache = {}
-- 글자 폭. 실제 클라이언트는 TextService 로 재고, 잴 수 없으면(헤드리스 검사) 보수적으로 추정한다
-- (FredokaOne/GothamBold 대문자 평균 ≈ 0.66em 로 넉넉하게 잡아 실제보다 좁게 판정하는 쪽으로 틀린다).
local function textWidth(text, size, font)
	local key = text .. "|" .. size .. "|" .. tostring(font)
	local cached = widthCache[key]
	if cached then
		return cached
	end
	local ok, w = pcall(function()
		return TextService:GetTextSize(text, size, font or Enum.Font.FredokaOne, Vector2.new(1000, 1000)).X
	end)
	if not ok or type(w) ~= "number" or w <= 0 then
		w = #text * size * 0.66
	end
	widthCache[key] = w
	return w
end
Hud.textWidth = textWidth

local function kitNames(field)
	local out = {}
	for _, kitId in ipairs(KitTable.EnabledOrder) do
		local kit = KitTable.get(kitId)
		if kit then
			if field == "short" then
				out[#out + 1] = kit.short
			elseif kit.skill then
				out[#out + 1] = kit.skill.short or kit.skill.name
			end
		end
	end
	return out
end

-- 이 줄 수·크기에서 text 가 width 안에 잘림 없이 들어가는가. 2줄은 단어 단위로 나누고 한 단어는 한 줄에 들어가야 한다
local function nameFits(text, size, lines, width, charWrap)
	local whole = textWidth(text, size)
	if lines == 1 then
		return whole <= width
	end
	if charWrap then
		-- 단어 하나가 한 줄보다 넓은 좁은 카드: 글자 단위로 두 줄에 나눠 쓴다(말줄임으로 잘리는 것보다 낫다)
		return whole <= width * 2 - size
	end
	local longest = 0
	for word in string.gmatch(text, "%S+") do
		longest = math.max(longest, textWidth(word, size))
	end
	return longest <= width and whole <= width * 2 - size
end

-- 모든 키트 short 가 '…' 없이 다 보이는 이름 칸의 글자 크기와 줄 수. 한 줄로 읽히는 큰 글자를 먼저 쓰고,
-- 안 되면 2줄(가독 한계 11px 까지), 그래도 안 되면 더 작은 글자 순서다. maxH 는 이름 칸에 쓸 수 있는 세로(math.huge 가능).
function Hud.fitName(width, maxH)
	local names = kitNames("short")
	local plan = {}
	for size = NAME_MAX, 11, -1 do
		plan[#plan + 1] = { size, 1 }
	end
	for size = NAME_MAX, 11, -1 do
		plan[#plan + 1] = { size, 2 }
	end
	plan[#plan + 1] = { 10, 1 }
	plan[#plan + 1] = { 10, 2 }
	plan[#plan + 1] = { NAME_MIN, 1 }
	plan[#plan + 1] = { NAME_MIN, 2 }
	plan[#plan + 1] = { 10, 2, true }
	plan[#plan + 1] = { NAME_MIN, 2, true }
	for _, step in ipairs(plan) do
		local size, lines, charWrap = step[1], step[2], step[3]
		if lines * (size + 3) <= maxH then
			local all = true
			for _, text in ipairs(names) do
				if not nameFits(text, size, lines, width, charWrap) then
					all = false
					break
				end
			end
			if all then
				return size, lines
			end
		end
	end
	-- 어떤 조합도 안 맞는 극단적으로 좁은 카드: 최소 글자 + 들어가는 만큼의 줄 수(글자가 칸 안에서 줄바꿈된다)
	return NAME_MIN, (maxH >= 2 * (NAME_MIN + 3)) and 2 or 1
end

-- 스킬 줄(한 줄): 모든 키트 스킬 이름이 width 안에 들어오는 가장 큰 글자 크기. 안 되면 최소 크기
function Hud.fitSkill(width)
	local names = kitNames("skill")
	for size = SKILL_MAX, SKILL_MIN, -1 do
		local all = true
		for _, text in ipairs(names) do
			if textWidth(text, size, Enum.Font.GothamBold) > width then
				all = false
				break
			end
		end
		if all then
			return size
		end
	end
	return SKILL_MIN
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

-- 상단바 실제 높이와 GetGuiInset 의 차이(+여유). 새 상단바에서는 GetGuiInset 이 실제보다 작아
-- ROLL 타이머가 상단바에 잘리는 일이 있었다. 이 값만큼 상단 한 줄을 더 내린다(0~40).
function Hud.topbarExtra()
	local ok, extra = pcall(function()
		local rect = GuiService.TopbarInset
		local applied = GuiService:GetGuiInset().Y
		return rect.Max.Y - applied
	end)
	if ok and type(extra) == "number" then
		return clamp(math.floor(extra + 0.5), 0, 40)
	end
	return 0
end

-- 입력 UI 선택: "auto"(마지막 입력 기준) | "pc" | "touch". ⚙ 패널에서 바꾼다.
Hud.inputMode = "auto"
local lastKnownTouch = nil

local PC_INPUT_TYPES = {
	"Keyboard", "MouseButton1", "MouseButton2", "MouseButton3", "MouseWheel", "MouseMovement",
}

-- 마지막 입력이 터치면 true, 키보드/마우스면 false. 그 외(게임패드·포커스 등)는 직전 판정을 유지한다.
function Hud.detectTouch()
	local ok, last = pcall(function()
		return UserInputService:GetLastInputType()
	end)
	if ok and last ~= nil then
		if last == Enum.UserInputType.Touch then
			lastKnownTouch = true
		else
			for _, name in ipairs(PC_INPUT_TYPES) do
				if last == Enum.UserInputType[name] then
					lastKnownTouch = false
					break
				end
			end
		end
	end
	if lastKnownTouch == nil then
		-- 아직 입력이 없을 때: 키보드가 없고 터치만 되는 기기(폰·태블릿)만 모바일로 본다
		local okT, touchEnabled = pcall(function()
			return UserInputService.TouchEnabled
		end)
		local okK, keyboard = pcall(function()
			return UserInputService.KeyboardEnabled
		end)
		return okT and touchEnabled == true and not (okK and keyboard == true)
	end
	return lastKnownTouch
end

function Hud.isTouch()
	if Hud.inputMode == "touch" then
		return true
	elseif Hud.inputMode == "pc" then
		return false
	end
	return Hud.detectTouch()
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
		M.side, M.top, M.bottom = sc(14), sc(14), sc(14)
		M.statusH, M.timerH, M.koH = sc(68), sc(68), sc(68)
		M.statusW, M.koW = sc(224), sc(152)
		M.cardW, M.cardH, M.cardGap = sc(150), sc(64), sc(6)
		M.btn, M.btnSmall, M.btnGap = sc(84), sc(66), sc(10)
		M.bannerH = sc(44)
		M.slotGapY = sc(8)
	elseif mode == "portrait" then
		M.scale = 1
		M.side, M.top, M.bottom = 10, 12, 12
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
		M.side, M.top, M.bottom = 10, 10, 8
		M.statusH, M.timerH, M.koH = sc(48), sc(48), sc(48)
		M.statusW, M.koW = sc(156), sc(110)
		M.cardW, M.cardH, M.cardGap = sc(100), sc(50), 5
		M.btnGap = 7
		M.bannerH = sc(30)
		M.slotGapY = 6
	end

	-- 상단바가 GetGuiInset 보다 크면 그만큼 더 내린다(ROLL 타이머 잘림 방지)
	M.extraTop = Hud.topbarExtra()
	M.top = M.top + M.extraTop

	-- 슬롯 폭 자동 축소: 3장 + 바 패딩이 화면 안에 들어오게
	local fitCard = math.floor((w - M.side * 2 - 8 - M.cardGap * 2) / 3)
	M.cardW = clamp(math.min(M.cardW, fitCard), 64, 400)

	local baseCardH = M.cardH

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

	-- 상단 한 줄 y, 슬롯 바 아래로 이어지는 세로 흐름.
	-- 카드 높이 하한: 모든 키트 short 가 '…' 없이 보이는 이름 칸(줄 수·글자 크기) + 스킬 줄 + 등급 줄이 다 들어가야 한다.
	-- 이름 칸 폭은 기본 키캡(28px) 기준이다. 긴 키 리바인드로 키캡이 넓어지면 layoutCard 가 글자를 더 줄여 맞춘다.
	-- 카드 폭이 나중에 줄면(가로 부채꼴 버튼 회피) 같은 계산을 다시 돈다.
	M.topY = M.top
	M.slotY = M.topY + M.statusH + M.slotGapY
	local function sizeCards()
		local nameReelX = M.keycaps and 37 or 8
		M.nameSize, M.nameLines = Hud.fitName(math.max(20, M.cardW - nameReelX - NAME_RIGHT), math.huge)
		M.cardH = math.max(baseCardH, NAME_RESERVE + M.nameLines * (M.nameSize + 3), M.keycaps and KEYCAP_CARD_H or 0)
		M.slotBarW = M.cardW * 3 + M.cardGap * 2 + 8
		M.slotBarH = M.cardH + 8
		M.bannerY = M.slotY + M.slotBarH + 6
		M.centerY = M.bannerY + M.bannerH + 4
		M.comboY = M.centerY + 30
		M.flowBottom = M.comboY + 26
	end
	sizeCards()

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
				sizeCards()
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

	-- ⚙ 설정 버튼: 왼쪽 가장자리, 슬롯 바 아래 줄(배너 줄). 위 줄은 상태 패널·슬롯 바가 쓴다.
	M.gearSize = touch and 44 or math.max(36, sc(40))
	M.gear = { x = M.side, y = M.bannerY, w = M.gearSize, h = M.gearSize }
	-- 가운데 흐름 문구는 ⚙ 와 좌우 대칭으로 폭을 줄인다
	M.flowLimitW = math.max(60, w - 2 * (M.gear.x + M.gear.w + 8))

	-- 순위표: KO 칩 아래 우측. 슬롯 바·가운데 문구·버튼과 겹치면 접는다(KO 칩의 "#순위 / 인원" 이 요약을 대신한다)
	local rowH = touch and 16 or math.max(16, sc(19))
	M.boardW = touch and 150 or math.max(150, sc(176))
	M.boardRowH, M.boardHdr = rowH, rowH + 4
	local rows = (Config.FFA.BoardRows or 5) + 1 -- 상위 N + 내 순위 줄
	M.boardMaxH = M.boardHdr + rows * rowH + 8
	M.board = { x = w - M.side - M.boardW, y = M.topY + M.koH + 6, w = M.boardW, h = M.boardMaxH }
	local clearLeft = w / 2 + math.max(M.slotBarW / 2, 150) + 8
	local shown = M.board.x >= clearLeft and M.board.y + M.board.h <= availH - 8
	for _, r in ipairs(M.btnRects) do
		if r.x < M.board.x + M.board.w + 4 and M.board.x < r.x + r.w + 4
			and r.y < M.board.y + M.board.h + 4 and M.board.y < r.y + r.h + 4 then
			shown = false
		end
	end
	M.boardShown = shown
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
-- Sol's RNG 오마주: 반투명 다크 면 + 네 모서리 ┌ ┐ └ ┘ 브라켓 + 하단 라인.
-- 하단 라인 중앙에 등급/확률 태그, 오른쪽 끝에 시너지(x2/x3) 태그가 선을 가로질러 걸친다.
local SLOT_BG = Color3.fromRGB(11, 13, 18) -- #0B0D12
local SLOT_BG_ALPHA, SLOT_BG_ALPHA_ACTIVE = 0.22, 0.1
local REEL_H = 18

-- 금빛 그라데이션(3번 슬롯). 성공하면 true: 대상 색은 흰색 바탕으로 둬야 이중 승산이 안 된다
local function goldGradient(parent, rotation)
	local grad
	local ok = pcall(function()
		local g = Instance.new("UIGradient")
		g.Rotation = rotation
		g.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 150)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 196, 28)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 222, 84)),
		})
		g.Parent = parent
		grad = g
	end)
	return ok and grad or nil
end

local BRACKET_TH = 2

-- 카드 안쪽 요소 배치. 빌드와 리사이즈(applyLayout)가 같은 식을 쓴다.
--   위: [키캡] [릴(이름)]            오른쪽 위: 쿨다운 숫자
--   아래: 등급/확률 줄 + 등급 바      맨 아래 선: 등급 태그(가운데) · 시너지 태그(오른쪽) 걸침
-- 릴 아래변은 항상 등급 줄 윗변보다 위에 있어야 한다(작은 카드·키캡 유무 모두).
function Hud.layoutCard(card, cardW, cardH, keycaps)
	card.cardW, card.cardH = cardW, cardH
	local arm = clamp(math.floor(cardH * 0.26), 8, 15)
	for _, part in ipairs(card.brackets) do
		if card.bracketHoriz[part] then
			part.Size = UDim2.fromOffset(arm, BRACKET_TH)
		else
			part.Size = UDim2.fromOffset(BRACKET_TH, arm)
		end
	end
	card.activeTop.Size = UDim2.new(1, -(arm * 2 + 6), 0, 2)

	-- 긴 키 이름(최대 58px)이 릴·쿨다운 숫자를 밀어내지 않게 키캡 폭에 상한을 둔다
	if keycaps and card.keycap then
		local label = card.keycap:FindFirstChild("KeyText")
		local want = clamp(10 + 7 * #(label and label.Text or ""), 28, 58)
		-- 이름이 잘리지 않는 폭을 먼저 보장하고(가장 긴 kit.short 를 10px 로), 남는 폭만 키캡에 준다. 최소 28px.
		local nameNeed = 0
		for _, text in ipairs(kitNames("short")) do
			nameNeed = math.max(nameNeed, textWidth(text, 10))
		end
		local room = cardW - 5 - 4 - NAME_RIGHT - math.ceil(nameNeed)
		card.keycap.Size = UDim2.fromOffset(math.min(want, math.max(28, room)), 16)
	end

	-- 세로 구성: 이름 칸(위) / 스킬 줄 / 등급 줄. 이름 칸은 남는 세로 안에서 가운데 정렬한다.
	local rarityTop = cardH - RARITY_BLOCK
	local skillTop = rarityTop - 1 - SKILL_H
	local reelX = 8
	if keycaps and card.keycap then
		reelX = 5 + card.keycap.Size.X.Offset + 4
	end
	local reelW = math.max(20, cardW - reelX - NAME_RIGHT)
	-- 모든 키트 short 가 잘리지 않는 글자 크기·줄 수(한 줄이 안 되면 2줄). 줄 높이 = 글자 크기 + 3
	local regionH = skillTop - 1 - NAME_TOP
	local textSize, lines = Hud.fitName(reelW, regionH)
	local reelH = lines * (textSize + 3)
	local reelTop = NAME_TOP + math.max(0, math.floor((regionH - reelH) / 2))
	card.reelH = reelH
	card.nameSize, card.nameLines = textSize, lines
	card.reel.Position = UDim2.fromOffset(reelX, reelTop)
	card.reel.Size = UDim2.fromOffset(reelW, reelH)
	card.name.TextSize = textSize
	card.nameGhost.TextSize = textSize

	local skillW = math.max(20, cardW - 16)
	card.skill.Position = UDim2.fromOffset(8, skillTop)
	card.skill.Size = UDim2.fromOffset(skillW, SKILL_H)
	card.skill.TextSize = Hud.fitSkill(skillW)
	card.rarity.Position = UDim2.fromOffset(8, rarityTop)
	card.rarity.Size = UDim2.fromOffset(math.max(20, cardW - 16 - 24), 9)
	card.rarityBar.Position = UDim2.new(1, -8, 0, rarityTop + 4)

	card.tagW = clamp(cardW - 20, 44, 96)
	Hud.layoutTag(card)
end

-- 등급 태그: 시너지 태그가 켜져 있으면 왼쪽으로 비켜 폭이 시너지 태그 왼쪽 경계를 넘지 않게 한다
function Hud.layoutTag(card)
	local synOn = card.synergyPill.Visible
	if synOn then
		local pillLeft = card.cardW - 5 - card.synergyPill.Size.X.Offset
		card.oddsTag.AnchorPoint = Vector2.new(0, 0.5)
		card.oddsTag.Position = UDim2.new(0, 6, 1, 0)
		card.oddsTag.Size = UDim2.fromOffset(math.max(24, math.min(card.tagW, pillLeft - 6 - 2)), 13)
	else
		card.oddsTag.AnchorPoint = Vector2.new(0.5, 0.5)
		card.oddsTag.Position = UDim2.new(0.5, 0, 1, 0)
		card.oddsTag.Size = UDim2.fromOffset(math.min(card.tagW, card.cardW - 8), 13)
	end
end

local function buildSlotCard(bar, index, M)
	local frameColor = Hud.SLOT_FRAME_COLORS[index]
	local gold = index == 3
	local button = Instance.new("TextButton")
	button.Name = "slotBtn" .. index
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Size = UDim2.fromOffset(M.cardW, M.cardH)
	local baseX = 4 + (index - 1) * (M.cardW + M.cardGap) + M.cardW / 2
	local baseY = 4 + M.cardH / 2
	button.Position = UDim2.fromOffset(baseX, baseY)
	button.BackgroundColor3 = SLOT_BG
	button.BackgroundTransparency = SLOT_BG_ALPHA
	button.BorderSizePixel = 0
	button.AutoButtonColor = false
	button.Text = ""
	button.ClipsDescendants = false
	button.Parent = bar
	corner(button, 3)

	-- 면을 꽉 채우는 테두리 대신 아주 옅은 헤어라인만 둔다(코너 브라켓이 주인공)
	local frameStroke = stroke(button, 1, frameColor)
	frameStroke.Name = "Frame"
	frameStroke.Transparency = 0.72
	local strokeBase = frameColor
	local goldOk = false
	local goldGradients = {} -- 번쩍임 중 잠깐 끌 금빛 그라데이션(색 승산으로 탁해지는 것 방지)
	local function addGold(parent, rotation)
		local g = goldGradient(parent, rotation)
		if g then
			goldGradients[#goldGradients + 1] = g
		end
		return g
	end
	if gold and addGold(frameStroke, 90) then
		goldOk = true
		strokeBase = Color3.new(1, 1, 1)
		frameStroke.Color = strokeBase
	end
	-- 그라데이션이 붙은 경우에만 흰색 바탕(이중 승산 방지). 실패하면 슬롯 색 그대로
	local partBase = goldOk and Color3.new(1, 1, 1) or frameColor

	-- 코너 브라켓 4개(가로·세로 팔 2개씩)
	local brackets, bracketHoriz = {}, {}
	local function bracketPart(name, ax, ay, horizontal)
		local part = frame(button, {
			Name = name,
			AnchorPoint = Vector2.new(ax, ay),
			Position = UDim2.new(ax, ax == 0 and -1 or 1, ay, ay == 0 and -1 or 1),
			Size = UDim2.fromOffset(BRACKET_TH, BRACKET_TH), -- layoutCard 가 팔 길이를 정한다
			BackgroundColor3 = partBase,
		})
		if goldOk then
			addGold(part, 90)
		end
		brackets[#brackets + 1] = part
		bracketHoriz[part] = horizontal
	end
	bracketPart("BrTLh", 0, 0, true)
	bracketPart("BrTLv", 0, 0, false)
	bracketPart("BrTRh", 1, 0, true)
	bracketPart("BrTRv", 1, 0, false)
	bracketPart("BrBLh", 0, 1, true)
	bracketPart("BrBLv", 0, 1, false)
	bracketPart("BrBRh", 1, 1, true)
	bracketPart("BrBRv", 1, 1, false)

	-- 하단 라인(슬롯 색). 태그가 이 선 위에 걸친다
	local bottomLine = frame(button, {
		Name = "BottomLine",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 1, 0),
		Size = UDim2.new(1, 0, 0, 2),
		BackgroundColor3 = partBase,
		BackgroundTransparency = 0.55,
	})
	if goldOk then
		addGold(bottomLine, 0)
	end

	-- 활성 슬롯: 윗변 가운데 라인(브라켓 사이)
	local activeTop = frame(button, {
		Name = "ActiveTop",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.new(1, -30, 0, 2), -- layoutCard 가 브라켓 팔 길이에 맞춘다
		Position = UDim2.new(0.5, 0, 0, 0),
		BackgroundColor3 = partBase,
		Visible = false,
	})
	if goldOk then
		addGold(activeTop, 0)
	end

	local keyPill = keycap(button, tostring(index), false)

	-- 이름 릴: 클립된 창 안에서 글자가 위→아래로 스쳐 간다(Hud.step / 정지 시 감속 트윈)
	local reel = frame(button, {
		Name = "Reel",
		Position = UDim2.fromOffset(8, 6),
		Size = UDim2.new(1, -46, 0, REEL_H),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
	})
	local function reelLabel(labelName)
		local label = textLabel(reel, {
			Name = labelName,
			Size = UDim2.fromScale(1, 1),
			Position = UDim2.fromOffset(0, 0),
			TextSize = 14,
			Font = Enum.Font.FredokaOne,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = "—",
		})
		label.TextStrokeTransparency = 0.55
		-- 이름은 잘리지 않는다: '…' 없이 필요하면 2줄(칸 높이는 Hud.layoutCard 가 줄 수에 맞춘다)
		label.TextTruncate = Enum.TextTruncate.None
		label.TextWrapped = true
		return label
	end
	local name = reelLabel("KitName")
	local nameGhost = reelLabel("KitNameGhost")
	nameGhost.Visible = false

	-- 스킬 줄: 이름 칸과 등급 줄 사이 한 줄(스킬 short name). 한 줄 고정이라 줄바꿈·말줄임 없이 글자 크기를 맞춘다
	local skill = textLabel(button, {
		Name = "SkillName",
		Size = UDim2.fromOffset(math.max(20, M.cardW - 16), SKILL_H),
		Position = UDim2.fromOffset(8, M.cardH - RARITY_BLOCK - 1 - SKILL_H),
		TextSize = SKILL_MAX,
		TextColor3 = SKILL_COLOR,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
	})
	skill.TextTruncate = Enum.TextTruncate.None
	skill.TextWrapped = false

	local rarity = textLabel(button, {
		Name = "Rarity",
		Size = UDim2.new(1, -40, 0, 9),
		Position = UDim2.new(0, 8, 1, -18),
		TextSize = 9,
		TextColor3 = COLORS.steel,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
	})

	local rarityBar = frame(button, {
		Name = "RarityBar",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 1, -14),
		Size = UDim2.fromOffset(18, 2),
		BackgroundColor3 = COLORS.steel,
	})

	-- 하단 선 중앙에 걸친 등급·확률 태그
	local tagW = clamp(M.cardW - 20, 44, 96)
	local oddsTag = frame(button, {
		Name = "OddsTag",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 1, 0),
		Size = UDim2.fromOffset(tagW, 13),
		BackgroundColor3 = SLOT_BG,
		BackgroundTransparency = 0,
		Visible = false,
		ZIndex = 3,
	})
	corner(oddsTag, 2)
	local tagStroke = stroke(oddsTag, 1, frameColor)
	tagStroke.Transparency = 0.35
	if gold and addGold(tagStroke, 90) then
		tagStroke.Color = Color3.new(1, 1, 1)
	end
	local odds = textLabel(oddsTag, {
		Name = "Odds",
		Size = UDim2.fromScale(1, 1),
		TextSize = 9,
		TextColor3 = Color3.fromRGB(150, 158, 178),
		Text = "",
		ZIndex = 4,
	})

	-- 시너지 태그: 하단 선 오른쪽 끝에 걸친다
	local synPill = frame(button, {
		Name = "SynergyPill",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -5, 1, 0),
		Size = UDim2.fromOffset(26, 14),
		BackgroundColor3 = COLORS.gold,
		Visible = false,
		ZIndex = 5,
	})
	corner(synPill, 3)
	local syn = textLabel(synPill, {
		Name = "Synergy",
		Size = UDim2.fromScale(1, 1),
		TextSize = 10,
		Font = Enum.Font.FredokaOne,
		TextColor3 = COLORS.ink,
		Text = "",
		Visible = true,
		ZIndex = 6,
	})

	local cd = frame(button, {
		Name = "Cooldown",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromScale(1, 0),
		BackgroundColor3 = Color3.fromRGB(0, 0, 0),
		BackgroundTransparency = 0.45,
	})
	corner(cd, 3)

	local cdLabel = textLabel(button, {
		Name = "CdText",
		AnchorPoint = Vector2.new(1, 0),
		Size = UDim2.fromOffset(22, 14),
		Position = UDim2.new(1, -6, 0, 4),
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "",
		TextColor3 = COLORS.paper,
	})
	cdLabel.TextStrokeTransparency = 0.4

	local flash = frame(button, {
		Name = "Flash",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BackgroundTransparency = 1,
	})
	corner(flash, 3)

	local scale = Instance.new("UIScale")
	scale.Scale = 1
	scale.Parent = button
	pressFeel(button, scale)

	local card = {
		index = index,
		button = button,
		body = button,
		frameStroke = frameStroke,
		stroke = frameStroke,
		strokeBase = strokeBase,
		partBase = partBase,
		brackets = brackets,
		bracketHoriz = bracketHoriz,
		goldGradients = goldGradients,
		bottomLine = bottomLine,
		activeTop = activeTop,
		keycap = keyPill,
		scale = scale,
		reel = reel,
		name = name,
		nameGhost = nameGhost,
		reelPos = 0,
		reelH = REEL_H,
		skill = skill,
		baseX = baseX,
		baseY = baseY,
		tiltY = 0,
		tweens = {},
		tiltTweens = {},
		flashing = false,
		borderId = 0,
		rarity = rarity,
		odds = odds,
		oddsTag = oddsTag,
		tagW = tagW,
		cardW = M.cardW,
		cardH = M.cardH,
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
		teasePulses = 0,
	}
	Hud.layoutCard(card, M.cardW, M.cardH, true)
	return card
end

-- 등급/확률 태그 문구. 빈 문자열이면 태그를 숨긴다
local function setOdds(card, text, color)
	card.odds.Text = text
	if color then
		card.odds.TextColor3 = color
	end
	card.oddsTag.Visible = text ~= ""
end

-- 시너지 태그(x2/x3). 켜지면 등급 태그가 비켜 선 위에서 겹치지 않는다
local function setSynergy(card, mark)
	card.synergy.Text = mark
	card.synergyPill.Visible = mark ~= ""
	Hud.layoutTag(card)
end

local function setCardContent(card, kitId, rarityId)
	local kit = kitId and KitTable.get(kitId) or nil
	card.kitId = kitId
	if not kit then
		card.name.Text = "—"
		card.name.TextColor3 = COLORS.paper
		card.skill.Text = ""
		card.rarity.Text = ""
		setOdds(card, "")
		card.rarityBar.BackgroundColor3 = Color3.fromRGB(80, 86, 104)
		return
	end
	local rid = rarityId or kit.rarity
	local color = KitTable.rarityColor(rid)
	card.name.Text = kit.short
	card.name.TextColor3 = color
	card.skill.Text = kit.skill and (kit.skill.short or kit.skill.name) or ""
	card.rarityBar.BackgroundColor3 = color
	local weight = Config.SlotRoll.Weights[rid]
	-- 뽑기 표기: 이 슬롯 자리에 그 희귀도가 나올 확률(단일 슬롯 기준) "1 in N"
	local oneIn = (weight and weight > 0) and string.format("1 in %d", math.floor(100 / weight + 0.5)) or ""
	local label = KitTable.Rarities[rid].label
	if rid == "epic" or rid == "mythic" then
		-- 상위 등급은 선 위 태그에 등급명을, 카드 안쪽에 확률을 둔다
		setOdds(card, label, color)
		card.rarity.Text = oneIn
	else
		setOdds(card, oneIn, color)
		card.rarity.Text = label
	end
	card.rarity.TextColor3 = color
end

-- 테두리 평상시 값(활성 슬롯은 더 또렷하게)
local function restState(card)
	if card.active then
		return 2, 0.35, 0, 0
	end
	return 1, 0.72, 0.25, 0.55
end

-- 평상시 테두리 속성 적용. 번쩍임 트윈이 도는 중에는 건드리지 않는다(트윈이 끝나고 borderFlash 가 다시 맞춘다)
local function applyRestBorder(card)
	local thick, strokeAlpha, partAlpha, lineAlpha = restState(card)
	card.frameStroke.Thickness = thick
	card.frameStroke.Transparency = strokeAlpha
	card.frameStroke.Color = card.strokeBase
	for _, part in ipairs(card.brackets) do
		part.BackgroundTransparency = partAlpha
		part.BackgroundColor3 = card.partBase
	end
	card.bottomLine.BackgroundTransparency = lineAlpha
	card.bottomLine.BackgroundColor3 = card.partBase
end

-- force: 상태가 같아도 다시 그린다(빌드 직후·롤 취소)
local function setCardActive(card, active, force)
	if card.active == active and not force then
		return
	end
	card.active = active
	card.body.BackgroundTransparency = active and SLOT_BG_ALPHA_ACTIVE or SLOT_BG_ALPHA
	card.activeTop.Visible = active
	if not card.flashing then
		applyRestBorder(card)
	end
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
	-- 형제끼리만 ZIndex 를 비교한다: 슬롯 태그/빛줄기(자식 ZIndex 3~20)가 설정 패널 위로 비치지 않게
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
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
		Size = UDim2.new(1, -6, 0.56, 0),
		Position = UDim2.new(0, 3, 0.04, 0),
		Font = Enum.Font.FredokaOne,
		Text = "KO 0 · 0",
		TextColor3 = COLORS.ink,
		TextSize = 15,
	})
	-- 내 순위 요약("#4 / 16"): 순위표가 접혀 있어도 항상 보인다
	refs.rankLabel = textLabel(koChip, {
		Name = "RankLabel",
		Size = UDim2.new(1, -6, 0.36, 0),
		Position = UDim2.new(0, 3, 0.6, 0),
		Font = Enum.Font.GothamBold,
		Text = "#- / -",
		TextColor3 = COLORS.turquoiseDark,
		TextSize = 11,
	})

	-- 슬롯 바 -------------------------------------------------------------
	local slotBar = frame(root, {
		Name = "slotBar",
		BackgroundTransparency = 1,
	})
	refs.slotBar = slotBar
	refs.slotCards = {}
	refs.tiltN, refs.tiltAngle = 0, 0
	refs.rollK, refs.rollD = 1, 0
	refs.barEnlarged = false
	-- 롤 시작 때 바 전체를 UIScale 로 키운다(레이아웃·카드 좌표는 건드리지 않는다). 위쪽 가운데가 고정점이라 아래·양옆으로 커진다.
	local barScale = Instance.new("UIScale")
	barScale.Scale = 1
	barScale.Parent = slotBar
	refs.slotScale = barScale
	-- 추세선: 카드 중심을 잇는 금색 선. 카드(ZIndex 1)보다 뒤(0)에 두고 롤 중 기울기와 함께 돈다
	refs.trendLine = frame(slotBar, {
		Name = "RollTrendLine",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(0, Config.Fx.RollTrendThickness),
		BackgroundColor3 = COLORS.gold,
		ZIndex = 0,
		Visible = false,
	})
	for i = 1, Config.SlotRoll.SlotCount do
		local card = buildSlotCard(slotBar, i, Hud.metrics(nil, false))
		refs.slotCards[i] = card
		refs["slotBtn" .. i] = card.button
	end
	for _, card in ipairs(refs.slotCards) do
		setCardActive(card, false, true)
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
		ZIndex = 20, -- 슬롯 바(확대 중)·카드 태그 위에 항상 그려진다(Sibling 모드: 형제 중 가장 위)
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

	-- ⚙ 설정 버튼 ----------------------------------------------------------
	local gear = Instance.new("TextButton")
	gear.Name = "settingsButton"
	gear.AutoButtonColor = false
	gear.BorderSizePixel = 0
	gear.BackgroundColor3 = COLORS.ink2
	gear.BackgroundTransparency = 0.12
	gear.Font = Enum.Font.GothamBold
	gear.Text = "⚙"
	gear.TextSize = 22
	gear.TextColor3 = COLORS.cream
	gear.Parent = root
	corner(gear, 12)
	stroke(gear, 2, COLORS.ink)
	pressFeel(gear)
	refs.gearButton = gear
	gear.Activated:Connect(function()
		Hud.toggleSettings(refs)
	end)

	-- 순위표(상위 N + 내 순위 줄) ---------------------------------------------
	local board = frame(root, {
		Name = "boardPanel",
		BackgroundColor3 = COLORS.ink2,
		BackgroundTransparency = 0.2,
	})
	corner(board, 10)
	stroke(board, 2, COLORS.ink)
	refs.boardPanel = board
	refs.boardHeader = textLabel(board, {
		Name = "Header",
		Position = UDim2.fromOffset(8, 2),
		Size = UDim2.new(1, -16, 0, 16),
		TextSize = 11,
		TextColor3 = COLORS.cream,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "RANKING",
	})
	refs.boardRows = {}
	for i = 1, (Config.FFA.BoardRows or 5) + 1 do
		local row = frame(board, {
			Name = "Row" .. i,
			BackgroundColor3 = COLORS.gold,
			BackgroundTransparency = 1,
			Visible = false,
		})
		corner(row, 5)
		local rank = textLabel(row, {
			Name = "Rank", Size = UDim2.new(0, 26, 1, 0), Position = UDim2.fromOffset(4, 0),
			TextSize = 11, TextColor3 = COLORS.steel, TextXAlignment = Enum.TextXAlignment.Left,
		})
		local name = textLabel(row, {
			Name = "Name", Size = UDim2.new(1, -66, 1, 0), Position = UDim2.fromOffset(30, 0),
			TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
		})
		local ko = textLabel(row, {
			Name = "Ko", AnchorPoint = Vector2.new(1, 0), Size = UDim2.new(0, 32, 1, 0), Position = UDim2.new(1, -4, 0, 0),
			TextSize = 11, TextColor3 = COLORS.gold, TextXAlignment = Enum.TextXAlignment.Right,
		})
		refs.boardRows[i] = { row = row, rank = rank, name = name, ko = ko }
	end

	Hud.buildSettings(refs)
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
	refs.viewport = viewport
	refs.layoutTouch = touch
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
		card.baseX = 4 + (i - 1) * (M.cardW + M.cardGap) + M.cardW / 2
		card.baseY = 4 + M.cardH / 2
		card.button.Position = UDim2.fromOffset(card.baseX, card.baseY + (card.tiltY or 0))
		if card.keycap then
			card.keycap.Visible = M.keycaps
		end
		-- 안쪽 요소(브라켓 팔·릴·등급 줄·태그)도 새 카드 크기에 맞춘다
		Hud.layoutCard(card, M.cardW, M.cardH, M.keycaps)
	end
	-- 롤 도중 리사이즈: 확대 배율·기울기 상승량을 새 화면 크기에 맞춰 다시 정하고(확대 중일 때만),
	-- 기울기·추세선을 새 기준 위치에 맞춰 다시 놓는다(진행 중이던 트윈은 끊고 현재 단계로 고정)
	if refs.barEnlarged then
		local geo = Hud.rollGeometry(refs)
		refs.rollK, refs.rollD = geo.k, geo.d
		pcall(function()
			refs.barTween:Cancel()
		end)
		refs.slotScale.Scale = geo.scale
	end
	Hud.snapTilt(refs)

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
		-- ⚙ 버튼과 같은 줄이면 좌우 대칭으로 줄여 겹치지 않게 한다
		local g = M.gear
		if g and g.y < y + h + 4 and y < g.y + g.h + 4 then
			limit = math.min(limit, M.flowLimitW)
		end
		return math.max(60, math.min(want, limit))
	end
	local bannerW = math.min(M.w - M.side * 2, M.slotBarW)
	local infoW = math.min(300, M.w - M.side * 2)
	refs.flowWidth, refs.bannerW, refs.infoW = flowWidth, bannerW, infoW
	Hud.placeFlow(refs) -- 슬롯 바가 확대 중이면 배너·중앙 문구·콤보가 확대된 아래변 아래

	-- ⚙ 버튼 · 순위표 · 설정 패널
	if refs.gearButton then
		place(refs.gearButton, 0, 0, M.gear.x, M.gear.y, M.gearSize, M.gearSize)
		refs.gearButton.TextSize = math.max(18, math.floor(M.gearSize * 0.55))
	end
	Hud.layoutBoard(refs)
	if refs.settingsPanel then
		local panelW = math.min(M.w - 20, 460)
		local panelH = math.min(M.h - 16, 470)
		place(refs.settingsPanel, 0.5, 0.5, 0, 0, panelW, panelH)
	end
	return M
end

-- 순위표 위치/높이/행 배치(보이는 행 수에 맞춰 높이를 줄인다)
function Hud.layoutBoard(refs)
	local M = refs and refs.metrics
	if not M or not refs.boardPanel then
		return
	end
	local rowsShown = refs.boardRowsShown or 0
	local height = M.boardHdr + rowsShown * M.boardRowH + 8
	place(refs.boardPanel, 0, 0, M.board.x, M.board.y, M.boardW, height)
	refs.boardPanel.Visible = M.boardShown and rowsShown > 0
	refs.boardHeader.TextSize = M.touch and 10 or math.max(11, math.floor(M.boardRowH * 0.6))
	local topShown = refs.boardTopShown or 0
	for i, r in ipairs(refs.boardRows) do
		local slot = (i <= (Config.FFA.BoardRows or 5)) and i or (topShown + 1)
		r.row.Position = UDim2.fromOffset(4, M.boardHdr + (slot - 1) * M.boardRowH)
		r.row.Size = UDim2.new(1, -8, 0, M.boardRowH)
		local size = M.touch and 10 or math.max(11, math.floor(M.boardRowH * 0.6))
		r.rank.TextSize, r.name.TextSize, r.ko.TextSize = size, size, size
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

-- 각성(버서크) 모드: 궁 직후 Config.Awaken.Duration 초 동안 스킬바 4칸(ATK/SKILL/BLOCK/DASH)이
-- 키트의 각성 이름(ult.mode.skills)과 오라 색 테두리로 바뀌고, ULT 칸·궁 바는 남은 시간 게이지로 바뀐다.
-- 단, 각성 중 궁 게이지가 다시 100% 가 되면 궁 바/ULT 칸은 ULT READY(금색) 표시를 유지한다.
-- 이 함수는 표시만 바꾼다(버프 수치는 서버가 적용): 버튼이 보내는 행동(공격/스킬/가드/대시)과 서버 수치는 그대로다.
Hud.AWAKEN_CELLS = {
	{ key = "attackButton", default = "ATK" },
	{ key = "skillButton", default = "SKILL" },
	{ key = "guardButton", default = "BLOCK" },
	{ key = "dashButton", default = "DASH" },
}
Hud.AWAKEN_FALLBACK = { "ATTACK", "SKILL", "GUARD", "DASH" }

function Hud.applyAwaken(refs, me)
	local remain = me and me.awaken or 0
	local on = remain > 0.05
	local kit = on and me.awakenKitId and KitTable.get(me.awakenKitId) or nil
	local mode = kit and kit.ult and kit.ult.mode or nil
	local names = mode and mode.skills or Hud.AWAKEN_FALLBACK
	local aura = mode and mode.aura or COLORS.gold
	local gaugeName = mode and mode.gauge or "AWAKEN"
	if on == (refs.awakenOn == true) and not on then
		return
	end
	refs.awakenOn = on
	for index, cell in ipairs(Hud.AWAKEN_CELLS) do
		local btn = refs[cell.key]
		if btn then
			if on then
				btn.label.Text = names[index] or cell.default
				btn.label.TextScaled = true
				btn.ring.Color = aura
				btn.awakened = true
			elseif btn.awakened then
				btn.label.Text = cell.default
				btn.label.TextScaled = false
				btn.ring.Color = COLORS.ink
				btn.awakened = false
			end
		end
	end
	local ultBtn = refs.ultButton
	if on then
		local duration = math.max(1, Config.Awaken.Duration)
		local ratio = math.clamp(remain / duration, 0, 1)
		-- 각성 중에도 궁 게이지가 다시 가득 차면 ULT READY 가 우선한다(궁은 실제로 쓸 수 있다).
		-- 이때 바는 금색 가득, 텍스트는 READY + 각성 남은 시간, ULT 칸은 Hud.update 가 칠한 금색 "ULT!" 를 그대로 둔다.
		if refs.ultReady then
			refs.ultText.Text = string.format("ULT READY · %s %ds", gaugeName, math.ceil(remain))
		else
			refs.ultText.Text = string.format("%s %ds", gaugeName, math.ceil(remain))
			refs.ultFill.Size = UDim2.fromScale(ratio, 1)
			refs.ultFill.BackgroundColor3 = aura
			if ultBtn then
				ultBtn.label.Text = string.format("%ds", math.ceil(remain))
				ultBtn.face.BackgroundColor3 = aura
				ultBtn.baseColor = aura
				ultBtn.label.TextColor3 = COLORS.ink
				ultBtn.ring.Color = aura
				ultBtn.charge.Size = UDim2.fromScale(1, ratio)
			end
		end
	end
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
	Hud.updateBoard(refs, state)

	-- 슬롯 카드
	local synergy = me.synergy or {}
	refs.lastMe = me
	-- 한 장이라도 돌고 있으면 시너지 배지는 건드리지 않는다: 먼저 멈춘 카드에 서버 상태의 x2/x3 가 미리 뜨면 스포일.
	-- 배지는 마지막 슬롯이 멈출 때 playRoll 이 켠다.
	local anySpinning = false
	for _, card in ipairs(refs.slotCards) do
		if card.spinning then
			anySpinning = true
			break
		end
	end
	for i, card in ipairs(refs.slotCards) do
		local kitId = me.slots and me.slots[i] or nil
		if not card.spinning then
			local kit = kitId and KitTable.get(kitId) or nil
			setCardContent(card, kitId, kit and kit.rarity or nil)
			local mark = ""
			if synergy.kind and kitId and kitId == synergy.kitId then
				mark = synergy.kind == "triple" and "x3" or "x2"
			end
			if not anySpinning then
				setSynergy(card, mark)
			end
			card.keycap.Visible = refs.keycapsOn ~= false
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

	-- 각성 모드: 위에서 쓴 SKILL 문구와 궁 바/ULT 칸을 각성 표시로 덮어쓴다(궁 게이지가 가득이면 READY 유지).
	-- 끝나면 기본 문구로 되돌린다(ULT 칸은 위 update 가 매 프레임 다시 칠한다)
	Hud.applyAwaken(refs, me)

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
-- 트윈 추적: 재롤·정지·취소 때 카드별로 한꺼번에 Cancel 한다
local function playTracked(card, inst, info, goals)
	local tween = TweenService:Create(inst, info, goals)
	local list = card.tweens
	if #list >= 40 then
		for _ = 1, 20 do
			table.remove(list, 1)
		end
	end
	list[#list + 1] = tween
	tween:Play()
	return tween
end

local function cancelTweens(card)
	for _, tween in ipairs(card.tweens) do
		pcall(function()
			tween:Cancel()
		end)
	end
	card.tweens = {}
	card.tiltTweens = {}
end

-- 카드 연출의 중심: 기울기 목표 위치(기준 + y 오프셋). 트윈이 아직 도는 중이어도 링·별·빛줄기가 목표에 맞는다
local function cardCenter(card)
	return card.baseX, card.baseY + (card.tiltY or 0)
end

----------------------------------------------------------------- 2D 기울기 그래프
-- 왼쪽부터 잠긴 슬롯 수 n(0..3). 모든 카드가 -RollTiltDeg × n 도 기울고, 카드 i 는 -(i-1) × RollTiltStepY × n px 올라간다.
-- 카드 중심을 잇는 추세선(RollTrendLine)이 같은 기울기로 따라 돌아, 3개가 잠기면 오른쪽 위로 뻗는 계단 그래프가 된다.
local atan2 = math.atan2 or function(y, x)
	return math.atan(y, x)
end

-- k: y 상승량 배율(0..1), d: 모든 카드를 아래로 내리는 px(최대 RollTiltMaxDrop). 기본값 1, 0 은 스펙 수치 그대로다.
-- Hud.rollGeometry 가 화면 크기에 맞춰 정한다(위 줄 칩·터치 버튼·상단바 침범 방지).
function Hud.tiltFor(n, i, k, d)
	local fx = Config.Fx
	if n == 0 then
		return 0, 0
	end
	return -fx.RollTiltDeg * n, (k or 1) * -(i - 1) * fx.RollTiltStepY * n + (d or 0) * n / Config.SlotRoll.SlotCount
end

-- 추세선 목표 상태(1번~마지막 카드 중심을 잇는 선분)
local function trendGoal(refs, n)
	local cards = refs.slotCards
	local first, last = cards[1], cards[#cards]
	local _, y1 = Hud.tiltFor(n, 1, refs.rollK, refs.rollD)
	local _, y2 = Hud.tiltFor(n, #cards, refs.rollK, refs.rollD)
	local x1, yy1 = first.baseX, first.baseY + y1
	local x2, yy2 = last.baseX, last.baseY + y2
	local dx, dy = x2 - x1, yy2 - yy1
	return {
		Position = UDim2.fromOffset((x1 + x2) / 2, (yy1 + yy2) / 2),
		Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy), Config.Fx.RollTrendThickness),
		Rotation = math.deg(atan2(dy, dx)),
	}
end

local function cancelTilt(refs)
	for _, card in ipairs(refs.slotCards) do
		for _, tween in ipairs(card.tiltTweens or {}) do
			pcall(function()
				tween:Cancel()
			end)
		end
		card.tiltTweens = {}
	end
	for _, tween in ipairs(refs.trendTweens or {}) do
		pcall(function()
			tween:Cancel()
		end)
	end
	refs.trendTweens = {}
end

-- 기울기 n 단계를 적용한다. info 가 있으면 그 트윈으로, 없으면 즉시(진행 중 트윈은 끊는다).
local function applyTilt(refs, n, info)
	if not refs or not refs.slotCards then
		return
	end
	cancelTilt(refs)
	refs.tiltN = n
	refs.tiltAngle = (n == 0) and 0 or -Config.Fx.RollTiltDeg * n
	for i, card in ipairs(refs.slotCards) do
		local rot, y = Hud.tiltFor(n, i, refs.rollK, refs.rollD)
		card.tiltY = y
		local pos = UDim2.fromOffset(card.baseX, card.baseY + y)
		if info then
			local tween = playTracked(card, card.button, info, { Rotation = rot, Position = pos })
			card.tiltTweens[#card.tiltTweens + 1] = tween
		else
			card.button.Rotation = rot
			card.button.Position = pos
		end
	end
	local line = refs.trendLine
	if line then
		local goal = trendGoal(refs, n)
		if n >= 1 then
			line.Visible = true
		end
		if info and line.Visible then
			local tween = TweenService:Create(line, info, goal)
			refs.trendTweens[#refs.trendTweens + 1] = tween
			tween:Play()
		else
			line.Position, line.Size, line.Rotation = goal.Position, goal.Size, goal.Rotation
		end
	end
end

-- 슬롯이 하나 잠길 때마다 호출한다(n = 잠긴 슬롯 수)
function Hud.setTilt(refs, n)
	applyTilt(refs, n, TweenInfo.new(Config.Fx.RollTiltStepTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out))
end

-- 3번째 정지 뒤: 회전·y 를 0 으로 탄성 복귀(Back Out). 추세선도 같이 수평으로 돌아온다
function Hud.returnTilt(refs)
	applyTilt(refs, 0, TweenInfo.new(Config.Fx.RollTiltReturnTime, Enum.EasingStyle.Back, Enum.EasingDirection.Out))
end

-- 기울기를 현재 단계로 즉시 고정(리사이즈·취소). n 을 주면 그 단계로
function Hud.snapTilt(refs, n)
	applyTilt(refs, n or refs.tiltN or 0, nil)
end

-- 롤 중 슬롯 바(확대 + 3번 정지 기울기)가 다른 HUD 를 침범하지 않게 배율 scale, y 상승 배율 k, 아래로 내림 d 를 정한다.
-- 장애물: 위 줄 칩(상태 패널·ROLL 타이머·KO 칩) · 가로 터치 버튼(M.btnRects) · 순위표(보일 때) · 화면 가장자리/상단바(y<0).
-- ⚙ 버튼은 s > 1 확대 시에만 넣는다(s=1 은 폰 세로에서 1번 카드의 회전 아래 모서리와 위 칩 사이를 동시에 만족시킬 수 없어(각각 ~1px) 예외로 둔다).
-- n = 0..슬롯 수 각 단계의 회전 카드 외접 사각형(UIScale 반영)이 모두 장애물과 겹치지 않는 후보 중
-- 0.35×(scale-1)/(RollBarScale-1) + k 가 가장 큰 조합을 고른다. 넓은 화면은 (RollBarScale, 1, 0) 그대로, 좁은 폰은 scale≈1 · k↓.
-- 카드 자신의 펑(RollPopScale, 0.09초)은 포함하지 않는다.
function Hud.rollGeometry(refs)
	local fx = Config.Fx
	local M = refs and refs.metrics
	local want = fx.RollBarScale
	local count = refs and refs.slotCards and #refs.slotCards or 0
	if not M or count == 0 then
		return { scale = want, k = 1, d = 0 }
	end
	local obstacles = {}
	-- onlyLast: 마지막(가장 높이 올라가는) 카드만 피한다. ROLL 타이머는 가운데 카드 바로 위에 있어서 2번 카드까지 피하면 계단이 사라진다
	-- onlyEnlarged: 확대(s>1)일 때만 피한다(1배 롤은 폰 세로에서 ⚙ 와 1번 카드 모서리가 ~2px 겹치는 걸 허용)
	local function add(x, y, w, h, onlyLast, onlyEnlarged)
		obstacles[#obstacles + 1] = { x0 = x, y0 = y, x1 = x + w, y1 = y + h, onlyLast = onlyLast, onlyEnlarged = onlyEnlarged }
	end
	add(M.side, M.topY, M.statusW, M.statusH)
	add(M.timerX - M.timerW / 2, M.topY, M.timerW, M.timerH, true)
	add(M.w - M.side - M.koW, M.topY, M.koW, M.koH)
	for _, r in ipairs(M.btnRects or {}) do
		add(r.x, r.y, r.w, r.h)
	end
	if M.boardShown and M.board then
		add(M.board.x, M.board.y, M.board.w, M.board.h)
	end
	if M.gear then
		add(M.gear.x, M.gear.y, M.gear.w, M.gear.h, false, true)
	end

	local cardW, cardH, gap = M.cardW, M.cardH, M.cardGap
	local barW = M.slotBarW
	local function fits(s, k, d)
		for n = 0, count do
			local theta = math.rad(fx.RollTiltDeg * n)
			local sin, cos = math.sin(theta), math.cos(theta)
			local halfW = (cardW / 2 * cos + cardH / 2 * sin) * s
			local halfH = (cardW / 2 * sin + cardH / 2 * cos) * s
			for i = 1, count do
				local lx = 4 + (i - 1) * (cardW + gap) + cardW / 2
				local ly = 4 + cardH / 2 + select(2, Hud.tiltFor(n, i, k, d))
				local cx = M.w / 2 + (lx - barW / 2) * s
				local cy = M.slotY + ly * s
				local x0, x1, y0, y1 = cx - halfW, cx + halfW, cy - halfH, cy + halfH
				if x0 < 0 or x1 > M.w or y0 < 0 then
					return false
				end
				for _, ob in ipairs(obstacles) do
					if (not ob.onlyLast or i == count) and (not ob.onlyEnlarged or s > 1.0001) and x0 < ob.x1 - 0.5 and ob.x0 < x1 - 0.5 and y0 < ob.y1 - 0.5 and ob.y0 < y1 - 0.5 then
						return false
					end
				end
			end
		end
		return true
	end

	local sMax = math.max(1, math.min(want, (M.w - M.side * 2) / math.max(1, barW)))
	local best, bestScore = nil, -1
	local span = math.max(want - 1, 1e-6)
	-- 후보 배율: sMax 에서 0.05 씩 내려가되, 1.00 은 항상 마지막에 명시적으로 평가한다
	-- (sMax=1.08 처럼 0.05 간격이 1.0 에 안 떨어지면 1배 후보가 통째로 빠지던 경계 버그)
	local candidates = {}
	local s = sMax
	while s > 1 + 1e-9 do
		candidates[#candidates + 1] = math.max(1, math.floor(s * 100 + 1e-6) / 100)
		s = s - 0.05
	end
	if #candidates == 0 or candidates[#candidates] > 1 then
		candidates[#candidates + 1] = 1
	end
	for _, sc in ipairs(candidates) do
		for ki = 10, 0, -1 do
			local k = ki / 10
			for d = 0, fx.RollTiltMaxDrop do
				local score = 0.35 * (sc - 1) / span + k -- 기울기 계단이 이 연출의 주인공이라 확대보다 가중
				if score > bestScore and fits(sc, k, d) then
					best, bestScore = { scale = sc, k = k, d = d }, score
					break -- 같은 s,k 에서는 d 가 작을수록 좋다
				end
			end
		end
	end
	-- 어떤 조합도 안 맞는 극단적으로 좁은 화면: 확대·상승 없이 최대로 내린 상태
	return best or { scale = 1, k = 0, d = fx.RollTiltMaxDrop }
end

function Hud.barScaleFor(refs)
	return Hud.rollGeometry(refs).scale
end

-- 가운데 세로 흐름(결과 배너 → 중앙 문구 → 콤보)은 한 덩어리다.
-- 슬롯 바가 확대돼 있으면 배너가 확대된 아래변(+RollBannerGap) 아래로 내려가는 만큼 셋이 함께 내려가 서로 겹치지 않는다.
local FLOW_KEYS = { "banner", "centerInfo", "comboBox" }

function Hud.flowShift(refs, s)
	local M = refs.metrics
	if s > 1.0001 then
		return math.max(0, M.slotY + M.slotBarH * s + Config.Fx.RollBannerGap - M.bannerY)
	end
	return 0
end

-- 흐름 요소 key 의 (y, 폭, 높이). 폭은 가로 버튼·⚙ 를 피한다
function Hud.flowRect(refs, key, s)
	local M = refs.metrics
	local base, h, want
	if key == "banner" then
		base, h, want = M.bannerY, M.bannerH, refs.bannerW
	elseif key == "centerInfo" then
		base, h, want = M.centerY, 28, refs.infoW
	else
		base, h, want = M.comboY, 26, refs.infoW
	end
	local y = base + Hud.flowShift(refs, s)
	return y, refs.flowWidth(y, h, want), h
end

function Hud.bannerRect(refs, s)
	return Hud.flowRect(refs, "banner", s)
end

function Hud.placeFlow(refs)
	if not refs or not refs.banner or not refs.metrics or not refs.flowWidth then
		return
	end
	refs.flowTweens = refs.flowTweens or {}
	for _, tween in ipairs(refs.flowTweens) do
		pcall(function()
			tween:Cancel()
		end)
	end
	refs.flowTweens = {}
	local s = refs.slotScale and refs.slotScale.Scale or 1
	for _, key in ipairs(FLOW_KEYS) do
		local y, w, h = Hud.flowRect(refs, key, s)
		place(refs[key], 0.5, 0, 0, y, w, h)
	end
end

local function tweenBarScale(refs, target)
	if not refs.slotScale then
		return
	end
	pcall(function()
		refs.barTween:Cancel()
	end)
	local info = TweenInfo.new(Config.Fx.RollBarScaleTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	refs.barTween = TweenService:Create(refs.slotScale, info, { Scale = target })
	refs.barTween:Play()
	-- 결과 배너·중앙 문구·콤보는 확대된 바 아래로 함께 비킨다(같은 시간에 오가게)
	if refs.banner and refs.metrics and refs.flowWidth then
		for _, tween in ipairs(refs.flowTweens or {}) do
			pcall(function()
				tween:Cancel()
			end)
		end
		refs.flowTweens = {}
		for _, key in ipairs(FLOW_KEYS) do
			local y, w, h = Hud.flowRect(refs, key, target)
			local tween = TweenService:Create(refs[key], info, {
				Position = UDim2.new(0.5, 0, 0, y),
				Size = UDim2.fromOffset(w, h),
			})
			refs.flowTweens[#refs.flowTweens + 1] = tween
			tween:Play()
		end
	end
end

local function burst(refs, card, color)
	local ring = Instance.new("Frame")
	ring.Name = "RollBurst"
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	local size = card.button.Size
	local cx, cy = cardCenter(card)
	ring.Position = UDim2.fromOffset(cx, cy)
	ring.Size = size
	ring.BackgroundTransparency = 1
	ring.BorderSizePixel = 0
	ring.Parent = refs.slotBar
	corner(ring, 10)
	local line = stroke(ring, 4, color)
	local w, h = size.X.Offset, size.Y.Offset
	playTracked(card, ring, TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = UDim2.fromOffset(w * 1.7, h * 1.9),
	})
	playTracked(card, line, TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Transparency = 1,
		Thickness = 1,
	})
	task.delay(0.45, function()
		pcall(function()
			ring:Destroy()
		end)
	end)
end

-- 당첨 팝인 별 폭죽: 희귀도가 높을수록 많이, 미식은 금색/흰색이 번갈아 튄다
local RARITY_STARS = { common = 0, uncommon = 4, rare = 7, epic = 11, mythic = 18 }
local function sparkle(refs, card, color, rarityId)
	local count = RARITY_STARS[rarityId] or 0
	local bx, by = cardCenter(card)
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
		playTracked(card, star, info, {
			Position = UDim2.fromOffset(bx + math.cos(angle) * reach, by + math.sin(angle) * reach * 0.7 - 6),
			Size = UDim2.fromOffset(2, 2),
			Rotation = 225,
			BackgroundTransparency = 1,
		})
		task.delay(0.75, function()
			pcall(function()
				star:Destroy()
			end)
		end)
	end
end

-- 테두리 번쩍: 브라켓·하단 라인·헤어라인이 color 로 튀었다가 평상시 색으로 돌아온다(맥박/당첨 공용)
-- 도는 동안 card.flashing 이라 setCardActive 가 같은 속성을 덮어쓰지 않는다. 끝나면 현재 상태로 다시 맞춘다.
local function setGoldGradients(card, on)
	for _, g in ipairs(card.goldGradients) do
		g.Enabled = on
	end
end

local function borderFlash(card, color, peak, dur)
	local thick, strokeAlpha, partAlpha, lineAlpha = restState(card)
	local info = TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	card.borderId = card.borderId + 1
	local id = card.borderId
	card.flashing = true
	setGoldGradients(card, false) -- 금빛 그라데이션 × 번쩍임 색이 곱해져 탁해지는 것을 막는다
	card.frameStroke.Color = color
	card.frameStroke.Thickness = peak
	card.frameStroke.Transparency = 0
	playTracked(card, card.frameStroke, info, {
		Thickness = thick,
		Transparency = strokeAlpha,
		Color = card.strokeBase,
	})
	for _, part in ipairs(card.brackets) do
		part.BackgroundColor3 = color
		part.BackgroundTransparency = 0
		playTracked(card, part, info, { BackgroundColor3 = card.partBase, BackgroundTransparency = partAlpha })
	end
	card.bottomLine.BackgroundColor3 = color
	card.bottomLine.BackgroundTransparency = 0
	playTracked(card, card.bottomLine, info, { BackgroundColor3 = card.partBase, BackgroundTransparency = lineAlpha })
	task.delay(dur + 0.03, function()
		if card.borderId == id then
			card.flashing = false
			setGoldGradients(card, true)
			applyRestBorder(card)
		end
	end)
end

-- 카드 한 장이 "펑": 작게 시작 → 크게 튀어나옴 → 바운스로 안착(+ 흰 플래시, 충격 링).
-- 회전은 건드리지 않는다: 카드 회전·y 는 Hud.setTilt/returnTilt(기울기 그래프)가 단독으로 쓴다.
local function popCard(refs, card, color, token, rarityId)
	local big = Config.Fx.RollPopScale
	card.scale.Scale = 0.55
	card.flash.BackgroundTransparency = rarityId == "mythic" and 0.05 or 0.3
	playTracked(card, card.scale, TweenInfo.new(0.09, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Scale = big,
	})
	borderFlash(card, color, 4, 0.34)
	burst(refs, card, color)
	sparkle(refs, card, color, rarityId)
	task.delay(0.09, function()
		if token and refs.rollToken ~= token then
			return
		end
		playTracked(card, card.scale, TweenInfo.new(0.34, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Scale = 1,
		})
		playTracked(card, card.flash, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			BackgroundTransparency = 1,
		})
	end)
end

-- 3번 슬롯 시너지 예고: 테두리가 두 번 맥박처럼 번쩍인다(2번이 멈춘 뒤 ~ 3번이 멈추기 전)
function Hud.synergyTease(refs, card, color, token)
	if not refs or not card or (token and refs.rollToken ~= token) or not card.spinning then
		return
	end
	card.teasePulses = (card.teasePulses or 0) + 1
	borderFlash(card, color:Lerp(Color3.new(1, 1, 1), 0.45), 5, Config.Fx.RollTeaseLead * 0.5)
end

local function destroyBeam(refs, entry)
	pcall(function()
		entry.tween:Cancel()
	end)
	pcall(function()
		entry.beam:Destroy()
	end)
	for i, e in ipairs(refs.activeBeams) do
		if e == entry then
			table.remove(refs.activeBeams, i)
			break
		end
	end
end

-- Epic/Mythic 당첨: 슬롯 주변에만 0.4초 빛줄기(세로 한 줄, 슬롯 바 높이 안팎). 전투 시야는 가리지 않는다.
function Hud.slotBeam(refs, card, color, rarityId)
	if not refs or not card or not refs.slotBar or (rarityId ~= "epic" and rarityId ~= "mythic") then
		return
	end
	refs.activeBeams = refs.activeBeams or {}
	local dur = Config.Fx.RollBeamTime
	local cx, cy = cardCenter(card)
	local h = card.button.Size.Y.Offset
	local function shaft(widthRatio, tint, alpha, name)
		while #refs.activeBeams >= 6 do
			destroyBeam(refs, refs.activeBeams[1])
		end
		local beam = Instance.new("Frame")
		beam.Name = name
		beam.AnchorPoint = Vector2.new(0.5, 0.5)
		beam.Position = UDim2.fromOffset(cx, cy)
		beam.Size = UDim2.fromOffset(card.cardW * widthRatio, h * 1.7)
		beam.BackgroundColor3 = tint
		beam.BackgroundTransparency = alpha
		beam.BorderSizePixel = 0
		beam.ZIndex = 20
		beam.Parent = refs.slotBar
		pcall(function()
			-- 위아래 끝이 사라지는 빛줄기
			local g = Instance.new("UIGradient")
			g.Rotation = 90
			g.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.5, 0),
				NumberSequenceKeypoint.new(1, 1),
			})
			g.Parent = beam
		end)
		local tween = TweenService:Create(beam, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = UDim2.fromOffset(card.cardW * widthRatio * 0.3, h * 2.1),
			BackgroundTransparency = 1,
		})
		local entry = { beam = beam, tween = tween }
		refs.activeBeams[#refs.activeBeams + 1] = entry
		tween:Play()
		task.delay(dur + 0.06, function()
			destroyBeam(refs, entry)
		end)
	end
	shaft(0.62, color, 0.35, "RollBeam")
	if rarityId == "mythic" then
		shaft(0.2, Color3.new(1, 1, 1), 0.15, "RollBeamCore")
	end
end

-- 롤 일정(Hud 연출·Fx 효과음·결과 문구가 같은 식을 쓴다).
-- 1·2번이 같은 작품이면 2번 정지 → 맥박 1 → 맥박 2 → 3번 정지 순서가 되도록 3번 정지를 늦춘다
-- (예고가 2번 정지 전에 시작해 "곧 시너지" 를 미리 흘리지 않게).
function Hud.rollSchedule(slots)
	local first, gap = Config.Fx.RollFirstStop, Config.Fx.RollStagger
	local count = Config.SlotRoll.SlotCount
	local stops = {}
	for i = 1, count do
		stops[i] = first + (i - 1) * gap
	end
	local sched = { stops = stops, tease = false, beats = {} }
	if count >= 3 and slots and slots[1] ~= nil and slots[1] == slots[2] then
		local lead = Config.Fx.RollTeaseLead
		local b0 = stops[2] + Config.Fx.RollTeaseDelay
		sched.tease = true
		sched.beats = { b0, b0 + lead * 0.5 }
		stops[count] = math.max(stops[count], b0 + lead)
	end
	-- settle: 마지막 정지 +RollSettleDelay(결과 문구·효과음). total: settle +RollResultHold(슬롯 바 원복 등 롤 연출 종료)
	sched.settle = stops[count] + Config.Fx.RollSettleDelay
	sched.total = sched.settle + Config.Fx.RollResultHold
	return sched
end

-- 진행 중인 롤 연출을 모두 끊고 카드를 평상시로 되돌린다(재롤·KO·사망·리스폰).
-- 예약된 정지·맥박 콜백은 토큰이 바뀌어 아무 일도 하지 않는다.
function Hud.cancelRoll(refs)
	if not refs or not refs.slotCards then
		return
	end
	refs.rollToken = (refs.rollToken or 0) + 1
	refs.activeBeams = refs.activeBeams or {}
	while #refs.activeBeams > 0 do
		destroyBeam(refs, refs.activeBeams[1])
	end
	if refs.slotBar then
		for _, child in ipairs(refs.slotBar:GetChildren()) do
			if child.Name == "RollBurst" or child.Name == "RollStar" then
				pcall(function()
					child:Destroy()
				end)
			end
		end
	end
	-- 기울기·추세선·슬롯 바 확대 원복(회전·y·추세선 전부 0/수평)
	cancelTilt(refs)
	Hud.snapTilt(refs, 0)
	if refs.trendLine then
		refs.trendLine.Visible = false
	end
	pcall(function()
		refs.barTween:Cancel()
	end)
	if refs.slotScale then
		refs.slotScale.Scale = 1
	end
	refs.barEnlarged = false
	Hud.placeFlow(refs) -- 확대 중 내려가 있던 배너·중앙 문구·콤보를 제자리로
	local me = refs.lastMe
	local synergy = me and me.synergy or {}
	for i, card in ipairs(refs.slotCards) do
		cancelTweens(card)
		card.spinning = false
		card.reelStop = (card.reelStop or 0) + 1
		card.scale.Scale = 1
		card.button.Rotation = 0
		card.flash.BackgroundTransparency = 1
		card.nameGhost.Visible = false
		card.name.Position = UDim2.fromOffset(0, 0)
		card.nameGhost.Position = UDim2.fromOffset(0, -card.reelH)
		card.borderId = card.borderId + 1
		card.flashing = false
		setGoldGradients(card, true)
		setCardActive(card, card.active, true)
		if me then
			-- 마지막 서버 상태의 슬롯으로 글자·태그를 되돌린다
			local kitId = me.slots and me.slots[i] or nil
			local kit = kitId and KitTable.get(kitId) or nil
			setCardContent(card, kitId, kit and kit.rarity or nil)
			local mark = ""
			if synergy.kind and kitId and kitId == synergy.kitId then
				mark = synergy.kind == "triple" and "x3" or "x2"
			end
			setSynergy(card, mark)
		end
		card.keycap.Visible = refs.keycapsOn ~= false
	end
end

-- 서버 slot_roll 알림: 3장이 함께 돌다가 왼쪽부터 차례로 멈춘다.
function Hud.playRoll(refs, payload)
	if not refs or not payload or not payload.slots then
		return
	end
	Hud.cancelRoll(refs) -- 이전 롤의 트윈·빛줄기·예약 콜백 정리
	refs.rollToken = (refs.rollToken or 0) + 1
	local token = refs.rollToken
	local order = KitTable.EnabledOrder
	-- 롤 시작: 슬롯 바 확대(결과 확인 뒤 원복). 화면 크기에 맞춘 배율·기울기 상승 배율을 한 번에 정한다
	local geo = Hud.rollGeometry(refs)
	refs.rollK, refs.rollD = geo.k, geo.d
	refs.barEnlarged = true
	tweenBarScale(refs, geo.scale)
	for _, card in ipairs(refs.slotCards) do
		card.spinning = true
		card.cooldown.Size = UDim2.fromScale(1, 0)
		card.cdText.Text = ""
		card.skill.Text = ""
		setSynergy(card, "")
		setOdds(card, "")
		card.rarityBar.BackgroundColor3 = Color3.fromRGB(120, 126, 146)
		card.rarity.Text = ""
		-- 릴 초기화: 현재 글자가 y=0, 들어올 글자는 위(-H)에서 내려온다
		card.reelPos = 0
		card.name.Position = UDim2.fromOffset(0, 0)
		card.nameGhost.Position = UDim2.fromOffset(0, -card.reelH)
		local kit = KitTable.get(order[((card.index * 3) % #order) + 1])
		card.nameGhost.Text = kit and kit.short or "—"
		card.nameGhost.TextColor3 = kit and KitTable.rarityColor(kit.rarity) or COLORS.paper
		card.nameGhost.Visible = true
	end
	local sched = Hud.rollSchedule(payload.slots)
	local count = #refs.slotCards
	local synergy = payload.synergy or {}
	for i, card in ipairs(refs.slotCards) do
		task.delay(sched.stops[i], function()
			if refs.rollToken ~= token then
				return
			end
			local kitId = payload.slots[i]
			local rarityId = payload.rarities and payload.rarities[i] or nil
			-- 감속 정지: 지금 보이는 글자는 아래로 빠지고, 확정 글자가 위에서 Quad Out 으로 내려와 선다
			local prevText, prevColor = card.name.Text, card.name.TextColor3
			local curY = clamp(card.name.Position.Y.Offset, 0, card.reelH)
			card.spinning = false
			setCardContent(card, kitId, rarityId)
			local H = card.reelH
			local stopId = (card.reelStop or 0) + 1
			card.reelStop = stopId
			card.nameGhost.Text = prevText
			card.nameGhost.TextColor3 = prevColor
			card.nameGhost.Position = UDim2.fromOffset(0, curY)
			card.nameGhost.Visible = true
			card.name.Position = UDim2.fromOffset(0, curY - H)
			local decel = TweenInfo.new(Config.Fx.RollDecelTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			playTracked(card, card.name, decel, { Position = UDim2.fromOffset(0, 0) })
			playTracked(card, card.nameGhost, decel, { Position = UDim2.fromOffset(0, H) })
			task.delay(Config.Fx.RollDecelTime + 0.04, function()
				if card.reelStop == stopId then
					card.nameGhost.Visible = false
					card.name.Position = UDim2.fromOffset(0, 0)
				end
			end)
			if i == count and synergy.kind then
				-- 시너지 배지는 마지막 슬롯이 멈추는 순간에 한꺼번에 켠다(앞 슬롯에서 미리 보이면 스포일)
				for j, other in ipairs(refs.slotCards) do
					if payload.slots[j] == synergy.kitId then
						setSynergy(other, synergy.kind == "triple" and "x3" or "x2")
					end
				end
			end
			Hud.setTilt(refs, i) -- 잠긴 슬롯 수 i: 계단식 기울기 한 단계 더
			popCard(refs, card, KitTable.rarityColor(rarityId), token, rarityId)
			if i == count then
				task.delay(Config.Fx.RollTiltReturnDelay, function()
					if refs.rollToken == token then
						Hud.returnTilt(refs)
					end
				end)
			end
		end)
	end
	-- 결과를 확인할 시간(settle + RollResultHold)이 지나면 슬롯 바 크기와 추세선을 원복한다
	task.delay(sched.total, function()
		if refs.rollToken ~= token then
			return
		end
		refs.barEnlarged = false
		tweenBarScale(refs, 1)
		if refs.trendLine then
			refs.trendLine.Visible = false
		end
	end)

	if sched.tease then
		local lastCard = refs.slotCards[count]
		local pairKit = KitTable.get(payload.slots[1])
		local color = KitTable.rarityColor((payload.rarities and payload.rarities[1]) or (pairKit and pairKit.rarity))
		for _, at in ipairs(sched.beats) do
			task.delay(at, function()
				Hud.synergyTease(refs, lastCard, color, token)
			end)
		end
	end
end

-- 매 프레임: 도는 중인 카드 글자 세로 스크롤(위→아래) + 활성 카드·궁극기 준비 글로우
function Hud.step(refs, dt)
	if not refs or not refs.slotCards then
		return
	end
	refs.glowClock = (refs.glowClock or 0) + dt
	if refs.ultButton and refs.ultReady then
		local pulse = 0.5 + 0.5 * math.sin(refs.glowClock * 6)
		refs.ultButton.ring.Thickness = 3 + pulse * 2
	end
	local order = KitTable.EnabledOrder
	for _, card in ipairs(refs.slotCards) do
		if card.spinning then
			local H = card.reelH
			card.reelPos = card.reelPos + H * Config.Fx.RollScrollSpeed * dt
			if card.reelPos >= H then
				-- 한 칸 지남: 내려온 글자가 현재 글자가 되고, 위에서 다음 글자가 들어온다
				card.reelPos = card.reelPos % H
				card.name.Text = card.nameGhost.Text
				card.name.TextColor3 = card.nameGhost.TextColor3
				refs.spinIndex = ((refs.spinIndex or 0) % #order) + 1
				local kit = KitTable.get(order[(refs.spinIndex + card.index) % #order + 1])
				if kit then
					card.nameGhost.Text = kit.short
					card.nameGhost.TextColor3 = KitTable.rarityColor(kit.rarity)
					card.rarityBar.BackgroundColor3 = KitTable.rarityColor(kit.rarity)
				end
			end
			card.name.Position = UDim2.fromOffset(0, card.reelPos)
			card.nameGhost.Position = UDim2.fromOffset(0, card.reelPos - H)
		end
	end
end

----------------------------------------------------------------- 순위표 갱신
-- 상위 N명 + (내가 밖이면) 내 순위 한 줄. 서버가 board 를 N명으로 잘라 보내므로 24명이어도 행 수는 N+1 이다.
function Hud.updateBoard(refs, state)
	if not refs or not refs.boardRows then
		return
	end
	local me = state.me
	local limit = Config.FFA.BoardRows or 5
	local list = state.board or {}
	local myRank = me and me.rank or nil
	refs.rankLabel.Text = myRank and string.format("#%d / %d", myRank, math.max(myRank, state.count or myRank)) or "#- / -"

	local topShown, meInTop = 0, false
	for i = 1, limit do
		local entry, r = list[i], refs.boardRows[i]
		if entry then
			topShown = i
			r.row.Visible = true
			r.rank.Text = tostring(i)
			r.name.Text = entry.name
			r.ko.Text = tostring(entry.ko)
			r.row.BackgroundTransparency = entry.isMe and 0.7 or 1
			r.name.TextColor3 = entry.isMe and COLORS.gold or (entry.isBot and COLORS.steel or COLORS.paper)
			meInTop = meInTop or entry.isMe == true
		else
			r.row.Visible = false
		end
	end
	local extra = refs.boardRows[limit + 1]
	local shown = topShown
	if myRank and myRank > limit and not meInTop and extra then
		shown = topShown + 1
		extra.row.Visible = true
		extra.rank.Text = "#" .. tostring(myRank)
		extra.name.Text = "YOU"
		extra.ko.Text = tostring(me.ko or 0)
		extra.row.BackgroundTransparency = 0.7
		extra.name.TextColor3 = COLORS.gold
	elseif extra then
		extra.row.Visible = false
	end
	refs.boardTopShown, refs.boardRowsShown = topShown, shown
	Hud.layoutBoard(refs)
end

----------------------------------------------------------------- 키캡 · 입력 모드
local function setKeycapText(pill, text)
	if not pill then
		return
	end
	local label = pill:FindFirstChild("KeyText")
	if label then
		label.Text = text
	end
	-- 긴 키 이름이 슬롯 카드/버튼을 넘치지 않게 폭 상한(58)
	pill.Size = UDim2.fromOffset(clamp(10 + 7 * #text, 28, 58), 16)
end

-- labels: { attackButton = "LMB", skillButton = "E", ..., slot1 = "1", ... } (Input.keycapLabels())
function Hud.setKeycaps(refs, labels)
	if not refs or not labels then
		return
	end
	refs.keycapLabels = labels
	for _, name in ipairs({ "attackButton", "skillButton", "ultButton", "guardButton", "dashButton" }) do
		local b = refs[name]
		if b and labels[name] then
			setKeycapText(b.keycap, labels[name])
		end
	end
	for i, card in ipairs(refs.slotCards or {}) do
		if labels["slot" .. i] then
			setKeycapText(card.keycap, labels["slot" .. i])
			Hud.layoutCard(card, card.cardW, card.cardH, refs.keycapsOn ~= false)
		end
	end
end

-- 입력 모드(자동/PC/모바일)를 반영해 레이아웃이 달라져야 하면 다시 계산한다
function Hud.refreshInputMode(refs, force)
	if not refs or not refs.viewport then
		return false
	end
	local touch = Hud.isTouch()
	if force or refs.layoutTouch ~= touch then
		Hud.applyLayout(refs, refs.viewport, touch)
		Hud.refreshKeys(refs) -- 모드 버튼 문구("지금 PC/모바일")도 함께 갱신
		return true
	end
	return false
end

function Hud.setInputMode(refs, mode)
	if mode ~= "pc" and mode ~= "touch" then
		mode = "auto"
	end
	Hud.inputMode = mode
	Hud.refreshInputMode(refs, true)
	Hud.refreshKeys(refs)
end

----------------------------------------------------------------- PC 조작키 설정 패널
local ROW_H = 36
local MODE_CYCLE = { auto = "pc", pc = "touch", touch = "auto" }

local function settingsButton(parent, props)
	local b = Instance.new("TextButton")
	b.AutoButtonColor = false
	b.BorderSizePixel = 0
	b.BackgroundColor3 = COLORS.ink
	b.Font = Enum.Font.GothamBold
	b.TextSize = 13
	b.TextColor3 = COLORS.paper
	b.Text = ""
	apply(b, props)
	b.Parent = parent
	corner(b, 8)
	stroke(b, 1, COLORS.steel).Transparency = 0.5
	return b
end

function Hud.buildSettings(refs)
	local panel = frame(refs.root, {
		Name = "settingsPanel",
		ZIndex = 30, -- 확대 중 롤 결과 배너(ZIndex 20)보다 위. 설정 패널이 열려 있으면 배너가 가리지 않는다
		BackgroundColor3 = COLORS.ink2,
		BackgroundTransparency = 0.03,
		Visible = false,
		Active = true, -- 패널 배경 클릭을 GUI 가 먹어 공격 입력으로 새지 않게 한다
	})
	corner(panel, 14)
	stroke(panel, 3, COLORS.ink)
	refs.settingsPanel = panel
	refs.settingsOpen = false

	textLabel(panel, {
		Name = "Title", Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -70, 0, 26),
		Font = Enum.Font.FredokaOne, TextSize = 17, TextColor3 = COLORS.cream,
		TextXAlignment = Enum.TextXAlignment.Left, Text = "PC 조작키 설정",
	})
	local close = settingsButton(panel, {
		Name = "CloseButton", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 6),
		Size = UDim2.fromOffset(40, 30), Text = "X", BackgroundColor3 = COLORS.redDark,
	})
	close.Activated:Connect(function()
		Hud.toggleSettings(refs, false)
	end)
	refs.settingsClose = close

	local rows = Instance.new("ScrollingFrame")
	rows.Name = "Rows"
	rows.BackgroundTransparency = 1
	rows.BorderSizePixel = 0
	rows.Position = UDim2.fromOffset(8, 44)
	rows.Size = UDim2.new(1, -16, 1, -134)
	rows.ScrollBarThickness = 6
	rows.CanvasSize = UDim2.fromOffset(0, 8 * ROW_H + 4)
	rows.Parent = panel
	refs.settingsRows = rows

	refs.settingsMsg = textLabel(panel, {
		Name = "Message", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, -52),
		Size = UDim2.new(1, -28, 0, 36), TextSize = 12, TextWrapped = true, TextColor3 = COLORS.steel,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "칸을 눌러 새 키 입력 · Esc 취소 · Backspace 로 2번 칸 비우기 · 마우스 버튼은 패널 밖을 클릭",
	})

	local reset = settingsButton(panel, {
		Name = "ResetButton", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, -10),
		Size = UDim2.new(0.5, -20, 0, 34), Text = "기본값으로 초기화",
	})
	local mode = settingsButton(panel, {
		Name = "ModeButton", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -14, 1, -10),
		Size = UDim2.new(0.5, -20, 0, 34), Text = "",
	})
	refs.settingsReset, refs.settingsMode = reset, mode
	reset.Activated:Connect(function()
		if refs.inputApi then
			refs.inputApi.cancelCapture()
			refs.inputApi.resetDefaults()
			Hud.say(refs, "기본값으로 되돌렸음", COLORS.green)
		end
	end)
	mode.Activated:Connect(function()
		Hud.setInputMode(refs, MODE_CYCLE[Hud.inputMode] or "auto")
	end)
	Hud.refreshKeys(refs)
end

function Hud.say(refs, text, color)
	if refs and refs.settingsMsg then
		refs.settingsMsg.Text = text
		refs.settingsMsg.TextColor3 = color or COLORS.steel
	end
end

-- 키 설정 행은 Input 모듈이 정해진 뒤에 만든다(HUD 는 Input 을 직접 require 하지 않는다)
function Hud.bindSettings(refs, api)
	refs.inputApi = api
	refs.keyButtons = {}
	for i, action in ipairs(api.ACTIONS) do
		local row = frame(refs.settingsRows, {
			Name = "Row_" .. action.id,
			BackgroundColor3 = COLORS.ink,
			BackgroundTransparency = 0.55,
			Position = UDim2.fromOffset(0, (i - 1) * ROW_H),
			Size = UDim2.new(1, -8, 0, ROW_H - 4),
		})
		corner(row, 8)
		textLabel(row, {
			Name = "Label", Position = UDim2.fromOffset(10, 0), Size = UDim2.new(0.3, -10, 1, 0),
			TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, Text = action.label,
		})
		local buttons = {}
		for slot = 1, 2 do
			local b = settingsButton(row, {
				Name = "Key" .. slot, AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(slot == 1 and 0.32 or 0.66, 0, 0.5, 0),
				Size = UDim2.new(0.32, -4, 0, 28),
			})
			b.Activated:Connect(function()
				Hud.beginRebind(refs, action, slot)
			end)
			buttons[slot] = b
		end
		refs.keyButtons[action.id] = buttons
	end
	api.onChanged(function()
		Hud.refreshKeys(refs)
	end)
	Hud.refreshKeys(refs)
end

function Hud.refreshKeys(refs)
	local api = refs and refs.inputApi
	if refs and refs.settingsMode then
		local label = Hud.inputMode == "pc" and "입력 UI: PC 고정"
			or (Hud.inputMode == "touch" and "입력 UI: 모바일 고정"
			or ("입력 UI: 자동 (지금 " .. (Hud.isTouch() and "모바일" or "PC") .. ")"))
		refs.settingsMode.Text = label
	end
	if not api or not refs.keyButtons then
		return
	end
	for _, action in ipairs(api.ACTIONS) do
		for slot, b in ipairs(refs.keyButtons[action.id]) do
			local waiting = refs.capturing and refs.capturing.action == action.id and refs.capturing.slot == slot
			b.Text = waiting and "키 입력…" or api.keyLabel(api.getKey(action.id, slot))
			b.BackgroundColor3 = waiting and COLORS.turquoiseDark or COLORS.ink
		end
	end
	Hud.setKeycaps(refs, api.keycapLabels())
end

local function actionLabel(api, id)
	for _, action in ipairs(api.ACTIONS) do
		if action.id == id then
			return action.label
		end
	end
	return id
end

function Hud.beginRebind(refs, action, slot)
	local api = refs.inputApi
	if not api then
		return
	end
	api.cancelCapture() -- 이미 기다리던 칸이 있으면 취소 콜백이 먼저 돈다
	refs.capturing = { action = action.id, slot = slot }
	Hud.say(refs, string.format("'%s' 새 키를 누르세요", action.label), COLORS.cream)
	Hud.refreshKeys(refs)
	api.beginCapture(function(token)
		refs.capturing = nil
		if token == nil then
			Hud.say(refs, "변경 취소", COLORS.steel)
			Hud.refreshKeys(refs)
			return
		end
		if token == "Backspace" then
			token = ""
		end
		local ok, reason, other = api.setKey(action.id, slot, token)
		if ok then
			Hud.say(refs, string.format("%s: %s", action.label, api.keyLabel(token)), COLORS.green)
		elseif reason == "conflict" then
			Hud.say(refs, string.format("이미 '%s'에서 쓰는 키라서 바꾸지 못함", actionLabel(api, other)), COLORS.red)
		elseif reason == "reserved" then
			Hud.say(refs, "이동·채팅·메뉴 키는 사용할 수 없음", COLORS.red)
		elseif reason == "empty" then
			Hud.say(refs, "1번 칸은 비울 수 없음(2번 칸만 비우기 가능)", COLORS.red)
		else
			Hud.say(refs, "바꾸지 못했음", COLORS.red)
		end
		Hud.refreshKeys(refs)
	end)
end

function Hud.toggleSettings(refs, open)
	if not refs or not refs.settingsPanel then
		return
	end
	if open == nil then
		open = not refs.settingsOpen
	end
	refs.settingsOpen = open == true
	refs.settingsPanel.Visible = refs.settingsOpen
	local api = refs.inputApi
	if api then
		api.setPaused(refs.settingsOpen) -- 열려 있는 동안 게임 키가 공격/스킬로 새지 않게
		if not refs.settingsOpen then
			api.cancelCapture()
		end
	end
	if refs.settingsOpen then
		Hud.refreshKeys(refs)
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
