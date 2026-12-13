--[[
	SLOTBRAWL · HUD (V4 "캐주얼" 개편, 모바일 우선)

	시각 언어 (레퍼런스: 두꺼운 외곽선 + 아래로 눌린 그림자의 캐주얼 모바일 게임 UI)
	  · 외곽선 2px(잉크) + 10px 라운드 + 아래 2px 오프셋 그림자. 버튼은 누르면 얼굴이 2px 내려앉는다.
	  · 팔레트 5색만: 잉크 / 종이 / 금 / 빨강 / 청록. 폰트는 FredokaOne 하나.
	  · 모든 수치(기준 해상도·safe rect·카드·버튼 비율·피드백 시간)는 Config.Hud 에 있다.

	배치 원칙
	  1) ScreenGui.IgnoreGuiInset = false → 로블록스 상단바(≡ · 채팅) 아래에서 시작한다.
	  2) 기준 해상도 4단(1920x1080 / 1280x720 / 850x480 / 640x360)을 보간한다. 슬롯 카드는 128x72 아래로 줄이지 않고,
	     좁은 화면은 롤 중 슬롯 바를 1.55배 확대해 읽게 한다(Hud.setRollZoom).
	  3) safe rect: 상단 8% · 하단 6% · 좌우 4%. statusPanel / rollTimer / koChip / slotBar 는 서로 8px 이상 띄운다.
	  4) 행동 버튼 5개는 지름 = 화면 높이의 12%(최소 44px). 터치에서는 점프 버튼 자리(140x140)를 침범하지 않는다.
	  5) 겹침·밖으로 나감·글자 넘침 0 을 client_check.lua 가 실제 사각형·글자 크기로 검사한다.

	구성
	  상단 한 줄 : 상태(HP·ULT) | ROLL 타이머 | KO/STREAK
	  그 아래    : 슬롯 카드 바(가운데) + 배너/리스폰/콤보 문구
	  하단       : 데스크톱 = 가운데 한 줄 핫바(키캡 배지) / 터치 = 점프 버튼 옆(가로)·위(세로) 3+2 도크
	  피드백     : 히트마커(내 타격) · 피격 방향 호 · 스킬명 · 킬캠(KILLED BY)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local TextService = game:GetService("TextService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local KitTable = require(Shared:WaitForChild("KitTable"))

local Hud = {}

local C = Config.Hud
local OUT, RAD, SHD = C.Outline, C.Radius, C.Shadow
local FONT = Enum.Font.FredokaOne

-- 팔레트 5색. 아래 별칭은 옛 이름이 가리키던 색을 이 5색 중 하나로 모은 것이다(새 색을 만들지 않는다).
local COLORS = {
	ink = Color3.fromRGB(26, 24, 38),
	paper = Color3.fromRGB(255, 246, 224),
	gold = Color3.fromRGB(255, 196, 56),
	red = Color3.fromRGB(232, 66, 78),
	teal = Color3.fromRGB(38, 196, 176),
}
COLORS.ink2, COLORS.panel = COLORS.ink, COLORS.ink
COLORS.cream, COLORS.steel = COLORS.paper, COLORS.paper
COLORS.yellow = COLORS.gold
COLORS.turquoise, COLORS.turquoiseDark = COLORS.teal, COLORS.teal
COLORS.green, COLORS.blue, COLORS.blueDark = COLORS.teal, COLORS.teal, COLORS.teal
COLORS.redDark = COLORS.red
Hud.COLORS = COLORS
Hud.PALETTE = { COLORS.ink, COLORS.paper, COLORS.gold, COLORS.red, COLORS.teal }

-- 슬롯 번호 키캡 색: 1번 종이 / 2번 청록 / 3번 금
Hud.SLOT_FRAME_COLORS = { COLORS.paper, COLORS.teal, COLORS.gold }
Hud.SLOT_FRAME_NAMES = { "paper", "teal", "gold" }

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
	ui.CornerRadius = UDim.new(0, radius or RAD)
	ui.Parent = parent
	return ui
end

local function circle(parent)
	local ui = Instance.new("UICorner")
	ui.CornerRadius = UDim.new(0.5, 0)
	ui.Parent = parent
	return ui
end

local function stroke(parent, thickness, color, mode)
	local ui = Instance.new("UIStroke")
	ui.Thickness = thickness or OUT
	ui.Color = color or COLORS.ink
	ui.ApplyStrokeMode = mode or Enum.ApplyStrokeMode.Border
	ui.Parent = parent
	return ui
end

-- 말줄임(…) 없음. 글자는 항상 Hud.fitSize 로 상자 안에 맞춘다.
local function textLabel(parent, props)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.Font = FONT
	label.TextColor3 = COLORS.ink
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.TextTruncate = Enum.TextTruncate.None
	label.Text = ""
	apply(label, props)
	label.Parent = parent
	return label
end

local function frame(parent, props)
	local obj = Instance.new("Frame")
	obj.BorderSizePixel = 0
	obj.BackgroundColor3 = COLORS.paper
	apply(obj, props)
	obj.Parent = parent
	return obj
end

-- 대비(WCAG): 확률 글자와 카드 바탕 검사에 쓴다
local function channel(v)
	if v <= 0.03928 then
		return v / 12.92
	end
	return ((v + 0.055) / 1.055) ^ 2.4
end
function Hud.luminance(color)
	return 0.2126 * channel(color.R) + 0.7152 * channel(color.G) + 0.0722 * channel(color.B)
end
function Hud.contrast(a, b)
	local la, lb = Hud.luminance(a), Hud.luminance(b)
	if la < lb then
		la, lb = lb, la
	end
	return (la + 0.05) / (lb + 0.05)
end

-- 글자 크기 측정: 실기기는 TextService, 실패하면 보수적 어림(헤드리스 하네스는 자체 모형을 쓴다)
local function measureText(text, size, width)
	local ok, v = pcall(function()
		return TextService:GetTextSize(text, size, FONT, Vector2.new(width or 100000, 100000))
	end)
	if ok and v then
		return v.X, v.Y
	end
	return #text * size * 0.62, size
end
Hud.measureText = measureText
-- 글자 폭(검사·레이아웃 공용). font 는 무시한다(전부 FredokaOne).
function Hud.textWidth(text, size)
	return (measureText(text, size, 100000))
end

-- texts 가 전부 (maxW x maxH, 최대 maxLines 줄) 안에 들어가는 가장 큰 크기. minSize 에서도 넘치면 (minSize, false).
local function fitSize(texts, maxSize, minSize, maxW, maxH, maxLines)
	maxLines = maxLines or 1
	for size = maxSize, minSize, -1 do
		local ok = true
		for _, text in ipairs(texts) do
			local w, h = measureText(text, size, maxW)
			if w > maxW + 0.5 or h > math.min(maxH, size * maxLines) + 0.5 then
				ok = false
				break
			end
		end
		if ok then
			return size, true
		end
	end
	return minSize, false
end
Hud.fitSize = fitSize

-- 같은 글자·같은 상자면 다시 재지 않는다(상태 갱신마다 부르는 라벨용)
local fitCache = setmetatable({}, { __mode = "k" })
local function setFitText(label, candidates, maxSize, minSize, maxW, maxH, maxLines)
	if type(candidates) == "string" then
		candidates = { candidates }
	end
	local key = table.concat(candidates, "\1") .. "|" .. maxSize .. "|" .. minSize .. "|" .. maxW .. "|" .. maxH
	if fitCache[label] == key then
		return
	end
	fitCache[label] = key
	-- 앞쪽 후보가 minSize 에서도 안 들어가면 다음(더 짧은) 후보로 넘어간다
	local chosen, size = candidates[#candidates], minSize
	for i, text in ipairs(candidates) do
		local s, ok = fitSize({ text }, maxSize, minSize, maxW, maxH, maxLines)
		if ok or i == #candidates then
			chosen, size = text, s
			break
		end
	end
	label.Text = chosen
	label.TextSize = size
end
Hud.setFitText = setFitText

-- 누름/호버 반응(설정 패널 버튼 등 보조 버튼용)
local function pressFeel(button, existingScale)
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
	return scale
end

-- 눌림 2px: 얼굴(Face)이 PressDepth 만큼 내려앉고 그림자는 그대로다(그림자 두께가 그만큼 줄어 "눌린" 느낌)
Hud.pressed = setmetatable({}, { __mode = "k" }) -- button -> true(누르는 중)
local function pressDepth(button, face, pressFilter)
	local function set(down)
		face.Position = UDim2.fromOffset(0, down and C.PressDepth or 0)
		Hud.pressed[button] = down or nil
	end
	pcall(function()
		button.InputBegan:Connect(function(input)
			local ok, isPress = pcall(function()
				return input.UserInputType == Enum.UserInputType.MouseButton1
					or input.UserInputType == Enum.UserInputType.Touch
			end)
			-- pressFilter: 카드 안 잠금 히트박스를 누른 경우 카드 전체가 같이 눌려 내려가지 않게 한다
			if ok and isPress and (not pressFilter or pressFilter(input)) then
				set(true)
			end
		end)
		button.InputEnded:Connect(function()
			set(false)
		end)
		button.MouseLeave:Connect(function()
			set(false)
		end)
	end)
end

-- 그림자 + 얼굴 + 외곽선 한 벌. 눌러지는 버튼이면 투명 TextButton 위에 얹는다(입력은 button 이 받는다).
-- radius: 숫자(px) 또는 "circle"
local function plate(parent, name, fill, radius, asButton, pressFilter)
	local holder
	if asButton then
		holder = Instance.new("TextButton")
		holder.AutoButtonColor = false
		holder.Text = ""
		holder.BorderSizePixel = 0
		holder.BackgroundTransparency = 1
		holder.Name = name
		holder.Parent = parent
	else
		holder = frame(parent, { Name = name, BackgroundTransparency = 1 })
	end
	local shadow = frame(holder, {
		Name = "Shadow", Position = UDim2.fromOffset(0, SHD), Size = UDim2.fromScale(1, 1), BackgroundColor3 = COLORS.ink,
	})
	local face = frame(holder, { Name = "Face", Size = UDim2.fromScale(1, 1), BackgroundColor3 = fill or COLORS.paper })
	local faceStroke
	for _, part in ipairs({ shadow, face }) do
		if radius == "circle" then
			circle(part)
		else
			corner(part, radius or RAD)
		end
		local line = stroke(part, OUT, COLORS.ink)
		if part == face then
			faceStroke = line
		end
	end
	if asButton then
		pressDepth(holder, face, pressFilter)
	end
	return holder, face, shadow, faceStroke
end

-- 방사형 게이지: 반원 두 장(오른쪽·왼쪽)을 클립하고 안쪽 원의 그라데이션을 돌려 부채꼴을 만든다.
-- set(ratio) 은 12시에서 시계 방향으로 ratio(0~1)만큼 채운다.
local function makeRadial(parent, name, color, alpha, z)
	local holder = frame(parent, {
		Name = name, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = z or 2,
	})
	local halves = {}
	for _, spec in ipairs({ { "Right", true }, { "Left", false } }) do
		local clip = frame(holder, {
			Name = spec[1], ClipsDescendants = true, BackgroundTransparency = 1,
			Size = UDim2.fromScale(0.5, 1), Position = UDim2.fromScale(spec[2] and 0.5 or 0, 0), ZIndex = z or 2,
		})
		local disc = frame(clip, {
			Name = "Disc", BackgroundColor3 = color, BackgroundTransparency = alpha or 0,
			Size = UDim2.fromScale(2, 1), Position = UDim2.fromScale(spec[2] and -1 or 0, 0), ZIndex = z or 2,
		})
		circle(disc)
		local grad
		pcall(function()
			grad = Instance.new("UIGradient")
			grad.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.5, 0),
				NumberSequenceKeypoint.new(0.501, 1),
				NumberSequenceKeypoint.new(1, 1),
			})
			grad.Parent = disc
		end)
		halves[#halves + 1] = { grad = grad, right = spec[2] }
	end
	local radial = { holder = holder, ratio = 0 }
	function radial.set(ratio)
		ratio = math.clamp(ratio or 0, 0, 1)
		radial.ratio = ratio
		holder.Visible = ratio > 0.001
		local angle = ratio * 360
		for _, half in ipairs(halves) do
			if half.grad then
				half.grad.Rotation = half.right and math.clamp(angle, 0, 180) or math.clamp(angle, 180, 360)
			end
		end
	end
	return radial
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
--   desktop  : 비터치. 하단 가운데 한 줄 핫바 + 키캡 배지
--   compact  : 터치 가로. 점프 버튼(140x140) 왼쪽에 3+2 도크 · 키캡 숨김
--   portrait : 터치 세로. 점프 버튼 위쪽 3+2 도크 · 슬롯 카드가 안 들어가면 2+1 로 쌓는다
local JUMP = C.JumpReserve

local function round(v)
	return math.floor(v + 0.5)
end

local function lerp(a, b, t)
	return a + (b - a) * t
end

-- ref(= min(w * 9 / 16, h)) 에 대응하는 (패널 배율, 카드 가로, 카드 세로). 범위 밖은 양 끝 값.
local function tierAt(ref)
	local tiers = C.Tiers
	local first, last = tiers[1], tiers[#tiers]
	if ref >= first.h then
		return first.s, first.card[1], first.card[2]
	end
	if ref <= last.h then
		return last.s, last.card[1], last.card[2]
	end
	for i = 1, #tiers - 1 do
		local a, b = tiers[i], tiers[i + 1]
		if ref <= a.h and ref >= b.h then
			local t = (ref - b.h) / (a.h - b.h)
			return lerp(b.s, a.s, t), lerp(b.card[1], a.card[1], t), lerp(b.card[2], a.card[2], t)
		end
	end
	return last.s, last.card[1], last.card[2]
end
Hud.tierAt = tierAt

-- 두 사각형 사이 거리(겹치면 음수): 가로·세로 중 더 벌어진 쪽
function Hud.rectGap(a, b)
	return math.max(a.x - (b.x + b.w), b.x - (a.x + a.w), a.y - (b.y + b.h), b.y - (a.y + a.h))
end

local DESKTOP_ORDER = { "dashButton", "guardButton", "attackButton", "skillButton", "ultButton" }
-- 도크: 오른쪽 아래(엄지 자리)부터 아래 줄 ATK·DASH·BLOCK, 윗줄 SKILL·ULT
local DOCK_ORDER = { "attackButton", "dashButton", "guardButton", "skillButton", "ultButton" }

local function dockRects(D, gap, xr, yb)
	local rects = {}
	for i, key in ipairs(DOCK_ORDER) do
		local row = (i <= 3) and 0 or 1
		local col = (i <= 3) and (i - 1) or (i - 4)
		rects[key] = { x = xr - D - col * (D + gap), y = yb - D - row * (D + gap), w = D, h = D }
	end
	return rects
end

-- 확대된 슬롯 바가 3번 정지 기울기로 올라가면 위 줄(상태 패널·ROLL 타이머·KO 칩) 높이를 얼마나 넘는가(px).
-- 슬롯 바 위에서 이 값만큼 비워 두면 y 상승 배율 k=1(스펙 수치 그대로)로도 겹치지 않는다. 확대 배율은 화면 폭 안으로 제한한다.
local function tiltReserve(M)
	local fx = Config.Fx
	local count = Config.SlotRoll.SlotCount
	local s = math.max(1, math.min(fx.RollBarScale, (M.w - M.side * 2) / math.max(1, M.slotBarW)))
	local tops = {
		{ M.safe.x0, M.safe.x0 + M.statusW },
		{ M.timerX - M.timerW / 2, M.timerX + M.timerW / 2 },
		{ M.safe.x1 - M.koW, M.safe.x1 },
	}
	local cw, ch = M.cardW, M.cardH
	local need = 0
	for n = 1, count do
		local theta = math.rad(fx.RollTiltDeg * n)
		local sin, cos = math.sin(theta), math.cos(theta)
		local halfW = (cw / 2 * cos + ch / 2 * sin) * s
		local halfH = (cw / 2 * sin + ch / 2 * cos) * s
		for i = 1, count do
			local pos = M.cardPos[i]
			local ly = pos.y + ch / 2 + select(2, Hud.tiltFor(n, i, 1, 0, { cols = M.slotCols, rows = M.slotRows }, 0))
			local cx = M.w / 2 + (pos.x + cw / 2 - M.slotBarW / 2) * s
			-- 카드 윗변 위로 돌출되는 키캡·시너지 태그 높이(CardTagLift)도 위 줄과 겹치면 안 된다
			local top = ly * s - halfH - C.CardTagLift * s
			for _, t in ipairs(tops) do
				if cx - halfW < t[2] and t[1] < cx + halfW then
					need = math.max(need, -top)
				end
			end
		end
	end
	return math.ceil(need)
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
	local s, tcw, tch = tierAt(math.min(w * 9 / 16, h))
	local M = { mode = mode, w = w, h = availH, rawH = h, touch = touch, keycaps = not touch, scale = s }
	local function sc(v)
		return round(v * s)
	end

	-- safe rect(HUD 영역 기준 비율). 상단바가 GetGuiInset 보다 크면 그만큼 더 내린다.
	M.extraTop = Hud.topbarExtra()
	local sx = round(w * C.Safe.side)
	M.safe = {
		x0 = sx,
		x1 = w - sx,
		y0 = round(availH * C.Safe.top) + M.extraTop,
		y1 = availH - round(availH * C.Safe.bottom),
	}
	M.side, M.top, M.bottom = sx, M.safe.y0, availH - M.safe.y1
	-- 요소 사이 간격 = 보이는 여백(Gap) + 외곽선·그림자가 번지는 만큼
	M.pad = C.Gap + OUT + SHD
	M.gapX = M.pad
	local safeW = M.safe.x1 - M.safe.x0

	-- 상단 한 줄: 상태 | 타이머 | KO
	M.topH = math.max(C.TopMinH, sc(C.TopH))
	M.statusH, M.timerH, M.koH = M.topH, M.topH, M.topH
	M.statusW = math.max(C.StatusMinW, sc(C.StatusW))
	M.koW = math.max(C.KoMinW, sc(C.KoW))
	local between = safeW - M.statusW - M.koW - M.pad * 2
	if between < C.TimerMinW then
		M.statusW = math.max(C.StatusMinW, M.statusW - (C.TimerMinW - between))
		between = safeW - M.statusW - M.koW - M.pad * 2
	end
	M.timerW = clamp(math.floor(between), C.TimerMinW, math.max(C.TimerMinW, sc(C.TimerW)))
	local leftEdge = M.safe.x0 + M.statusW + M.pad
	local rightEdge = M.safe.x1 - M.koW - M.pad
	if w / 2 - M.timerW / 2 >= leftEdge and w / 2 + M.timerW / 2 <= rightEdge then
		M.timerX = w / 2
	else
		M.timerX = (leftEdge + rightEdge) / 2
	end
	M.topY = M.safe.y0
	M.topBottom = M.topY + M.topH

	-- 슬롯 바: 카드는 128x72 아래로 줄이지 않는다. 한 줄이 안전 폭에 안 들어가면 2+1 로 쌓는다.
	local count = Config.SlotRoll.SlotCount
	local cw = math.max(C.CardMin[1], round(tcw))
	local ch = math.max(C.CardMin[2], round(tch))
	M.cardW, M.cardH, M.cardGap = cw, ch, C.CardGap
	local rowW = count * cw + (count - 1) * M.cardGap
	M.slotCols = (rowW <= safeW) and count or 2
	M.slotRows = math.ceil(count / M.slotCols)
	M.slotBarW = M.slotCols * cw + (M.slotCols - 1) * M.cardGap
	M.slotBarH = M.slotRows * ch + (M.slotRows - 1) * M.cardGap
	M.cardPos = {}
	for i = 1, count do
		local col = (i - 1) % M.slotCols
		local row = math.floor((i - 1) / M.slotCols)
		local x = col * (cw + M.cardGap)
		-- 마지막 줄에 한 장만 남으면 가운데에 둔다
		if row == M.slotRows - 1 and i == count and col == 0 and M.slotCols > 1 and (count % M.slotCols) == 1 then
			x = (M.slotBarW - cw) / 2
		end
		M.cardPos[i] = { x = x, y = row * (ch + M.cardGap) }
	end
	-- 슬롯 바 y: 위 줄(상태·ROLL 타이머·KO)과의 간격. 롤 중 확대된 바가 기울어 올라가는 높이만큼 비워(tiltReserve)
	-- 모바일·태블릿에서도 기울기 상승(k>0)이 살아나고 PC 2번 카드가 ROLL 타이머를 침범하지 않게 한다.
	-- 아래 흐름(배너·문구·콤보)·버튼이 모자라면 간격부터 줄이고(최소 pad), 그래도 모자라면 흐름 줄 높이를 줄인다.
	M.tiltReserve = tiltReserve(M)
	-- 슬롯 바 윗변은 화면 위쪽 SlotMaxY 비율 안에 둔다(손가락·점프 버튼 자리·전투 시야를 아래에서 비워 둔다)
	local gapCap = math.min(C.TiltGapMax, math.floor(availH * C.SlotMaxY) - M.topBottom)
	local desiredGap = clamp(M.tiltReserve + C.Gap, M.pad, math.max(M.pad, gapCap))
	M.bannerH = math.max(C.BannerMinH, sc(C.BannerH))
	M.centerH, M.comboH = C.CenterH, C.ComboH
	local gap = math.max(C.BtnGap, sc(10))
	-- 지름 = 화면 높이 x BtnRatio, 단 큰 화면에서 과도하게 커지지 않게 PC 핫바 BtnMax · 터치 도크 TouchBtnMax 상한
	local D0 = math.max(C.BtnMin, math.min(round(h * C.BtnRatio), touch and C.TouchBtnMax or C.BtnMax))
	local D = D0
	M.flowLimit = M.safe.y1

	-- 모드별 버튼 지름과 흐름 문구 아래 한계(limit). 흐름이 limit 을 넘으면 간격부터 줄이고, 그래도 넘으면 줄 높이를 줄인다.
	local Dnom, Dfloor = D0, D0
	local yb
	if mode == "desktop" then
		if 5 * Dnom + 4 * gap > safeW then
			Dnom = math.max(C.BtnMin, math.floor((safeW - 4 * gap) / 5))
		end
		Dfloor = Dnom
	elseif mode == "portrait" then
		Dnom = math.max(C.BtnMin, math.min(D0, round(w * C.BtnPortraitMaxW)))
		-- 슬롯 바 위 간격을 지키려고 버튼을 조금(BtnShrinkOk 비율까지) 줄이는 건 허용한다: 간격이 있어야 기울기 상승(k>0)이 산다
		Dfloor = math.max(C.BtnMin, math.floor(Dnom * C.BtnShrinkOk))
		yb = availH - JUMP - gap
	end
	local function limitFor(beside)
		if beside and mode == "portrait" then
			-- 마지막 수단(아주 작은 세로 폰): 흐름 문구가 도크 옆(왼쪽)으로 비켜 서도록 점프 버튼 자리 위까지만 막는다
			return availH - JUMP - M.pad
		end
		if mode == "desktop" then
			return M.safe.y1 - Dnom - M.pad
		elseif mode == "portrait" then
			return yb - (2 * Dfloor + gap) - M.pad
		end
		return M.safe.y1
	end

	local function arrange(g, shrink, beside)
		M.slotGapY = g
		M.slotY = M.topBottom + g
		M.bannerH = math.max(C.BannerMinH, sc(C.BannerH))
		M.centerH, M.comboH = C.CenterH, C.ComboH
		M.bannerY = M.slotY + M.slotBarH + M.pad
		M.centerY = M.bannerY + M.bannerH + 4
		M.comboY = M.centerY + M.centerH + 4
		M.flowBottom = M.comboY + M.comboH
		local limit = limitFor(beside)
		local fits = M.flowBottom <= limit
		if shrink and not fits then
			local F = C.FlowMin
			local need = math.max(F.banner + F.center + F.combo + 8, limit - M.bannerY)
			local k = (need - 8) / (M.bannerH + M.centerH + M.comboH)
			M.bannerH = math.max(F.banner, math.floor(M.bannerH * k))
			M.centerH = math.max(F.center, math.floor(M.centerH * k))
			M.comboH = math.max(F.combo, math.floor(M.comboH * k))
			M.centerY = M.bannerY + M.bannerH + 4
			M.comboY = M.centerY + M.centerH + 4
			M.flowBottom = M.comboY + M.comboH
		end
		M.flowLimit = (mode == "desktop") and limit or M.safe.y1

		-- 행동 버튼 5개: 지름 = 화면 높이 x BtnRatio (최소 BtnMin)
		M.buttons = {}
		D = Dnom
		if mode == "desktop" then
			local x = round((w - (5 * D + 4 * gap)) / 2)
			for _, key in ipairs(DESKTOP_ORDER) do
				M.buttons[key] = { x = x, y = M.safe.y1 - D, w = D, h = D }
				x = x + D + gap
			end
		elseif mode == "compact" then
			M.buttons = dockRects(D, gap, math.min(M.safe.x1, w - JUMP - gap), M.safe.y1)
		else
			-- 슬롯·흐름 문구와 겹치지 않게 지름을 줄인다(최소 BtnMin)
			local room = yb - (M.flowBottom + M.pad)
			D = math.max(C.BtnMin, math.min(D, math.floor((room - gap) / 2)))
			M.buttons = dockRects(D, gap, M.safe.x1, yb)
		end
		return fits
	end
	-- 1) 흐름을 줄이지 않고 간격만 줄여 본다  2) 흐름 줄 높이를 줄이며 다시 간격을 줄여 본다
	-- 3) (세로 폰만) 흐름이 도크 옆으로 비켜 서게 하고 간격을 줄여 본다
	local fitted = false
	local stages = { { false, false }, { true, false }, { true, true } }
	for si, st in ipairs(stages) do
		if st[2] and mode ~= "portrait" then
			break
		end
		local g = desiredGap
		fitted = arrange(g, st[1], st[2])
		while not fitted and g > M.pad do
			g = math.max(M.pad, g - 4)
			fitted = arrange(g, st[1], st[2])
		end
		if fitted then
			break
		end
		if si == #stages or (si == 2 and mode ~= "portrait") then
			arrange(g, st[1], st[2])
		end
	end
	M.btn = D
	M.btnGap = gap
	M.btnRects = {}
	for _, key in ipairs(DESKTOP_ORDER) do
		M.btnRects[#M.btnRects + 1] = M.buttons[key]
	end

	-- ⚙ 설정 버튼: 왼쪽 가장자리, 슬롯 바 아래 줄(배너 줄)
	M.gearSize = math.max(C.BtnMin, sc(40))
	M.gear = { x = M.safe.x0, y = M.bannerY, w = M.gearSize, h = M.gearSize }
	M.obstacles = { M.gear }
	for _, r in ipairs(M.btnRects) do
		M.obstacles[#M.obstacles + 1] = r
	end

	-- 순위표: KO 칩 아래 우측. 슬롯 바·가운데 문구·버튼과 겹치면 접는다(KO 칩의 "#순위 / 인원" 이 요약을 대신한다)
	local rowH = math.max(18, sc(21))
	M.boardW = math.max(150, sc(176))
	M.boardRowH, M.boardHdr = rowH, rowH + 4
	local rows = (Config.FFA.BoardRows or 5) + 1 -- 상위 N + 내 순위 줄
	M.boardMaxH = M.boardHdr + rows * rowH + 8
	M.board = { x = M.safe.x1 - M.boardW, y = M.topBottom + M.pad, w = M.boardW, h = M.boardMaxH }
	local clearLeft = w / 2 + math.max(M.slotBarW / 2, 150) + M.pad
	local shown = M.board.x >= clearLeft and M.board.y + M.board.h <= M.safe.y1
	for _, r in ipairs(M.btnRects) do
		if r.x < M.board.x + M.board.w + M.pad and M.board.x < r.x + r.w + M.pad
			and r.y < M.board.y + M.board.h + M.pad and M.board.y < r.y + r.h + M.pad then
			shown = false
		end
	end
	M.boardShown = shown
	return M
end

----------------------------------------------------------------- 부품
-- 키캡 배지: 종이색 알약 + 잉크 외곽선. 번호는 슬롯 색, 버튼은 종이색.
local function keycap(parent, text, fill)
	local pill = Instance.new("Frame")
	pill.Name = "Keycap"
	pill.BackgroundColor3 = fill or COLORS.paper
	pill.BorderSizePixel = 0
	pill.Size = UDim2.fromOffset(28, 18)
	pill.ZIndex = 9
	pill.Parent = parent
	corner(pill, 6)
	stroke(pill, OUT, COLORS.ink)
	textLabel(pill, {
		Name = "KeyText",
		Size = UDim2.fromScale(1, 1),
		TextSize = C.OddsMinText,
		Text = text,
		ZIndex = 10,
	})
	return pill
end

-- 키캡 폭: 글자 수에 비례(최소 28, 상한 maxW)
local function keycapWidth(text, maxW)
	return math.min(maxW or 58, clamp(10 + 7 * #text, 28, 58))
end

----------------------------------------------------------------- 슬롯 카드
-- 캐주얼 카드: 종이색 면 + 2px 잉크 외곽선 + 아래 2px 그림자. 맨 위 4px 띠가 희귀도 색.
--   위: 이름(최대 2줄) · 3글자 코드 칩        아래: 등급 이름(왼쪽) · "1 in N"(오른쪽)
--   위 테두리에 걸쳐: 키캡(왼쪽, PC) · x2/x3 시너지 태그(오른쪽)
-- 활성 슬롯은 금색 면. 글자는 항상 잉크색이라 두 면 모두 대비가 4.5:1 을 넘는다.
local SKILL_MAX, SKILL_MIN = 11, 8
local function rarityTexts()
	local labels, odds = {}, {}
	for _, id in ipairs(KitTable.RarityOrder) do
		labels[#labels + 1] = KitTable.Rarities[id].label
		local weight = Config.SlotRoll.Weights[id]
		if weight and weight > 0 then
			odds[#odds + 1] = string.format("1 in %d", math.floor(100 / weight + 0.5))
		end
	end
	return labels, odds
end

-- 카드 이름 칸에 쓰는 글자: kit.short(카드용 약칭). 3글자 코드 칩이 옆에 붙는다.
local function kitNames()
	local names = {}
	for _, kitId in ipairs(KitTable.EnabledOrder) do
		local kit = KitTable.get(kitId)
		if kit then
			names[#names + 1] = kit.short or kit.name
		end
	end
	return names
end

-- 카드 스킬 줄에 쓰는 글자: skill.short(없으면 skill.name)
local function skillNames()
	local names = {}
	for _, kitId in ipairs(KitTable.EnabledOrder) do
		local kit = KitTable.get(kitId)
		if kit and kit.skill then
			names[#names + 1] = kit.skill.short or kit.skill.name
		end
	end
	return names
end

-- 모든 키트 이름이 '…' 없이 (width x maxH) 안에 들어가는 가장 큰 글자 크기·줄 수. 같은 크기면 한 줄을 먼저 쓴다.
-- 줄 높이 = 크기 + 3. 11px 아래는 마지막 수단(10, 9).
local NAME_LINE_PAD = 3
local function fitNameBlock(width, maxH, maxSize)
	local names = kitNames()
	local function fitsAll(size, lines)
		for _, text in ipairs(names) do
			local w, h = measureText(text, size, lines == 1 and 100000 or width)
			if w > width or h > lines * size + 0.5 then
				return false
			end
		end
		return true
	end
	local sizes = {}
	for size = maxSize, C.OddsMinText, -1 do
		sizes[#sizes + 1] = size
	end
	sizes[#sizes + 1] = 10
	sizes[#sizes + 1] = 9
	for _, size in ipairs(sizes) do
		for lines = 1, C.NameMaxLines do
			if lines * (size + NAME_LINE_PAD) <= maxH and fitsAll(size, lines) then
				return size, lines
			end
		end
	end
	return 9, (maxH >= 2 * (9 + NAME_LINE_PAD)) and 2 or 1
end

-- 카드 안쪽 요소 배치. 빌드와 리사이즈(applyLayout)가 같은 식을 쓴다.
function Hud.layoutCard(card, cardW, cardH, keycaps)
	card.cardW, card.cardH = cardW, cardH
	local pad = 8
	card.band.Position = UDim2.fromOffset(RAD, 0)
	card.band.Size = UDim2.new(1, -RAD * 2, 0, C.RarityBand)

	-- 아래 줄(등급 · 확률): 11px 이상, 두 칸이 각자 상자 안에 들어가는 가장 큰 크기
	local labels, oddsList = rarityTexts()
	local lineW = cardW - pad * 2
	local rarW = round(lineW * 0.55)
	local oddW = lineW - rarW
	local want = clamp(round(cardH * 0.15), C.OddsMinText, 14)
	local sizeA = fitSize(labels, want, C.OddsMinText, rarW, 99, 1)
	local sizeB = fitSize(oddsList, want, C.OddsMinText, oddW, 99, 1)
	local oddsSize = math.min(sizeA, sizeB)
	local rowH = oddsSize + 4
	local rowY = cardH - 7 - rowH
	card.oddsSize = oddsSize
	card.rarity.Position = UDim2.fromOffset(pad, rowY)
	card.rarity.Size = UDim2.fromOffset(rarW, rowH)
	card.rarity.TextSize = oddsSize
	card.odds.AnchorPoint = Vector2.new(1, 0)
	card.odds.Position = UDim2.fromOffset(cardW - pad, rowY)
	card.odds.Size = UDim2.fromOffset(oddW, rowH)
	card.odds.TextSize = oddsSize

	-- 스킬 줄(등급 줄 바로 위, 한 줄): 모든 키트 스킬 이름이 들어가는 가장 큰 글자
	local skillW = cardW - pad * 2
	local skillSize = fitSize(skillNames(), SKILL_MAX, SKILL_MIN, skillW, 99, 1)
	local skillH = skillSize + 2
	local skillY = rowY - 1 - skillH
	card.skillSize = skillSize
	card.skill.Position = UDim2.fromOffset(pad, skillY)
	card.skill.Size = UDim2.fromOffset(skillW, skillH)
	card.skill.TextSize = skillSize

	-- 코드 칩(오른쪽 위) · 이름 상자(왼쪽, 최대 2줄)
	local codeW = round(measureText("MMM", oddsSize, 999)) + 12
	local codeH = oddsSize + 6
	local nameY = C.RarityBand + 8 -- 잠금 아이콘(윗변 위 Lift 부터 18px)이 y=12 에서 끝나므로 이름 칸·코드 칩은 그 아래서 시작
	card.codePill.AnchorPoint = Vector2.new(1, 0)
	card.codePill.Position = UDim2.fromOffset(cardW - pad, nameY)
	card.codePill.Size = UDim2.fromOffset(codeW, codeH)
	card.codeLabel.TextSize = oddsSize
	local nameW = cardW - pad * 2 - codeW - 4
	-- 키캡(PC)은 위 테두리에 걸쳐(-9..9) 있으므로 이름 칸(nameY=11~)·스킬 줄과 겹치지 않는다
	local nameH = skillY - 2 - nameY
	card.reel.Position = UDim2.fromOffset(pad, nameY)
	card.reel.Size = UDim2.fromOffset(nameW, nameH)
	card.reelH = nameH
	local nameSize, nameLines = fitNameBlock(nameW, nameH, 18)
	card.nameSize, card.nameLines = nameSize, nameLines
	card.name.TextSize = nameSize
	card.nameGhost.TextSize = nameSize

	-- 쿨다운 숫자는 카드 한가운데
	local cdSize = clamp(round(cardH * 0.28), 16, 26)
	card.cdText.Size = UDim2.fromOffset(cardW, cdSize + 6)
	card.cdText.TextSize = cdSize

	-- 위 테두리에 걸친 키캡(왼쪽) · 시너지 태그(오른쪽)
	card.keycap.AnchorPoint = Vector2.new(0, 0.5)
	card.keycap.Position = UDim2.fromOffset(8, 0)
	if keycaps and card.keycap then
		local label = card.keycap:FindFirstChild("KeyText")
		card.keycap.Size = UDim2.fromOffset(keycapWidth(label and label.Text or "", math.max(28, round(cardW / 2) - 12)), 18)
	end
	card.synergyPill.AnchorPoint = Vector2.new(1, 0.5)
	card.synergyPill.Position = UDim2.new(1, -8, 0, 0)
	card.synergyPill.Size = UDim2.fromOffset(32, 18)

	-- 잠금 아이콘(18x18): 시너지 태그 왼쪽, 윗변에 걸침. 히트박스(>=36): 아이콘 가로 중심에 맞춰 아이콘 윗변부터 아래로.
	local SL = C.SlotLock
	local iconX = cardW - 8 - 32 - SL.Gap - SL.Icon
	local iconY = -SL.Lift
	card.lockIcon.Position = UDim2.fromOffset(iconX, iconY)
	card.lockIcon.Size = UDim2.fromOffset(SL.Icon, SL.Icon)
	card.lockHit.Position = UDim2.fromOffset(iconX + round(SL.Icon / 2) - round(SL.Hit / 2), iconY)
	card.lockHit.Size = UDim2.fromOffset(SL.Hit, SL.Hit)
end

-- 슬롯 잠금 토글: 18x18 자물쇠 아이콘(그림만) + 그 위에 얹은 36x36 이상 투명 TextButton(실제 누르는 곳).
-- 아이콘·히트박스는 카드 윗변 위로 Lift(<= CardGap) px 만 나와 윗줄 카드를 침범하지 않는다. 시너지 태그 왼쪽, 카드 폭 안.
local function buildLockToggle(face, index)
	local SL = C.SlotLock
	local icon = frame(face, { Name = "LockIcon", Size = UDim2.fromOffset(SL.Icon, SL.Icon), BackgroundColor3 = COLORS.paper, ZIndex = 9 })
	corner(icon, 6)
	stroke(icon, OUT, COLORS.ink)
	-- 걸쇠(고리): 잠기면 몸통에 붙고, 풀리면 위로 떠서 오른쪽으로 열린다
	local shackle = frame(icon, { Name = "Shackle", Size = UDim2.fromOffset(6, 6), BackgroundTransparency = 1, ZIndex = 10 })
	corner(shackle, 3)
	stroke(shackle, 2, COLORS.ink)
	local body = frame(icon, { Name = "LockBody", Size = UDim2.fromOffset(8, 5), Position = UDim2.fromOffset(5, 9), BackgroundColor3 = COLORS.ink, ZIndex = 10 })
	corner(body, 2)

	local hit = Instance.new("TextButton")
	hit.Name = "LockHit"
	hit.Text = ""
	hit.AutoButtonColor = false
	hit.BorderSizePixel = 0
	hit.BackgroundTransparency = 1
	hit.Active = true
	hit.Size = UDim2.fromOffset(SL.Hit, SL.Hit)
	hit.ZIndex = 12
	hit.Parent = face
	return { icon = icon, shackle = shackle, body = body, hit = hit, index = index }
end

-- 화면 좌표 pos 가 카드 잠금 히트박스 안인가. 카드 회전(롤 중 -4~-12°)·UIScale·윗변 위 돌출 영역을 반영한다:
-- 카드 버튼(회전하지 않는 슬롯 바의 자식)의 AbsolutePosition/Size 는 회전 전 사각형이므로, 점을 카드 중심 기준으로 역회전해 카드 로컬 좌표로 바꿔 비교한다.
function Hud.pointInLockHit(card, pos)
	local b, hit = card and card.button, card and card.lockHit
	if not b or not hit or not pos or hit.Visible == false then
		return false
	end
	local ps, sz = b.AbsolutePosition, b.AbsoluteSize
	if not ps or not sz then
		return false
	end
	local w, h = card.cardW, card.cardH
	local k = sz.X / math.max(1, w)
	local th = math.rad(b.Rotation or 0)
	local c, s = math.cos(th), math.sin(th)
	local dx, dy = pos.X - (ps.X + sz.X / 2), pos.Y - (ps.Y + sz.Y / 2)
	local lx = (dx * c + dy * s) / k + w / 2
	local ly = (-dx * s + dy * c) / k + h / 2
	local hp, hs = hit.Position, hit.Size
	return lx >= hp.X.Offset and lx <= hp.X.Offset + hs.X.Offset and ly >= hp.Y.Offset and ly <= hp.Y.Offset + hs.Y.Offset
end

-- 롤 중에는 모든 자물쇠를 즉시 숨기고 히트박스도 끈다(잔상 오터치 방지). 서버가 이번 롤에서 유지한 칸(lockKept)만 잠긴 아이콘으로 남긴다.
function Hud.refreshLock(card)
	local spin = card.spinning == true
	card.lockHit.Visible = not spin
	if spin then
		card.lockIcon.Visible = card.lockKept == true
		if card.lockKept then
			Hud.setLock(card, true)
		end
	else
		card.lockKept = nil
		card.lockIcon.Visible = true
	end
end

-- 잠금 표시: 켜면 금색 면 + 걸쇠가 몸통에 닫힘, 끄면 종이색 면 + 걸쇠가 열림
function Hud.setLock(card, on)
	on = on == true
	card.locked = on
	card.lockIcon.BackgroundColor3 = on and COLORS.gold or COLORS.paper
	card.lockShackle.Position = on and UDim2.fromOffset(6, 4) or UDim2.fromOffset(8, 1)
end

local function buildSlotCard(bar, index, M)
	local cardRef = {}
	local button, face, shadow, faceStroke = plate(bar, "slotBtn" .. index, COLORS.paper, RAD, true, function(input)
		return not Hud.pointInLockHit(cardRef.card, input and input.Position)
	end)
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Size = UDim2.fromOffset(M.cardW, M.cardH)
	local pos = M.cardPos[index]
	local baseX, baseY = round(pos.x + M.cardW / 2), round(pos.y + M.cardH / 2)
	button.Position = UDim2.fromOffset(baseX, baseY)
	button.ClipsDescendants = false
	faceStroke.Name = "Frame"

	local band = frame(face, { Name = "RarityBand", BackgroundColor3 = COLORS.ink, ZIndex = 3 })
	corner(band, 2)

	-- 이름 릴: 클립된 창 안에서 글자가 위→아래로 스쳐 간다(Hud.step / 정지 시 감속 트윈). 이름은 최대 2줄.
	local reel = frame(face, { Name = "Reel", BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 2 })
	local function reelLabel(labelName)
		return textLabel(reel, {
			Name = labelName,
			Size = UDim2.fromScale(1, 1),
			Position = UDim2.fromOffset(0, 0),
			TextSize = 14,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextWrapped = true,
			Text = "—",
			ZIndex = 2,
		})
	end
	local name = reelLabel("KitName")
	local nameGhost = reelLabel("KitNameGhost")
	nameGhost.Visible = false

	local codePill = frame(face, { Name = "CodePill", BackgroundColor3 = COLORS.ink, ZIndex = 3 })
	corner(codePill, 6)
	local codeLabel = textLabel(codePill, {
		Name = "Code", Size = UDim2.fromScale(1, 1), TextColor3 = COLORS.paper, Text = "", ZIndex = 4,
	})

	-- 스킬 줄: 이름 칸과 등급 줄 사이 한 줄(skill.short). 줄바꿈·말줄임 없이 글자 크기만 맞춘다
	local skill = textLabel(face, {
		Name = "SkillName", TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, Text = "", ZIndex = 3,
	})
	skill.TextTruncate = Enum.TextTruncate.None

	local rarity = textLabel(face, {
		Name = "Rarity", TextXAlignment = Enum.TextXAlignment.Left, Text = "", ZIndex = 3,
	})
	local odds = textLabel(face, {
		Name = "Odds", TextXAlignment = Enum.TextXAlignment.Right, Text = "", ZIndex = 3,
	})

	local cd = frame(face, {
		Name = "Cooldown",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromScale(1, 0),
		BackgroundColor3 = COLORS.ink,
		BackgroundTransparency = 0.45,
		ZIndex = 6,
	})
	corner(cd, RAD)
	local cdLabel = textLabel(face, {
		Name = "CdText",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		TextColor3 = COLORS.paper,
		Text = "",
		ZIndex = 7,
	})
	cdLabel.TextStrokeTransparency = 0
	cdLabel.TextStrokeColor3 = COLORS.ink

	local flash = frame(face, {
		Name = "Flash", Size = UDim2.fromScale(1, 1), BackgroundColor3 = COLORS.paper, BackgroundTransparency = 1, ZIndex = 8,
	})
	corner(flash, RAD)

	local synPill = frame(face, {
		Name = "SynergyPill", BackgroundColor3 = COLORS.gold, Visible = false, ZIndex = 9,
	})
	corner(synPill, 6)
	stroke(synPill, OUT, COLORS.ink)
	local syn = textLabel(synPill, {
		Name = "Synergy", Size = UDim2.fromScale(1, 1), TextSize = 13, Text = "", ZIndex = 10,
	})

	local keyPill = keycap(face, tostring(index), Hud.SLOT_FRAME_COLORS[index])
	local lock = buildLockToggle(face, index)

	local scale = Instance.new("UIScale")
	scale.Scale = 1
	scale.Parent = button

	local card = {
		index = index,
		button = button,
		face = face,
		shadow = shadow,
		body = face,
		frameStroke = faceStroke,
		stroke = faceStroke,
		band = band,
		keycap = keyPill,
		lockIcon = lock.icon,
		lockShackle = lock.shackle,
		lockHit = lock.hit,
		locked = false,
		scale = scale,
		reel = reel,
		name = name,
		nameGhost = nameGhost,
		skill = skill,
		reelPos = 0,
		reelH = 30,
		baseX = baseX,
		baseY = baseY,
		tiltY = 0,
		tweens = {},
		tiltTweens = {},
		flashing = false,
		borderId = 0,
		codePill = codePill,
		codeLabel = codeLabel,
		rarity = rarity,
		odds = odds,
		oddsTag = odds,
		cardW = M.cardW,
		cardH = M.cardH,
		cooldown = cd,
		cdText = cdLabel,
		synergyPill = synPill,
		synergy = syn,
		flash = flash,
		spinning = false,
		active = false,
		kitId = nil,
		rarityId = nil,
		teasePulses = 0,
	}
	cardRef.card = card
	card.pointInLock = function(pos)
		return Hud.pointInLockHit(card, pos)
	end
	Hud.layoutCard(card, M.cardW, M.cardH, true)
	Hud.setLock(card, false)
	return card
end

-- 슬롯 카드 비움(롤 도는 중·정보 없음): 등급 줄·코드 칩을 숨기고 띠는 잉크색
local function clearCardInfo(card)
	card.skill.Text = ""
	card.rarity.Text = ""
	card.odds.Text = ""
	card.codePill.Visible = false
	card.rarityId = nil
	card.band.BackgroundColor3 = COLORS.ink
end

-- 시너지 태그(x2/x3)
local function setSynergy(card, mark)
	card.synergy.Text = mark
	card.synergyPill.Visible = mark ~= ""
end

local function setCardContent(card, kitId, rarityId)
	local kit = kitId and KitTable.get(kitId) or nil
	card.kitId = kitId
	if not kit then
		card.name.Text = "—"
		card.codeLabel.Text = ""
		clearCardInfo(card)
		return
	end
	local rid = rarityId or kit.rarity
	card.rarityId = rid
	card.name.Text = kit.short or kit.name
	card.skill.Text = kit.skill and (kit.skill.short or kit.skill.name) or ""
	card.codeLabel.Text = kit.code or string.upper(string.sub(kit.short or kit.name, 1, 3))
	card.codePill.Visible = true
	card.band.BackgroundColor3 = KitTable.rarityColor(rid)
	local weight = Config.SlotRoll.Weights[rid]
	-- 뽑기 표기: 이 슬롯 자리에 그 희귀도가 나올 확률(단일 슬롯 기준) "1 in N"
	card.odds.Text = (weight and weight > 0) and string.format("1 in %d", math.floor(100 / weight + 0.5)) or ""
	card.rarity.Text = KitTable.Rarities[rid].label
	card.odds.TextColor3 = COLORS.ink
	card.rarity.TextColor3 = COLORS.ink
end

-- 테두리 평상시 값: 항상 잉크 2px
local function applyRestBorder(card)
	card.frameStroke.Thickness = OUT
	card.frameStroke.Color = COLORS.ink
	card.frameStroke.Transparency = 0
end

-- force: 상태가 같아도 다시 그린다(빌드 직후·롤 취소). 활성 슬롯은 금색 면.
local function setCardActive(card, active, force)
	if card.active == active and not force then
		return
	end
	card.active = active
	card.face.BackgroundColor3 = active and COLORS.gold or COLORS.paper
	if not card.flashing then
		applyRestBorder(card)
	end
end

----------------------------------------------------------------- 액션 버튼
-- 지름 D 의 원형 버튼. 쿨다운은 어두운 방사형 게이지 + 남은 초, 궁극기는 금색 방사형 충전.
function Hud.layoutButton(btn, D)
	btn.size = D
	local labelSize = clamp(round(D * 0.24), C.OddsMinText, 22)
	btn.labelSize = labelSize
	btn.labelW, btn.labelH = D - 4, labelSize + 4
	btn.label.Size = UDim2.fromOffset(btn.labelW, btn.labelH)
	btn.label.Position = UDim2.fromOffset(2, round(D * 0.40 - btn.labelH / 2))
	if not btn.label.TextScaled then
		btn.label.TextSize = labelSize
	end
	local cdSize = clamp(round(D * 0.22), C.OddsMinText, 20)
	btn.cdText.Size = UDim2.fromOffset(D - 4, cdSize + 4)
	btn.cdText.Position = UDim2.fromOffset(2, round(D * 0.74 - (cdSize + 4) / 2))
	btn.cdText.TextSize = cdSize
	if btn.keycap then
		local keyLabel = btn.keycap:FindFirstChild("KeyText")
		btn.keycap.Size = UDim2.fromOffset(keycapWidth(keyLabel and keyLabel.Text or "", D), 18)
	end
end

-- 버튼 글자 바꾸기: 상자에 맞게 크기를 줄인다(각성 중 TextScaled 는 그대로 둔다)
local function setBtnLabel(btn, text)
	if btn.label.TextScaled then
		btn.label.Text = text
		return
	end
	setFitText(btn.label, text, btn.labelSize or 14, C.OddsMinText, btn.labelW or 40, btn.labelH or 18)
end

local function buildActionButton(name, parent, text, fill, textColor)
	local button, face, shadow, ring = plate(parent, name, fill, "circle", true)
	ring.Name = "Ring"

	-- 궁 충전(금) → 쿨다운(잉크) 순으로 깔고, 글자는 그 위
	local chargeRadial = makeRadial(face, "ChargeRadial", COLORS.gold, 0, 2)
	local cdRadial = makeRadial(face, "CooldownRadial", COLORS.ink, 0.35, 3)
	local label = textLabel(face, {
		Name = "Label",
		TextColor3 = textColor or COLORS.ink,
		Text = text,
		ZIndex = 5,
	})
	local cdText = textLabel(face, {
		Name = "CdText",
		TextColor3 = COLORS.paper,
		Text = "",
		ZIndex = 5,
	})
	cdText.TextStrokeTransparency = 0
	cdText.TextStrokeColor3 = COLORS.ink
	local key = keycap(button, Hud.KEYCAPS[name] or "")
	key.AnchorPoint = Vector2.new(1, 0)
	key.Position = UDim2.fromScale(1, 0)

	local btn = {
		button = button,
		face = face,
		shadow = shadow,
		ring = ring,
		label = label,
		cdText = cdText,
		cooldown = cdRadial,
		chargeRadial = chargeRadial,
		keycap = key,
		baseColor = fill,
		cdRatio = 0,
		cdActive = false,
	}
	Hud.layoutButton(btn, 60)
	return btn
end

-- 준비되는 순간 테두리가 1회 굵어졌다 돌아온다(연속 펄스 아님)
function Hud.readyPulse(btn)
	local pulse = C.ReadyPulse
	btn.pulseId = (btn.pulseId or 0) + 1
	btn.pulses = (btn.pulses or 0) + 1
	local id = btn.pulseId
	btn.ring.Thickness = pulse.thick
	pcall(function()
		TweenService:Create(btn.ring, TweenInfo.new(pulse.down, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Thickness = OUT,
		}):Play()
	end)
	task.delay(pulse.up + pulse.down + 0.03, function()
		if btn.pulseId == id then
			btn.ring.Thickness = OUT
		end
	end)
end

----------------------------------------------------------------- 빌드
function Hud.build(parentGui)
	local gui = Instance.new("ScreenGui")
	gui.Name = "SLOTBRAWL_HUD"
	-- 상단바(≡·채팅)에 가리지 않도록 인셋 안쪽에 그린다
	gui.IgnoreGuiInset = false
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	-- 형제끼리만 ZIndex 를 비교한다
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = parentGui

	local root = Instance.new("Frame")
	root.Name = "Root"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.Parent = gui

	local refs = { gui = gui, root = root, rollToken = 0, metrics = nil }

	-- 상태 패널: HP + ULT ------------------------------------------------
	local statusPanel, statusFace = plate(root, "statusPanel", COLORS.paper)
	local function bar(parent, barName, fillColor, fillRatio)
		local back = frame(parent, { Name = barName .. "Back", BackgroundColor3 = COLORS.ink })
		corner(back, 6)
		local fill = frame(back, {
			Name = barName .. "Fill", Size = UDim2.fromScale(fillRatio, 1), BackgroundColor3 = fillColor,
		})
		corner(fill, 6)
		local text = textLabel(back, { Name = barName .. "Text", Size = UDim2.fromScale(1, 1), TextColor3 = COLORS.paper, ZIndex = 3 })
		text.TextStrokeTransparency = 0
		text.TextStrokeColor3 = COLORS.ink
		return back, fill, text
	end
	local hpBack, hpFill, hpText = bar(statusFace, "Hp", COLORS.teal, 1)
	hpText.Text = "HP 100"
	local ultBack, ultFill, ultText = bar(statusFace, "Ult", COLORS.gold, 0)
	ultText.Text = "ULT 0%"
	refs.statusPanel = statusPanel
	refs.hpBack, refs.hpFill, refs.hpText = hpBack, hpFill, hpText
	refs.ultBack, refs.ultFill, refs.ultText = ultBack, ultFill, ultText

	-- ROLL 타이머 ---------------------------------------------------------
	local rollTimer, rollFace, _, rollStroke = plate(root, "rollTimer", COLORS.paper)
	refs.rollTimer, refs.rollFace, refs.rollStroke = rollTimer, rollFace, rollStroke
	refs.rollLabel = textLabel(rollFace, { Name = "RollLabel", Text = "ROLL 0:30", ZIndex = 3 })
	-- 3개 슬롯 핍(남은 시간이 줄면 왼쪽부터 채워진다)
	refs.rollPips = {}
	for i = 1, 3 do
		local pip = frame(rollFace, {
			Name = "Pip" .. i, BackgroundColor3 = COLORS.ink, BackgroundTransparency = 0.55, ZIndex = 3,
		})
		corner(pip, 2)
		refs.rollPips[i] = pip
	end

	-- KO 칩 ---------------------------------------------------------------
	local koChip, koFace = plate(root, "koChip", COLORS.paper)
	refs.koChip = koChip
	refs.koLabel = textLabel(koFace, { Name = "KoLabel", Text = "KO 0 · 0", ZIndex = 3 })
	-- 내 순위 요약("#4 / 16"): 순위표가 접혀 있어도 항상 보인다
	refs.rankLabel = textLabel(koFace, { Name = "RankLabel", Text = "#- / -", ZIndex = 3 })

	-- 슬롯 바 -------------------------------------------------------------
	local slotBar = frame(root, { Name = "slotBar", BackgroundTransparency = 1 })
	-- 롤 때 바 전체를 UIScale 로 키운다(레이아웃·카드 좌표는 건드리지 않는다). 위쪽 가운데가 고정점이라 아래·양옆으로 커진다.
	local barScale = Instance.new("UIScale")
	barScale.Scale = 1
	barScale.Parent = slotBar
	refs.slotBar, refs.barScale, refs.slotScale = slotBar, barScale, barScale
	refs.slotCards = {}
	refs.tiltN, refs.tiltAngle = 0, 0
	refs.rollK, refs.rollD, refs.rollR = 1, 0, 0
	refs.barEnlarged = false
	-- 추세선: 카드 중심을 잇는 금색 선. 카드보다 뒤(ZIndex 0)에 두고 롤 중 기울기와 함께 돈다
	refs.trendLine = frame(slotBar, {
		Name = "RollTrendLine",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(0, Config.Fx.RollTrendThickness),
		BackgroundColor3 = COLORS.gold,
		ZIndex = 0,
		Visible = false,
	})
	local M0 = Hud.metrics(nil, false)
	for i = 1, Config.SlotRoll.SlotCount do
		local card = buildSlotCard(slotBar, i, M0)
		refs.slotCards[i] = card
		refs["slotBtn" .. i] = card.button
	end
	for _, card in ipairs(refs.slotCards) do
		setCardActive(card, false, true)
	end
	setCardActive(refs.slotCards[1], true)

	-- 액션 버튼 5개 ---------------------------------------------------------
	refs.attackButton = buildActionButton("attackButton", root, "ATK", COLORS.red, COLORS.paper)
	refs.skillButton = buildActionButton("skillButton", root, "SKILL", COLORS.teal, COLORS.ink)
	refs.ultButton = buildActionButton("ultButton", root, "ULT", COLORS.ink, COLORS.paper)
	refs.guardButton = buildActionButton("guardButton", root, "BLOCK", COLORS.paper, COLORS.ink)
	refs.dashButton = buildActionButton("dashButton", root, "DASH", COLORS.paper, COLORS.ink)

	-- 중앙 배너 ------------------------------------------------------------
	local banner, bannerFace = plate(root, "banner", COLORS.ink)
	banner.Visible = false
	refs.banner = banner
	banner.ZIndex = 20 -- 확대 중인 슬롯 바·카드 태그 위에 항상 그린다(Sibling 모드: 형제 중 가장 위)
	refs.bannerText = textLabel(bannerFace, {
		Name = "BannerText", Size = UDim2.fromScale(1, 1), TextColor3 = COLORS.paper, ZIndex = 3,
	})

	-- 중앙 상태 문구(리스폰 등) ----------------------------------------------
	local centerInfo = textLabel(root, { Name = "centerInfo", TextColor3 = COLORS.paper })
	centerInfo.TextStrokeTransparency = 0
	centerInfo.TextStrokeColor3 = COLORS.ink
	refs.centerInfo = centerInfo

	-- 콤보 카운터 ----------------------------------------------------------
	local combo = textLabel(root, { Name = "comboBox", TextColor3 = COLORS.gold, TextSize = C.ComboSize.min, Text = "" })
	combo.TextStrokeTransparency = 0
	combo.TextStrokeColor3 = COLORS.ink
	refs.comboBox = combo
	refs.comboCount = 0
	refs.comboUntil = 0

	-- ⚙ 설정 버튼 ----------------------------------------------------------
	local gear, gearFace = plate(root, "settingsButton", COLORS.ink, RAD, true)
	refs.gearButton, refs.gearFace = gear, gearFace
	refs.gearLabel = textLabel(gearFace, {
		Name = "Glyph", Size = UDim2.fromScale(1, 1), TextColor3 = COLORS.paper, Text = "⚙", TextSize = 22, ZIndex = 3,
	})
	gear.Activated:Connect(function()
		Hud.toggleSettings(refs)
	end)

	-- 순위표(상위 N + 내 순위 줄) ---------------------------------------------
	local board, boardFace = plate(root, "boardPanel", COLORS.paper)
	refs.boardPanel = board
	refs.boardHeader = textLabel(boardFace, {
		Name = "Header",
		Position = UDim2.fromOffset(8, 2),
		Size = UDim2.new(1, -16, 0, 18),
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "RANKING",
	})
	refs.boardRows = {}
	for i = 1, (Config.FFA.BoardRows or 5) + 1 do
		local row = frame(boardFace, {
			Name = "Row" .. i, BackgroundColor3 = COLORS.gold, BackgroundTransparency = 1, Visible = false,
		})
		corner(row, 5)
		local rank = textLabel(row, {
			Name = "Rank", Size = UDim2.new(0, 28, 1, 0), Position = UDim2.fromOffset(4, 0),
			TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
		})
		local nameLabel = textLabel(row, {
			Name = "Name", Size = UDim2.new(1, -70, 1, 0), Position = UDim2.fromOffset(32, 0),
			TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
		})
		local ko = textLabel(row, {
			Name = "Ko", AnchorPoint = Vector2.new(1, 0), Size = UDim2.new(0, 34, 1, 0), Position = UDim2.new(1, -4, 0, 0),
			TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right,
		})
		refs.boardRows[i] = { row = row, rank = rank, name = nameLabel, ko = ko }
	end

	Hud.buildFeedback(refs)
	Hud.buildSettings(refs)
	return refs
end

----------------------------------------------------------------- 레이아웃 적용
local function putRect(inst, r)
	inst.AnchorPoint = Vector2.new(0, 0)
	inst.Position = UDim2.fromOffset(round(r.x), round(r.y))
	inst.Size = UDim2.fromOffset(round(r.w), round(r.h))
end

-- 가운데 흐름 한 줄의 (x, 폭): 가운데 정렬을 기본으로, 버튼·⚙ 에 닿으면 폭을 줄이고, 그래도 좁으면 빈 구간으로 옮긴다
local function flowRect(M, y, h, want)
	local left, right = M.safe.x0, M.safe.x1
	for _, r in ipairs(M.obstacles) do
		if r.y < y + h + M.pad and y < r.y + r.h + M.pad then
			if r.x + r.w / 2 > M.w / 2 then
				right = math.min(right, r.x - M.pad)
			else
				left = math.max(left, r.x + r.w + M.pad)
			end
		end
	end
	local half = math.min(M.w / 2 - left, right - M.w / 2)
	local width = math.min(want, 2 * half)
	if width >= math.min(want, 120) then
		return M.w / 2 - width / 2, width
	end
	width = math.max(60, math.min(want, right - left))
	return left, width
end

-- 상태 패널 안쪽: HP 바 / ULT 바(높이는 패널 높이에서 나눈다), ROLL 핍, KO 칩 글자
function Hud.layoutStatus(refs, M)
	local pad = 6
	local bh = math.floor((M.statusH - pad * 3) / 2)
	local innerW = M.statusW - pad * 2
	refs.statusBar = { w = innerW, h = bh, size = clamp(bh - 1, C.OddsMinText, 15) }
	refs.hpBack.Position = UDim2.fromOffset(pad, pad)
	refs.hpBack.Size = UDim2.fromOffset(innerW, bh)
	refs.ultBack.Position = UDim2.fromOffset(pad, pad * 2 + bh)
	refs.ultBack.Size = UDim2.fromOffset(innerW, bh)
	fitCache[refs.hpText], fitCache[refs.ultText] = nil, nil
	refs.hpText.TextSize, refs.ultText.TextSize = refs.statusBar.size, refs.statusBar.size

	-- ROLL 타이머: 글자 위, 핍 아래
	local labelH = M.timerH - 14
	refs.rollLabel.Position = UDim2.fromOffset(4, 1)
	refs.rollLabel.Size = UDim2.fromOffset(M.timerW - 8, labelH)
	refs.rollBox = { w = M.timerW - 8, h = labelH, size = clamp(labelH - 2, C.OddsMinText, 18) }
	fitCache[refs.rollLabel] = nil
	refs.rollLabel.TextSize = refs.rollBox.size
	for i, pip in ipairs(refs.rollPips) do
		pip.Position = UDim2.fromOffset(round(M.timerW / 2) - 18 + (i - 1) * 13, M.timerH - 10)
		pip.Size = UDim2.fromOffset(10, 4)
	end

	-- KO 칩: 위 KO · 연속 / 아래 #순위
	local kh = M.koH - 8
	refs.koBox = { w = M.koW - 8, h = math.floor(kh * 0.56), size = clamp(math.floor(kh * 0.5), C.OddsMinText, 18) }
	refs.koLabel.Position = UDim2.fromOffset(4, 3)
	refs.koLabel.Size = UDim2.fromOffset(M.koW - 8, refs.koBox.h)
	refs.rankLabel.Position = UDim2.fromOffset(4, 3 + refs.koBox.h)
	refs.rankLabel.Size = UDim2.fromOffset(M.koW - 8, kh - refs.koBox.h)
	refs.rankBox = { w = M.koW - 8, h = kh - refs.koBox.h, size = clamp(kh - refs.koBox.h - 2, C.OddsMinText, 14) }
	fitCache[refs.koLabel], fitCache[refs.rankLabel] = nil, nil
	refs.koLabel.TextSize, refs.rankLabel.TextSize = refs.koBox.size, refs.rankBox.size
end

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
	putRect(refs.statusPanel, { x = M.safe.x0, y = M.topY, w = M.statusW, h = M.topH })
	putRect(refs.rollTimer, { x = M.timerX - M.timerW / 2, y = M.topY, w = M.timerW, h = M.topH })
	putRect(refs.koChip, { x = M.safe.x1 - M.koW, y = M.topY, w = M.koW, h = M.topH })
	Hud.layoutStatus(refs, M)

	-- 슬롯 바(상단 가운데). 가운데 기준이라 UIScale 확대가 제자리에서 커진다.
	refs.slotBar.AnchorPoint = Vector2.new(0.5, 0)
	refs.slotBar.Position = UDim2.fromOffset(round(M.w / 2), round(M.slotY))
	refs.slotBar.Size = UDim2.fromOffset(M.slotBarW, M.slotBarH)
	for i, card in ipairs(refs.slotCards) do
		local pos = M.cardPos[i]
		card.button.Size = UDim2.fromOffset(M.cardW, M.cardH)
		card.baseX, card.baseY = round(pos.x + M.cardW / 2), round(pos.y + M.cardH / 2)
		card.button.Position = UDim2.fromOffset(card.baseX, card.baseY + (card.tiltY or 0))
		if card.keycap then
			card.keycap.Visible = M.keycaps
		end
		-- 안쪽 요소(이름·등급 줄·코드 칩)도 새 카드 크기에 맞춘다
		Hud.layoutCard(card, M.cardW, M.cardH, M.keycaps)
	end
	-- 롤 도중 리사이즈: 확대 배율·기울기 상승량을 새 화면 크기에 맞춰 다시 정하고(확대 중일 때만),
	-- 기울기·추세선을 새 기준 위치에 맞춰 다시 놓는다(진행 중이던 트윈은 끊고 현재 단계로 고정)
	refs.rollStack = { cols = M.slotCols, rows = M.slotRows }
	if refs.barEnlarged then
		local geo = Hud.rollGeometry(refs)
		refs.rollK, refs.rollD, refs.rollR = geo.k, geo.d, geo.r
		pcall(function()
			refs.barTween:Cancel()
		end)
		refs.slotScale.Scale = geo.scale
	else
		-- 롤이 끝났는데 원복 트윈이 도는 중(또는 확대가 남은 채)이면 여기서 끊고 1배로 맞춘다: 흐름 UI 가 확대 위치에 고착되지 않게
		pcall(function()
			refs.barTween:Cancel()
		end)
		refs.slotScale.Scale = 1
		refs.rollR = 0
	end
	Hud.snapTilt(refs)

	-- 하단 액션 버튼
	for _, key in ipairs(DESKTOP_ORDER) do
		local b = refs[key]
		if b then
			putRect(b.button, M.buttons[key])
			Hud.layoutButton(b, M.buttons[key].w)
			-- 키캡 배지: PC 만 보인다(터치에는 키보드가 없다)
			b.keycap.Visible = M.keycaps
		end
	end

	-- 배너 · 리스폰 문구 · 콤보 (가운데 세로 흐름). 버튼·⚙ 쪽으로 번지지 않게 폭을 줄인다.
	refs.bannerW = math.min(M.safe.x1 - M.safe.x0, math.max(M.slotBarW, 260))
	refs.infoW = math.min(300, M.safe.x1 - M.safe.x0)
	refs.centerInfo.TextSize = clamp(M.centerH - 6, 14, 22)
	refs.comboBox.TextSize = clamp(refs.comboBox.TextSize, C.ComboSize.min, C.ComboSize.max)
	Hud.placeFlow(refs) -- 슬롯 바가 확대 중이면 배너·중앙 문구·콤보가 확대된 아래변 아래

	-- ⚙ 버튼 · 순위표 · 설정 패널
	putRect(refs.gearButton, M.gear)
	refs.gearLabel.TextSize = math.max(18, math.floor(M.gearSize * 0.5))
	Hud.layoutBoard(refs)
	if refs.settingsPanel then
		local panelW = math.min(M.w - 20, 460)
		local panelH = math.min(M.h - 16, 470)
		place(refs.settingsPanel, 0.5, 0.5, 0, 0, panelW, panelH)
	end
	Hud.layoutFeedback(refs)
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
	putRect(refs.boardPanel, { x = M.board.x, y = M.board.y, w = M.boardW, h = height })
	refs.boardPanel.Visible = M.boardShown and rowsShown > 0
	local size = clamp(M.boardRowH - 7, C.OddsMinText, 14)
	refs.boardHeader.TextSize = size
	local nameW = M.boardW - 8 - 4 - 28 - 34 - 8
	refs.boardNameW = nameW
	local topShown = refs.boardTopShown or 0
	for i, r in ipairs(refs.boardRows) do
		local slot = (i <= (Config.FFA.BoardRows or 5)) and i or (topShown + 1)
		r.row.Position = UDim2.fromOffset(4, M.boardHdr + (slot - 1) * M.boardRowH)
		r.row.Size = UDim2.new(1, -8, 0, M.boardRowH)
		r.name.Size = UDim2.new(1, -70, 1, 0)
		r.rank.TextSize, r.name.TextSize, r.ko.TextSize = size, size, size
	end
	refs.boardSize = size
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
				btn.label.TextScaled = false
				fitCache[btn.label] = nil
				btn.label.TextSize = btn.labelSize or btn.label.TextSize
				setBtnLabel(btn, cell.default)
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
		local sb = refs.statusBar or { w = 100, h = 14, size = 12 }
		if refs.ultReady then
			-- 좁은 패널에서는 긴 문구가 안 들어가므로 짧은 후보로 내려간다(말줄임 없음)
			setFitText(refs.ultText, {
				string.format("ULT READY · %s %ds", gaugeName, math.ceil(remain)),
				string.format("READY · %ds", math.ceil(remain)),
			}, sb.size, C.OddsMinText, sb.w, sb.h)
		else
			setFitText(refs.ultText, {
				string.format("%s %ds", gaugeName, math.ceil(remain)),
				string.format("%ds", math.ceil(remain)),
			}, sb.size, C.OddsMinText, sb.w, sb.h)
			refs.ultFill.Size = UDim2.fromScale(ratio, 1)
			refs.ultFill.BackgroundColor3 = aura
			if ultBtn then
				setBtnLabel(ultBtn, string.format("%ds", math.ceil(remain)))
				ultBtn.face.BackgroundColor3 = aura
				ultBtn.baseColor = aura
				ultBtn.label.TextColor3 = COLORS.ink
				ultBtn.ring.Color = aura
				ultBtn.chargeRatio = ratio
				ultBtn.chargeRadial.set(ratio)
			end
		end
	end
end

function Hud.update(refs, state)
	if not refs or not state then
		return
	end
	local me = state.me

	-- 롤 타이머: 5초 이하면 금색으로 점멸 + 핍이 왼쪽부터 사라진다
	local rollIn = state.rollIn or Config.SlotRoll.Interval
	local rb = refs.rollBox or { w = 66, h = 20, size = 14 }
	setFitText(refs.rollLabel, formatRoll(rollIn), rb.size, C.OddsMinText, rb.w, rb.h)
	local urgent = rollIn <= 5
	if urgent then
		local on = math.floor(clock() * 4) % 2 == 0
		refs.rollFace.BackgroundColor3 = on and COLORS.gold or COLORS.paper
	else
		refs.rollFace.BackgroundColor3 = COLORS.paper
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

	local sb = refs.statusBar or { w = 100, h = 14, size = 12 }
	local maxHp = math.max(1, me.maxHp or Config.FFA.MaxHP)
	local hpRatio = math.clamp(me.hp / maxHp, 0, 1)
	refs.hpFill.Size = UDim2.fromScale(hpRatio, 1)
	refs.hpFill.BackgroundColor3 = hpRatio > 0.5 and COLORS.teal or (hpRatio > 0.25 and COLORS.gold or COLORS.red)
	setFitText(refs.hpText, string.format("HP %d", me.hp), sb.size, C.OddsMinText, sb.w, sb.h)

	local gaugeMax = Config.Combat.UltGaugeMax
	local ult = math.clamp(me.ultGauge or 0, 0, gaugeMax)
	local ready = ult >= gaugeMax
	refs.ultFill.Size = UDim2.fromScale(ult / gaugeMax, 1)
	refs.ultFill.BackgroundColor3 = COLORS.gold
	setFitText(refs.ultText, ready and "ULT READY" or string.format("ULT %d%%", ult), sb.size, C.OddsMinText, sb.w, sb.h)
	refs.ultReady = ready

	local ultBtn = refs.ultButton
	setBtnLabel(ultBtn, ready and "ULT!" or "ULT")
	ultBtn.face.BackgroundColor3 = ready and COLORS.gold or COLORS.ink
	ultBtn.baseColor = ultBtn.face.BackgroundColor3
	ultBtn.label.TextColor3 = ready and COLORS.ink or COLORS.paper
	ultBtn.ring.Color = COLORS.ink
	ultBtn.chargeRatio = ult / gaugeMax
	ultBtn.chargeRadial.set(ult / gaugeMax)
	-- 궁이 준비되는 순간에만 테두리가 1회 굵어진다
	if ready and not refs.ultWasReady then
		Hud.readyPulse(ultBtn)
	end
	refs.ultWasReady = ready

	local kb = refs.koBox or { w = 80, h = 18, size = 14 }
	setFitText(refs.koLabel, string.format("KO %d · %d", me.ko or 0, me.streak or 0), kb.size, C.OddsMinText, kb.w, kb.h)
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
		if not card.spinning and card.locked ~= (me.lockSlot == i) then
			Hud.setLock(card, me.lockSlot == i)
		end
		Hud.refreshLock(card)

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

	-- 스킬 버튼: 활성 슬롯 스킬 쿨다운(방사형 게이지 + 남은 초)
	local activeSlot = me.activeSlot or 1
	if activeSlot < 1 or activeSlot > #refs.slotCards then
		activeSlot = 1
	end
	local activeRemain = me.skillCd and me.skillCd[activeSlot] or 0
	local activeCard = refs.slotCards[activeSlot]
	local activeKit = activeCard and activeCard.kitId and KitTable.get(activeCard.kitId) or nil
	local activeTotal = activeKit and activeKit.skill.cd or 1
	local skillBtn = refs.skillButton
	local cooling = activeRemain > 0.05
	if cooling then
		local ratio = math.clamp(activeRemain / activeTotal, 0, 1)
		skillBtn.cdRatio = ratio
		skillBtn.cooldown.set(ratio)
		skillBtn.cdText.Text = string.format("%.1f", activeRemain)
	else
		skillBtn.cdRatio = 0
		skillBtn.cooldown.set(0)
		skillBtn.cdText.Text = ""
	end
	-- 쿨다운이 끝나 다시 쓸 수 있게 되는 순간 테두리가 1회 굵어진다
	if skillBtn.cdActive and not cooling then
		Hud.readyPulse(skillBtn)
	end
	skillBtn.cdActive = cooling
	setBtnLabel(skillBtn, "SKILL")
	skillBtn.face.BackgroundColor3 = COLORS.teal
	skillBtn.baseColor = COLORS.teal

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
		refs.comboBox.TextSize = clamp(C.ComboSize.min + refs.comboCount, C.ComboSize.min, C.ComboSize.max)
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
-- stack(선택): { cols, rows } 로 2줄 이상(모바일 세로 2+1)이면 "계단"을 윗줄 안에서만 만든다 — 열 번호(0,1)만큼 올라가고,
-- 아랫줄(3번)은 올라가지 않고 오히려 r px 내려가(r×n/슬롯 수) 회전한 윗줄 카드와 겹치지 않는다. 한 줄이면 스펙 그대로 -(i-1)×step×n.
function Hud.tiltFor(n, i, k, d, stack, r)
	local fx = Config.Fx
	if n == 0 then
		return 0, 0
	end
	local count = Config.SlotRoll.SlotCount
	local steps, drop = i - 1, 0
	if stack and stack.rows and stack.rows > 1 then
		local row = math.floor((i - 1) / stack.cols)
		steps = (row == 0) and ((i - 1) % stack.cols) or 0
		if row == stack.rows - 1 then
			drop = (r or 0) * n / count
		end
	end
	return -fx.RollTiltDeg * n, (k or 1) * -steps * fx.RollTiltStepY * n + (d or 0) * n / count + drop
end

-- 추세선 목표 상태(1번~마지막 카드 중심을 잇는 선분)
local function trendGoal(refs, n)
	local cards = refs.slotCards
	-- 한 줄이면 1번→마지막 카드, 2줄 이상이면 윗줄(1번→2번)의 우상향 선(아랫줄은 선에서 빠진다)
	local stacked = refs.rollStack and refs.rollStack.rows > 1
	local lastIdx = stacked and refs.rollStack.cols or #cards
	local first, last = cards[1], cards[lastIdx]
	local _, y1 = Hud.tiltFor(n, 1, refs.rollK, refs.rollD, refs.rollStack, refs.rollR)
	local _, y2 = Hud.tiltFor(n, lastIdx, refs.rollK, refs.rollD, refs.rollStack, refs.rollR)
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
		local rot, y = Hud.tiltFor(n, i, refs.rollK, refs.rollD, refs.rollStack, refs.rollR)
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

-- 회전한 두 사각형(OBB) 사이 거리 근사: 분리축 정리로 각 축의 간격 중 가장 큰 값(겹치면 음수).
-- box = { cx, cy, w, h, rot(도, Roblox 시계 방향 +) }
function Hud.obbGap(a, b)
	local function axes(box)
		local t = math.rad(box.rot)
		local c, s = math.cos(t), math.sin(t)
		return { { c, s }, { -s, c } }
	end
	local function project(box, ax)
		local half = (box.w / 2) * math.abs(ax[1] * math.cos(math.rad(box.rot)) + ax[2] * math.sin(math.rad(box.rot)))
			+ (box.h / 2) * math.abs(-ax[1] * math.sin(math.rad(box.rot)) + ax[2] * math.cos(math.rad(box.rot)))
		local center = box.cx * ax[1] + box.cy * ax[2]
		return center - half, center + half
	end
	local best = -math.huge
	for _, set in ipairs({ axes(a), axes(b) }) do
		for _, ax in ipairs(set) do
			local a0, a1 = project(a, ax)
			local b0, b1 = project(b, ax)
			best = math.max(best, math.max(b0 - a1, a0 - b1))
		end
	end
	return best
end

-- 롤 중 슬롯 바(확대 + 3번 정지 기울기)가 다른 HUD 를 침범하지 않게 배율 scale, y 상승 배율 k, 아래로 내림 d 를 정한다.
-- 장애물: 위 줄 칩(상태 패널·ROLL 타이머·KO 칩, 모든 카드) · 터치 버튼(M.btnRects) · 순위표(보일 때) · 화면 가장자리/상단바(y<0).
-- ⚙ 버튼은 s > 1 확대 시에만 넣는다. 확대된 바 아래로 내려가는 배너·문구·콤보 흐름이 PC 핫바를 넘지 않는 것도 조건이다.
-- n = 0..슬롯 수 각 단계의 회전 카드 외접 사각형(UIScale 반영)이 모두 장애물과 겹치지 않는 후보 중
-- 0.35×(scale-1)/(RollBarScale-1) + k 가 가장 큰 조합을 고른다. 넓은 화면은 (RollBarScale, 1, 0) 그대로, 좁은 폰은 scale≈1 · k↓.
-- 카드 자신의 펑(RollPopScale, 0.09초)은 포함하지 않는다.
function Hud.rollGeometry(refs)
	local fx = Config.Fx
	local M = refs and refs.metrics
	local want = fx.RollBarScale
	local count = refs and refs.slotCards and #refs.slotCards or 0
	if not M or count == 0 then
		return { scale = want, k = 1, d = 0, r = 0 }
	end
	local obstacles = {}
	-- onlyEnlarged: 확대(s>1)일 때만 피한다(1배 롤은 폰 세로에서 ⚙ 와 1번 카드 모서리가 겹치는 걸 허용)
	local function add(x, y, w, h, onlyEnlarged)
		obstacles[#obstacles + 1] = { x0 = x, y0 = y, x1 = x + w, y1 = y + h, onlyEnlarged = onlyEnlarged }
	end
	add(M.safe.x0, M.topY, M.statusW, M.statusH)
	add(M.timerX - M.timerW / 2, M.topY, M.timerW, M.timerH)
	add(M.safe.x1 - M.koW, M.topY, M.koW, M.koH)
	for _, r in ipairs(M.btnRects or {}) do
		add(r.x, r.y, r.w, r.h)
	end
	if M.boardShown and M.board then
		add(M.board.x, M.board.y, M.board.w, M.board.h)
	end
	if M.gear then
		add(M.gear.x, M.gear.y, M.gear.w, M.gear.h, true)
	end

	local cardW, cardH = M.cardW, M.cardH
	local barW = M.slotBarW
	local stack = { cols = M.slotCols or count, rows = M.slotRows or 1 }
	local lift = C.CardTagLift -- 카드 윗변 위로 돌출되는 키캡·시너지 태그(외곽선 포함)
	local SL = C.SlotLock
	local iconCx = cardW - 8 - 32 - SL.Gap - SL.Icon + SL.Icon / 2 -- layoutCard 와 같은 잠금 아이콘 가로 중심
	local function fits(s, k, d, r)
		for n = 0, count do
			local theta = math.rad(fx.RollTiltDeg * n)
			local sin, cos = math.sin(theta), math.cos(theta)
			local halfW = (cardW / 2 * cos + cardH / 2 * sin) * s
			local halfH = (cardW / 2 * sin + cardH / 2 * cos) * s
			local boxes = {}
			for i = 1, count do
				local pos = M.cardPos[i]
				local lx = round(pos.x + cardW / 2) -- applyLayout 이 놓는 반올림된 좌표 그대로
				local ly = round(pos.y + cardH / 2) + select(2, Hud.tiltFor(n, i, k, d, stack, r))
				local cx = round(M.w / 2) + (lx - barW / 2) * s
				local cy = round(M.slotY) + ly * s
				boxes[i] = { cx = cx, cy = cy, w = cardW * s, h = cardH * s, rot = -fx.RollTiltDeg * n }
				local x0, x1, y0, y1 = cx - halfW, cx + halfW, cy - halfH - lift * s, cy + halfH
				if x0 < 0 or x1 > M.w or y0 < 0 then
					return false
				end
				for _, ob in ipairs(obstacles) do
					if (not ob.onlyEnlarged or s > 1.0001) and x0 < ob.x1 + 0.5 and ob.x0 < x1 + 0.5 and y0 < ob.y1 + 0.5 and ob.y0 < y1 + 0.5 then
						return false
					end
				end
			end
			-- 카드끼리: 회전한 사각형(OBB) 둘이 겹치지 않는다(1px 여유)
			for i = 1, count do
				for j = i + 1, count do
					if Hud.obbGap(boxes[i], boxes[j]) < 1 then
						return false
					end
				end
			end
			-- 윗변 위로 돌출한 잠금 아이콘·히트박스(카드와 함께 회전·확대): 다른 카드 본체와 겹치지 않고(0px) 화면·장애물 안
			local th = math.rad(-fx.RollTiltDeg * n)
			local c, sn = math.cos(th), math.sin(th)
			for i = 1, count do
				local b = boxes[i]
				for _, part in ipairs({ { SL.Icon, SL.Icon }, { SL.Hit, SL.Hit } }) do
					local pw = part[1]
					local ox = iconCx - cardW / 2
					local oy = -SL.Lift + pw / 2 - cardH / 2
					local box = {
						cx = b.cx + (ox * c - oy * sn) * s, cy = b.cy + (ox * sn + oy * c) * s,
						w = pw * s, h = pw * s, rot = b.rot,
					}
					for j = 1, count do
						if j ~= i and Hud.obbGap(box, boxes[j]) < -1e-6 then
							return false
						end
					end
					local ex = (box.w / 2) * (math.abs(c) + math.abs(sn))
					local lx0, lx1, ly0, ly1 = box.cx - ex, box.cx + ex, box.cy - ex, box.cy + ex
					if lx0 < 0 or lx1 > M.w or ly0 < 0 then
						return false
					end
					for _, ob in ipairs(obstacles) do
						if (not ob.onlyEnlarged or s > 1.0001) and lx0 < ob.x1 + 0.5 and ob.x0 < lx1 + 0.5 and ly0 < ob.y1 + 0.5 and ob.y0 < ly1 + 0.5 then
							return false
						end
					end
				end
			end
		end
		return true
	end
	-- 확대된 바 아래로 내려간 흐름(배너·중앙 문구·콤보)이 핫바(PC)·화면 아래를 넘지 않는다
	local function flowFits(s, r, d)
		if s <= 1.0001 and r + d <= 0 then
			return true
		end
		local shift = math.max(0, M.slotY + M.slotBarH * s + (r + d) * s + fx.RollBannerGap - M.bannerY)
		return M.flowBottom + shift <= (M.flowLimit or M.safe.y1)
	end

	local sMax = math.max(1, math.min(want, (M.w - M.side * 2) / math.max(1, barW)))
	local best, bestScore = nil, -1
	local span = math.max(want - 1, 1e-6)
	-- 후보 배율: sMax 에서 0.05 씩 내려가되, 1.00 은 항상 마지막에 명시적으로 평가한다
	-- (sMax=1.08 처럼 0.05 간격이 1.0 에 안 떨어지면 1배 후보가 통째로 빠지던 경계 버그)
	local candidates = {}
	local sc = sMax
	while sc > 1 + 1e-9 do
		candidates[#candidates + 1] = math.max(1, math.floor(sc * 100 + 1e-6) / 100)
		sc = sc - 0.05
	end
	if #candidates == 0 or candidates[#candidates] > 1 then
		candidates[#candidates + 1] = 1
	end
	-- 2줄 이상(모바일 세로 2+1)에서만 아랫줄을 내리는 양 r 을 탐색한다(0, 4, 8 .. RollStackDrop)
	local rMax = (stack.rows > 1) and fx.RollStackDrop or 0
	for _, cand in ipairs(candidates) do
		for r = 0, rMax, 4 do
			do
				for ki = 10, 0, -1 do
					local k = ki / 10
					for d = 0, fx.RollTiltMaxDrop do
						if not flowFits(cand, r, d) then
							break
						end
						-- 기울기 계단이 이 연출의 주인공: 조금이라도 올라가는(k>0) 조합이 k=0 인 조합(확대만 큰 것)을 항상 이긴다. r 은 작을수록 좋다.
						local score = 0.35 * (cand - 1) / span + k + (k > 0 and 1 or 0) - r * 0.001
						if score > bestScore and fits(cand, k, d, r) then
							best, bestScore = { scale = cand, k = k, d = d, r = r }, score
							break -- 같은 s,k,r 에서는 d 가 작을수록 좋다
						end
					end
				end
			end
		end
	end
	-- 어떤 조합도 안 맞는 극단적으로 좁은 화면: 확대·상승 없이 최대로 내린 상태
	return best or { scale = 1, k = 0, d = fx.RollTiltMaxDrop, r = rMax }
end

function Hud.barScaleFor(refs)
	return Hud.rollGeometry(refs).scale
end

-- 가운데 세로 흐름(결과 배너 → 중앙 문구 → 콤보)은 한 덩어리다.
-- 슬롯 바가 확대돼 있으면 배너가 확대된 아래변(+RollBannerGap) 아래로 내려가는 만큼 셋이 함께 내려가 서로 겹치지 않는다.
local FLOW_KEYS = { "banner", "centerInfo", "comboBox" }

function Hud.flowShift(refs, s)
	local M = refs.metrics
	-- 롤 중 카드가 아래로 내려가는 만큼(전체 d + 2줄 배치 아랫줄 r)도 함께 내려간다(롤 중에만)
	local r = refs.barEnlarged and ((refs.rollR or 0) + (refs.rollD or 0)) or 0
	if s > 1.0001 or r > 0 then
		return math.max(0, M.slotY + M.slotBarH * s + r * s + Config.Fx.RollBannerGap - M.bannerY)
	end
	return 0
end

-- 흐름 요소 key 의 (y, 폭, 높이, x). 폭은 가로 버튼·⚙ 를 피한다
function Hud.flowRect(refs, key, s)
	local M = refs.metrics
	local base, h, want
	if key == "banner" then
		base, h, want = M.bannerY, M.bannerH, refs.bannerW
	elseif key == "centerInfo" then
		base, h, want = M.centerY, M.centerH, refs.infoW
	else
		base, h, want = M.comboY, M.comboH, refs.infoW
	end
	local y = base + Hud.flowShift(refs, s)
	local x, w = flowRect(M, y, h, want)
	return y, w, h, x
end

function Hud.bannerRect(refs, s)
	return Hud.flowRect(refs, "banner", s)
end

-- 결과 배너 글자를 폭 w 에 맞춘다(말줄임 없이 글자 크기·뒤쪽 단어를 줄인다)
local function fitBannerText(refs, w)
	local M = refs.metrics
	local size = clamp(M.bannerH - 14, C.OddsMinText, 22)
	refs.bannerBox = { w = w - 12, h = M.bannerH - 8, size = size }
	refs.bannerText.Position = UDim2.fromOffset(6, 2)
	refs.bannerText.Size = UDim2.fromOffset(w - 12, M.bannerH - 8)
	fitCache[refs.bannerText] = nil
	refs.bannerText.TextSize = size
	if refs.bannerFull and refs.bannerFull ~= "" then
		Hud.fitBanner(refs, refs.bannerFull)
	end
end

function Hud.placeFlow(refs)
	if not refs or not refs.banner or not refs.metrics or not refs.bannerW then
		return
	end
	for _, tween in ipairs(refs.flowTweens or {}) do
		pcall(function()
			tween:Cancel()
		end)
	end
	refs.flowTweens = {}
	-- 롤이 끝났으면(barEnlarged=false) 원복 트윈이 도는 중이어도 1배 기준으로 놓는다
	local s = (refs.barEnlarged and refs.slotScale) and refs.slotScale.Scale or 1
	for _, key in ipairs(FLOW_KEYS) do
		local y, w, h, x = Hud.flowRect(refs, key, s)
		putRect(refs[key], { x = x, y = y, w = w, h = h })
		if key == "banner" then
			fitBannerText(refs, w)
		end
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
	if refs.banner and refs.metrics and refs.bannerW then
		for _, tween in ipairs(refs.flowTweens or {}) do
			pcall(function()
				tween:Cancel()
			end)
		end
		refs.flowTweens = {}
		for _, key in ipairs(FLOW_KEYS) do
			local y, w, h, x = Hud.flowRect(refs, key, target)
			if key == "banner" then
				fitBannerText(refs, w)
			end
			local tween = TweenService:Create(refs[key], info, {
				Position = UDim2.fromOffset(round(x), round(y)),
				Size = UDim2.fromOffset(round(w), round(h)),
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

-- 테두리 번쩍: 외곽선이 color 로 굵게 튀었다가 평상시(잉크 2px)로 돌아온다(맥박/당첨 공용)
-- 도는 동안 card.flashing 이라 setCardActive 가 같은 속성을 덮어쓰지 않는다. 끝나면 현재 상태로 다시 맞춘다.
local function borderFlash(card, color, peak, dur)
	local info = TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	card.borderId = card.borderId + 1
	local id = card.borderId
	card.flashing = true
	card.frameStroke.Color = color
	card.frameStroke.Thickness = peak
	card.frameStroke.Transparency = 0
	playTracked(card, card.frameStroke, info, { Thickness = OUT, Color = COLORS.ink })
	task.delay(dur + 0.03, function()
		if card.borderId == id then
			card.flashing = false
			applyRestBorder(card)
		end
	end)
end

-- 카드 한 장이 "펑": 작게 시작 → 크게 튀어나옴 → 바운스로 안착(+ 흰 플래시, 충격 링).
-- 회전은 건드리지 않는다: 카드 회전·y 는 Hud.setTilt/returnTilt(기울기 그래프)가 단독으로 쓴다.
local function popCard(refs, card, color, token, rarityId)
	local big = Config.Fx.RollPopScale
	card.scale.Scale = 0.8
	card.flash.BackgroundTransparency = rarityId == "mythic" and 0.05 or 0.3
	playTracked(card, card.scale, TweenInfo.new(0.09, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Scale = big,
	})
	borderFlash(card, color, 5, 0.34)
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
	local me = refs.lastMe
	local synergy = me and me.synergy or {}
	-- 기울기·추세선·슬롯 바 확대 원복(회전·y·추세선 전부 0/수평). 재롤이면 playRoll 이 바로 다시 켠다.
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
	for i, card in ipairs(refs.slotCards) do
		cancelTweens(card)
		card.spinning = false
		card.lockKept = nil
		Hud.refreshLock(card)
		card.reelStop = (card.reelStop or 0) + 1
		card.scale.Scale = 1
		card.flash.BackgroundTransparency = 1
		card.nameGhost.Visible = false
		card.name.Position = UDim2.fromOffset(0, 0)
		card.nameGhost.Position = UDim2.fromOffset(0, -card.reelH)
		card.borderId = card.borderId + 1
		card.flashing = false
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
	refs.rollK, refs.rollD, refs.rollR = geo.k, geo.d, geo.r
	refs.barEnlarged = true
	tweenBarScale(refs, geo.scale)
	for _, card in ipairs(refs.slotCards) do
		card.spinning = true
		card.lockKept = payload.lockKept == card.index
		Hud.setLock(card, card.lockKept)
		Hud.refreshLock(card)
		card.cooldown.Size = UDim2.fromScale(1, 0)
		card.cdText.Text = ""
		setSynergy(card, "")
		clearCardInfo(card)
		-- 릴 초기화: 현재 글자가 y=0, 들어올 글자는 위(-H)에서 내려온다
		card.reelPos = 0
		card.name.Position = UDim2.fromOffset(0, 0)
		card.nameGhost.Position = UDim2.fromOffset(0, -card.reelH)
		local kit = KitTable.get(order[((card.index * 3) % #order) + 1])
		card.nameGhost.Text = kit and (kit.short or kit.name) or "—"
		card.nameGhost.Visible = true
	end
	local sched = Hud.rollSchedule(payload.slots)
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
			local prevText = card.name.Text
			local curY = clamp(card.name.Position.Y.Offset, 0, card.reelH)
			card.spinning = false
			Hud.refreshLock(card)
			setCardContent(card, kitId, rarityId)
			local H = card.reelH
			local stopId = (card.reelStop or 0) + 1
			card.reelStop = stopId
			card.nameGhost.Text = prevText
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
	local order = KitTable.EnabledOrder
	for _, card in ipairs(refs.slotCards) do
		if card.spinning then
			local H = card.reelH
			card.reelPos = card.reelPos + H * Config.Fx.RollScrollSpeed * dt
			if card.reelPos >= H then
				-- 한 칸 지남: 내려온 글자가 현재 글자가 되고, 위에서 다음 글자가 들어온다
				card.reelPos = card.reelPos % H
				card.name.Text = card.nameGhost.Text
				refs.spinIndex = ((refs.spinIndex or 0) % #order) + 1
				local kit = KitTable.get(order[(refs.spinIndex + card.index) % #order + 1])
				if kit then
					card.nameGhost.Text = kit.short or kit.name
					card.band.BackgroundColor3 = KitTable.rarityColor(kit.rarity)
				end
			end
			card.name.Position = UDim2.fromOffset(0, card.reelPos)
			card.nameGhost.Position = UDim2.fromOffset(0, card.reelPos - H)
		end
	end
end

----------------------------------------------------------------- 순위표 갱신
-- 한 줄 글자를 상자에 맞춘다: 크기를 줄이고, 최소 크기에서도 넘치면 글자를 잘라낸다(말줄임 없음)
local function fitOneLine(label, text, maxSize, minSize, maxW, maxH)
	local shown = tostring(text or "")
	local size, ok = fitSize({ shown }, maxSize, minSize, maxW, maxH, 1)
	while not ok and #shown > 1 do
		shown = string.sub(shown, 1, (utf8.offset(shown, -1) or #shown) - 1)
		size, ok = fitSize({ shown }, maxSize, minSize, maxW, maxH, 1)
	end
	label.Text = shown
	label.TextSize = size
end
Hud.fitOneLine = fitOneLine

-- 상위 N명 + (내가 밖이면) 내 순위 한 줄. 서버가 board 를 N명으로 잘라 보내므로 24명이어도 행 수는 N+1 이다.
function Hud.updateBoard(refs, state)
	if not refs or not refs.boardRows then
		return
	end
	local me = state.me
	local limit = Config.FFA.BoardRows or 5
	local list = state.board or {}
	local myRank = me and me.rank or nil
	local rk = refs.rankBox or { w = 76, h = 14, size = 12 }
	-- 순위(보조)는 KO 문구(주)보다 작거나 같은 글자: KO 가 좁은 칩에서 줄어들면 순위도 따라 줄인다
	local rankText = myRank and string.format("#%d / %d", myRank, math.max(myRank, state.count or myRank)) or "#- / -"
	local rankSize = fitSize({ rankText }, rk.size, C.OddsMinText, rk.w, rk.h, 1)
	refs.rankLabel.Text = rankText
	refs.rankLabel.TextSize = math.min(rankSize, refs.koLabel.TextSize)
	local nameW, nameSize = refs.boardNameW or 80, refs.boardSize or 12
	local function setName(label, text)
		fitOneLine(label, text, nameSize, C.OddsMinText, nameW, refs.metrics and refs.metrics.boardRowH or 18)
	end

	local topShown, meInTop = 0, false
	for i = 1, limit do
		local entry, r = list[i], refs.boardRows[i]
		if entry then
			topShown = i
			r.row.Visible = true
			r.rank.Text = tostring(i)
			setName(r.name, entry.name)
			r.ko.Text = tostring(entry.ko)
			r.row.BackgroundTransparency = entry.isMe and 0.2 or 1
			r.name.TextColor3 = COLORS.ink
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
		extra.row.BackgroundTransparency = 0.2
		extra.name.TextColor3 = COLORS.ink
	elseif extra then
		extra.row.Visible = false
	end
	refs.boardTopShown, refs.boardRowsShown = topShown, shown
	Hud.layoutBoard(refs)
end

----------------------------------------------------------------- 키캡 · 입력 모드
local function setKeycapText(pill, text, maxW)
	if not pill then
		return
	end
	local label = pill:FindFirstChild("KeyText")
	if label then
		label.Text = text
	end
	-- 긴 키 이름이 슬롯 카드/버튼을 넘치지 않게 폭 상한(58, 버튼은 지름 D, 카드는 카드 폭의 절반)
	pill.Size = UDim2.fromOffset(keycapWidth(text, maxW), pill.Size.Y.Offset > 0 and pill.Size.Y.Offset or 18)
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
			setKeycapText(b.keycap, labels[name], b.size)
		end
	end
	for i, card in ipairs(refs.slotCards or {}) do
		if labels["slot" .. i] then
			setKeycapText(card.keycap, labels["slot" .. i], math.max(28, round((card.cardW or 128) / 2) - 12))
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
	b.Font = FONT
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
			TextColor3 = COLORS.paper, -- 행 배경이 어두운 잉크색이라 종이색 글자(대비 확보)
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
			b.BackgroundColor3 = waiting and COLORS.teal or COLORS.ink
			b.TextColor3 = waiting and COLORS.ink or COLORS.paper -- 청록 면(대기)은 잉크 글자, 잉크 면은 종이 글자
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

-- 배너 글자 맞춤: 최소 크기에서도 한 줄에 안 들어가면 뒤쪽 단어(이름 등)부터 떼어 낸다(말줄임표 금지).
-- 원문은 refs.bannerFull 에 두어 폭이 바뀌면(롤 확대로 흐름이 내려감) 다시 맞춘다.
function Hud.fitBanner(refs, text)
	local box = refs.bannerBox or { w = 200, h = 30, size = 18 }
	local words = {}
	for word in tostring(text):gmatch("%S+") do
		words[#words + 1] = word
	end
	local total = #words
	while #words > 1 and measureText(table.concat(words, " "), C.OddsMinText, 100000) > box.w do
		words[#words] = nil
	end
	if #words >= 1 and #words < total then
		text = table.concat(words, " ")
	end
	setFitText(refs.bannerText, text, box.size, C.OddsMinText, box.w, box.h)
end

function Hud.banner(refs, text, seconds, color)
	if not refs then
		return
	end
	refs.banner.Visible = true
	refs.bannerFull = tostring(text)
	Hud.fitBanner(refs, refs.bannerFull)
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

----------------------------------------------------------------- 피드백 레이어 (연출 전용 · 판정은 서버)
function Hud.buildFeedback(refs)
	local root = refs.root
	local HM = C.HitMarker
	-- 내 타격: 화면 가운데 X 마커
	local marker = frame(root, {
		Name = "hitMarker", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(HM.size, HM.size), BackgroundTransparency = 1, Visible = false, ZIndex = 20,
	})
	local markerScale = Instance.new("UIScale")
	markerScale.Parent = marker
	local reach = HM.size * 0.3
	for i, sign in ipairs({ { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }) do
		local arm = frame(marker, {
			Name = "Arm" .. i, AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, sign[1] * reach, 0.5, sign[2] * reach),
			Size = UDim2.fromOffset(HM.arm, HM.thick), BackgroundColor3 = COLORS.paper,
			Rotation = (sign[1] * sign[2] > 0) and 45 or -45, ZIndex = 20,
		})
		corner(arm, 2)
		stroke(arm, HM.outline, COLORS.ink)
	end
	refs.hitMarker, refs.hitMarkerScale, refs.hitMarkerCount = marker, markerScale, 0

	-- 피격: 화면 가장자리를 따라 그려지는 방향 호(조각 N개)
	local arcHolder = frame(root, {
		Name = "hitArc", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 19,
	})
	refs.hitArc, refs.hitArcSegs, refs.hitArcStrokes, refs.hitArcCount = arcHolder, {}, {}, 0
	for i = 1, C.HitArc.segments do
		local seg = frame(arcHolder, {
			Name = "Seg" .. i, AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = COLORS.red, ZIndex = 19,
		})
		corner(seg, 3)
		refs.hitArcSegs[i] = seg
		refs.hitArcStrokes[i] = stroke(seg, 1, COLORS.ink)
	end

	-- 스킬 사용: 버튼 위에 뜨는 스킬명 칩
	local chip, chipFace = plate(root, "skillName", COLORS.paper, 8)
	chip.Visible = false
	chip.ZIndex = 18
	refs.skillChip = chip
	refs.skillChipLabel = textLabel(chipFace, { Name = "SkillText", Size = UDim2.fromScale(1, 1), ZIndex = 3 })
	refs.skillNameCount = 0

	-- 사망: 킬캠(화면 어둡게 + KILLED BY 패널)
	local dim = frame(root, {
		Name = "killcamDim", Size = UDim2.fromScale(1, 1), BackgroundColor3 = COLORS.ink,
		BackgroundTransparency = 1, Visible = false, ZIndex = 22, Active = false,
	})
	local panel, face = plate(root, "killcamPanel", COLORS.paper)
	panel.Visible = false
	panel.ZIndex = 24
	local strip = frame(face, { Name = "Strip", BackgroundColor3 = COLORS.ink, ZIndex = 3 })
	corner(strip, 6)
	local stripLabel = textLabel(strip, {
		Name = "KilledBy", Size = UDim2.fromScale(1, 1), TextColor3 = COLORS.gold, Text = "KILLED BY", ZIndex = 4,
	})
	local nameLabel = textLabel(face, { Name = "KillerName", ZIndex = 3 })
	local kitLabel = textLabel(face, { Name = "KillerKit", ZIndex = 3 })
	refs.killcam = { dim = dim, panel = panel, strip = strip, stripLabel = stripLabel, name = nameLabel, kit = kitLabel, token = 0, count = 0 }
end

function Hud.layoutFeedback(refs)
	local M = refs.metrics
	if not M or not refs.hitMarker then
		return
	end
	-- 화면 정중앙(상단바 인셋만큼 HUD 영역이 아래로 밀려 있다)
	local inset = M.rawH - M.h
	refs.hitMarker.Position = UDim2.new(0.5, 0, 0.5, -round(inset / 2))
	local K = C.KillCam
	local kc = refs.killcam
	local pw = math.min(K.panelW, M.safe.x1 - M.safe.x0)
	local ph = K.panelH
	kc.box = { w = pw, h = ph }
	kc.panel.AnchorPoint = Vector2.new(0.5, 0.5)
	kc.panel.Position = UDim2.new(0.5, 0, 0.38, 0)
	kc.panel.Size = UDim2.fromOffset(pw, ph)
	local stripH = math.floor(ph * 0.26)
	kc.strip.Position = UDim2.fromOffset(6, 6)
	kc.strip.Size = UDim2.fromOffset(pw - 12, stripH)
	kc.stripLabel.TextSize = clamp(stripH - 6, C.OddsMinText, 16)
	local nameH = math.floor(ph * 0.34)
	kc.nameBox = { w = pw - 16, h = nameH, size = clamp(nameH - 4, 14, 26) }
	kc.name.Position = UDim2.fromOffset(8, 6 + stripH + 4)
	kc.name.Size = UDim2.fromOffset(pw - 16, nameH)
	local kitH = ph - (6 + stripH + 4 + nameH) - 8
	kc.kitBox = { w = pw - 16, h = kitH, size = clamp(kitH - 2, C.OddsMinText, 16) }
	kc.kit.Position = UDim2.fromOffset(8, 6 + stripH + 4 + nameH)
	kc.kit.Size = UDim2.fromOffset(pw - 16, kitH)
end

-- 카메라 앞(fx, fz)을 위로 둔 화면 각도(도, 시계 방향 +, 0=정면 위 · 90=오른쪽 · 180=뒤). 방향 (dx, dz) 이 0 이면 nil.
function Hud.bearing(fx, fz, dx, dz)
	local fl, dl = math.sqrt(fx * fx + fz * fz), math.sqrt(dx * dx + dz * dz)
	if fl < 1e-4 or dl < 1e-4 then
		return nil
	end
	fx, fz, dx, dz = fx / fl, fz / fl, dx / dl, dz / dl
	-- 카메라 오른쪽 = (-fz, fx)
	local forward = dx * fx + dz * fz
	local right = dx * -fz + dz * fx
	return math.deg(math.atan2(right, forward))
end

-- 내 타격: 중앙 히트마커 Config.Hud.HitMarker.life 초
function Hud.hitMarker(refs)
	if not refs or not refs.hitMarker then
		return
	end
	local HM = C.HitMarker
	refs.hitMarkerToken = (refs.hitMarkerToken or 0) + 1
	local token = refs.hitMarkerToken
	refs.hitMarkerCount = (refs.hitMarkerCount or 0) + 1
	refs.hitMarker.Visible = true
	refs.hitMarkerScale.Scale = HM.pop
	pcall(function()
		TweenService:Create(refs.hitMarkerScale, TweenInfo.new(HM.life, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Scale = 1,
		}):Play()
	end)
	task.delay(HM.life, function()
		if refs.hitMarkerToken == token then
			refs.hitMarker.Visible = false
		end
	end)
end

-- 피격: bearing(도) 방향의 화면 가장자리에 span(120°) 짜리 호를 life(0.5초) 동안 그린다
function Hud.hitArc(refs, bearing)
	if not refs or not refs.hitArcSegs or type(bearing) ~= "number" then
		return
	end
	local A = C.HitArc
	local M = refs.metrics
	local w, h = M and M.w or 960, M and M.h or 540
	local n = #refs.hitArcSegs
	local rx, ry = (0.5 - A.edge) * w, (0.5 - A.edge) * h
	local step = math.rad(A.span) / math.max(1, n - 1)
	refs.hitArcToken = (refs.hitArcToken or 0) + 1
	local token = refs.hitArcToken
	refs.hitArcCount = (refs.hitArcCount or 0) + 1
	refs.hitArcBearing = bearing
	local info = TweenInfo.new(A.life, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	for i, seg in ipairs(refs.hitArcSegs) do
		local phi = math.rad(bearing) - math.rad(A.span) / 2 + (i - 1) * step
		-- 화면 가장자리 타원 위의 점과 접선
		local tx, ty = math.cos(phi) * rx, math.sin(phi) * ry
		seg.Position = UDim2.new(0.5, math.sin(phi) * rx, 0.5, -math.cos(phi) * ry)
		seg.Size = UDim2.fromOffset(math.max(6, math.ceil(math.sqrt(tx * tx + ty * ty) * step * 1.25)), A.thick)
		seg.Rotation = math.deg(math.atan2(ty, tx))
		seg.BackgroundTransparency = 0.05
		refs.hitArcStrokes[i].Transparency = 0
		pcall(function()
			TweenService:Create(seg, info, { BackgroundTransparency = 1 }):Play()
			TweenService:Create(refs.hitArcStrokes[i], info, { Transparency = 1 }):Play()
		end)
	end
	refs.hitArc.Visible = true
	task.delay(A.life, function()
		if refs.hitArcToken == token then
			refs.hitArc.Visible = false
		end
	end)
end

-- 스킬 사용: 해당 버튼 위에 스킬명을 SkillName.life 초 동안 띄운다(안전 영역 안으로 맞춘다)
function Hud.skillName(refs, key, text)
	local M = refs and refs.metrics
	local rect = M and M.buttons[key]
	if not rect or not refs.skillChip or not text or text == "" then
		return
	end
	local S = C.SkillName
	local size = clamp(round(rect.w * 0.26), S.minSize, S.maxSize)
	local width = math.min(M.safe.x1 - M.safe.x0, math.ceil(measureText(text, size, 100000)) + 20)
	local height = size + 12
	local x = clamp(rect.x + rect.w / 2 - width / 2, M.safe.x0, M.safe.x1 - width)
	local y = math.max(0, rect.y - height - 8)
	refs.skillNameToken = (refs.skillNameToken or 0) + 1
	local token = refs.skillNameToken
	refs.skillNameCount = (refs.skillNameCount or 0) + 1
	local chip = refs.skillChip
	chip.Size = UDim2.fromOffset(width, height)
	chip.Position = UDim2.fromOffset(round(x), round(y + S.rise))
	refs.skillChipLabel.Text = text
	refs.skillChipLabel.TextSize = size
	chip.Visible = true
	refs.skillChipRect = { x = round(x), y = round(y), w = width, h = height }
	pcall(function()
		TweenService:Create(chip, TweenInfo.new(S.life, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.fromOffset(round(x), round(y)),
		}):Play()
	end)
	task.delay(S.life, function()
		if refs.skillNameToken == token then
			chip.Visible = false
		end
	end)
end

-- 사망: 킬캠 KillCam.life 초 + KILLED BY 이름·키트. info = { name, kitId } (없으면 THE ARENA)
function Hud.killcam(refs, info)
	local kc = refs and refs.killcam
	if not kc then
		return
	end
	local K = C.KillCam
	info = info or {}
	local box = kc.nameBox or { w = 200, h = 24, size = 20 }
	fitOneLine(kc.name, (info.name and info.name ~= "") and info.name or "THE ARENA", box.size, C.OddsMinText, box.w, box.h)
	local kit = info.kitId and KitTable.get(info.kitId) or nil
	local kb = kc.kitBox or { w = 200, h = 16, size = 14 }
	fitOneLine(kc.kit, kit and string.format("%s · %s", kit.name, kit.code or "") or "", kb.size, C.OddsMinText, kb.w, kb.h)
	kc.token = kc.token + 1
	kc.count = kc.count + 1
	local token = kc.token
	kc.dim.Visible = true
	kc.dim.BackgroundTransparency = K.dim
	kc.panel.Visible = true
	-- 끝나기 직전 0.3초 동안 어둠이 걷힌다
	pcall(function()
		TweenService:Create(kc.dim, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, K.life - 0.3), {
			BackgroundTransparency = 1,
		}):Play()
	end)
	task.delay(K.life, function()
		if kc.token == token then
			kc.dim.Visible = false
			kc.panel.Visible = false
		end
	end)
end

-- 킬캠 해제(리스폰·라운드 리셋)
function Hud.cancelKillcam(refs)
	local kc = refs and refs.killcam
	if kc then
		kc.token = kc.token + 1
		kc.dim.Visible = false
		kc.panel.Visible = false
	end
end

return Hud
