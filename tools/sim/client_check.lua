--[[
	SLOTBRAWL · V3 HUD 레이아웃/연출 검사 (헤드리스)

	Hud.build 를 실제로 실행해 화면 좌표를 계산하고 5개 화면 크기에서
	  1) 상단바(≡·채팅) 인셋 아래, 화면 안(위/아래/좌우)에 있는지
	  2) 서로 겹치지 않는지, 터치 44px 이상인지
	  3) 터치 기기에서 우하단 점프 버튼 자리(140x140)를 침범하지 않는지
	  4) 슬롯 프레임 색(흰/파/금)·키캡·쿨다운 바늘·궁 게이지·콤보가 동작하는지
	를 확인한다. 실기기에서 버튼이 잘리던 회귀를 막는 것이 목적이다.
]]

local G = _G
local GAME = G.GAME
local RS = GAME.ReplicatedStorage
local SS = GAME.ServerScriptService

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

local function registerModule(name, path, parent)
	local inst = Instance.new("ModuleScript", parent)
	inst.Name = name
	G.MODULE_SOURCES[inst] = path
	return inst
end

local SharedFolder = Instance.new("Folder", RS)
SharedFolder.Name = "Shared"
registerModule("Config", "src/ReplicatedStorage/Shared/Config.lua", SharedFolder)
registerModule("KitTable", "src/ReplicatedStorage/Shared/KitTable.lua", SharedFolder)

local Controllers = Instance.new("Folder", SS)
Controllers.Name = "ClientControllers"
registerModule("Hud", "src/StarterPlayer/StarterPlayerScripts/Controllers/Hud.lua", Controllers)
registerModule("Input", "src/StarterPlayer/StarterPlayerScripts/Controllers/Input.lua", Controllers)

local Config = require(SharedFolder.Config)
local KitTable = require(SharedFolder.KitTable)
local Hud = require(Controllers.Hud)
local InputModule = require(Controllers.Input)

local baseInset = G.GUI_INSET
local player = G.ADD_PLAYER("UIViewer", 2001)
local gui = Hud.build(player.PlayerGui)
check("U1 HUD 생성", gui ~= nil and gui.root ~= nil and #gui.slotCards == 3)
check("U1b 상단바 인셋 안쪽에 그린다(IgnoreGuiInset=false)", gui.gui.IgnoreGuiInset == false)

local function rectOf(inst)
	return inst and G.UI_RECT(inst) or nil
end

local function inside(r, vp)
	return r and r.x >= vp.x - 0.5 and r.y >= vp.y - 0.5
		and r.x + r.w <= vp.x + vp.w + 0.5 and r.y + r.h <= vp.y + vp.h + 0.5
end

local function overlap(a, b)
	if not a or not b then
		return false
	end
	return a.x < b.x + b.w - 0.5 and b.x < a.x + a.w - 0.5 and a.y < b.y + b.h - 0.5 and b.y < a.y + a.h - 0.5
end

local PANELS = { "statusPanel", "rollTimer", "koChip", "slotBar", "banner", "centerInfo", "comboBox", "gearButton" }

-- 24인 서버 상태: 순위표(상위 5 + 내 순위 줄)가 보이는 상태에서 모든 해상도의 겹침을 검사한다
local state24 = {
	mode = "ffa", rollIn = 12, count = 24,
	board = {
		{ name = "Brawler_01", ko = 12, streak = 3, isBot = true, isMe = false },
		{ name = "SomeVeryLongPlayerName", ko = 9, streak = 0, isBot = false, isMe = false },
		{ name = "Brawler_02", ko = 7, streak = 1, isBot = true, isMe = false },
		{ name = "Tester", ko = 6, streak = 0, isBot = false, isMe = false },
		{ name = "Brawler_03", ko = 5, streak = 0, isBot = true, isMe = false },
	},
	me = {
		alive = true, hp = 80, maxHp = 100, ultGauge = 10, ko = 1, streak = 0, rank = 17,
		slots = { "elastic_brawler", "nitro_striker", "infinite_void" }, activeSlot = 1, skillCd = { 0, 0, 0 }, synergy = {},
	},
}
Hud.update(gui, state24)
local BUTTONS = { "attackButton", "skillButton", "ultButton", "guardButton", "dashButton" }
-- 실제 실기기 회귀가 났던 조합: 모바일 세로/가로, 작은 폰, PC 720p/1080p
local viewports = {
	{ name = "390x844 모바일 세로", w = 390, h = 844, inset = 44, touch = true },
	{ name = "844x390 모바일 가로", w = 844, h = 390, inset = 44, touch = true },
	{ name = "360x640 작은 폰", w = 360, h = 640, inset = 44, touch = true },
	{ name = "1280x720 PC", w = 1280, h = 720, inset = 36, touch = false },
	{ name = "1920x1080 PC", w = 1920, h = 1080, inset = 36, touch = false },
	{ name = "667x375 구형 폰 가로", w = 667, h = 375, inset = 44, touch = true },
	{ name = "640x360 작은 폰 가로", w = 640, h = 360, inset = 44, touch = true },
	{ name = "932x430 대형 폰 가로", w = 932, h = 430, inset = 44, touch = true },
	{ name = "1024x768 태블릿 가로", w = 1024, h = 768, inset = 36, touch = true },
	{ name = "768x1024 태블릿 세로", w = 768, h = 1024, inset = 36, touch = true },
	{ name = "375x667 구형 폰 세로", w = 375, h = 667, inset = 44, touch = true },
	{ name = "800x600 작은 PC 창", w = 800, h = 600, inset = 36, touch = false },
	{ name = "480x720 좁은 PC 창", w = 480, h = 720, inset = 36, touch = false },
	{ name = "2560x1440 PC", w = 2560, h = 1440, inset = 36, touch = false },
}

local function collect(vp)
	local items = {}
	for _, key in ipairs(PANELS) do
		items[#items + 1] = { name = key, rect = rectOf(gui[key]), panel = true }
	end
	if gui.boardPanel.Visible then
		items[#items + 1] = { name = "boardPanel", rect = rectOf(gui.boardPanel), panel = true }
	end
	for _, key in ipairs(BUTTONS) do
		items[#items + 1] = { name = key, rect = rectOf(gui[key].button), button = gui[key] }
	end
	for i, card in ipairs(gui.slotCards) do
		items[#items + 1] = { name = "slot" .. i, rect = rectOf(card.button), card = card }
	end
	return items
end

for _, vp in ipairs(viewports) do
	G.GUI_INSET = vp.inset
	G.SET_VIEWPORT(vp.w, vp.h)
	Hud.applyLayout(gui, Vector2.new(vp.w, vp.h), vp.touch)
	local label = vp.name
	local items = collect(vp)
	local viewRect = { x = 0, y = vp.inset, w = vp.w, h = vp.h - vp.inset }

	check(string.format("U2 [%s] 패널 8(⚙ 포함)·슬롯 3·버튼 5(16개+순위표) 모두 생성", label), #items >= 16,
		string.format("%d개", #items))

	local allInside, insideDetail = true, ""
	for _, item in ipairs(items) do
		if not inside(item.rect, viewRect) then
			allInside = false
			insideDetail = string.format("%s %s", item.name,
				item.rect and string.format("%.0f,%.0f %.0fx%.0f", item.rect.x, item.rect.y, item.rect.w, item.rect.h) or "없음")
		end
	end
	check(string.format("U2b [%s] 화면(상단바 인셋 포함) 밖으로 나간 요소 0", label), allInside, insideDetail)

	local belowTopbar, topbarDetail = true, ""
	for _, item in ipairs(items) do
		if item.rect and item.rect.y < vp.inset - 0.5 then
			belowTopbar = false
			topbarDetail = string.format("%s y=%.1f < inset %d", item.name, item.rect.y, vp.inset)
		end
	end
	check(string.format("U2c [%s] 모든 요소가 로블록스 상단바(≡·채팅) 아래", label), belowTopbar, topbarDetail)

	local minOk, minDetail = true, ""
	for _, item in ipairs(items) do
		if not item.panel and item.rect and (item.rect.w < 44 or item.rect.h < 44) then
			minOk = false
			minDetail = string.format("%s %.0fx%.0f", item.name, item.rect.w, item.rect.h)
		end
	end
	check(string.format("U3 [%s] 터치 대상(슬롯·버튼 8개) 44px 이상", label), minOk, minDetail)

	local hit = nil
	for i = 1, #items do
		for j = i + 1, #items do
			local a, b = items[i], items[j]
			local nested = (a.card and b.name == "slotBar") or (b.card and a.name == "slotBar")
			if not nested and overlap(a.rect, b.rect) then
				hit = a.name .. " x " .. b.name
			end
		end
	end
	check(string.format("U4 [%s] 어떤 요소도 서로 겹치지 않음", label), hit == nil, hit)

	-- 카드는 slotBar 안에 완전히 들어간다
	local bar = rectOf(gui.slotBar)
	local cardInside = true
	for _, card in ipairs(gui.slotCards) do
		local r = rectOf(card.button)
		if not (r.x >= bar.x - 0.5 and r.x + r.w <= bar.x + bar.w + 0.5 and r.y >= bar.y - 0.5 and r.y + r.h <= bar.y + bar.h + 0.5) then
			cardInside = false
		end
	end
	check(string.format("U4b [%s] 슬롯 카드 3장이 슬롯 바 안에 들어감", label), cardInside)

	-- 슬롯 바: 가로 중앙, 상단 1/4 이내
	local centerX = bar.x + bar.w / 2
	check(string.format("U5 [%s] 슬롯 UI가 화면 가로 중앙(±2px) · 상단 30%% 이내", label),
		math.abs(centerX - vp.w / 2) <= 2 and bar.y <= vp.inset + (vp.h - vp.inset) * 0.3 and bar.y >= vp.inset,
		string.format("cx=%.1f y=%.1f", centerX, bar.y))

	local r1, r2, r3 = rectOf(gui.slotCards[1].button), rectOf(gui.slotCards[2].button), rectOf(gui.slotCards[3].button)
	-- 한 줄이면 왼쪽→오른쪽, 폭이 모자라 2+1 로 쌓이면 읽는 순서(1·2 윗줄, 3 아랫줄)
check(string.format("U6 [%s] 슬롯 카드 1·2·3이 읽는 순서", label),
	(r1.x < r2.x and r2.x < r3.x) or (r1.x < r2.x and r3.y > r1.y and r3.y > r2.y))

	local s, t, k = rectOf(gui.statusPanel), rectOf(gui.rollTimer), rectOf(gui.koChip)
	check(string.format("U7 [%s] 상단 3패널 가로 한 줄(상태 | 타이머 | KO)", label),
		s.x + s.w <= t.x + 0.5 and t.x + t.w <= k.x + 0.5 and math.abs(s.y - t.y) <= 10 and math.abs(t.y - k.y) <= 10,
		string.format("status %.0f..%.0f timer %.0f..%.0f ko %.0f..%.0f", s.x, s.x + s.w, t.x, t.x + t.w, k.x, k.x + k.w))

	-- banner / centerInfo / comboBox 세로로 분리
	local b, c, co = rectOf(gui.banner), rectOf(gui.centerInfo), rectOf(gui.comboBox)
	check(string.format("U7b [%s] banner·centerInfo·combo 세로 분리(겹침 0)", label),
		not overlap(b, c) and not overlap(b, co) and not overlap(c, co) and not overlap(b, bar) and not overlap(co, bar)
			and b.y < c.y and c.y < co.y,
		string.format("banner %.0f..%.0f center %.0f..%.0f combo %.0f..%.0f", b.y, b.y + b.h, c.y, c.y + c.h, co.y, co.y + co.h))

	check(string.format("U7c [%s] 타이머 폭 74 이상 · 글자 11~18", label),
		t.w >= 74 and gui.rollLabel.TextSize <= 18 and gui.rollLabel.TextSize >= 11)

	-- 터치 기기: 우하단 점프 버튼 자리 회피
	if vp.touch then
		local jump = { x = vp.w - 140, y = vp.h - 140, w = 140, h = 140 }
		local invaded = nil
		for _, item in ipairs(items) do
			if not item.panel and overlap(item.rect, jump) then
				invaded = item.name
			end
		end
		check(string.format("U7e [%s] 로블록스 점프 버튼 자리(우하단 140x140) 침범 0", label), invaded == nil, invaded)
	end
end

G.GUI_INSET = baseInset
G.SET_VIEWPORT(1280, 720)
Hud.applyLayout(gui, Vector2.new(1280, 720), false)
check("U7d 레이아웃 모드: 1280x720 = desktop", gui.layoutName == "desktop", gui.layoutName)
Hud.applyLayout(gui, Vector2.new(390, 844), true)
check("U7f 레이아웃 모드: 390x844 = portrait · 844x390 = compact",
	gui.layoutName == "portrait" and (function()
		Hud.applyLayout(gui, Vector2.new(844, 390), true)
		return gui.layoutName == "compact"
	end)())

-- 환경별 배치 규칙 + 실시간 재계산 ---------------------------------------------
local function allItems()
	local items = {}
	for _, key in ipairs(PANELS) do
		items[#items + 1] = { name = key, rect = rectOf(gui[key]), panel = true }
	end
	if gui.boardPanel.Visible then
		items[#items + 1] = { name = "boardPanel", rect = rectOf(gui.boardPanel), panel = true }
	end
	for _, key in ipairs(BUTTONS) do
		items[#items + 1] = { name = key, rect = rectOf(gui[key].button) }
	end
	for i, card in ipairs(gui.slotCards) do
		items[#items + 1] = { name = "slot" .. i, rect = rectOf(card.button), card = true }
	end
	return items
end

local function clean(vp, touch, inset)
	local view = { x = 0, y = inset, w = vp.X, h = vp.Y - inset }
	local items = allItems()
	for _, it in ipairs(items) do
		if not inside(it.rect, view) then
			return false, "밖: " .. it.name
		end
	end
	for i = 1, #items do
		for j = i + 1, #items do
			local a, b = items[i], items[j]
			local nested = (a.card and b.name == "slotBar") or (b.card and a.name == "slotBar")
			if not nested and overlap(a.rect, b.rect) then
				return false, "겹침: " .. a.name .. " x " .. b.name
			end
		end
	end
	if touch then
		local jump = { x = vp.X - 140, y = vp.Y - 140, w = 140, h = 140 }
		for _, it in ipairs(items) do
			if not it.panel and overlap(it.rect, jump) then
				return false, "점프 침범: " .. it.name
			end
		end
	end
	return true
end

local function capsVisible()
	for _, key in ipairs(BUTTONS) do
		if gui[key].keycap.Visible ~= true then
			return false
		end
	end
	for _, card in ipairs(gui.slotCards) do
		if card.keycap.Visible ~= true then
			return false
		end
	end
	return true
end
local function capsHidden()
	for _, key in ipairs(BUTTONS) do
		if gui[key].keycap.Visible ~= false then
			return false
		end
	end
	for _, card in ipairs(gui.slotCards) do
		if card.keycap.Visible ~= false then
			return false
		end
	end
	return true
end

G.GUI_INSET = 44
G.SET_VIEWPORT(1280, 720)
Hud.applyLayout(gui, Vector2.new(1280, 720), false)
local pcSmall = rectOf(gui.attackButton.button)
local dashR, ultR = rectOf(gui.dashButton.button), rectOf(gui.ultButton.button)
local barL, barR = dashR.x, ultR.x + ultR.w
check("U40 PC: 핫바가 화면 하단 중앙(±2px) · 키캡 배지 표시", math.abs((barL + barR) / 2 - 640) <= 2 and capsVisible()
	and gui.layoutName == "desktop", string.format("%.1f..%.1f", barL, barR))
Hud.applyLayout(gui, Vector2.new(2560, 1440), false)
local bigAtk = rectOf(gui.attackButton.button)
Hud.applyLayout(gui, Vector2.new(800, 600), false)
local smallAtk = rectOf(gui.attackButton.button)
check("U40b PC: 창 크기에 비례해 핫바 스케일(작은 창 < 720p < 1440p)", smallAtk.w < pcSmall.w and pcSmall.w < bigAtk.w,
	string.format("%.0f < %.0f < %.0f", smallAtk.w, pcSmall.w, bigAtk.w))

G.SET_VIEWPORT(844, 390)
Hud.applyLayout(gui, Vector2.new(844, 390), true)
local atk, ult = rectOf(gui.attackButton.button), rectOf(gui.ultButton.button)
local jumpLeft, jumpTop = 844 - 140, 390 - 140
check("U41 터치 가로: 모든 액션 버튼이 점프 버튼 왼쪽에 있고 키캡 숨김",
	capsHidden() and gui.layoutName == "compact" and atk.x + atk.w <= jumpLeft + 0.5 and ult.x + ult.w <= jumpLeft + 0.5,
	string.format("atk %.0f..%.0f ult y %.0f..%.0f", atk.x, atk.x + atk.w, ult.y, ult.y + ult.h))
local thumbOk, thumbDetail = true, ""
local jc = { x = 844 - 70, y = 390 - 70 }
for _, key in ipairs(BUTTONS) do
	local r = rectOf(gui[key].button)
	local d = math.sqrt((r.x + r.w / 2 - jc.x) ^ 2 + (r.y + r.h / 2 - jc.y) ^ 2)
	if d > 300 then
		thumbOk, thumbDetail = false, string.format("%s %.0f", key, d)
	end
end
check("U41b 터치 가로: 5개 버튼이 점프 버튼 중심에서 엄지 반경(300px) 이내", thumbOk, thumbDetail)

G.SET_VIEWPORT(390, 844)
Hud.applyLayout(gui, Vector2.new(390, 844), true)
local pa = rectOf(gui.attackButton.button)
local topCluster = math.huge
for _, key in ipairs(BUTTONS) do
	local r = rectOf(gui[key].button)
	topCluster = math.min(topCluster, r.y)
	if r.y + r.h > 844 - 140 + 0.5 then
		topCluster = -1
	end
end
local cols = {}
for _, key in ipairs(BUTTONS) do
	local r = rectOf(gui[key].button)
	cols[#cols + 1] = math.floor((r.x + r.w / 2) / 40)
end
check("U42 터치 세로: 클러스터 전체가 점프 버튼 위쪽(2열) · 키캡 숨김", capsHidden() and topCluster > 0 and pa.x + pa.w > 390 - 24, "top=" .. tostring(topCluster))
local bar390 = rectOf(gui.slotBar).w
Hud.applyLayout(gui, Vector2.new(320, 568), true)
local bar320 = rectOf(gui.slotBar).w
local narrowCardsOk = true
for _, card in ipairs(gui.slotCards) do
	local r = rectOf(card.button)
	if r.w < 128 - 0.5 or r.h < 72 - 0.5 then
		narrowCardsOk = false
	end
end
check("U42b 터치 세로 좁은 화면: 카드는 128x72 아래로 줄이지 않고 2+1 로 쌓아 화면 폭 이내", narrowCardsOk and bar320 <= 320 and gui.metrics.slotCols == 2,
	string.format("%.0f -> %.0f cols=%d", bar390, bar320, gui.metrics.slotCols))

-- 회전·리사이즈 시퀀스: 매 단계 경계/겹침 0
local seqOk, seqDetail = true, ""
local seq = {
	{ 390, 844, true }, { 844, 390, true }, { 390, 844, true }, { 1280, 720, false }, { 1024, 768, true },
	{ 768, 1024, true }, { 1920, 1080, false }, { 900, 600, false }, { 640, 360, true }, { 360, 640, true },
	{ 800, 600, false }, { 1366, 768, false }, { 932, 430, true }, { 430, 932, true },
}
for step, v in ipairs(seq) do
	G.SET_VIEWPORT(v[1], v[2])
	Hud.applyLayout(gui, Vector2.new(v[1], v[2]), v[3])
	local ok, why = clean(Vector2.new(v[1], v[2]), v[3], 44)
	local capsOk = v[3] and capsHidden() or (not v[3] and capsVisible())
	if not ok or not capsOk then
		seqOk = false
		seqDetail = string.format("step %d %dx%d touch=%s %s", step, v[1], v[2], tostring(v[3]), why or "키캡")
		break
	end
end
check("U43 화면 회전/리사이즈 14단계 연속 재계산: 경계 밖·겹침·점프 침범 0 · 키캡 상태 일치", seqOk, seqDetail)

-- 스윕: 폭·높이를 촘촘히 바꿔도 깨지지 않는다
local sweepOk, sweepDetail = true, ""
for _, touch in ipairs({ false, true }) do
	for w = 640, 1400, 60 do
		for h = 360, 1000, 80 do
			if sweepOk then
				G.SET_VIEWPORT(w, h)
				Hud.applyLayout(gui, Vector2.new(w, h), touch)
				local ok, why = clean(Vector2.new(w, h), touch, 44)
				if not ok then
					sweepOk = false
					sweepDetail = string.format("%dx%d touch=%s %s", w, h, tostring(touch), why)
				end
			end
		end
	end
end
check("U44 해상도 스윕(640..1400 x 360..1000, 터치/비터치) 경계·겹침 0", sweepOk, sweepDetail)
G.GUI_INSET = baseInset
G.SET_VIEWPORT(390, 844)
Hud.applyLayout(gui, Vector2.new(390, 844), true)

-- 카드는 중앙 기준(AnchorPoint 0.5/0.5)이라 팝인 스케일과 RollBurst 중심이 같다
local anchorOk = true
for _, card in ipairs(gui.slotCards) do
	if card.button.AnchorPoint.X ~= 0.5 or card.button.AnchorPoint.Y ~= 0.5 then
		anchorOk = false
	end
end
check("U7g 슬롯 카드 AnchorPoint = (0.5, 0.5)", anchorOk)

-- 키캡 배지 -------------------------------------------------------------
local capsOk = true
local capDetail = ""
for _, key in ipairs(BUTTONS) do
	local cap = gui[key].keycap
	local label = cap and cap:FindFirstChild("KeyText")
	if not cap or not label or label.Text ~= Hud.KEYCAPS[key] then
		capsOk = false
		capDetail = key
	end
end
check("U33 액션 버튼 5개에 키캡 배지(LMB/E/R/F/Q)", capsOk, capDetail)
local slotCaps = gui.slotCards[1].keycap:FindFirstChild("KeyText")
check("U33b 슬롯 카드에 1/2/3 키캡", slotCaps ~= nil and slotCaps.Text == "1", slotCaps and slotCaps.Text)

-- 슬롯 프레임 색 ---------------------------------------------------------
local function colorEq(a, b)
	return a and b and math.abs(a.R - b.R) < 0.01 and math.abs(a.G - b.G) < 0.01 and math.abs(a.B - b.B) < 0.01
end
local white, blue, gold = Hud.SLOT_FRAME_COLORS[1], Hud.SLOT_FRAME_COLORS[2], Hud.SLOT_FRAME_COLORS[3]
check("U8 슬롯 번호 키캡 색: 종이 / 청록 / 금",
	colorEq(gui.slotCards[1].keycap.BackgroundColor3, white) and colorEq(gui.slotCards[2].keycap.BackgroundColor3, blue)
		and colorEq(gui.slotCards[3].keycap.BackgroundColor3, gold)
		and colorEq(white, Hud.COLORS.paper) and colorEq(blue, Hud.COLORS.teal) and colorEq(gold, Hud.COLORS.gold))
check("U8b 카드 외곽선 잉크 2px · 라운드 10px · 아래 그림자",
	colorEq(gui.slotCards[3].frameStroke.Color, Hud.COLORS.ink) and gui.slotCards[3].frameStroke.Thickness == Config.Hud.Outline
		and gui.slotCards[3].shadow ~= nil and gui.slotCards[3].shadow.Position.Y.Offset == Config.Hud.Shadow)
check("U9 세 슬롯 키캡 색이 서로 확연히 다름", not colorEq(white, blue) and not colorEq(blue, gold) and not colorEq(white, gold))

-- 갱신 -------------------------------------------------------------------
G.SET_VIEWPORT(390, 844)
Hud.applyLayout(gui, Vector2.new(390, 844), true)
local state = {
	mode = "ffa",
	rollIn = 24.2,
	me = {
		alive = true, hp = 64, maxHp = 100, ultGauge = 40, ko = 3, streak = 2,
		slots = { "elastic_brawler", "nitro_striker", "infinite_void" },
		activeSlot = 2,
		skillCd = { 0, 4.2, 0 },
		synergy = {},
	},
}
local okUpdate = pcall(function()
	Hud.update(gui, state)
end)
check("U10 HUD 갱신 예외 없음", okUpdate)
check("U11 롤 타이머 문구 ROLL 0:25", gui.rollLabel.Text == "ROLL 0:25", gui.rollLabel.Text)
check("U12 KO·스트릭 문구", gui.koLabel.Text == "KO 3 · 2", gui.koLabel.Text)
check("U13 HP 바 64% · 문구", math.abs(gui.hpFill.Size.X.Scale - 0.64) < 0.001 and gui.hpText.Text == "HP 64",
	tostring(gui.hpFill.Size.X.Scale))
check("U14 궁 바 40% · ULT 40%", math.abs(gui.ultFill.Size.X.Scale - 0.4) < 0.001 and gui.ultText.Text == "ULT 40%", gui.ultText.Text)
check("U14b ULT 버튼 방사형 게이지가 40% 차오름", math.abs(gui.ultButton.chargeRatio - 0.4) < 0.001
	and math.abs(gui.ultButton.chargeRadial.ratio - 0.4) < 0.001, tostring(gui.ultButton.chargeRatio))
check("U15 슬롯 카드에 키트 이름(2줄 허용) · 3글자 코드 표시", gui.slotCards[1].name.Text == "ELASTIC" and gui.slotCards[2].name.Text == "NITRO"
	and gui.slotCards[1].codeLabel.Text == "ELB" and gui.slotCards[1].codePill.Visible == true
	and gui.slotCards[3].kitId == "infinite_void")
check("U16 키트 희귀도 색은 카드 맨 위 4px 띠(활성 슬롯 면 색과 분리)",
	colorEq(gui.slotCards[3].band.BackgroundColor3, KitTable.rarityColor("mythic"))
		and gui.slotCards[3].band.Size.Y.Offset == Config.Hud.RarityBand and gui.slotCards[3].band.Position.Y.Offset == 0)
check("U16b 아래 줄: 등급 이름(왼쪽) + 1 in N(오른쪽)", gui.slotCards[1].rarity.Text == "COMMON" and gui.slotCards[1].odds.Text == "1 in 2"
	and gui.slotCards[3].rarity.Text == "MYTHIC" and gui.slotCards[3].odds.Text == "1 in 33",
	gui.slotCards[1].odds.Text .. " / " .. gui.slotCards[3].odds.Text)
check("U17 활성 슬롯 표시(2번) · 스킬 쿨다운 4.2 → 5 표시",
	gui.slotCards[2].active == true and gui.slotCards[1].active == false and gui.slotCards[2].cdText.Text == "5"
		and gui.slotCards[1].cdText.Text == "")
check("U18 활성 스킬 쿨다운이 SKILL 버튼에 표시(방사형 게이지 + 남은 초)",
	string.find(gui.skillButton.cdText.Text, "4") ~= nil and gui.skillButton.cooldown.holder.Visible == true
		and gui.skillButton.cdRatio > 0.2 and gui.skillButton.cooldown.ratio > 0.2, gui.skillButton.cdText.Text)
check("U19 궁 100 미만이면 ULT 버튼 대기 문구", gui.ultButton.label.Text == "ULT", gui.ultButton.label.Text)

state.me.ultGauge = 100
Hud.update(gui, state)
check("U20 궁 100 → ULT! 강조 + ULT READY", gui.ultButton.label.Text == "ULT!" and gui.ultText.Text == "ULT READY")

state.me.synergy = { kind = "pair", kitId = "elastic_brawler" }
state.me.slots = { "elastic_brawler", "elastic_brawler", "nitro_striker" }
Hud.update(gui, state)
check("U21 페어 시너지: 같은 키트 카드 2장에 x2 배지",
	gui.slotCards[1].synergy.Text == "x2" and gui.slotCards[2].synergy.Text == "x2"
		and gui.slotCards[1].synergyPill.Visible == true and gui.slotCards[3].synergyPill.Visible == false)

state.rollIn = 3.2
Hud.update(gui, state)
check("U22 롤 5초 이하: 타이머 금색 점멸 강조", gui.rollUrgent == true and gui.rollLabel.Text == "ROLL 0:04"
	and (colorEq(gui.rollFace.BackgroundColor3, gold) or colorEq(gui.rollFace.BackgroundColor3, Hud.COLORS.paper)))

state.me.alive = false
state.me.respawnIn = 1.5
Hud.update(gui, state)
check("U23 사망 시 RESPAWN 카운트다운 문구", string.find(gui.centerInfo.Text, "RESPAWN 1.5") ~= nil, gui.centerInfo.Text)

-- 콤보 카운터 -------------------------------------------------------------
state.me.alive = true
Hud.update(gui, state)
Hud.registerHit(gui)
Hud.registerHit(gui)
check("U34 타격 2회 → COMBO x2 표시", gui.comboBox.Text == "COMBO x2", gui.comboBox.Text)
GAME.step(1.4)
Hud.update(gui, state)
check("U34b 1.2초 지나면 콤보 초기화", gui.comboBox.Text == "", gui.comboBox.Text)

-- 롤 연출: 왼쪽부터 순차 정지 ------------------------------------------------
local payload = {
	slots = { "thunder_flash", "saw_fiend", "infinite_void" },
	rarities = { "rare", "epic", "mythic" },
	synergy = {},
}
Hud.playRoll(gui, payload)
local allSpinning = gui.slotCards[1].spinning and gui.slotCards[2].spinning and gui.slotCards[3].spinning
check("U24 롤 시작: 세 카드 모두 스핀 중", allSpinning == true)

local first, gap = Config.Fx.RollFirstStop, Config.Fx.RollStagger
GAME.step(first + 0.01)
check("U25 첫 정지: 왼쪽(1번)만 멈추고 2·3번은 계속 돈다",
	gui.slotCards[1].spinning == false and gui.slotCards[2].spinning == true and gui.slotCards[3].spinning == true
		and gui.slotCards[1].kitId == "thunder_flash")
GAME.step(gap)
check("U26 두 번째 정지: 2번 멈춤, 3번은 아직", gui.slotCards[2].spinning == false and gui.slotCards[3].spinning == true
	and gui.slotCards[2].kitId == "saw_fiend")
GAME.step(gap)
check("U27 세 번째 정지: 3번 멈춤 · 최종 키트 반영", gui.slotCards[3].spinning == false and gui.slotCards[3].kitId == "infinite_void"
	and gui.slotCards[3].name.Text == KitTable.get("infinite_void").short)
GAME.step(1.0)
local scaleOk = true
for _, card in ipairs(gui.slotCards) do
	if math.abs(card.scale.Scale - 1) > 0.001 or math.abs(card.button.Rotation) > 0.01 then
		scaleOk = false
	end
end
check("U28 펑 연출 종료 후 스케일 1·회전 0으로 안착(찌그러짐 없음)", scaleOk)
check("U29 펀치 스케일이 1보다 크게 설정됨(손맛)", Config.Fx.RollPopScale > 1.1 and Config.Fx.RollStagger >= 0.15)

-- 롤 연출 개편 S1~S6: 시간 구조 · 기울기 그래프 · 크기/정보 -----------------------------
-- 목 시계는 step 만큼 한 번에 점프하므로 0.01초씩 쪼개 정지 시각·기울기 변화를 관측한다.
local function approx(a, b, tol)
	return math.abs(a - b) <= (tol or 0.0001)
end
local function relBox(inst, pw, ph)
	local w = inst.Size.X.Scale * pw + inst.Size.X.Offset
	local h = inst.Size.Y.Scale * ph + inst.Size.Y.Offset
	local x = inst.Position.X.Scale * pw + inst.Position.X.Offset - ((inst.AnchorPoint and inst.AnchorPoint.X) or 0) * w
	local y = inst.Position.Y.Scale * ph + inst.Position.Y.Offset - ((inst.AnchorPoint and inst.AnchorPoint.Y) or 0) * h
	return { x = x, y = y, w = w, h = h, r = x + w, b = y + h }
end
local function snapshotTilt()
	local rows = {}
	for i, c in ipairs(gui.slotCards) do
		rows[i] = { rot = c.button.Rotation, dy = c.button.Position.Y.Offset - c.baseY }
	end
	return rows
end
-- 회전은 항상 -RollTiltDeg×n. y 는 스펙식 -(i-1)×RollTiltStepY×n 에 화면별 상승 배율 k·내림 d(Hud.rollGeometry)를 곱해 더한 값
local function tiltIs(n, rows)
	for i, row in ipairs(rows) do
		local rot, dy = Hud.tiltFor(n, i, gui.rollK, gui.rollD)
		if not approx(row.rot, -Config.Fx.RollTiltDeg * n, 0.001) or not approx(row.rot, rot, 0.001) or not approx(row.dy, dy, 0.001) then
			return false
		end
	end
	return true
end

G.GUI_INSET = 44
G.SET_VIEWPORT(390, 844)
Hud.applyLayout(gui, Vector2.new(390, 844), true)
Hud.cancelRoll(gui)
local fx = Config.Fx
local pairSlots = { slots = { "saw_fiend", "saw_fiend", "infinite_void" }, rarities = { "epic", "epic", "mythic" }, synergy = { kind = "pair", kitId = "saw_fiend" } }

-- 한 번 돌리며 정지 시각·tiltAngle 변화를 기록한다
local function observeRoll(p)
	Hud.cancelRoll(gui)
	local t0 = GAME.clock()
	Hud.playRoll(gui, p)
	local stopAt, angles, last = {}, {}, nil
	for _ = 1, 320 do
		GAME.step(0.01)
		local t = GAME.clock() - t0
		for i, c in ipairs(gui.slotCards) do
			if not c.spinning and not stopAt[i] then
				stopAt[i] = t
			end
		end
		if gui.tiltAngle ~= last then
			angles[#angles + 1] = gui.tiltAngle
			last = gui.tiltAngle
		end
	end
	return stopAt, angles
end

local plainSched = Hud.rollSchedule(payload.slots)
local stopPlain, anglesPlain = observeRoll(payload)
check("S1 시간 구조: 정지 1.00/1.38/1.76초 · settle ≥ 1.9 · 전체 2.53초",
	plainSched.settle >= 1.9 and approx(plainSched.settle, 1.98, 0.001) and approx(plainSched.total, 2.53, 0.001)
		and approx(plainSched.stops[1], 1.00, 0.001) and approx(plainSched.stops[2], 1.38, 0.001) and approx(plainSched.stops[3], 1.76, 0.001)
		and approx(stopPlain[1], 1.00, 0.02) and approx(stopPlain[2], 1.38, 0.02) and approx(stopPlain[3], 1.76, 0.02),
	string.format("settle=%.2f total=%.2f 관측 %.2f/%.2f/%.2f", plainSched.settle, plainSched.total, stopPlain[1] or -1, stopPlain[2] or -1, stopPlain[3] or -1))

local pairSched = Hud.rollSchedule(pairSlots.slots)
local stopPair = observeRoll(pairSlots)
check("S2 정지 간격 ≥ 0.34초 (일반 롤 · 1·2번 일치 예고 롤 둘 다, 관측값)",
	stopPlain[2] - stopPlain[1] >= 0.34 and stopPlain[3] - stopPlain[2] >= 0.34
		and stopPair[2] - stopPair[1] >= 0.34 and stopPair[3] - stopPair[2] >= 0.34 and pairSched.settle >= 1.9,
	string.format("일반 %.2f/%.2f 예고 %.2f/%.2f", stopPlain[2] - stopPlain[1], stopPlain[3] - stopPlain[2], stopPair[2] - stopPair[1], stopPair[3] - stopPair[2]))

-- tiltAngle: 잠긴 슬롯이 늘 때마다 기울기(크기)가 단조 증가, 3번째에서 ≤ -10(반시계), 복귀 뒤 0
local seq3 = { anglesPlain[1], anglesPlain[2], anglesPlain[3], anglesPlain[4], anglesPlain[5] }
local mono = seq3[1] == 0 and seq3[5] == 0
for k = 2, 4 do
	mono = mono and seq3[k] ~= nil and seq3[k - 1] ~= nil and math.abs(seq3[k]) > math.abs(seq3[k - 1])
end
check("S3 tiltAngle: 0 → -4 → -8 → -12 단조 증가(크기) · 3번째에서 ≤ -10 · 복귀 뒤 0",
	mono and seq3[4] <= -10 and #anglesPlain == 5, table.concat((function()
		local t = {}
		for _, a in ipairs(anglesPlain) do
			t[#t + 1] = tostring(a)
		end
		return t
	end)(), ","))

-- 카드별 회전·y: 1번째 정지(n=1) / 3번째 정지(n=3) 순간, 그리고 복귀 지연·복귀 후.
-- 넓은 PC 화면(1280x720)에서는 위 줄 칩과 겹치지 않아 y 상승 배율 k=1(스펙 수치 -(i-1)×8×n 그대로)이다.
G.GUI_INSET = 36
G.SET_VIEWPORT(1280, 720)
Hud.applyLayout(gui, Vector2.new(1280, 720), false)
Hud.cancelRoll(gui)
Hud.playRoll(gui, payload)
check("S3a 1280x720 PC: 확대 1.55배 · y 상승 배율 k=1(스펙 수치 그대로) · 내림 d ≤ RollTiltMaxDrop",
	approx(gui.slotScale.Scale, fx.RollBarScale, 0.0001) and gui.rollK == 1 and gui.rollD >= 0 and gui.rollD <= fx.RollTiltMaxDrop,
	string.format("scale=%.2f k=%s d=%s", gui.slotScale.Scale, tostring(gui.rollK), tostring(gui.rollD)))
local guard = 0
while gui.slotCards[1].spinning and guard < 400 do
	GAME.step(0.01)
	guard = guard + 1
end
local atFirst = snapshotTilt()
check("S3b 1번 정지: 모든 카드 -4° · y = -(i-1)×8(×k, +d/3) · 추세선 표시", tiltIs(1, atFirst) and gui.trendLine.Visible == true)
guard = 0
while gui.slotCards[3].spinning and guard < 400 do
	GAME.step(0.01)
	guard = guard + 1
end
local atThird = snapshotTilt()
local lineTilted = gui.trendLine.Rotation
local gx = (gui.slotCards[3].baseX - gui.slotCards[1].baseX)
local _, yLast = Hud.tiltFor(3, 3, gui.rollK, gui.rollD)
local _, yFirst = Hud.tiltFor(3, 1, gui.rollK, gui.rollD)
check("S3c 3번 정지: 모든 카드 -12° · y = 0/-24/-48(k=1, 내림 d 포함) · 추세선이 카드 1·3 중심을 오른쪽 위로 잇는다",
	tiltIs(3, atThird) and lineTilted < 0 and approx(lineTilted, math.deg(math.atan((yLast - yFirst) / gx)), 0.01)
		and approx(gui.trendLine.Size.Y.Offset, Config.Fx.RollTrendThickness, 0.0001) and gui.trendLine.ZIndex < (gui.slotCards[1].button.ZIndex or 1),
	string.format("line=%.2f", lineTilted))
GAME.step(Config.Fx.RollTiltReturnDelay - 0.01)
local beforeReturn = tiltIs(3, snapshotTilt())
GAME.step(0.02)
local afterReturn = tiltIs(0, snapshotTilt())
GAME.step(0.6 - Config.Fx.RollTiltReturnDelay - 0.01)
local rows06 = snapshotTilt()
local allZero = tiltIs(0, rows06) and gui.tiltAngle == 0 and gui.tiltN == 0
check("S4 마지막 정지 +0.18초에 복귀 시작 · +0.6초에 모든 카드 회전 0 · y 0 · 추세선 수평",
	beforeReturn and afterReturn and allZero and approx(gui.trendLine.Rotation, 0, 0.0001),
	string.format("전=%s 후=%s 0.6초=%s line=%.3f", tostring(beforeReturn), tostring(afterReturn), tostring(allZero), gui.trendLine.Rotation))
GAME.step(1.0)
check("S4b 롤 종료(total) 뒤 추세선 숨김 · 슬롯 바 원복", gui.trendLine.Visible == false and gui.slotScale.Scale == 1)

-- cancelRoll: 기울기 한창일 때 끊으면 회전·y·추세선·확대 전부 원복, 남은 콜백은 무효
Hud.playRoll(gui, payload)
guard = 0
while gui.slotCards[2].spinning and guard < 400 do
	GAME.step(0.01)
	guard = guard + 1
end
local wasTilted = tiltIs(2, snapshotTilt()) and gui.slotScale.Scale > 1
Hud.cancelRoll(gui)
local cancelRows = snapshotTilt()
check("S3d cancelRoll: 회전·y 0 · 추세선 수평·숨김 · 슬롯 바 1배 · tiltAngle 0",
	wasTilted and tiltIs(0, cancelRows) and approx(gui.trendLine.Rotation, 0, 0.0001) and gui.trendLine.Visible == false
		and gui.slotScale.Scale == 1 and gui.tiltAngle == 0 and gui.tiltN == 0)
GAME.step(3.0)
check("S3e cancelRoll 뒤 예약된 정지·복귀·원복 콜백은 기울기를 다시 만들지 않는다",
	tiltIs(0, snapshotTilt()) and gui.trendLine.Visible == false and gui.slotScale.Scale == 1 and gui.slotCards[3].spinning == false)

-- S5: 어떤 키트 이름도 잘리지 않는다(모든 화면 크기 + 긴 키캡 리바인드). 폭은 Hud.textWidth(헤드리스는 보수적 추정).
local nameOk, nameDetail, nameCount = true, "", 0
local function checkNames(vpName)
	for i, c in ipairs(gui.slotCards) do
		local reelW, reelH = c.reel.Size.X.Offset, c.reel.Size.Y.Offset
		local function bad(why)
			if nameOk then
				nameDetail = string.format("%s slot%d %s (reelW=%d size=%d lines=%d)", vpName, i, why, reelW, c.nameSize or -1, c.nameLines or -1)
			end
			nameOk = false
		end
		if c.name.TextTruncate == Enum.TextTruncate.AtEnd or c.nameGhost.TextTruncate == Enum.TextTruncate.AtEnd then
			bad("TextTruncate AtEnd")
		end
		if c.name.TextTruncate ~= Enum.TextTruncate.None or c.name.TextWrapped ~= true then
			bad("줄바꿈 허용·말줄임 금지 아님")
		end
		if c.nameLines > 2 or reelH < c.nameLines * (c.nameSize + 3) - 0.01 then
			bad("이름 칸 높이 부족")
		end
		for _, kitId in ipairs(KitTable.EnabledOrder) do
			local kit = KitTable.get(kitId)
			nameCount = nameCount + 1
			if c.nameLines == 1 then
				if Hud.textWidth(kit.short, c.nameSize) > reelW then
					bad(kit.short .. " 한 줄 폭 초과")
				end
			else
				-- 2줄: 단어 단위로 나눠 한 단어가 한 줄에 들어가거나, 한 단어가 더 넓으면 글자 단위 줄바꿈으로 두 줄 안에 들어가야 한다
				local wordsFit = true
				for word in string.gmatch(kit.short, "%S+") do
					if Hud.textWidth(word, c.nameSize) > reelW then
						wordsFit = false
					end
				end
				if not wordsFit and Hud.textWidth(kit.short, c.nameSize) > reelW * 2 - c.nameSize then
					bad(kit.short .. " 두 줄 폭 초과")
				end
			end
			local skillName = kit.skill.short or kit.skill.name
			if Hud.textWidth(skillName, c.skill.TextSize, Enum.Font.GothamBold) > c.skill.Size.X.Offset then
				bad(skillName .. " 스킬 줄 폭 초과")
			end
		end
		if c.skill.TextTruncate ~= Enum.TextTruncate.None or c.skill.TextWrapped ~= false then
			bad("스킬 줄이 한 줄·말줄임 금지가 아님")
		end
		if c.nameSize < 9 or c.skill.TextSize < 8 then
			bad("글자가 너무 작음")
		end
		-- 이름 칸 < 스킬 줄 < 등급 줄 세로 순서, 카드 안쪽
		local cw, ch = c.button.Size.X.Offset, c.button.Size.Y.Offset
		local reel, sk, rar = relBox(c.reel, cw, ch), relBox(c.skill, cw, ch), relBox(c.rarity, cw, ch)
		if reel.b > sk.y + 0.01 or sk.b > rar.y + 0.01 or reel.y < 0 or sk.r > cw + 0.01 then
			bad("이름·스킬·등급 줄이 겹치거나 카드 밖")
		end
		-- 키캡(PC) × 스킬 줄: 키캡이 보이면 두 사각형이 겹치지 않아야 한다(작은 PC 창 회귀)
		if c.keycap.Visible then
			local key = relBox(c.keycap, cw, ch)
			if key.x < sk.r - 0.01 and sk.x < key.r - 0.01 and key.y < sk.b - 0.01 and sk.y < key.b - 0.01 then
				bad(string.format("keycap × skillName 겹침 (key.b=%.0f skill.y=%.0f)", key.b, sk.y))
			end
		end
	end
end
for _, vp in ipairs(viewports) do
	G.GUI_INSET = vp.inset
	G.SET_VIEWPORT(vp.w, vp.h)
	Hud.applyLayout(gui, Vector2.new(vp.w, vp.h), vp.touch)
	checkNames(vp.name)
end
for _, vp in ipairs(viewports) do
	if not vp.touch then
		G.GUI_INSET = vp.inset
		G.SET_VIEWPORT(vp.w, vp.h)
		Hud.applyLayout(gui, Vector2.new(vp.w, vp.h), false)
		Hud.setKeycaps(gui, { slot1 = "Right Shift", slot2 = "RightControl", slot3 = "Backspace" })
		checkNames(vp.name .. " 긴 키캡")
	end
end
Hud.setKeycaps(gui, { slot1 = "1", slot2 = "2", slot3 = "3" })
check("S5 모든 키트 short·스킬 이름이 잘리지 않는다: 14개 화면 + 긴 키캡 PC · TextTruncate 없음 · 이름 칸/스킬/등급 세로 순서",
	nameOk and nameCount >= #KitTable.EnabledOrder * 3 * #viewports, nameDetail .. " n=" .. nameCount)

-- 카드에 실제로 들어간 글자: 롤이 끝나면 kit.short 전체 + 스킬 short name 한 줄
G.GUI_INSET = 44
G.SET_VIEWPORT(390, 844)
Hud.applyLayout(gui, Vector2.new(390, 844), true)
Hud.playRoll(gui, payload)
GAME.step(1.0)
local midSkill = gui.slotCards[3].skill.Text -- 3번은 아직 도는 중: 스킬 줄 비어 있음
GAME.step(3.0)
local contentOk = true
for i, c in ipairs(gui.slotCards) do
	local kit = KitTable.get(payload.slots[i])
	if c.name.Text ~= kit.short or c.skill.Text ~= (kit.skill.short or kit.skill.name) or c.skill.Text == "" then
		contentOk = false
	end
end
check("S5b 롤 종료 후 카드: 이름 = kit.short 전체 · 하단 한 줄 = 스킬 이름 · 도는 동안엔 스킬 줄 비움", contentOk and midSkill == "")

-- S6: 롤 시작 시 슬롯 바 UIScale 확대(0.2초), 결과 확인 뒤 원복. 화면 밖으로 나가지 않게 상한.
local scaleOk, scaleDetail = true, ""
for _, vp in ipairs({ viewports[1], viewports[4], viewports[5], viewports[3] }) do
	G.GUI_INSET = vp.inset
	G.SET_VIEWPORT(vp.w, vp.h)
	Hud.applyLayout(gui, Vector2.new(vp.w, vp.h), vp.touch)
	local before = rectOf(gui.slotBar)
	local childPos = gui.slotCards[1].button.Position.X.Offset
	local barSizeX, barPosY = gui.slotBar.Size.X.Offset, gui.slotBar.Position.Y.Offset
	Hud.playRoll(gui, payload)
	local s = gui.slotScale.Scale
	local after = rectOf(gui.slotBar) -- UIScale 반영 사각형: 폭 = 원래 × s, 가운데·위쪽 고정
	local sw = before.w * s
	local sch = Hud.barScaleFor(gui)
	if not (approx(s, sch, 0.0001) and s >= 1 and s <= fx.RollBarScale + 0.0001 and sw <= vp.w + 0.01
		and approx(after.w, sw, 0.01) and approx(after.x + after.w / 2, before.x + before.w / 2, 0.01) and approx(after.y, before.y, 0.01)
		and gui.slotBar.Size.X.Offset == barSizeX and gui.slotBar.Position.Y.Offset == barPosY -- 레이아웃 값 자체는 그대로(재계산 금지)
		and childPos == gui.slotCards[1].button.Position.X.Offset) then
		scaleOk = false
		scaleDetail = string.format("%s scale=%.3f bar=%.0f vp=%d", vp.name, s, before.w, vp.w)
	end
	if vp.w >= 1280 and not approx(s, fx.RollBarScale, 0.0001) then
		scaleOk = false
		scaleDetail = vp.name .. " 넓은 화면은 정확히 " .. fx.RollBarScale .. "배여야 함 (" .. s .. ")"
	end
	GAME.step(plainSched.total - 0.05)
	local stillBig = gui.slotScale.Scale == s
	GAME.step(0.2)
	if not (stillBig and gui.slotScale.Scale == 1) then
		scaleOk = false
		scaleDetail = vp.name .. " 원복 시점 이상 scale=" .. gui.slotScale.Scale
	end
	GAME.step(1.0)
end
check("S6 슬롯 바 확대: 넓은 화면 1.55배 · 모든 화면에서 확대 폭 ≤ 화면 폭 · 레이아웃 좌표 불변 · total 뒤 1배 원복", scaleOk, scaleDetail)
G.GUI_INSET = baseInset
G.SET_VIEWPORT(390, 844)
Hud.applyLayout(gui, Vector2.new(390, 844), true)
Hud.cancelRoll(gui)
GAME.step(1.0)

-- S7: 확대(1.55x) + 3번 정지 기울기가 다른 HUD 를 침범하지 않는다(UIScale·회전 반영 외접 사각형, 롤 전 구간 0.01초 샘플링)
--   (a) 어떤 카드도 상단바 위(HUD y<0)·화면 밖으로 나가지 않는다  (b) 3번 카드는 ROLL 타이머를, 모든 카드는 상태 패널·KO 칩을 침범하지 않는다
--   (c) 터치 버튼·PC 핫바 버튼·순위표를 침범하지 않는다  (d) 결과 배너(x3 JACKPOT!)는 확대된 바 아래변 · 카드 · 태그와 겹치지 않고, 위쪽 ZIndex 를 가진다
local function cardBox(c)
	local r = rectOf(c.button) -- 바 UIScale·카드 UIScale 반영(회전은 미반영)
	local u = c.scale.Scale
	local w, h = r.w / u, r.h / u -- 펑(RollPopScale)은 제외하고 기울기·확대만 본다
	local th = math.rad(c.button.Rotation)
	local bw = w * math.abs(math.cos(th)) + h * math.abs(math.sin(th))
	local bh = w * math.abs(math.sin(th)) + h * math.abs(math.cos(th))
	local cx, cy = r.x + r.w / 2, r.y + r.h / 2
	return { x = cx - bw / 2, y = cy - bh / 2, w = bw, h = bh }
end
local function describe(b)
	return string.format("(%.0f,%.0f %.0fx%.0f)", b.x, b.y, b.w, b.h)
end
local s7Ok, s7Detail, s7Samples, s7Banner = true, "", 0, 0
local geoNotes = {}
for _, vp in ipairs(viewports) do
	G.GUI_INSET = vp.inset
	G.SET_VIEWPORT(vp.w, vp.h)
	Hud.applyLayout(gui, Vector2.new(vp.w, vp.h), vp.touch)
	Hud.cancelRoll(gui)
	local function fail(why)
		if s7Ok then
			s7Detail = vp.name .. " " .. why
		end
		s7Ok = false
	end
	local M = gui.metrics
	-- 모든 카드·배너가 피할 것: 상태 패널·KO 칩·버튼·(보이면) 순위표·중앙 문구·콤보. inst 는 매 샘플 현재 위치로 본다
	-- (확대 중 배너와 함께 내려가는 centerInfo·comboBox 는 제자리 좌표로 고정해 비교하면 안 된다)
	local others = {}
	local function addObs(name, inst)
		if inst and inst.Visible ~= false then
			others[#others + 1] = { name = name, inst = inst }
		end
	end
	addObs("statusPanel", gui.statusPanel)
	addObs("koChip", gui.koChip)
	addObs("centerInfo", gui.centerInfo)
	addObs("comboBox", gui.comboBox)
	for _, key in ipairs(BUTTONS) do
		addObs(key, gui[key] and gui[key].button)
	end
	if gui.boardPanel and gui.boardPanel.Visible then
		addObs("board", gui.boardPanel)
	end
	for i, r in ipairs(M.btnRects or {}) do
		others[#others + 1] = { name = "btnRect" .. i, rect = { x = r.x, y = r.y + vp.inset, w = r.w, h = r.h } }
	end
	local timerRect = rectOf(gui.rollTimer)
	local function orect(o)
		return o.inst and rectOf(o.inst) or o.rect
	end
	local gearRect = rectOf(gui.gearButton)

	local t0 = GAME.clock()
	Hud.playRoll(gui, payload)
	local geo = string.format("%s scale=%.2f k=%.1f d=%d", vp.name, gui.slotScale.Scale, gui.rollK, gui.rollD)
	geoNotes[#geoNotes + 1] = geo
	local bannerShown = false
	for _ = 1, math.floor((plainSched.total + 0.3) / 0.01) do
		GAME.step(0.01)
		local t = GAME.clock() - t0
		if not bannerShown and t >= plainSched.settle then
			Hud.banner(gui, "x3 JACKPOT!", 1.6, Hud.COLORS.gold) -- Fx 가 settle 에 띄우는 결과 배너와 같은 호출
			bannerShown = true
		end
		local boxes = {}
		for i, c in ipairs(gui.slotCards) do
			local b = cardBox(c)
			boxes[i] = b
			s7Samples = s7Samples + 1
			if b.y < vp.inset - 0.01 then
				fail(string.format("t=%.2f 카드%d 가 상단바 위(HUD y<0)로 나감 %s", t, i, describe(b)))
			end
			if b.x < -0.01 or b.x + b.w > vp.w + 0.01 then
				fail(string.format("t=%.2f 카드%d 가 화면 가로 밖 %s", t, i, describe(b)))
			end
			if i == #gui.slotCards and overlap(b, timerRect) then
				fail(string.format("t=%.2f 카드%d 가 rollTimer 침범 %s × %s", t, i, describe(b), describe(timerRect)))
			end
			for _, o in ipairs(others) do
				if overlap(b, orect(o)) then
					fail(string.format("t=%.2f 카드%d 가 %s 침범 %s × %s", t, i, o.name, describe(b), describe(orect(o))))
				end
			end
			-- gear: 확대(s>1)일 때만 지킨다(폰 세로 s=1 은 ~2px 겹침 허용)
			if gui.slotScale.Scale > 1.0001 and overlap(b, gearRect) then
				fail(string.format("t=%.2f 확대(%.2f) 중 카드%d 가 gear 침범 %s × %s", t, gui.slotScale.Scale, i, describe(b), describe(gearRect)))
			end
		end
		if gui.banner.Visible then
			s7Banner = s7Banner + 1
			local br = rectOf(gui.banner)
			local barR = rectOf(gui.slotBar)
			if gui.slotScale.Scale > 1.0001 and br.y < barR.y + barR.h - 0.01 then
				fail(string.format("t=%.2f 배너가 확대된 바 아래변보다 위 (banner.y=%.0f barBottom=%.0f)", t, br.y, barR.y + barR.h))
			end
			for i, b in ipairs(boxes) do
				if overlap(br, b) then
					fail(string.format("t=%.2f 배너가 카드%d 와 겹침 %s × %s", t, i, describe(br), describe(b)))
				end
				local c = gui.slotCards[i]
				for _, tag in ipairs({ c.oddsTag, c.synergyPill }) do
					if tag.Visible and overlap(br, rectOf(tag)) then
						fail(string.format("t=%.2f 배너가 카드%d %s 와 겹침", t, i, tag.Name))
					end
				end
			end
			for _, o in ipairs(others) do
				if overlap(br, orect(o)) then
					fail(string.format("t=%.2f 배너가 %s 와 겹침 %s × %s", t, o.name, describe(br), describe(orect(o))))
				end
			end
			if overlap(br, gearRect) then
				fail(string.format("t=%.2f 배너가 gear 와 겹침", t))
			end
			-- 배너·중앙 문구·콤보는 같은 양만큼 함께 내려간다(제자리 대비 y 이동량이 같다)
			local shift = br.y - vp.inset - M.bannerY
			local ci, cb = rectOf(gui.centerInfo), rectOf(gui.comboBox)
			if not approx(ci.y - vp.inset - M.centerY, shift, 0.01) or not approx(cb.y - vp.inset - M.comboY, shift, 0.01) then
				fail(string.format("t=%.2f 배너(%.1f)·centerInfo(%.1f)·combo(%.1f) 이동량이 다름", t, shift, ci.y - vp.inset - M.centerY, cb.y - vp.inset - M.comboY))
			end
			if not ((gui.settingsPanel.ZIndex or 1) > (gui.banner.ZIndex or 1)) then
				fail(string.format("settingsPanel.ZIndex(%s) 가 banner.ZIndex(%s) 보다 위가 아님", tostring(gui.settingsPanel.ZIndex), tostring(gui.banner.ZIndex)))
			end
			if not ((gui.banner.ZIndex or 1) > (gui.slotBar.ZIndex or 1)) then
				fail("배너 ZIndex 가 슬롯 바보다 위가 아님")
			end
		end
	end
	-- 롤이 끝나면(total 뒤) 슬롯 바 1배 · 배너는 제자리(M.bannerY)
	local br = rectOf(gui.banner)
	if gui.slotScale.Scale ~= 1 or not approx(br.y - vp.inset, M.bannerY, 0.01) then
		fail(string.format("롤 종료 뒤 원복 안 됨 (scale=%.2f banner.y=%.0f want=%.0f)", gui.slotScale.Scale, br.y - vp.inset, M.bannerY))
	end
	GAME.step(2.0)
	Hud.cancelRoll(gui)
end
check("S7 확대+기울기 충돌 0: 14개 화면 전 구간 — 상단바(y<0)·화면 밖·ROLL 타이머(3번 카드)·KO 칩·상태 패널·터치/핫바 버튼·확대 시 gear 침범 없음 · 배너·중앙 문구·콤보는 함께 확대된 바·카드·태그 아래 · settingsPanel ZIndex > 배너",
	s7Ok and s7Samples >= #viewports * 3 * 250 and s7Banner >= #viewports * 60, s7Detail .. string.format(" samples=%d bannerSamples=%d", s7Samples, s7Banner))
check("S7b 화면별 확대·기울기 한도(정보): 넓은 PC 는 1.55배 · 상승 k=1, 좁은 화면은 scale≈1 · k↓",
	geoNotes[4] ~= nil and string.find(geoNotes[4], "scale=1.55 k=1.0", 1, true) ~= nil and string.find(geoNotes[5], "scale=1.55 k=1.0", 1, true) ~= nil,
	table.concat(geoNotes, " | "))

-- S7c: 후보 배율 경계 — sMax 가 0.05 간격에 안 떨어져도(1.08) s=1.00 을 명시적으로 평가한다.
--   확대(s>1)일 때만 막는 장애물(gear)을 바 전체에 깔아 1.08·1.03 은 모두 불가, 1.00 만 가능하게 만들면 (scale=1, k=1) 이어야 한다
--   (옛 루프는 1.08→1.03→0.98 에서 멈춰 1배를 평가 못 하고 폴백 k=0 으로 떨어졌다)
do
	G.GUI_INSET = 36
	G.SET_VIEWPORT(1280, 720)
	Hud.applyLayout(gui, Vector2.new(1280, 720), false)
	Hud.cancelRoll(gui)
	local base = gui.metrics
	local M2 = {}
	for k, v in pairs(base) do
		M2[k] = v
	end
	M2.w = base.slotBarW * 1.08 + base.side * 2
	M2.statusW, M2.koW, M2.timerW, M2.btnRects, M2.boardShown = 0, 0, 0, {}, false
	M2.gear = { x = 0, y = -100, w = M2.w, h = 2000 } -- 화면 전체를 덮는 확대 전용 장애물
	local fake = { metrics = M2, slotCards = gui.slotCards }
	local geo = Hud.rollGeometry(fake)
	M2.gear = nil
	local free = Hud.rollGeometry(fake)
	check("S7c rollGeometry: sMax=1.08 에서도 s=1.00 을 평가한다 (확대 전용 장애물이 있으면 scale=1 · k=1, 없으면 1 초과 1.08 이하로 확대)",
		approx(geo.scale, 1, 0.0001) and approx(geo.k, 1, 0.0001) and free.scale > 1.0001 and free.scale <= 1.08 + 0.0001,
		string.format("blocked scale=%.2f k=%.1f d=%d | free scale=%.2f", geo.scale, geo.k, geo.d, free.scale))
end

-- 롤 도중 리사이즈: 확대 중이면 새 화면 크기에 맞게 즉시 재클램프(화면 폭을 넘지 않는다) · 롤이 끝났으면 건드리지 않는다
G.GUI_INSET = 36
G.SET_VIEWPORT(1280, 720)
Hud.applyLayout(gui, Vector2.new(1280, 720), false)
Hud.cancelRoll(gui)
Hud.playRoll(gui, payload)
local bigScale = gui.slotScale.Scale
GAME.step(0.3)
G.GUI_INSET = 44
G.SET_VIEWPORT(390, 844)
Hud.applyLayout(gui, Vector2.new(390, 844), true)
local clampedScale = gui.slotScale.Scale
local clampedRect = rectOf(gui.slotBar)
check("S8 롤 중 applyLayout: 1280→390 으로 바뀌면 slotScale 이 즉시 barScaleFor 로 재클램프 · 바가 화면 폭 안 · 배너 위치 동기",
	approx(bigScale, fx.RollBarScale, 0.0001) and approx(clampedScale, Hud.barScaleFor(gui), 0.0001) and clampedScale < bigScale
		and clampedRect.w <= 390 + 0.01 and gui.rollK == Hud.rollGeometry(gui).k
		and approx(rectOf(gui.banner).y - 44, Hud.bannerRect(gui, clampedScale), 0.01),
	string.format("big=%.2f clamped=%.2f barW=%.0f", bigScale, clampedScale, clampedRect.w))
GAME.step(plainSched.total + 0.5)
G.GUI_INSET = 36
G.SET_VIEWPORT(1280, 720)
Hud.applyLayout(gui, Vector2.new(1280, 720), false)
check("S8b 롤이 끝난 뒤 applyLayout 은 슬롯 바 배율을 건드리지 않는다(1배 유지)", gui.slotScale.Scale == 1 and gui.barEnlarged == false)
G.GUI_INSET = baseInset
G.SET_VIEWPORT(390, 844)
Hud.applyLayout(gui, Vector2.new(390, 844), true)
Hud.cancelRoll(gui)
GAME.step(1.0)

-- 감속 정지 · 시너지 예고(맥박) · 빛줄기 · 취소 · 카드 안쪽 레이아웃 ------------------
GAME.step(1.0)
local card1, card2, card3 = gui.slotCards[1], gui.slotCards[2], gui.slotCards[3]
local pulsesBefore = card3.teasePulses
Hud.playRoll(gui, payload)
GAME.step(first + gap * 2 + 1.0)
check("U29b 1·2번이 다르면 3번 예고 맥박 없음", card3.teasePulses == pulsesBefore)

local pairPayload = { slots = { "saw_fiend", "saw_fiend", "infinite_void" }, rarities = { "epic", "epic", "mythic" }, synergy = { kind = "pair", kitId = "saw_fiend" } }
local sched = Hud.rollSchedule(pairPayload.slots)
local plain = Hud.rollSchedule(payload.slots)
check("U29a 일정: 2번 정지 < 맥박1 < 맥박2 < 3번 정지 (1·2번 일치)",
	sched.tease and sched.stops[2] < sched.beats[1] and sched.beats[1] < sched.beats[2] and sched.beats[2] < sched.stops[3],
	string.format("%.2f %.2f %.2f %.2f", sched.stops[2], sched.beats[1], sched.beats[2], sched.stops[3]))
check("U29a2 일치하지 않으면 기존 정지 간격 유지 · settle 은 3번 정지 뒤",
	plain.tease == false and math.abs(plain.stops[3] - (first + gap * 2)) < 1e-6 and sched.settle > sched.stops[3]
		and sched.stops[1] == plain.stops[1] and sched.stops[2] == plain.stops[2])

Hud.playRoll(gui, pairPayload)
GAME.step(sched.beats[1] + 0.01)
check("U29c 첫 맥박: 2번은 이미 멈춤 · 3번은 도는 중 · 시너지 배지는 아직 숨김(스포일 방지)",
	card3.teasePulses == pulsesBefore + 1 and card2.spinning == false and card3.spinning == true
		and card1.synergyPill.Visible == false and card2.synergyPill.Visible == false)
GAME.step(sched.beats[2] - sched.beats[1])
check("U29d 두 번째 맥박 · 3번은 정지 전", card3.teasePulses == pulsesBefore + 2 and card3.spinning == true)
GAME.step(sched.stops[3] - sched.beats[2] + 0.02)
check("U29e 3번 정지: 확정 글자가 감속하며 내려옴 · 이 순간 1·2번 x2 배지가 켜짐 · 키캡 유지",
	card3.spinning == false and card3.nameGhost.Visible == true
		and card3.name.Text == KitTable.get("infinite_void").short and card3.odds.Text ~= ""
		and card1.synergy.Text == "x2" and card2.synergy.Text == "x2" and card1.synergyPill.Visible == true
		and card1.keycap.Visible == (gui.keycapsOn ~= false))
GAME.step(Config.Fx.RollDecelTime + 0.5)
check("U29f 감속 종료 후 글자 y=0 · 고스트 숨김", card3.name.Position.Y.Offset == 0 and card3.nameGhost.Visible == false)
GAME.step(1.0)

-- 릴 세로 스크롤: 위→아래로 흐르고 글자가 바뀐다
Hud.playRoll(gui, payload)
local scrollOk, wraps, lastY, seen, nSeen = true, 0, 0, {}, 0
for _ = 1, 30 do
	Hud.step(gui, 0.03)
	local y = card1.name.Position.Y.Offset
	local gy = card1.nameGhost.Position.Y.Offset
	if y < 0 or y >= card1.reelH or math.abs(gy - (y - card1.reelH)) > 0.01 or card1.nameGhost.Visible ~= true then
		scrollOk = false
	end
	if y < lastY then
		wraps = wraps + 1
	elseif y == lastY then
		scrollOk = false
	end
	lastY = y
	if not seen[card1.name.Text] then
		seen[card1.name.Text] = true
		nSeen = nSeen + 1
	end
end
check("U29s 릴 스크롤: y 가 아래로 증가 · 한 칸마다 래핑 · 고스트는 한 칸 위 · 글자가 여러 번 바뀜",
	scrollOk and wraps >= 5 and nSeen >= 3, string.format("wraps=%d seen=%d", wraps, nSeen))
Hud.cancelRoll(gui)

-- 중도 재롤: 이전 롤의 예약 맥박·정지가 새 롤을 건드리지 않는다
Hud.playRoll(gui, pairPayload)
GAME.step(sched.beats[1] + 0.01)
local pulsesMid = card3.teasePulses
Hud.playRoll(gui, payload)
GAME.step(sched.stops[3] + 1.0)
GAME.step(1.0) -- 목 시계는 한 번에 점프: 정지 콜백이 예약한 팝/감속 후속 콜백을 마저 돌린다
local cleanBorder = true
for _, c in ipairs(gui.slotCards) do
	if c.flashing or c.spinning or math.abs(c.scale.Scale - 1) > 0.001 or c.nameGhost.Visible then
		cleanBorder = string.format("slot%d flashing=%s spinning=%s scale=%.3f ghost=%s", c.index, tostring(c.flashing), tostring(c.spinning), c.scale.Scale, tostring(c.nameGhost.Visible))
	end
end
check("U29j 중도 재롤: 남은 맥박 무효 · 새 롤 정상 종료 · 테두리/스케일/고스트 정리",
	card3.teasePulses == pulsesMid and cleanBorder == true and card3.kitId == "infinite_void",
	tostring(card3.teasePulses) .. "/" .. pulsesMid .. " " .. tostring(cleanBorder) .. " " .. tostring(card3.kitId))

-- KO/사망/리스폰: cancelRoll 이 트윈·빛줄기·잔상·스핀을 모두 끊는다
Hud.playRoll(gui, pairPayload)
GAME.step(sched.stops[1] + 0.01) -- 1번 정지: 링/별/펑 트윈 진행 중
Hud.slotBeam(gui, card3, KitTable.rarityColor("mythic"), "mythic")
local pulsesCut = card3.teasePulses
local kitCut = card3.kitId
Hud.cancelRoll(gui)
local function strays()
	for _, child in ipairs(gui.slotBar:GetChildren()) do
		if child.Name == "RollBurst" or child.Name == "RollStar" or child.Name == "RollBeam" or child.Name == "RollBeamCore" then
			return child.Name
		end
	end
	return nil
end
local cancelOk = true
for _, c in ipairs(gui.slotCards) do
	if c.spinning or c.flashing or c.scale.Scale ~= 1 or c.button.Rotation ~= 0 or c.flash.BackgroundTransparency ~= 1
		or c.nameGhost.Visible or #c.tweens ~= 0 then
		cancelOk = false
	end
end
check("U29k cancelRoll: 스핀·번쩍임·스케일·회전·플래시·고스트·트윈 목록 복원", cancelOk)
check("U29l cancelRoll: 링/별/빛줄기 즉시 제거 · activeBeams 비움", strays() == nil and #gui.activeBeams == 0, tostring(strays()))
GAME.step(sched.stops[3] + 1.0)
check("U29m cancelRoll 뒤 예약 콜백(정지·맥박)은 무효", card3.teasePulses == pulsesCut and card3.kitId == kitCut
	and card3.spinning == false and card1.spinning == false)

-- 번쩍임 도중 활성 슬롯이 바뀌어도 테두리를 덮어쓰지 않고, 끝난 뒤 새 상태로 맞춘다
Hud.playRoll(gui, payload)
GAME.step(sched.stops[1] + 0.01)
local prevActive = state.me.activeSlot
state.me.activeSlot = (card1.active and 2) or 1
Hud.update(gui, state)
local midFlash = card1.flashing
GAME.step(1.0)
check("U29n 번쩍임 중 활성 변경: flashing 동안 보류 → 종료 후 잉크 2px 로 복귀 · 새 활성 면 색", midFlash == true and card1.flashing == false
	and card1.frameStroke.Thickness == Config.Hud.Outline and colorEq(card1.frameStroke.Color, Hud.COLORS.ink)
	and colorEq(card1.face.BackgroundColor3, card1.active and Hud.COLORS.gold or Hud.COLORS.paper))
state.me.activeSlot = prevActive
Hud.update(gui, state)

-- 빛줄기: Mythic 은 본체+코어, 0.4초 뒤 정리 · Rare 이하는 즉시 생성 안 됨
Hud.slotBeam(gui, card3, KitTable.rarityColor("mythic"), "mythic")
local beam = gui.slotBar:FindFirstChild("RollBeam")
check("U29g Mythic 빛줄기: 본체+코어 생성 · 슬롯 높이 2.1배 이내",
	beam ~= nil and gui.slotBar:FindFirstChild("RollBeamCore") ~= nil and beam.Size.Y.Offset <= card3.button.Size.Y.Offset * 2.1 + 0.5)
GAME.step(Config.Fx.RollBeamTime + 0.2)
check("U29h 빛줄기 0.4초 뒤 본체·코어 모두 정리 · Rare 는 즉시 nil",
	(function()
		local cleaned = gui.slotBar:FindFirstChild("RollBeam") == nil and gui.slotBar:FindFirstChild("RollBeamCore") == nil and #gui.activeBeams == 0
		Hud.slotBeam(gui, card3, KitTable.rarityColor("rare"), "rare")
		return cleaned and gui.slotBar:FindFirstChild("RollBeam") == nil and gui.slotBar:FindFirstChild("RollBeamCore") == nil
	end)() and Config.Fx.RollBeamTime <= 0.45)

-- 카드 안쪽 요소: 시너지 3개 켠 채로 모든 해상도로 리사이즈
local function relBox(inst, pw, ph)
	local w = inst.Size.X.Scale * pw + inst.Size.X.Offset
	local h = inst.Size.Y.Scale * ph + inst.Size.Y.Offset
	local x = inst.Position.X.Scale * pw + inst.Position.X.Offset - ((inst.AnchorPoint and inst.AnchorPoint.X) or 0) * w
	local y = inst.Position.Y.Scale * ph + inst.Position.Y.Offset - ((inst.AnchorPoint and inst.AnchorPoint.Y) or 0) * h
	return { x = x, y = y, w = w, h = h, r = x + w, b = y + h }
end
Hud.playRoll(gui, { slots = { "elastic_brawler", "elastic_brawler", "elastic_brawler" }, rarities = { "common", "common", "common" }, synergy = { kind = "triple", kitId = "elastic_brawler" } })
GAME.step(3.0)
local innerOk, innerDetail = true, ""
local innerCount = 0
for _, vp in ipairs(viewports) do
	G.GUI_INSET = vp.inset
	G.SET_VIEWPORT(vp.w, vp.h)
	Hud.applyLayout(gui, Vector2.new(vp.w, vp.h), vp.touch)
	for i, card in ipairs(gui.slotCards) do
		innerCount = innerCount + 1
		local cw, ch = card.button.Size.X.Offset, card.button.Size.Y.Offset
		local function fail(why)
			if innerOk then
				innerDetail = string.format("%s slot%d %s (cw=%d ch=%d)", vp.name, i, why, cw, ch)
			end
			innerOk = false
		end
		local reel, rar, odds = relBox(card.reel, cw, ch), relBox(card.rarity, cw, ch), relBox(card.odds, cw, ch)
		local code = relBox(card.codePill, cw, ch)
		if cw < Config.Hud.CardMin[1] or ch < Config.Hud.CardMin[2] then
			fail("카드가 최소 128x72 아래로 줄었음")
		end
		if reel.b > rar.y + 0.01 then
			fail("reel 이 등급 줄과 세로 겹침")
		end
		if reel.r > code.x + 0.01 then
			fail("reel 이 코드 칩 침범")
		end
		if rar.r > odds.x + 0.01 then
			fail("등급 이름이 확률 침범")
		end
		for name, b in pairs({ reel = reel, rarity = rar, odds = odds, code = code }) do
			if b.x < -0.01 or b.r > cw + 0.01 or b.y < -0.01 or b.b > ch + 0.01 then
				fail(name .. " 카드 경계 초과")
			end
		end
		if card.cardW ~= cw or card.cardH ~= ch then
			fail("card.cardW/cardH 미동기")
		end
		if card.synergyPill.Visible ~= true then
			fail("시너지 태그가 리사이즈 중 꺼짐")
		end
	end
end
check("U29i 해상도 sweep: 이름/등급 줄 세로 겹침 0 · 코드 칩/확률 침범 0 · 경계 초과 0 · 최소 128x72 · cardW 동기",
	innerOk and innerCount >= 3 * 10, innerDetail .. " n=" .. innerCount)
G.GUI_INSET = baseInset
G.SET_VIEWPORT(390, 844)
Hud.applyLayout(gui, Vector2.new(390, 844), true)

-- 스포일 방지: 롤이 도는 동안 Hud.update 가 시너지 배지를 켜지 않는다 ------------------
Hud.cancelRoll(gui)
local savedSlots, savedSyn = state.me.slots, state.me.synergy
Hud.playRoll(gui, pairPayload)
GAME.step(sched.stops[1] + 0.01) -- 1번만 멈춤(2·3번은 도는 중)
state.me.slots = { "saw_fiend", "saw_fiend", "infinite_void" }
state.me.synergy = { kind = "pair", kitId = "saw_fiend" }
Hud.update(gui, state)
local early = card1.synergyPill.Visible or card2.synergyPill.Visible or card3.synergyPill.Visible
GAME.step(sched.beats[1] - sched.stops[1] + 0.01) -- 2번 정지 후 맥박 구간: 3번만 도는 중
Hud.update(gui, state)
local mid = card1.synergyPill.Visible or card2.synergyPill.Visible or card3.synergyPill.Visible
check("U35a stops[1] < t < stops[3] 동안 Hud.update 가 와도 시너지 배지 숨김 유지", early == false and mid == false and card3.spinning == true)
GAME.step(sched.stops[3] + 1.0)
GAME.step(1.0)
check("U35b 마지막 슬롯이 멈춘 뒤에는 x2 배지가 켜지고 update 로도 유지", card1.synergyPill.Visible and card2.synergyPill.Visible
	and not card3.synergyPill.Visible and (function()
		Hud.update(gui, state)
		return card1.synergy.Text == "x2" and card2.synergy.Text == "x2" and card3.synergyPill.Visible == false
	end)())
state.me.slots, state.me.synergy = savedSlots, savedSyn
Hud.update(gui, state)
local screenGui = gui.slotBar
while screenGui and screenGui.ClassName ~= "ScreenGui" do
	screenGui = screenGui.Parent
end
check("U35c ScreenGui ZIndexBehavior = Sibling 명시", screenGui ~= nil and screenGui.ZIndexBehavior == Enum.ZIndexBehavior.Sibling)

-- 번쩍임: 3번 슬롯 정지 때 외곽선이 튀고, 끝나면 잉크 2px 로 복귀
Hud.cancelRoll(gui)
Hud.playRoll(gui, payload)
GAME.step(sched.stops[1] + 0.01)
GAME.step(plain.stops[3] - plain.stops[1]) -- 3번 정지 → borderFlash 시작
local flashingDuring = card3.flashing == true
GAME.step(1.0)
GAME.step(1.0)
check("U35d 3번 번쩍임: 진행 중 flashing · 종료 후 잉크 2px 복귀", flashingDuring and card3.flashing == false
	and card3.frameStroke.Thickness == Config.Hud.Outline and colorEq(card3.frameStroke.Color, Hud.COLORS.ink))

-- 빛줄기: Epic 은 본체만, 상한 6 FIFO, Fx.announce 로도 생성
Hud.cancelRoll(gui)
Hud.slotBeam(gui, card2, KitTable.rarityColor("epic"), "epic")
check("U36a Epic 빛줄기: 본체만(코어 없음)", gui.slotBar:FindFirstChild("RollBeam") ~= nil and gui.slotBar:FindFirstChild("RollBeamCore") == nil
	and #gui.activeBeams == 1)
Hud.cancelRoll(gui)
Hud.slotBeam(gui, card1, KitTable.rarityColor("mythic"), "mythic")
local oldest = gui.activeBeams[1].beam
for _ = 1, 4 do
	Hud.slotBeam(gui, card1, KitTable.rarityColor("mythic"), "mythic")
end
local stillThere = false
for _, e in ipairs(gui.activeBeams) do
	if e.beam == oldest then
		stillThere = true
	end
end
check("U36b activeBeams 상한 6: 가장 오래된 것부터 정리(FIFO)", #gui.activeBeams == 6 and not stillThere
	and gui.activeBeams[#gui.activeBeams].beam.Name == "RollBeamCore", "n=" .. #gui.activeBeams)
Hud.cancelRoll(gui)
if fxInst then
	local tokenBefore = gui.rollToken
	local okNoSlots = pcall(fxInst.announce, { kind = "slot_roll" })
	check("U36c Fx.announce(slot_roll) slots 없음: 예외 없이 무시(롤 시작 안 함)", okNoSlots and gui.rollToken == tokenBefore)
	local epicPayload = { kind = "slot_roll", slots = { "thunder_flash", "saw_fiend", "infinite_void" }, rarities = { "common", "epic", "common" }, synergy = { kind = "none" } }
	fxInst.announce(epicPayload)
	local s = Hud.rollSchedule(epicPayload.slots)
	GAME.step(s.stops[2] + 0.01)
	check("U36d Fx.announce(slot_roll): Epic 슬롯이 멈출 때 빛줄기 생성", gui.slotBar:FindFirstChild("RollBeam") ~= nil)
	GAME.step(3.0)
	GAME.step(1.0)
	Hud.cancelRoll(gui)
end

-- 긴 키캡 리바인드: 키캡은 카드 위 테두리에 걸쳐 있어 이름·확률 줄과 겹치지 않고, 폭은 카드 절반 이내
local longOk, longDetail, longCount = true, "", 0
for _, vp in ipairs(viewports) do
	if not vp.touch then
		G.GUI_INSET = vp.inset
		G.SET_VIEWPORT(vp.w, vp.h)
		Hud.applyLayout(gui, Vector2.new(vp.w, vp.h), false)
		Hud.setKeycaps(gui, { slot1 = "Right Shift", slot2 = "RightControl", slot3 = "Backspace" })
		for i, card in ipairs(gui.slotCards) do
			longCount = longCount + 1
			local cw, ch = card.button.Size.X.Offset, card.button.Size.Y.Offset
			local key, pill = relBox(card.keycap, cw, ch), relBox(card.synergyPill, cw, ch)
			if not (card.keycap.Visible and key.x >= 0 and key.r <= cw / 2 + 0.01 and key.r <= pill.x + 0.01 and key.w >= 28 - 0.01) then
				if longOk then
					longDetail = string.format("%s slot%d key=%.0f..%.0f pill.x=%.0f", vp.name, i, key.x, key.r, pill.x)
				end
				longOk = false
			end
		end
	end
end
Hud.setKeycaps(gui, { slot1 = "1", slot2 = "2", slot3 = "3" })
check("U37 긴 키캡 리바인드: 키캡 폭 ≤ 카드 절반 · 시너지 태그 침범 0 (PC 해상도 전부)", longOk and longCount >= 6, longDetail .. " n=" .. longCount)
G.GUI_INSET = baseInset
G.SET_VIEWPORT(390, 844)
Hud.applyLayout(gui, Vector2.new(390, 844), true)

Hud.playRoll(gui, payload)
GAME.step(first + 0.01)
Hud.playRoll(gui, { slots = { "elastic_brawler", "elastic_brawler", "elastic_brawler" }, rarities = { "common", "common", "common" }, synergy = { kind = "triple", kitId = "elastic_brawler" } })
GAME.step(first + gap * 2 + 1.0)
check("U30 롤 도중 재롤 시 이전 연출 취소 · 최종 값만 반영 · 트리플 x3",
	gui.slotCards[1].kitId == "elastic_brawler" and gui.slotCards[3].kitId == "elastic_brawler"
		and gui.slotCards[2].synergy.Text == "x3" and gui.slotCards[3].spinning == false)

Hud.playRoll(gui, payload)
state.me.slots = { "elastic_brawler", "elastic_brawler", "elastic_brawler" }
Hud.update(gui, state)
check("U31 스핀 중 상태 갱신이 롤 연출을 방해하지 않음", gui.slotCards[1].spinning == true)
GAME.step(first + gap * 2 + 1.0)

Hud.banner(gui, "JACKPOT", 1.0)
check("U32 배너 표시 후 자동 숨김", gui.banner.Visible == true and (function()
	GAME.step(1.2)
	return gui.banner.Visible == false
end)())

-- U33: SFX 표는 검증된 rbxassetid 만(임의 문자열 금지) · 필요한 효과음이 전부 있다
local REQUIRED_SFX = { "hitLight", "hitHeavy", "swing", "block", "perfect", "guardBreak", "dash", "slotSpin", "slotStop", "winChime", "jackpot", "ultCharge", "ultImpact" }
local sfxOk, sfxDetail = true, ""
local seenIds = {}
for _, name in ipairs(REQUIRED_SFX) do
	local def = Config.Sfx and Config.Sfx.Sounds[name]
	if not def or not string.match(def.id or "", "^rbxassetid://%d+$") or def.volume <= 0 or def.volume > 1 or def.maxLength <= 0 then
		sfxOk, sfxDetail = false, name
		break
	end
	seenIds[def.id] = true
end
check("U33 Config.Sfx: 13종 전부 rbxassetid://숫자 · 볼륨 0~1 · maxLength>0", sfxOk, sfxDetail)

-- U34: 신규 VFX(히트 코어/퍼펙트 파동/돔)가 상한 안에서 생성·소멸하고 SFX 호출이 안전하다
registerModule("Fx", "src/StarterPlayer/StarterPlayerScripts/Controllers/Fx.lua", Controllers)
local okFx, Fx = pcall(require, Controllers.Fx)
local fxInst = okFx and Fx.new(gui) or nil
check("U34a Fx.new 생성", fxInst ~= nil, tostring(Fx))
if fxInst then
	local origin = Vector3.new(0, 3, 0)
	fxInst.flare(origin, Color3.fromRGB(255, 120, 40), 3)
	local afterFlare = fxInst.liveParts()
	fxInst.guardWave(origin, Color3.fromRGB(120, 210, 255), Vector3.new(0, 0, 1))
	fxInst.dome(origin, Color3.fromRGB(255, 120, 40), 13, 0.5)
	fxInst.punchTrail(origin, Vector3.new(0, 0, 1), Color3.fromRGB(255, 120, 40), true)
	local peak = fxInst.liveParts()
	for _ = 1, 40 do
		fxInst.flare(origin, Color3.fromRGB(255, 255, 255), 3)
	end
	local capped = fxInst.liveParts()
	GAME.step(1.0)
	for _ = 1, 20 do
		fxInst.step(0.05)
	end
	check("U34b flare 5파트(핵·후광·줄3) · 파동/돔/트레일 추가 · FlashCap 상한 · 시간이 지나면 전부 소멸",
		afterFlare == 5 and peak > afterFlare and capped <= Config.Fx.FlashCap + Config.Fx.SparkCap + Config.Fx.DustCap + Config.Fx.MaxDebrisParts
			and fxInst.liveParts() == 0, string.format("flare=%d peak=%d capped=%d after=%d", afterFlare, peak, capped, fxInst.liveParts()))
	local before = fxInst.stats.sfx
	local s1 = fxInst.sfx("hitHeavy", origin, 1, 1)
	local s2 = fxInst.sfx("nope", origin, 1, 1)
	local s3 = fxInst.sfx("hitHeavy", origin, 0.01, 1)
	check("U34c sfx: 등록된 이름만 재생 · 미등록/무음 거리(scale<0.05)는 무시", s1 ~= nil and s2 == nil and s3 == nil and fxInst.stats.sfx == before + 1)
	-- 서버 이벤트 경로: perfect(direction 포함) · hit(ult) · 컷씬 임팩트가 예외 없이 처리된다
	local okEvents = pcall(function()
		fxInst.handle({ kind = "perfect", attacker = "X", victim = "P:1", position = { 0, 3, 0 }, direction = { 0, 0, 1 } })
		fxInst.handle({ kind = "hit", tier = "ult", kitId = "nitro_striker", attacker = "X", victim = "Y", position = { 0, 3, 0 }, amount = 40 })
		fxInst.handle({ kind = "swing", kitId = "elastic_brawler", id = "X", position = { 0, 3, 0 }, direction = { 0, 0, 1 }, finisher = true })
		fxInst.announce({ kind = "slot_roll", slots = { "infinite_void", "saw_fiend", "nitro_striker" }, rarities = { "mythic", "epic", "uncommon" }, synergy = { kind = "none" }, mythic = true })
	end)
	check("U34d perfect/hit(ult)/swing/slot_roll 이벤트 처리 예외 없음", okEvents)
	local function sfxFor(slots, syn)
		local before = fxInst.stats.sfx
		fxInst.announce({ kind = "slot_roll", slots = slots, rarities = { "common", "common", "common" }, synergy = syn })
		GAME.step(3.0)
		return fxInst.stats.sfx - before
	end
	local sfxPlain = sfxFor({ "thunder_flash", "saw_fiend", "infinite_void" }, { kind = "none" })
	local sfxPair = sfxFor({ "saw_fiend", "saw_fiend", "infinite_void" }, { kind = "pair", kitId = "saw_fiend" })
	check("U34e 1·2번 페어: 맥박음 2개 추가 · 일치하지 않으면 없음", sfxPair == sfxPlain + 2 and sfxPlain >= 4, sfxPlain .. " / " .. sfxPair)
end

-- 입력 연결: HUD 가 넘기는 묶음 refs 가 실제 버튼으로 풀려 눌림을 잡는지(실기기 회귀 방지)
local sent, payloads = {}, {}
local fakeRemote = {
	FireServer = function(_, action, payload)
		table.insert(sent, action)
		payloads[#sent] = payload
	end,
}
local reached, inputState = pcall(function()
	return InputModule.new(gui, fakeRemote, function()
		return { 0, 0, 1 }
	end)
end)
check("U35 Input 가 HUD 묶음 refs 로 연결된다(버튼 5 + 슬롯 3)", reached, tostring(inputState))
if reached then
	local press = { UserInputType = Enum.UserInputType.MouseButton1 }
	gui.attackButton.button.InputBegan:Fire(press)
	gui.skillButton.button.InputBegan:Fire(press)
	gui.ultButton.button.InputBegan:Fire(press)
	gui.dashButton.button.InputBegan:Fire(press)
	gui.guardButton.button.InputBegan:Fire(press)
	gui.guardButton.button.InputEnded:Fire(press)
	gui.slotBtn2.InputBegan:Fire(press)
	check("U35b 버튼 누름이 서버 Action 으로 전달(attack/skill/ult/dash/guard/guard_off/slot)",
		sent[1] == "attack" and sent[2] == "skill" and sent[3] == "ult" and sent[4] == "dash"
			and sent[5] == "guard" and sent[6] == "guard_off" and sent[7] == "slot" and payloads[7] == 2,
		table.concat(sent, ","))
	check("U35c 가드 홀드 상태 추적", inputState.guarding() == false)
end

-- ======================================================================
-- V4: 순위표 · ⚙ 키 설정 · 입력 자동 감지 · 상단 안전 영역 · 피격 VFX · 다수 전투 과부하 방지
-- ======================================================================
local UIS = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
G.GUI_INSET = 36

-- U50: 순위표 — 상위 5 + 내 순위 줄, 24명이어도 행 수 고정. 넓은 화면은 펼치고 좁은 화면은 접는다
do
	G.SET_VIEWPORT(1280, 720)
	Hud.applyLayout(gui, Vector2.new(1280, 720), false)
	Hud.update(gui, state24)
	local pcShown = gui.boardPanel.Visible
	local extra = gui.boardRows[6]
	local boardRect = rectOf(gui.boardPanel)
	local m = gui.metrics
	check("U50 PC 1280x720: 순위표 펼침 · 5행 + 내 순위 줄(#17) · 높이 상한 이내",
		pcShown and extra.row.Visible and extra.rank.Text == "#17" and extra.name.Text == "YOU"
			and gui.boardRows[5].row.Visible and boardRect.h <= m.boardMaxH + 0.5,
		string.format("shown=%s h=%.0f max=%.0f", tostring(pcShown), boardRect and boardRect.h or -1, m.boardMaxH))
	check("U50b KO 칩 순위 요약 '#17 / 24'", gui.rankLabel.Text == "#17 / 24", gui.rankLabel.Text)
	local nameLabel = gui.boardRows[2].name
	local nameW = G.MEASURE_TEXT(nameLabel.Text, nameLabel.TextSize, 1e9)
	check("U50c 긴 닉네임은 크기를 줄이고 글자를 잘라 행 안에 맞춤(말줄임 없음 · 넘침 0)",
		nameLabel.TextTruncate == Enum.TextTruncate.None and nameLabel.Text ~= "SomeVeryLongPlayerName"
			and not string.find(nameLabel.Text, "…", 1, true) and nameW <= gui.boardNameW + 0.5,
		string.format("%s %.0f/%d", nameLabel.Text, nameW, gui.boardNameW))

	G.SET_VIEWPORT(360, 640)
	Hud.applyLayout(gui, Vector2.new(360, 640), true)
	Hud.update(gui, state24)
	check("U50d 360x640 폰: 순위표는 접고 KO 칩 요약만 남김(가림 방지)",
		gui.boardPanel.Visible == false and gui.rankLabel.Text == "#17 / 24", tostring(gui.boardPanel.Visible))

	-- 내가 상위 5위 안: 별도 내 순위 줄 없음
	local inTop = {
		mode = "ffa", count = 24, board = { { name = "Tester", ko = 9, streak = 0, isBot = false, isMe = true } },
		me = { alive = true, hp = 100, maxHp = 100, ultGauge = 0, ko = 9, streak = 0, rank = 1, slots = state24.me.slots, activeSlot = 1, skillCd = { 0, 0, 0 }, synergy = {} },
	}
	Hud.update(gui, inTop)
	check("U50e 내가 상위권이면 내 순위 줄 생략 · 행 1개", gui.boardRows[6].row.Visible == false and gui.boardRowsShown == 1,
		tostring(gui.boardRowsShown))
	Hud.update(gui, state24)
end

-- U51: 키 설정 로직(토큰) — 기본값 · 충돌 방지 · 예약 키 · 초기화
InputModule.resetDefaults()
local function key(id, slot)
	return InputModule.getKey(id, slot)
end
check("U51 기본 키맵: 공격 LMB/Z · 스킬 E · 궁 R · 가드 F/X · 대시 Q/C · 슬롯 1/2/3",
	key("attack", 1) == "MouseButton1" and key("attack", 2) == "Z" and key("skill", 1) == "E" and key("ult", 1) == "R"
		and key("guard", 1) == "F" and key("guard", 2) == "X" and key("dash", 1) == "Q" and key("dash", 2) == "C"
		and key("slot1", 1) == "One" and key("slot2", 1) == "Two" and key("slot3", 1) == "Three")
local caps = InputModule.keycapLabels()
check("U51b 키캡 라벨 기본값 LMB/E/R/F/Q/1/2/3",
	caps.attackButton == "LMB" and caps.skillButton == "E" and caps.ultButton == "R" and caps.guardButton == "F"
		and caps.dashButton == "Q" and caps.slot1 == "1" and caps.slot2 == "2" and caps.slot3 == "3")
local okC, reasonC, otherC = InputModule.setKey("skill", 1, "R")
local okR, reasonR = InputModule.setKey("skill", 1, "W")
local okE, reasonE = InputModule.setKey("attack", 1, "")
check("U51c 중복 키는 거부(어느 액션과 충돌인지 반환) · 이동키(W) 예약 · 1번 칸 비우기 불가",
	okC == false and reasonC == "conflict" and otherC == "ult" and key("skill", 1) == "E"
		and okR == false and reasonR == "reserved" and okE == false and reasonE == "empty")
local okG = InputModule.setKey("dash", 1, "G")
local okSame = InputModule.setKey("dash", 1, "G")
check("U51d 변경 성공 · 같은 칸에 같은 키 재지정 허용 · 이전 키(Q)는 다시 사용 가능",
	okG and okSame and key("dash", 1) == "G" and InputModule.findConflict("Q", "skill", 1) == nil
		and InputModule.keycapLabels().dashButton == "G")
InputModule.resetDefaults()
check("U51e 기본값 초기화", key("dash", 1) == "Q" and InputModule.keycapLabels().dashButton == "Q")

-- U52: 입력 디스패치 — 리바인드가 실제 키 입력에 즉시 반영된다
do
	local function clear()
		for i = #sent, 1, -1 do
			sent[i] = nil
			payloads[i] = nil
		end
	end
	local function keyEvent(name, processed)
		UIS.InputBegan:Fire({ UserInputType = Enum.UserInputType.Keyboard, KeyCode = Enum.KeyCode[name] }, processed or false)
	end
	local function keyUp(name)
		UIS.InputEnded:Fire({ UserInputType = Enum.UserInputType.Keyboard, KeyCode = Enum.KeyCode[name] })
	end
	GAME.step(0.3)
	clear()
	keyEvent("E")
	keyEvent("R")
	keyEvent("Q")
	keyEvent("Two")
	check("U52 기본키: E→skill · R→ult · Q→dash(이동 방향 전달) · 2→slot 2",
		sent[1] == "skill" and sent[2] == "ult" and sent[3] == "dash" and sent[4] == "slot" and payloads[4] == 2,
		table.concat(sent, ","))
	InputModule.setKey("skill", 1, "G")
	clear()
	keyEvent("E")
	keyEvent("G")
	check("U52b 스킬을 G 로 바꾸면 E 는 무시되고 G 가 skill 을 보냄", #sent == 1 and sent[1] == "skill", table.concat(sent, ","))
	clear()
	keyEvent("G", true)
	InputModule.setPaused(true)
	keyEvent("G")
	InputModule.setPaused(false)
	check("U52c GUI 가 먹은 입력(processed) · 설정 패널이 열린 동안(paused)에는 게임 키 무시", #sent == 0, table.concat(sent, ","))
	GAME.step(0.3)
	clear()
	UIS.InputBegan:Fire({ UserInputType = Enum.UserInputType.MouseButton1 }, false)
	keyEvent("F")
	keyUp("F")
	keyEvent("X")
	keyUp("X")
	check("U52d LMB→attack · F/X 가드 홀드(누르면 guard, 떼면 guard_off)",
		sent[1] == "attack" and sent[2] == "guard" and sent[3] == "guard_off" and sent[4] == "guard" and sent[5] == "guard_off",
		table.concat(sent, ","))
	InputModule.resetDefaults()
end

-- U53: ⚙ 패널 — 버튼으로 열기/닫기 · 칸 눌러 리바인드 · 충돌 거부 메시지 · 키캡 즉시 반영 · 초기화
do
	Hud.bindSettings(gui, InputModule)
	G.SET_VIEWPORT(1280, 720)
	Hud.applyLayout(gui, Vector2.new(1280, 720), false)
	gui.gearButton.Activated:Fire()
	local opened = gui.settingsPanel.Visible and InputModule.isPaused()
	local panelRect = rectOf(gui.settingsPanel)
	local viewRect = { x = 0, y = 36, w = 1280, h = 720 - 36 }
	gui.gearButton.Activated:Fire()
	check("U53 ⚙ 버튼으로 패널 열기(게임 키 일시정지)/닫기 · 패널이 화면 안", opened and inside(panelRect, viewRect)
		and gui.settingsPanel.Visible == false and not InputModule.isPaused())

	gui.gearButton.Activated:Fire()
	gui.keyButtons.dash[1].Activated:Fire()
	local waiting = InputModule.isCapturing() and gui.keyButtons.dash[1].Text == "키 입력…"
	UIS.InputBegan:Fire({ UserInputType = Enum.UserInputType.Keyboard, KeyCode = Enum.KeyCode.H }, false)
	check("U53b 대시 1번 칸 → H: 입력 대기 후 변경 · 버튼/PC 핫바 키캡 즉시 H",
		waiting and not InputModule.isCapturing() and gui.keyButtons.dash[1].Text == "H"
			and gui.dashButton.keycap:FindFirstChild("KeyText").Text == "H",
		gui.keyButtons.dash[1].Text)

	gui.keyButtons.skill[1].Activated:Fire()
	UIS.InputBegan:Fire({ UserInputType = Enum.UserInputType.Keyboard, KeyCode = Enum.KeyCode.R }, false)
	check("U53c 이미 궁극기가 쓰는 R 은 거부 · 스킬 키 E 유지 · 사유 메시지(궁극기)",
		key("skill", 1) == "E" and string.find(gui.settingsMsg.Text, "궁극기", 1, true) ~= nil, gui.settingsMsg.Text)

	gui.keyButtons.skill[2].Activated:Fire()
	UIS.InputBegan:Fire({ UserInputType = Enum.UserInputType.MouseButton3 }, true)
	local stillWaiting = InputModule.isCapturing()
	UIS.InputBegan:Fire({ UserInputType = Enum.UserInputType.MouseButton3 }, false)
	check("U53d 패널 위 마우스 클릭(processed)은 캡처 안 함 · 패널 밖 클릭은 MMB 로 지정",
		stillWaiting and key("skill", 2) == "MouseButton3" and gui.keyButtons.skill[2].Text == "MMB", gui.keyButtons.skill[2].Text)

	gui.keyButtons.ult[1].Activated:Fire()
	UIS.InputBegan:Fire({ UserInputType = Enum.UserInputType.Keyboard, KeyCode = Enum.KeyCode.Escape }, false)
	check("U53e Esc 는 변경 취소(기존 키 유지)", not InputModule.isCapturing() and key("ult", 1) == "R")

	gui.settingsReset.Activated:Fire()
	check("U53f 기본값 초기화 버튼: 키 · 키캡 · 버튼 문구 전부 복원",
		key("dash", 1) == "Q" and key("skill", 2) == "" and gui.dashButton.keycap:FindFirstChild("KeyText").Text == "Q"
			and gui.keyButtons.dash[1].Text == "Q" and gui.keyButtons.skill[2].Text == "—")
	gui.settingsClose.Activated:Fire()
	check("U53g 닫기 버튼 · 닫으면 일시정지 해제", gui.settingsPanel.Visible == false and not InputModule.isPaused())

	-- 작은 창/폰에서도 패널이 화면 안에 들어온다
	local okPanel = true
	for _, vp in ipairs({ { 360, 640, true }, { 844, 390, true }, { 800, 600, false }, { 480, 720, false } }) do
		G.SET_VIEWPORT(vp[1], vp[2])
		Hud.applyLayout(gui, Vector2.new(vp[1], vp[2]), vp[3])
		local r = rectOf(gui.settingsPanel)
		if not inside(r, { x = 0, y = 36, w = vp[1], h = vp[2] - 36 }) then
			okPanel = false
		end
	end
	check("U53h 설정 패널: 360x640 · 844x390 · 800x600 · 480x720 에서 화면 밖으로 안 나감", okPanel)
	check("U53i 설정 패널 ZIndex > 결과 배너 ZIndex(확대 롤 중에도 패널이 배너 위)", (gui.settingsPanel.ZIndex or 1) > (gui.banner.ZIndex or 1),
		string.format("panel=%s banner=%s", tostring(gui.settingsPanel.ZIndex), tostring(gui.banner.ZIndex)))
end

-- U54: PC/모바일 HUD 자동 감지(GetLastInputType) + 수동 전환
do
	local last = Enum.UserInputType.Keyboard
	UIS.GetLastInputType = function()
		return last
	end
	Hud.inputMode = "auto"
	G.SET_VIEWPORT(1280, 720)
	Hud.applyLayout(gui, Vector2.new(1280, 720))
	local keyboardState = gui.layoutName == "desktop" and gui.keycapsOn == true and gui.attackButton.keycap.Visible == true
	last = Enum.UserInputType.Touch
	local changedToTouch = Hud.refreshInputMode(gui)
	local touchState = gui.layoutName ~= "desktop" and gui.keycapsOn == false and gui.attackButton.keycap.Visible == false
	last = Enum.UserInputType.Gamepad1
	local keptOnGamepad = Hud.refreshInputMode(gui) == false and gui.layoutName ~= "desktop"
	last = Enum.UserInputType.MouseMovement
	local changedToPc = Hud.refreshInputMode(gui)
	local pcState = gui.layoutName == "desktop" and gui.keycapsOn == true and gui.attackButton.keycap.Visible == true
	check("U54 터치 노트북/작은 창: 키보드·마우스 → PC 핫바+키캡, 터치 → 모바일 버튼, 게임패드는 직전 유지, 마우스 → 즉시 복귀",
		keyboardState and changedToTouch and touchState and keptOnGamepad and changedToPc and pcState,
		string.format("kb=%s toTouch=%s touch=%s pad=%s toPc=%s pc=%s", tostring(keyboardState), tostring(changedToTouch),
			tostring(touchState), tostring(keptOnGamepad), tostring(changedToPc), tostring(pcState)))
	check("U54b 같은 입력이 이어지면 불필요한 재계산 없음", Hud.refreshInputMode(gui) == false)

	-- 수동 전환(⚙ 패널): 자동 → PC 고정 → 모바일 고정 → 자동
	last = Enum.UserInputType.Keyboard
	gui.settingsMode.Activated:Fire() -- auto → pc
	local pcMode = Hud.inputMode == "pc" and gui.layoutName == "desktop"
	last = Enum.UserInputType.Touch
	Hud.refreshInputMode(gui)
	local pcLocked = gui.layoutName == "desktop"
	gui.settingsMode.Activated:Fire() -- pc → touch
	local touchMode = Hud.inputMode == "touch" and gui.layoutName ~= "desktop" and gui.keycapsOn == false
	gui.settingsMode.Activated:Fire() -- touch → auto (마지막 입력이 터치라 모바일)
	local autoAgain = Hud.inputMode == "auto" and gui.layoutName ~= "desktop"
	check("U54c 수동 토글: 자동→PC 고정(터치 입력에도 유지)→모바일 고정→자동", pcMode and pcLocked and touchMode and autoAgain,
		string.format("%s %s %s %s", tostring(pcMode), tostring(pcLocked), tostring(touchMode), tostring(autoAgain)))
	check("U54d 모드 버튼 문구가 현재 상태를 보여 줌", string.find(gui.settingsMode.Text, "자동", 1, true) ~= nil, gui.settingsMode.Text)

	-- 터치스크린 노트북: TouchEnabled=true 여도 키보드가 있고 마지막 입력이 마우스면 PC
	UIS.GetLastInputType = nil
	Hud.inputMode = "auto"
	last = Enum.UserInputType.MouseMovement
	UIS.GetLastInputType = function()
		return last
	end
	UIS.TouchEnabled, UIS.KeyboardEnabled = true, true
	Hud.applyLayout(gui, Vector2.new(1280, 720))
	check("U54e 터치스크린 노트북(TouchEnabled+키보드)에서 마우스를 쓰면 PC 핫바", gui.layoutName == "desktop" and gui.keycapsOn == true,
		gui.layoutName)
	UIS.GetLastInputType = nil
	UIS.TouchEnabled, UIS.KeyboardEnabled = nil, nil
	Hud.inputMode = "auto"
	Hud.refreshKeys(gui)
end

-- U55: ROLL 타이머 상단 안전 영역 — GetGuiInset 보다 상단바가 크면 그만큼 더 내린다
do
	G.GUI_INSET = 36
	G.SET_VIEWPORT(1280, 720)
	GuiService.TopbarInset = { Max = Vector2.new(0, 58) }
	Hud.applyLayout(gui, Vector2.new(1280, 720), false)
	local roll = rectOf(gui.rollTimer)
	local slot = rectOf(gui.slotBar)
	check("U55 ROLL 타이머가 상단바(58px) 아래에서 시작 · 슬롯 바와 안 겹침", roll.y >= 58 and roll.y + roll.h <= slot.y,
		string.format("roll.y=%.0f bottom=%.0f slot.y=%.0f", roll.y, roll.y + roll.h, slot.y))
	GuiService.TopbarInset = nil
	Hud.applyLayout(gui, Vector2.new(1280, 720), false)
	local rollNormal = rectOf(gui.rollTimer)
	check("U55b 상단바 정보가 없으면 기본 여백(최소 10px) 아래에서 시작", rollNormal.y - 36 >= 10, string.format("%.0f", rollNormal.y - 36))
end

-- U56: 피격 VFX 다듬기(작게·0.15초) + 다수 동시 전투 과부하 방지
if fxInst then
	local origin = Vector3.new(0, 3, 0)
	-- 앞선 테스트(U34d)의 잔여 파편(수명 3.5초)을 먼저 비운다
	local function flush()
		for _ = 1, 100 do
			fxInst.step(0.05)
		end
	end
	flush()
	fxInst.flare(origin, Color3.fromRGB(255, 220, 90), Config.Fx.HitFlareScale.light, Config.Fx.HitFlareLife)
	fxInst.step(0.16)
	check("U56 피격 플레어는 0.16초 안에 전부 소멸(수명 0.15초)", fxInst.liveParts() == 0, tostring(fxInst.liveParts()))
	local maxHalo = Config.Fx.HitFlareScale.ult
	check("U56b 피격 플레어 크기: light 1.3 / heavy 1.9 / ult 3.0 스터드 이하(이전 3.5/5.1/7.2)",
		Config.Fx.HitFlareScale.light <= 1.3 and Config.Fx.HitFlareScale.heavy <= 1.9 and maxHalo <= 3.0
			and Config.Fx.HitFlareLife <= 0.15)

	-- 가까운(내가 관여 안 한) 교전은 연출, 먼 교전(>80 스터드)은 파트·숫자 생략
	GAME.step(1.0)
	flush()
	local dmgFolder = workspace:FindFirstChild("SB_Damage")
	local function dmgCount()
		return dmgFolder and #dmgFolder:GetChildren() or 0
	end
	local d0 = dmgCount()
	fxInst.handle({ kind = "hit", tier = "light", attacker = "P:900", victim = "P:901", position = { 0, 3, 0 }, amount = 12 })
	local nearParts, nearDmg = fxInst.liveParts(), dmgCount() - d0
	GAME.step(1.0)
	flush()
	local d1 = dmgCount()
	fxInst.handle({ kind = "hit", tier = "ult", attacker = "P:900", victim = "P:901", position = { 400, 3, 0 }, amount = 40 })
	local farParts, farDmg = fxInst.liveParts(), dmgCount() - d1
	check("U56c 가까운 타인의 교전은 VFX·숫자 표시, 먼 교전(400 스터드)은 파트 0 · 숫자 0",
		nearParts > 0 and nearDmg == 1 and farParts == 0 and farDmg == 0,
		string.format("near=%d/%d far=%d/%d", nearParts, nearDmg, farParts, farDmg))

	-- 동시 표시 상한
	GAME.step(1.0)
	local d2 = dmgCount()
	for _ = 1, Config.Fx.DamageNumberCap + 12 do
		fxInst.damageNumber(origin, 10, false, "light")
	end
	local burst = dmgCount() - d2
	check("U56d 데미지 숫자 동시 표시 상한 " .. Config.Fx.DamageNumberCap, burst == Config.Fx.DamageNumberCap, tostring(burst))
	GAME.step(1.0)
end

-- U57: 비-hit 이벤트의 원거리 VFX 컷(swing/skill_cast/block/perfect/guard_break/dash/skill_fx/blast/ko)
if fxInst then
	local function flush()
		for _ = 1, 100 do
			fxInst.step(0.05)
		end
	end
	flush()
	local far, near = { 400, 3, 0 }, { 0, 3, 0 }
	local events = {
		{ kind = "swing", kitId = "elastic_brawler", id = "P:900", position = far, direction = { 0, 0, 1 }, finisher = true },
		{ kind = "skill_cast", kitId = "nitro_striker", id = "P:900", position = far, windup = 0.4 },
		{ kind = "block", attacker = "P:900", victim = "P:901", position = far },
		{ kind = "perfect", attacker = "P:900", victim = "P:901", position = far, direction = { 0, 0, 1 } },
		{ kind = "guard_break", victim = "P:901", position = far },
		{ kind = "dash", id = "P:900", position = far, direction = { 0, 0, 1 } },
		{ kind = "skill_fx", kitId = "nitro_striker", id = "P:900", position = far, direction = { 0, 0, 1 }, length = 12 },
		{ kind = "blast", kitId = "nitro_striker", position = far, radius = 10 },
		{ kind = "ko", victim = "P:901", position = far },
	}
	local leaked, noEvent = {}, true
	for _, ev in ipairs(events) do
		local ok = pcall(fxInst.handle, ev)
		noEvent = noEvent and ok
		if fxInst.liveParts() > 0 then
			table.insert(leaked, ev.kind)
		end
		flush()
	end
	check("U57 비-hit 9종: 먼 교전(400 스터드)은 파티클 0 · 예외 없음", #leaked == 0 and noEvent, table.concat(leaked, ","))
	local shown = 0
	for _, ev in ipairs(events) do
		ev.position = near
		pcall(fxInst.handle, ev)
		if fxInst.liveParts() > 0 then
			shown = shown + 1
		end
		flush()
	end
	check("U57b 같은 9종이 가까우면 정상 연출(최소 7종 파티클)", shown >= 7, tostring(shown))
	-- 내가 관여한 교전은 멀어도 연출 유지
	G.SET_LOCAL_PLAYER(player)
	local selfFx = Fx.new(gui)
	local selfId = selfFx.localId
	if selfId then
		local fxInst = selfFx
		local function flush()
			for _ = 1, 100 do
				fxInst.step(0.05)
			end
		end
		fxInst.handle({ kind = "block", attacker = selfId, victim = "P:901", position = far })
		check("U57c 내가 관여한 먼 교전은 VFX 유지", fxInst.liveParts() > 0)
		flush()
		fxInst.handle({ kind = "ko", killer = selfId, victim = "P:901", position = far })
		check("U57e 내가 킬한 먼 ko(절벽 낙하 등)도 VFX 유지", fxInst.liveParts() > 0)
		flush()
	end
	-- 상한에서도 내 타격 숫자는 버리지 않는다
	GAME.step(1.0)
	local folder = workspace:FindFirstChild("SB_Damage")
	local before = #folder:GetChildren()
	for _ = 1, Config.Fx.DamageNumberCap do
		fxInst.damageNumber(near and Vector3.new(0, 3, 0), 10, false, "light")
	end
	fxInst.damageNumber(Vector3.new(0, 3, 0), 10, false, "light")
	local droppedOther = #folder:GetChildren() - before == Config.Fx.DamageNumberCap
	fxInst.damageNumber(Vector3.new(0, 3, 0), 33, true, "heavy")
	check("U57d 숫자 상한(10) 도달 시 남의 숫자는 드롭, 내 타격 숫자는 우선 표시",
		droppedOther and #folder:GetChildren() - before == Config.Fx.DamageNumberCap + 1)
	GAME.step(1.0)
end

-- U58: 키 설정 edge case
do
	InputModule.resetDefaults()
	check("U58 긴 키 이름은 6자로 줄여 키캡 폭 상한(58px) 이내",
		#InputModule.keyLabel("KeypadMultiply") <= 6 and #InputModule.keyLabel("LeftShift") <= 6)
	InputModule.setKey("dash", 1, "RightControl")
	Hud.refreshKeys(gui)
	local capW = gui.dashButton.keycap.Size.X.Offset
	check("U58b 긴 키 라벨에도 키캡 폭 28~58", capW >= 28 and capW <= 58, tostring(capW))
	InputModule.resetDefaults()
	check("U58c 설정 패널 Active=true(배경 클릭 흡수)", gui.settingsPanel.Active == true)
	-- 패널이 열린 동안 HUD 버튼 클릭은 서버로 가지 않는다
	for i = #sent, 1, -1 do
		sent[i] = nil
	end
	Hud.toggleSettings(gui, true)
	gui.attackButton.button.InputBegan:Fire({ UserInputType = Enum.UserInputType.MouseButton1 })
	gui.slotBtn1.InputBegan:Fire({ UserInputType = Enum.UserInputType.MouseButton1 })
	local blocked = #sent == 0
	Hud.toggleSettings(gui, false)
	GAME.step(0.3)
	gui.attackButton.button.InputBegan:Fire({ UserInputType = Enum.UserInputType.MouseButton1 })
	check("U58d 패널 열림 중 HUD 버튼 차단 · 닫으면 다시 동작", blocked and sent[1] == "attack", table.concat(sent, ","))
	-- 같은 칸 재지정/2번 칸 비우기/충돌 해소 후 재사용
	InputModule.setKey("attack", 2, "")
	local ok2 = InputModule.setKey("skill", 1, "Z")
	check("U58e 비운 키는 다른 액션이 바로 사용 가능 · 비운 칸 라벨 '—'",
		ok2 and InputModule.keyLabel(InputModule.getKey("attack", 2)) == "—")
	InputModule.resetDefaults()
	-- 모드 전환 시 설정 버튼 문구 갱신
	UIS.GetLastInputType = function()
		return Enum.UserInputType.Touch
	end
	Hud.inputMode = "auto"
	G.SET_VIEWPORT(1280, 720)
	Hud.applyLayout(gui, Vector2.new(1280, 720), false)
	Hud.refreshInputMode(gui)
	local touchText = gui.settingsMode.Text
	UIS.GetLastInputType = function()
		return Enum.UserInputType.MouseMovement
	end
	Hud.refreshInputMode(gui)
	check("U58f 자동 감지가 바뀌면 모드 버튼 문구(지금 모바일→PC)도 갱신",
		string.find(touchText, "모바일", 1, true) ~= nil and string.find(gui.settingsMode.Text, "PC", 1, true) ~= nil,
		touchText .. " / " .. gui.settingsMode.Text)
	UIS.GetLastInputType = nil
end

-- V: Step 1.5 전투 연출(임팩트 프레임 · 카메라 펀치 · 가드/기동/피니셔) --------------------
;(function()
	G.SET_LOCAL_PLAYER(player)
	local Lighting = game:GetService("Lighting")
	local function countNamed(parent, name)
		local n = 0
		for _, child in ipairs(parent:GetChildren()) do
			if child.Name == name then
				n = n + 1
			end
		end
		return n
	end
	local f = Fx.new(gui)
	local me = f.localId
	local near, far = { 0, 3, 0 }, { 400, 3, 0 }
	local function run(seconds)
		local n = math.ceil(seconds / 0.05)
		for _ = 1, n do
			GAME.step(0.05)
			f.step(0.05)
		end
	end
	local function drain()
		run(5)
	end
	drain()
	local cap = Config.Fx.FlashCap + Config.Fx.SparkCap + Config.Fx.DustCap + Config.Fx.MaxDebrisParts

	-- V1: 임팩트 프레임: 발동 → Lighting 에 ColorCorrection 1개 + UI 표시 → ImpactFrameHold 뒤 둘 다 제거 · 쿨다운
	local fired = f.impactFrame()
	local ccDuring = countNamed(Lighting, "SB_ImpactCC")
	local uiDuring = f.impactGui.Visible
	local again = f.impactFrame()
	run(Config.Fx.ImpactFrameHold + 0.1)
	check("V1 임팩트 프레임: 발동 시 ColorCorrection 1 + UI 표시, 진행 중 재발동 거부, 0.066초 뒤 둘 다 제거",
		fired == true and ccDuring == 1 and uiDuring == true and again == false and countNamed(Lighting, "SB_ImpactCC") == 0
			and f.impactGui.Visible == false and f.impactActive() == false,
		string.format("fired=%s cc=%d ui=%s again=%s", tostring(fired), ccDuring, tostring(uiDuring), tostring(again)))
	local cooled = f.impactFrame()
	run(Config.Fx.ImpactFrameCooldown + 0.1)
	local afterCool = f.impactFrame()
	run(Config.Fx.ImpactFrameHold + 0.1)
	check("V1b 쿨다운(1초) 안 재발동 거부 · 지나면 허용", cooled == false and afterCool == true)

	-- V1c: 20회 연속 발동 후 Lighting/HUD 잔여 0
	for _ = 1, 20 do
		run(Config.Fx.ImpactFrameCooldown + 0.05)
		f.impactFrame()
		run(Config.Fx.ImpactFrameHold + 0.05)
	end
	check("V1c 임팩트 프레임 20회 연속: ColorCorrection 잔여 0 · UI 숨김", countNamed(Lighting, "SB_ImpactCC") == 0
		and f.impactGui.Visible == false and f.stats.impactFrames >= 22, tostring(f.stats.impactFrames))

	-- V2: 방향성 카메라 펀치: 더 센 펀치가 이기고, 시간이 지나면 0 으로 돌아온다(모형 카메라는 매 프레임 재설정되지 않으므로 예외 없음만 본다)
	local punchesBefore = f.stats.punches
	local okPunch = pcall(function()
		f.punch(Vector3.new(0, 0, 1) * 0.5)
		f.punch(Vector3.new(0, 0, 1) * 0.2)
		f.punch(Vector3.new(0, 0, 1) * 1.4)
		run(1.0)
	end)
	check("V2 방향성 카메라 펀치: 약한 것은 무시(합산 금지) · 예외 없음", okPunch and f.stats.punches == punchesBefore + 2, tostring(f.stats.punches - punchesBefore))

	-- V3: 가드 브레이크 8조각 큐브: 큐브 1 + 파편 8, 같은 위치 20번 연타해도 상한 이하, 시간이 지나면 0
	local v = Vector3.new(0, 3, 0)
	f.shatterCube(v, Color3.fromRGB(150, 205, 255), 8)
	local shards = f.liveParts()
	for _ = 1, 20 do
		f.shatterCube(v, Color3.fromRGB(150, 205, 255), 8)
	end
	local capped = f.liveParts()
	drain()
	check("V3 shatterCube: 파편 8 + 큐브 1 = 9파트 · 20연타해도 풀 상한 이하 · 소멸", shards == 9 and capped <= cap and f.liveParts() == 0,
		string.format("first=%d capped=%d after=%d", shards, capped, f.liveParts()))
	f.shatterCube(v, Color3.fromRGB(150, 205, 255), 30)
	check("V3b 조각 수를 30으로 요청해도 8조각(옥탄트)으로 제한", f.liveParts() == 9, tostring(f.liveParts()))
	drain()

	-- V4: 가드 충격파 / 잔상 / 다운슬램 / 벽 균열 / 피니셔 / 각성 오라가 상한 안에서 생성·소멸
	local order = {
		function() f.guardShock(v, Vector3.new(0, 0, 1)) end,
		function() f.ghosts(v, Vector3.new(0, 0, 1), Color3.fromRGB(140, 215, 255)) end,
		function() f.slam(v - Vector3.new(0, 2.8, 0), Color3.fromRGB(255, 130, 40)) end,
		function() f.wallPin(Vector3.new(-Config.Arena.FfaRadius + 4, 3, 0), Color3.fromRGB(255, 130, 40), true) end,
		function() f.finisherGrab(v, Vector3.new(0, 0, 1), Color3.fromRGB(255, 130, 40), true) end,
		function() f.awakenAura(v, Color3.fromRGB(255, 200, 60)) end,
	}
	local names = { "guardShock", "ghosts", "slam", "wallPin", "finisherGrab", "awakenAura" }
	local allOk, emptyNames = true, {}
	for i, fn in ipairs(order) do
		local ok = pcall(fn)
		allOk = allOk and ok
		if f.liveParts() == 0 then
			table.insert(emptyNames, names[i])
		end
		drain()
		if f.liveParts() ~= 0 then
			allOk = false
		end
		f.stats.finishers = f.stats.finishers
	end
	check("V4 가드 충격파·잔상·다운슬램·벽 균열·피니셔·각성 오라: 예외 없이 파트 생성 후 전부 소멸", allOk and #emptyNames == 0, table.concat(emptyNames, ","))
	check("V4b 잔상은 3장 × 2파트(몸통+머리) = 6파트(FlashCap 20 이내)", (function()
		f.ghosts(v, Vector3.new(0, 0, 1), Color3.fromRGB(255, 255, 255))
		local n = f.liveParts()
		drain()
		return n == 2 * Config.Fx.GhostCount
	end)())
	local slamA = f.slam(Vector3.new(0, 0.2, 0), Color3.fromRGB(255, 130, 40))
	local slamB = f.slam(Vector3.new(1, 0.2, 0), Color3.fromRGB(255, 130, 40))
	run(Config.Fx.SlamThrottle + 0.1)
	local slamC = f.slam(Vector3.new(1, 0.2, 0), Color3.fromRGB(255, 130, 40))
	drain()
	check("V4c 다운슬램은 같은 자리 0.35초 안 재발동 거부 · 지나면 허용", slamA == true and slamB == false and slamC == true)
	local pinOk = f.wallPin(Vector3.new(0, 3, 0), Color3.fromRGB(255, 255, 255), false)
	check("V4d 광장 한가운데는 벽이 없어 wallPin 연출 생략", pinOk == false)

	-- V5: 파티클 상한: 16~24인 난전 동시 폭주(40명분 이벤트) 후에도 풀 상한 이하
	local peak = 0
	for i = 1, 40 do
		f.handle({ kind = "hit", tier = "heavy", hitIndex = 4, down = true, wallPin = (i % 2 == 0), grab = (i % 3 == 0), kitId = "nitro_striker",
			attacker = "P:900", victim = "P:901", position = near, direction = { 0, 0, 1 }, amount = 10, v = 2 })
		f.handle({ kind = "guard_break", attacker = "P:900", victim = "P:901", position = near, direction = { 0, 0, 1 } })
		f.handle({ kind = "block", attacker = "P:900", victim = "P:901", position = near, direction = { 0, 0, 1 } })
		f.handle({ kind = "dash", id = "P:900", position = near, direction = { 0, 0, 1 }, wake = true, ghost = true })
		peak = math.max(peak, f.liveParts())
	end
	drain()
	check("V5 4타 다운/가드 브레이크/가드/기상 대시 160건 폭주: 파트 합계 상한(FlashCap+SparkCap+DustCap+MaxDebris) 이하 · 전부 소멸",
		peak <= cap and f.liveParts() == 0 and f.stats.debrisPeak <= Config.Fx.MaxDebrisParts,
		string.format("peak=%d cap=%d debrisPeak=%d", peak, cap, f.stats.debrisPeak))

	-- V6: FarVfxCut: 내가 관여하지 않은 먼 교전은 새 연출도 파트 0, 가까우면 연출
	local farKinds = {
		{ kind = "hit", tier = "heavy", hitIndex = 4, down = true, wallPin = true, grab = true, kitId = "nitro_striker", attacker = "P:900", victim = "P:901", position = far, direction = { 0, 0, 1 } },
		{ kind = "block", attacker = "P:900", victim = "P:901", position = far, direction = { 0, 0, 1 } },
		{ kind = "guard_break", attacker = "P:900", victim = "P:901", position = far, direction = { 0, 0, 1 } },
		{ kind = "dash", id = "P:900", position = far, direction = { 0, 0, 1 }, wake = true, ghost = true },
		{ kind = "awaken", id = "P:900", kitId = "thunder_flash", position = far },
	}
	local leaks = {}
	for _, ev in ipairs(farKinds) do
		pcall(f.handle, ev)
		if f.liveParts() > 0 then
			table.insert(leaks, ev.kind)
		end
		drain()
	end
	local nearShown = 0
	for _, ev in ipairs(farKinds) do
		ev.position = near
		pcall(f.handle, ev)
		if f.liveParts() > 0 then
			nearShown = nearShown + 1
		end
		drain()
	end
	check("V6 FarVfxCut: 먼 교전(400스터드) 신규 연출 5종 파트 0 · 같은 5종이 가까우면 모두 연출", #leaks == 0 and nearShown == 5,
		table.concat(leaks, ",") .. " near=" .. nearShown)

	-- V7: 임팩트 프레임은 "내가 관여한" 4타/가드 브레이크에서만, 남의 교전에서는 터지지 않는다
	drain()
	run(Config.Fx.ImpactFrameCooldown + 0.1)
	local before = f.stats.impactFrames
	f.handle({ kind = "hit", tier = "heavy", hitIndex = 4, down = true, attacker = "P:900", victim = "P:901", position = near, direction = { 0, 0, 1 } })
	f.handle({ kind = "guard_break", attacker = "P:900", victim = "P:901", position = near, direction = { 0, 0, 1 } })
	local others = f.stats.impactFrames - before
	f.handle({ kind = "hit", tier = "light", hitIndex = 2, attacker = me, victim = "P:901", position = near, direction = { 0, 0, 1 } })
	local light = f.stats.impactFrames - before
	f.handle({ kind = "hit", tier = "heavy", hitIndex = 4, down = true, attacker = me, victim = "P:901", position = near, direction = { 0, 0, 1 } })
	local mine = f.stats.impactFrames - before
	run(Config.Fx.ImpactFrameHold + 0.1)
	run(Config.Fx.ImpactFrameCooldown + 0.1)
	f.handle({ kind = "guard_break", attacker = "P:900", victim = me, position = near, direction = { 0, 0, 1 } })
	local gbreak = f.stats.impactFrames - before
	run(Config.Fx.ImpactFrameHold + 0.1)
	check("V7 임팩트 프레임: 남의 4타/가드 브레이크 0 · 내 1~3타 0 · 내 4타 1 · 내가 가드 브레이크 당하면 1 더",
		others == 0 and light == 0 and mine == 1 and gbreak == 2, string.format("%d/%d/%d/%d", others, light, mine, gbreak))
	drain()

	-- V8: 컷씬 슬로모션 배율: 느려지면 파트가 늦게 사라지고, 1 로 돌리면 정상
	f.setTimeScale(0.25)
	f.ring(v, Color3.fromRGB(255, 255, 255), 6)
	run(0.45)
	local aliveSlow = f.liveParts()
	f.setTimeScale(1)
	run(0.6)
	check("V8 setTimeScale(0.25): 0.45초 링(수명 0.45)이 슬로모션에서는 살아 있고 1 로 복귀하면 소멸",
		aliveSlow >= 1 and f.liveParts() == 0 and f.timeScale() == 1, tostring(aliveSlow))
	drain()
end)()

-- C: 궁 컷씬 TSB 문법(암전 · 레터박스 · 어둡게 · 타이포 · 슬로모션 · 임팩트 · 복귀) ---------------
;(function()
	G.SET_LOCAL_PLAYER(player)
	registerModule("Cutscene", "src/StarterPlayer/StarterPlayerScripts/Controllers/Cutscene.lua", Controllers)
	local okCs, Cutscene = pcall(require, Controllers.Cutscene)
	check("C0 Cutscene 모듈 require", okCs, tostring(Cutscene))
	if not okCs then
		return
	end
	local Lighting = game:GetService("Lighting")
	local camera = workspace.CurrentCamera
	local CUT = Config.Fx.Cut
	local function countNamed(parent, name)
		local n = 0
		for _, child in ipairs(parent:GetChildren()) do
			if child.Name == name then
				n = n + 1
			end
		end
		return n
	end
	local f = Fx.new(gui)
	local me = f.localId
	local cs = Cutscene.new(player.PlayerGui, f)
	local function tick(dt)
		GAME.step(dt)
		f.step(dt)
		cs.step(dt)
	end
	local function run(seconds)
		for _ = 1, math.ceil(seconds / 0.05) do
			tick(0.05)
		end
	end
	local function clean()
		return countNamed(Lighting, "SB_CutsceneGrade") == 0 and cs.top.Visible == false and cs.bottom.Visible == false
			and cs.title.Visible == false and cs.blackout.Visible == false and f.timeScale() == 1 and not cs.isActive()
	end
	local ult = KitTable.get("elastic_brawler").ult
	local function payload(caster, victim, kitId)
		local kit = KitTable.get(kitId or "elastic_brawler")
		return {
			kitId = kit.id, casterId = caster, victimId = victim,
			origin = { 0, 3, 0 }, look = { 0, 0, 1 }, victimPos = { 0, 3, 8 },
			duration = kit.ult.duration, impactTime = kit.ult.impactTime, beats = kit.ult.beats,
		}
	end

	-- C1: 진입 직후: 카메라 Scriptable · 레터박스 · 암전 · 어둡게(색보정 1개)
	local framesBefore = f.stats.impactFrames
	cs.play(payload(me, "P:901"))
	local entered = camera.CameraType == "Enum.CameraType.Scriptable" and cs.top.Visible and cs.bottom.Visible
		and cs.blackout.Visible and cs.blackout.BackgroundTransparency == 0 and countNamed(Lighting, "SB_CutsceneGrade") == 1
	check("C1 시전자 진입: 카메라 Scriptable · 레터박스 · 암전 컷 · 배경 어둡게(ColorCorrection 1개)", entered)

	-- C2: 암전이 걷히고(0.12초) 비트2(0.6초)에서 궁 이름 타이포가 찍힌다
	run(CUT.BlackoutTime + 0.1)
	local blackoutGone = cs.blackout.BackgroundTransparency == 1
	local titleBefore = cs.title.Visible
	run(ult.beats[1] - CUT.BlackoutTime - 0.1 + 0.1)
	check("C2 암전은 0.12초 뒤 걷히고 · 궁 이름 타이포는 비트2 에서 켜진다(COLOSSAL BARRAGE · 키트색)",
		blackoutGone and titleBefore == false and cs.title.Visible and cs.title.Text == ult.name
			and cs.title.TextColor3 == KitTable.get("elastic_brawler").color, cs.title.Text)

	-- C3: 슬로모션 줌: 임팩트 직전 0.34초 동안만 월드 시간 배율 0.3 · 임팩트 뒤 1
	run(ult.impactTime - CUT.SlowWindow + 0.1 - (ult.beats[1] + 0.1))
	local slowed = f.timeScale() == CUT.SlowScale
	run(CUT.SlowWindow)
	local afterImpact = f.timeScale()
	check("C3 슬로모션: 임팩트 직전 timeScale=0.3 · 임팩트 이후 1 로 복귀", slowed and afterImpact == 1,
		string.format("slow=%s after=%s", tostring(slowed), tostring(afterImpact)))
	check("C3b 임팩트 순간 임팩트 프레임(내가 시전자) 발동", f.stats.impactFrames == framesBefore + 1, tostring(f.stats.impactFrames - framesBefore))
	run(Config.Fx.ImpactFrameHold + 0.1)

	-- C4: 정상 종료: 카메라는 곧바로 끊기지 않고 ReturnBlend 동안 보간 → restore() 1회 → Custom
	local restoresBefore = cs.restores
	run(ult.duration - ult.impactTime - CUT.SlowWindow + 0.1)
	local returningNow = cs.isReturning()
	local stillScripted = camera.CameraType == "Enum.CameraType.Scriptable"
	run(CUT.ReturnBlend + 0.2)
	check("C4 정상 종료: 복귀 보간 중에는 Scriptable 유지 → ReturnBlend 후 restore() 1회 · Custom · 모든 화면 효과 정리",
		returningNow and stillScripted and cs.restores == restoresBefore + 1 and camera.CameraType == "Enum.CameraType.Custom" and clean(),
		string.format("returning=%s scripted=%s restores=%d", tostring(returningNow), tostring(stillScripted), cs.restores - restoresBefore))

	-- C4b: 복귀 시선 보간: 시작/목표 시선이 정반대여도(영벡터 보간) NaN/영벡터가 나오지 않는다
	;(function()
		local fromLook, toLook = Vector3.new(0, 0, 1), Vector3.new(0, 0, -1)
		local worst, nils = math.huge, 0
		for step = 0, 20 do
			local dir = Cutscene.blendLook(fromLook, toLook, step / 20)
			if dir == nil or dir.X ~= dir.X or dir.Y ~= dir.Y or dir.Z ~= dir.Z then
				nils = nils + 1
			else
				worst = math.min(worst, dir.Magnitude)
			end
		end
		local nanDir = Cutscene.blendLook(Vector3.new(0 / 0, 0, 1), toLook, 0.5)
		local normal = Cutscene.blendLook(Vector3.new(0, 0, 1), Vector3.new(1, 0, 0), 0.5)
		check("C4b 복귀 시선 보간: 정반대 시선 전 구간 영벡터/NaN 없음(단위벡터) · NaN 입력은 nil · 일반 보간은 정상",
			nils == 0 and worst > 0.99 and nanDir == nil and normal ~= nil and normal.X > 0.5 and normal.Z > 0.5,
			string.format("nils=%d worst=%s", nils, tostring(worst)))
	end)()

	-- C5: 중단(abort)·서버 abort 신호: 즉시 복원
	cs.play(payload(me, "P:901"))
	run(0.9)
	cs.abort()
	check("C5 abort(): 즉시 Custom · 레터박스/타이포/어둡게/슬로모션 전부 정리", camera.CameraType == "Enum.CameraType.Custom" and clean())
	cs.play(payload(me, "P:901"))
	run(0.5)
	cs.play({ abort = true, casterId = me, victimId = "P:901" })
	check("C5b 서버 abort 페이로드(시전자 사망): 즉시 복원", camera.CameraType == "Enum.CameraType.Custom" and clean())

	-- C6: 타임아웃: step 이 멈춰도(프레임 없음) duration+0.5초에 task 가 복원
	cs.play(payload(me, "P:901"))
	local restoresT = cs.restores
	GAME.step(ult.duration + 0.6)
	check("C6 타임아웃: 프레임이 멈춘 채 duration+0.5초 경과 → restore() 로 즉시 복원", cs.restores == restoresT + 1
		and camera.CameraType == "Enum.CameraType.Custom" and clean())

	-- C7: 구경꾼(관여 안 함)은 카메라·색보정·레터박스·타이포·시간 배율 모두 건드리지 않는다
	camera.CameraType = "Enum.CameraType.Custom"
	cs.play(payload("P:900", "P:901"))
	run(ult.impactTime - 0.1)
	local bystanderClean = camera.CameraType == "Enum.CameraType.Custom" and countNamed(Lighting, "SB_CutsceneGrade") == 0
		and cs.top.Visible == false and cs.title.Visible == false and cs.blackout.Visible == false and f.timeScale() == 1
	run(ult.duration)
	check("C7 구경꾼 컷씬: 카메라/색보정/레터박스/타이포/암전/슬로모션 전부 무변화", bystanderClean and clean())

	-- C8: 5키트 + SHOTS 가 없는 신규 키트(Step 2) 모두 같은 문법으로 재생·복구
	local allKits = { "elastic_brawler", "nitro_striker", "thunder_flash", "saw_fiend", "infinite_void" }
	local fake = {}
	for k, v in pairs(KitTable.get("thunder_flash")) do
		fake[k] = v
	end
	fake.id = "unit_test_kit"
	KitTable.Kits.unit_test_kit = fake
	table.insert(allKits, "unit_test_kit")
	local kitsOk, kitDetail = true, ""
	for _, kitId in ipairs(allKits) do
		local kit = KitTable.get(kitId)
		cs.play(payload(me, "P:901", kitId))
		run(0.5)
		local scripted = camera.CameraType == "Enum.CameraType.Scriptable" and countNamed(Lighting, "SB_CutsceneGrade") == 1
		run(kit.ult.duration + CUT.ReturnBlend + 0.5)
		if not (scripted and clean() and camera.CameraType == "Enum.CameraType.Custom") then
			kitsOk = false
			kitDetail = kitDetail .. kitId .. " "
		end
	end
	KitTable.Kits.unit_test_kit = nil
	check("C8 5키트 + 연출 데이터가 없는 신규 키트: 모두 카메라 잡고 → 끝나면 전부 복구", kitsOk, kitDetail)

	-- C9: 20회 연속(재생→중간 abort) 후 Lighting 잔여 0
	for _ = 1, 20 do
		cs.play(payload(me, "P:901"))
		run(0.3)
		cs.abort()
	end
	check("C9 컷씬 20회 연속 시작·중단: ColorCorrection 잔여 0 · 카메라 Custom · 시간 배율 1", clean() and camera.CameraType == "Enum.CameraType.Custom")

	-- C10: 새 컷씬이 복귀 보간 중에 시작돼도 이전 보간이 새 컷씬을 덮어쓰지 않는다
	cs.play(payload(me, "P:901"))
	run(ult.duration + 0.02)
	local midReturn = cs.isReturning()
	cs.play(payload(me, "P:901", "nitro_striker"))
	local replaced = cs.isReturning() == false and cs.isActive()
	run(0.4)
	cs.abort()
	check("C10 복귀 보간 중 새 컷씬 시작: 보간 해제 · 새 컷씬이 카메라 유지 · 이후 정상 복구", midReturn and replaced and clean())
end)()

-- A: 각성(버서크) 스킬바 4칸 교체 ---------------------------------------------------------------
;(function()
	G.SET_VIEWPORT(390, 844)
	Hud.applyLayout(gui, Vector2.new(390, 844), true)
	local keys = { "attackButton", "skillButton", "guardButton", "dashButton" }
	local function rects()
		local out = {}
		for _, key in ipairs(keys) do
			local r = G.UI_RECT(gui[key].button)
			table.insert(out, string.format("%.0f,%.0f,%.0f,%.0f", r.x, r.y, r.w, r.h))
		end
		return table.concat(out, "|")
	end
	local function stateWith(awaken, kitId)
		return {
			mode = "ffa", rollIn = 20,
			me = {
				alive = true, hp = 80, maxHp = 100, ultGauge = 0, ko = 0, streak = 0,
				slots = { "thunder_flash", "nitro_striker", "infinite_void" }, activeSlot = 1,
				skillCd = { 0, 0, 0 }, synergy = {}, awaken = awaken, awakenKitId = kitId,
			},
		}
	end
	Hud.update(gui, stateWith(0, nil))
	local layoutBefore = rects()
	local defaults = gui.attackButton.label.Text == "ATK" and gui.skillButton.label.Text == "SKILL"
		and gui.guardButton.label.Text == "BLOCK" and gui.dashButton.label.Text == "DASH"
	Hud.update(gui, stateWith(7.2, "thunder_flash"))
	local mode = KitTable.get("thunder_flash").ult.mode
	local swapped = gui.attackButton.label.Text == mode.skills[1] and gui.skillButton.label.Text == mode.skills[2]
		and gui.guardButton.label.Text == mode.skills[3] and gui.dashButton.label.Text == mode.skills[4]
	check("A1 각성: 스킬바 4칸(ATK/SKILL/BLOCK/DASH)이 각성 이름 4개(SLASH+/ARCBOLT/PARRY/FLASH)로 교체", defaults and swapped,
		gui.attackButton.label.Text .. "/" .. gui.skillButton.label.Text .. "/" .. gui.guardButton.label.Text .. "/" .. gui.dashButton.label.Text)
	check("A1b 각성: 4칸 테두리가 오라 색 · 칸 글자는 TextScaled(7자 이름이 칸에 맞게 줄어듦)",
		gui.attackButton.ring.Color == mode.aura and gui.dashButton.ring.Color == mode.aura and gui.guardButton.label.TextScaled == true)
	check("A1c 각성: 궁 바·ULT 칸이 남은 시간(STORM MODE 8s · 8s)으로 바뀌고 위치 변화 0",
		gui.ultText.Text == "STORM MODE 8s" and gui.ultButton.label.Text == "8s" and rects() == layoutBefore, gui.ultText.Text .. " / " .. gui.ultButton.label.Text)
	Hud.update(gui, stateWith(0, nil))
	local restored = gui.attackButton.label.Text == "ATK" and gui.skillButton.label.Text == "SKILL"
		and gui.guardButton.label.Text == "BLOCK" and gui.dashButton.label.Text == "DASH"
		and gui.attackButton.label.TextScaled == false and gui.dashButton.ring.Color ~= mode.aura and gui.ultText.Text == "ULT 0%"
	check("A2 각성 종료: 4칸 문구·테두리·궁 바가 기본으로 복귀", restored, gui.attackButton.label.Text .. " / " .. gui.ultText.Text)
	Hud.update(gui, stateWith(5, "unknown_kit"))
	local fallback = gui.attackButton.label.Text == "ATTACK" and gui.guardButton.label.Text == "GUARD" and gui.ultText.Text == "AWAKEN 5s"
	Hud.update(gui, stateWith(0, nil))
	check("A3 각성 이름이 없는 키트는 기본 이름(ATTACK/SKILL/GUARD/DASH · AWAKEN)으로 채움", fallback, gui.attackButton.label.Text)
	-- A3b: 각성 중 궁 게이지가 다시 100% 가 되면 ULT READY(금색 · ULT!) 가 보이고, 남은 시간도 같이 표시된다
	do
		local ready = stateWith(6, "thunder_flash")
		ready.me.ultGauge = Config.Combat.UltGaugeMax
		Hud.update(gui, ready)
		local mode3 = KitTable.get("thunder_flash").ult.mode
		-- 좁은 패널에서는 긴 문구(ULT READY · 게이지명 6s) 대신 짧은 후보(READY · 6s)로 내려간다
		local readyShown = (gui.ultText.Text == "ULT READY · " .. mode3.gauge .. " 6s" or gui.ultText.Text == "READY · 6s")
			and gui.ultButton.label.Text == "ULT!"
			and gui.ultButton.face.BackgroundColor3 == Hud.COLORS.gold and gui.ultFill.BackgroundColor3 == Hud.COLORS.gold
			and math.abs(gui.ultFill.Size.X.Scale - 1) < 1e-6 and gui.ultReady == true
			and gui.attackButton.label.Text == mode3.skills[1]
		check("A3b 각성 중 궁 게이지 100%: ULT READY · ULT!(금색) 유지 + 각성 남은 시간 표시 + 4칸은 각성 이름", readyShown,
			string.format("%s / %s face=%s fill=%s size=%s ready=%s atk=%s", gui.ultText.Text, gui.ultButton.label.Text,
				tostring(gui.ultButton.face.BackgroundColor3 == Hud.COLORS.gold), tostring(gui.ultFill.BackgroundColor3 == Hud.COLORS.gold),
				tostring(gui.ultFill.Size.X.Scale), tostring(gui.ultReady), gui.attackButton.label.Text))
		local drained = stateWith(6, "thunder_flash")
		drained.me.ultGauge = 40
		Hud.update(gui, drained)
		check("A3c 각성 중 게이지가 다시 비면 남은 시간 게이지로 복귀(READY 해제)",
			gui.ultText.Text == mode3.gauge .. " 6s" and gui.ultButton.label.Text == "6s" and gui.ultReady == false, gui.ultText.Text)
		Hud.update(gui, ready)
		Hud.update(gui, stateWith(0, nil))
		check("A3d 각성 종료 시 READY 상태에서도 4칸 기본 문구로 복귀",
			gui.attackButton.label.Text == "ATK" and gui.ultText.Text == "ULT 0%" and gui.ultButton.label.Text == "ULT")
	end
	-- 모든 레이아웃에서 각성 중에도 겹침·이탈 없음(문구만 바뀌므로 버튼 사각형이 같아야 한다)
	local sweepOk = true
	for _, size in ipairs({ { 390, 844 }, { 844, 390 }, { 360, 640 }, { 1280, 720 } }) do
		G.SET_VIEWPORT(size[1], size[2])
		Hud.applyLayout(gui, Vector2.new(size[1], size[2]), size[1] < 900)
		Hud.update(gui, stateWith(0, nil))
		local plain = rects()
		Hud.update(gui, stateWith(9, "infinite_void"))
		if rects() ~= plain then
			sweepOk = false
		end
		Hud.update(gui, stateWith(0, nil))
	end
	check("A4 각성 중에도 4개 화면 크기에서 버튼 사각형 불변(레이아웃·터치 타깃 유지)", sweepOk)
	G.SET_VIEWPORT(390, 844)
	Hud.applyLayout(gui, Vector2.new(390, 844), true)
end)()


-- ============================================================================
-- S19~S22: 캐주얼 HUD 개편 검증(텍스트 오버플로 · 터치 타깃 · 상단 겹침 · safe rect)
-- ============================================================================
;(function()
	local CH = Config.Hud
	local fx0 = Config.Fx
	local S_REF = {
		{ name = "1920x1080", w = 1920, h = 1080, inset = 36, touch = false },
		{ name = "1280x720", w = 1280, h = 720, inset = 36, touch = false },
		{ name = "850x480", w = 850, h = 480, inset = 36, touch = false },
		{ name = "640x360", w = 640, h = 360, inset = 44, touch = true },
	}
	local S_ALL = {}
	for _, vp in ipairs(S_REF) do
		S_ALL[#S_ALL + 1] = vp
	end
	for _, vp in ipairs(viewports) do
		S_ALL[#S_ALL + 1] = vp
	end

	local function setVp(vp)
		G.GUI_INSET = vp.inset
		G.SET_VIEWPORT(vp.w, vp.h)
		Hud.applyLayout(gui, Vector2.new(vp.w, vp.h), vp.touch)
	end
	local function shown(inst)
		local node = inst
		while node and node.ClassName ~= "ScreenGui" do
			if node.Visible == false then
				return false
			end
			node = node.Parent
		end
		return node ~= nil
	end
	local function hudRel(r, vp)
		return { x = r.x, y = r.y - vp.inset, w = r.w, h = r.h }
	end

	-- 모든 키트가 3장에 들어가도록 롤 결과를 돌려가며 카드 이름을 채운다
	local kitIds = {}
	for id in pairs(KitTable.Kits or KitTable) do
		if type(id) == "string" then
			kitIds[#kitIds + 1] = id
		end
	end
	table.sort(kitIds)
	local rarities = { "common", "rare", "epic", "mythic", "legendary" }
	local function fillCards(a, b, c)
		Hud.update(gui, {
			mode = "ffa", rollIn = 12, count = 8, board = {},
			me = { alive = true, hp = 80, maxHp = 100, ultGauge = 10, ko = 1, streak = 0, rank = 3,
				slots = { a, b, c }, activeSlot = 1, skillCd = { 0, 0, 0 }, synergy = {} },
		})
	end

	-- S19: 텍스트 오버플로 0, TextTruncate 금지, 카드 이름 2줄 이하
	local s19Bad, s19Detail, s19Texts, s19Combos = 0, "", 0, 0
	local function scanText(vp, tag)
		for _, inst in ipairs(gui.root:GetDescendants()) do
			local cls = inst.ClassName
			if (cls == "TextLabel" or cls == "TextButton") and inst.Text ~= "" and shown(inst) and not inst.TextScaled then
				s19Texts = s19Texts + 1
				local r = G.UI_RECT(inst)
				if r then
					local text = inst.Text
					local size = inst.TextSize
					local w, h, lines = G.MEASURE_TEXT(text, size, inst.TextWrapped and r.w or 1e9)
					local trunc = tostring(inst.TextTruncate or "")
					local bad
					if trunc:find("AtEnd") then
						bad = "TextTruncate=AtEnd"
					elseif w > r.w + 0.5 then
						bad = string.format("가로 넘침 %.1f>%.1f", w, r.w)
					elseif h > r.h + 0.5 then
						bad = string.format("세로 넘침 %.1f>%.1f", h, r.h)
					elseif text:find("…") or text:find("%.%.%.$") then
						bad = "말줄임 문자"
					end
					if bad then
						s19Bad = s19Bad + 1
						if s19Detail == "" then
							s19Detail = string.format("%s %s '%s' %s", vp.name, tag, text, bad)
						end
					end
				end
			end
		end
	end
	for _, vp in ipairs(S_ALL) do
		setVp(vp)
		for n = 1, math.max(1, #kitIds - 2) do
			local a, b, c = kitIds[n], kitIds[(n % #kitIds) + 1], kitIds[((n + 1) % #kitIds) + 1]
			fillCards(a, b, c)
			s19Combos = s19Combos + 1
			scanText(vp, "kit" .. n)
		end
		for _, text in ipairs({ "x3 JACKPOT!", "x2 OVERCLOCK", "JACKPOT!  Brawler_01", "JACKPOT!  SomeVeryLongPlayerName", "STREAK x12" }) do
			Hud.banner(gui, text, 1.0)
			scanText(vp, "banner:" .. text)
		end
	end
	check(string.format("S19 텍스트 오버플로 0 (%d개 글자 요소 · %d조합 · 14+4 화면) · TextTruncate AtEnd/… 없음", s19Texts, s19Combos),
		s19Bad == 0 and s19Texts > 200, s19Detail .. " bad=" .. s19Bad)

	-- 카드 이름 2줄 이하 + 3글자 코드
	local nameOk, nameDetail = true, ""
	for _, vp in ipairs(S_ALL) do
		setVp(vp)
		for n = 1, #kitIds do
			fillCards(kitIds[n], kitIds[n], kitIds[n])
			for i, card in ipairs(gui.slotCards) do
				local r = G.UI_RECT(card.name)
				if r then
					local _, _, lines = G.MEASURE_TEXT(card.name.Text, card.name.TextSize, r.w)
					if lines > CH.NameMaxLines then
						nameOk = false
						nameDetail = string.format("%s %s slot%d %d줄", vp.name, kitIds[n], i, lines)
					end
				end
				if #tostring(card.codeLabel.Text) ~= 3 then
					nameOk = false
					nameDetail = string.format("%s %s 코드 '%s'", vp.name, kitIds[n], card.codeLabel.Text)
				end
			end
		end
	end
	check("S19b 카드 이름 최대 2줄 · 코드 칩 3글자(모든 키트 x 모든 화면)", nameOk, nameDetail)

	-- S20: 터치 타깃 44px, 버튼 지름 = 화면 높이 12%(최소 44)
	local s20Ok, s20Detail = true, ""
	for _, vp in ipairs(S_ALL) do
		setVp(vp)
		for _, key in ipairs(BUTTONS) do
			local r = rectOf(gui[key].button)
			if r.w < CH.BtnMin - 0.5 or r.h < CH.BtnMin - 0.5 then
				s20Ok = false
				s20Detail = string.format("%s %s %dx%d", vp.name, key, r.w, r.h)
			end
		end
		for i, card in ipairs(gui.slotCards) do
			local r = rectOf(card.button)
			if r.w < CH.BtnMin - 0.5 or r.h < CH.BtnMin - 0.5 then
				s20Ok = false
				s20Detail = string.format("%s slot%d %dx%d", vp.name, i, r.w, r.h)
			end
		end
		local gr = rectOf(gui.gearButton)
		if gr.w < CH.BtnMin - 0.5 or gr.h < CH.BtnMin - 0.5 then
			s20Ok = false
			s20Detail = string.format("%s gear %dx%d", vp.name, gr.w, gr.h)
		end
	end
	check("S20 터치 타깃 44px 이상: 버튼 5 + 카드 3 + ⚙ (18개 화면)", s20Ok, s20Detail)

	local diaOk, diaDetail = true, ""
	for _, vp in ipairs(S_REF) do
		setVp(vp)
		local want = math.max(CH.BtnMin, math.min(math.floor(CH.BtnRatio * vp.h + 0.5), vp.touch and CH.TouchBtnMax or CH.BtnMax))
		for _, key in ipairs(BUTTONS) do
			local r = rectOf(gui[key].button)
			if math.abs(r.w - want) > 1.5 or math.abs(r.h - want) > 1.5 or r.w ~= r.h then
				diaOk = false
				diaDetail = string.format("%s %s %dx%d want %d", vp.name, key, r.w, r.h, want)
			end
		end
	end
	local r640 = (function()
		setVp(S_REF[4])
		return rectOf(gui.attackButton.button)
	end)()
	check("S20b 버튼 지름 = 화면 높이 12%(최소 44): 4개 기준 해상도, 640x360 에서도 44 이상",
		diaOk and r640.w >= 44 and r640.h >= 44, diaDetail .. string.format(" 640x360=%dx%d", r640.w, r640.h))

	-- S21: 상단 4개 패널 서로 8px 이상
	local PAIR = { "statusPanel", "rollTimer", "koChip", "slotBar" }
	local function pairGap(vp)
		local worst, who = 1e9, ""
		for i = 1, #PAIR do
			for j = i + 1, #PAIR do
				local a, b = rectOf(gui[PAIR[i]]), rectOf(gui[PAIR[j]])
				-- 슬롯 바는 UIScale 이 1.0 일 때의 사각형으로 본다(확대는 아래에서 따로 검사)
				local gap = Hud.rectGap(a, b)
				if gap < worst then
					worst, who = gap, PAIR[i] .. "↔" .. PAIR[j]
				end
			end
		end
		return worst, who
	end
	local s21Ok, s21Detail = true, ""
	for _, vp in ipairs(S_ALL) do
		setVp(vp)
		Hud.update(gui, state24)
		local gap, who = pairGap(vp)
		if gap < CH.Gap - 0.5 then
			s21Ok = false
			s21Detail = string.format("%s %s gap=%.1f", vp.name, who, gap)
		end
	end
	check("S21 statusPanel/rollTimer/koChip/slotBar 상단 4패널 서로 8px 이상(18개 화면, 순위표 켠 상태)", s21Ok, s21Detail)

	-- S21b: 롤 중(확대 1.55배 + 기울기) 모든 카드가 상태 패널·ROLL 타이머·KO 칩을 침범하지 않는다(14개 화면 전 구간 0.05초 샘플),
	--       슬롯 바 윗변·ROLL 타이머는 제자리, 롤이 끝나면 1배로 원복. (3번 카드만이 아니라 PC 2번 카드도 타이머를 지킨다)
	local liftOk, liftDetail, liftSamples = true, "", 0
	for _, vp in ipairs(viewports) do
		setVp(vp)
		Hud.cancelRoll(gui)
		fillCards(kitIds[1], kitIds[2], kitIds[3])
		local top = {}
		for _, key in ipairs({ "statusPanel", "rollTimer", "koChip" }) do
			top[key] = rectOf(gui[key])
		end
		local barBefore = rectOf(gui.slotBar)
		Hud.playRoll(gui, { slots = { kitIds[1], kitIds[2], kitIds[3] }, rarities = { "common", "rare", "epic" }, synergy = {} })
		local sched = Hud.rollSchedule({ kitIds[1], kitIds[2], kitIds[3] })
		for _ = 1, math.floor((sched.total + 0.3) / 0.05) do
			GAME.step(0.05)
			local barNow = rectOf(gui.slotBar)
			if math.abs(barNow.y - barBefore.y) > 0.01 then
				liftOk = false
				liftDetail = vp.name .. " 슬롯 바 윗변이 움직임"
			end
			for i, card in ipairs(gui.slotCards) do
				liftSamples = liftSamples + 1
				local b = cardBox(card)
				for key, r in pairs(top) do
					if overlap(b, r) then
						liftOk = false
						liftDetail = string.format("%s 카드%d × %s", vp.name, i, key)
					end
				end
			end
			for key, r in pairs(top) do
				local now = rectOf(gui[key])
				if math.abs(now.x - r.x) > 0.01 or math.abs(now.y - r.y) > 0.01 then
					liftOk = false
					liftDetail = vp.name .. " " .. key .. " 이 움직임"
				end
			end
		end
		if math.abs(gui.slotScale.Scale - 1) > 0.001 then
			liftOk = false
			liftDetail = vp.name .. " 롤 뒤 1배 원복 실패"
		end
		Hud.cancelRoll(gui)
	end
	check(string.format("S21b 롤 중 모든 카드(1~3번) × 상태 패널·ROLL 타이머·KO 칩 침범 0 (14개 화면 %d 샘플) · 윗변·타이머 고정 · 롤 뒤 1배", liftSamples),
		liftOk and liftSamples > 14 * 3 * 40, liftDetail)

	-- S23: 상단 칩·타이머와 슬롯 바 사이 세로 간격 확보: 모든 화면에서 기울기 상승 k>0, 넓은 화면은 1.55배·k=1(스펙 수치 그대로)
	local geoOk, geoDetail = true, ""
	for _, vp in ipairs(viewports) do
		setVp(vp)
		local geo = Hud.rollGeometry(gui)
		local M = gui.metrics
		if geo.k <= 0 then
			geoOk = false
			geoDetail = string.format("%s k=%.1f", vp.name, geo.k)
		end
		if vp.w >= 1280 and (geo.k < 1 or math.abs(geo.scale - fx0.RollBarScale) > 1e-6) then
			geoOk = false
			geoDetail = string.format("%s 넓은 화면인데 scale=%.2f k=%.1f", vp.name, geo.scale, geo.k)
		end
		local timer = rectOf(gui.rollTimer)
		local bar = rectOf(gui.slotBar)
		if bar.y - (timer.y + timer.h) < CH.Gap - 0.5 then
			geoOk = false
			geoDetail = string.format("%s 타이머-바 간격 %.1f", vp.name, bar.y - (timer.y + timer.h))
		end
	end
	check("S23 상단 칩·ROLL 타이머와 슬롯 바 사이 간격 8px 이상 · 14개 화면 모두 기울기 상승 k>0 · 폭 1280 이상은 1.55배 k=1", geoOk, geoDetail)

	-- S22: safe rect(상 8% · 하 6% · 좌우 4%)
	local s22Ok, s22Detail, s22N = true, "", 0
	local SAFE_ITEMS = { "statusPanel", "rollTimer", "koChip", "slotBar", "gearButton" }
	for _, vp in ipairs(S_ALL) do
		setVp(vp)
		Hud.update(gui, state24)
		local availH = vp.h - vp.inset
		local x0, x1 = math.floor(vp.w * CH.Safe.side + 0.5), vp.w - math.floor(vp.w * CH.Safe.side + 0.5)
		local y0 = math.floor(availH * CH.Safe.top + 0.5)
		local y1 = availH - math.floor(availH * CH.Safe.bottom + 0.5)
		local function within(name, r)
			s22N = s22N + 1
			local rr = hudRel(r, vp)
			if rr.x < x0 - 1 or rr.x + rr.w > x1 + 1 or rr.y < y0 - 1 or rr.y + rr.h > y1 + 1 then
				s22Ok = false
				if s22Detail == "" then
					s22Detail = string.format("%s %s (%.0f,%.0f,%.0f,%.0f) safe(%d,%d,%d,%d)", vp.name, name,
						rr.x, rr.y, rr.x + rr.w, rr.y + rr.h, x0, y0, x1, y1)
				end
			end
		end
		for _, key in ipairs(SAFE_ITEMS) do
			within(key, rectOf(gui[key]))
		end
		for _, key in ipairs(BUTTONS) do
			within(key, rectOf(gui[key].button))
		end
		for i, card in ipairs(gui.slotCards) do
			within("slot" .. i, rectOf(card.button))
		end
	end
	check(string.format("S22 safe rect(상 8%% · 하 6%% · 좌우 4%%) 안: 패널·버튼·카드 %d개 요소 (18개 화면)", s22N), s22Ok and s22N >= 200, s22Detail)

	-- ---- 블라인드 리뷰 수정 회귀 검사 (S24~S30) ----
	local S_EXTRA = {
		{ name = "360x844 세로 폰", w = 360, h = 844, inset = 44, touch = true },
	}
	local S_WIDE = {}
	for _, vp in ipairs(S_ALL) do
		S_WIDE[#S_WIDE + 1] = vp
	end
	for _, vp in ipairs(S_EXTRA) do
		S_WIDE[#S_WIDE + 1] = vp
	end
	local PHONES = { "360x844 세로 폰", "390x844 모바일 세로", "360x640 작은 폰", "375x667 구형 폰 세로" }
	local function obbOf(c)
		local r = rectOf(c.button)
		local u = c.scale.Scale
		return { cx = r.x + r.w / 2, cy = r.y + r.h / 2, w = r.w / u, h = r.h / u, rot = c.button.Rotation }
	end
	local rollPayload = function()
		return { slots = { kitIds[1], kitIds[2], kitIds[3] }, rarities = { "common", "rare", "epic" }, synergy = { kind = "triple", kitId = kitIds[1] } }
	end

	-- S24: 카드↔카드 회전 OBB 비겹침(롤 전 구간) + 2+1 스택은 윗줄만 계단·추세선 우상향
	local obbOk, obbDetail, obbSamples, stackSeen = true, "", 0, 0
	for _, vp in ipairs(S_WIDE) do
		setVp(vp)
		Hud.cancelRoll(gui)
		fillCards(kitIds[1], kitIds[2], kitIds[3])
		local rows = gui.metrics.slotRows
		Hud.playRoll(gui, rollPayload())
		local sched = Hud.rollSchedule({ kitIds[1], kitIds[2], kitIds[3] })
		local maxRot = 0
		for _ = 1, math.floor((sched.total + 0.3) / 0.01) do
			GAME.step(0.01)
			local boxes = {}
			for i, c in ipairs(gui.slotCards) do
				boxes[i] = obbOf(c)
				maxRot = math.max(maxRot, math.abs(boxes[i].rot))
			end
			for i = 1, #boxes do
				for j = i + 1, #boxes do
					obbSamples = obbSamples + 1
					local gap = Hud.obbGap(boxes[i], boxes[j])
					if gap < 0.99 then
						obbOk = false
						obbDetail = string.format("%s 카드%d×카드%d gap=%.2f rot=%.0f", vp.name, i, j, gap, boxes[i].rot)
					end
				end
			end
			if rows > 1 and gui.tiltN == 3 then
				-- 2+1: 3번 카드는 올라가지 않는다(윗줄만 계단), 추세선은 1→2번을 잇는 우상향
				local c3 = gui.slotCards[3]
				local _, y1 = Hud.tiltFor(3, 1, gui.rollK, gui.rollD, gui.rollStack, gui.rollR)
				local _, y2 = Hud.tiltFor(3, 2, gui.rollK, gui.rollD, gui.rollStack, gui.rollR)
				local _, y3 = Hud.tiltFor(3, 3, gui.rollK, gui.rollD, gui.rollStack, gui.rollR)
				local cx = gui.slotCards[2].baseX - gui.slotCards[1].baseX
				local want = math.deg(math.atan((y2 - y1) / cx))
				if y3 < -0.01 or y2 > y1 + 0.001 or math.abs(gui.trendLine.Rotation - want) > 0.05 or gui.trendLine.Rotation > 0 then
					obbOk = false
					obbDetail = string.format("%s 2+1 계단/추세선 이상 y=%.1f/%.1f/%.1f line=%.2f want=%.2f", vp.name, y1, y2, y3, gui.trendLine.Rotation, want)
				end
				stackSeen = stackSeen + 1
			end
		end
		Hud.cancelRoll(gui)
	end
	check(string.format("S24 롤 중 카드↔카드 회전 OBB 비겹침(%d쌍 샘플 · 360x844/390x844/360x640/375x667 포함) · 2+1 은 윗줄만 계단 · 추세선 우상향", obbSamples),
		obbOk and obbSamples > 19 * 3 * 250 and stackSeen > 0, obbDetail .. " stack=" .. stackSeen)

	-- 2+1 대상 4개 폰이 실제로 2줄 배치인지(검사 전제)
	local phoneRows = {}
	for _, vp in ipairs(S_WIDE) do
		for _, name in ipairs(PHONES) do
			if vp.name == name then
				setVp(vp)
				phoneRows[#phoneRows + 1] = tostring(gui.metrics.slotRows)
			end
		end
	end
	check("S24b 360x844 · 390x844 · 360x640 · 375x667 모두 2+1(슬롯 2줄) 배치", #phoneRows == 4 and table.concat(phoneRows, "") == "2222", table.concat(phoneRows, ","))

	-- S25: 돌출 키캡·시너지 태그(CardTagLift x 확대 배율)까지 상단 칩(상태 패널·ROLL 타이머·KO 칩) 침범 0
	local tagOk, tagDetail, tagSamples = true, "", 0
	for _, vp in ipairs(S_WIDE) do
		setVp(vp)
		Hud.cancelRoll(gui)
		fillCards(kitIds[1], kitIds[2], kitIds[3])
		local top = {}
		for _, key in ipairs({ "statusPanel", "rollTimer", "koChip" }) do
			top[key] = rectOf(gui[key])
		end
		Hud.playRoll(gui, rollPayload())
		local sched = Hud.rollSchedule({ kitIds[1], kitIds[2], kitIds[3] })
		for _ = 1, math.floor((sched.total + 0.3) / 0.02) do
			GAME.step(0.02)
			local sc = gui.slotScale.Scale
			for i, c in ipairs(gui.slotCards) do
				tagSamples = tagSamples + 1
				local b = cardBox(c)
				local lifted = { x = b.x, y = b.y - CH.CardTagLift * sc, w = b.w, h = b.h + CH.CardTagLift * sc }
				for key, r in pairs(top) do
					if overlap(lifted, r) then
						tagOk = false
						tagDetail = string.format("%s 카드%d 태그 × %s", vp.name, i, key)
					end
				end
			end
		end
		Hud.cancelRoll(gui)
	end
	check(string.format("S25 돌출 키캡/시너지 태그(+%dpx x 확대) 포함 상단 칩 침범 0px (%d 해상도 · %d 샘플)", CH.CardTagLift, #S_WIDE, tagSamples),
		tagOk and tagSamples > 19 * 3 * 100, tagDetail)

	-- S26: PC 조작키 설정 패널 대비(WCAG 4.5:1): 행 라벨(종이색) · 키 버튼 · 입력 대기 버튼
	local contrastOk, contrastDetail = true, ""
	setVp(S_REF[2])
	local rowCount = 0
	for _, row in ipairs(gui.settingsRows:GetChildren()) do
		if row.Name:find("^Row_") then
			rowCount = rowCount + 1
			local label = row:FindFirstChild("Label")
			-- 배경: 패널(잉크) 위에 얹힌 반투명 잉크 행 = 사실상 잉크
			if not label or Hud.contrast(label.TextColor3, row.BackgroundColor3) < CH.MinContrast then
				contrastOk = false
				contrastDetail = row.Name .. " 라벨 대비 " .. (label and string.format("%.2f", Hud.contrast(label.TextColor3, row.BackgroundColor3)) or "라벨 없음")
			end
		end
	end
	for id, buttons in pairs(gui.keyButtons) do
		for slot, b in ipairs(buttons) do
			if Hud.contrast(b.TextColor3, b.BackgroundColor3) < CH.MinContrast then
				contrastOk = false
				contrastDetail = string.format("%s[%d] 키 버튼 대비 %.2f", id, slot, Hud.contrast(b.TextColor3, b.BackgroundColor3))
			end
		end
	end
	gui.keyButtons.dash[1].Activated:Fire()
	local waitBtn = gui.keyButtons.dash[1]
	local waitContrast = Hud.contrast(waitBtn.TextColor3, waitBtn.BackgroundColor3)
	local waiting = waitBtn.Text == "키 입력…"
	if not waiting or waitContrast < CH.MinContrast or waitBtn.TextColor3 ~= Hud.COLORS.ink then
		contrastOk = false
		contrastDetail = string.format("대기 버튼 waiting=%s 대비 %.2f", tostring(waiting), waitContrast)
	end
	InputModule.cancelCapture()
	Hud.refreshKeys(gui)
	check(string.format("S26 설정 패널 대비 >= 4.5:1: 행 라벨 %d개(종이색) · 키 버튼 · 입력 대기 버튼(청록 면 + 잉크 글자)", rowCount),
		contrastOk and rowCount == 8, contrastDetail)

	-- S27: 버튼 지름 상한 — PC 핫바 BtnMax · 터치 도크 TouchBtnMax
	local capOk, capDetail = true, ""
	for _, vp in ipairs(S_WIDE) do
		setVp(vp)
		local cap = vp.touch and CH.TouchBtnMax or CH.BtnMax
		for _, key in ipairs(BUTTONS) do
			local r = rectOf(gui[key].button)
			if r.w > cap + 0.5 then
				capOk = false
				capDetail = string.format("%s %s %d > %d", vp.name, key, r.w, cap)
			end
		end
	end
	setVp(S_REF[1])
	local big1080 = rectOf(gui.attackButton.button).w
	setVp({ name = "2560x1440", w = 2560, h = 1440, inset = 36, touch = false })
	local big1440 = rectOf(gui.attackButton.button).w
	setVp({ name = "768x1024", w = 768, h = 1024, inset = 36, touch = true })
	local tablet = rectOf(gui.attackButton.button).w
	check(string.format("S27 버튼 지름 상한: 1920x1080=%d · 2560x1440=%d (PC <= %d) · 768x1024=%d (터치 <= %d)", big1080, big1440, CH.BtnMax, tablet, CH.TouchBtnMax),
		capOk and big1080 == CH.BtnMax and big1440 == CH.BtnMax and tablet == CH.TouchBtnMax, capDetail)

	-- S28: 롤이 끝난 뒤(barEnlarged=false) 원복 트윈 도중 리사이즈 → 흐름 UI 가 확대 위치에 고착되지 않는다
	local stuckOk, stuckDetail = true, ""
	for _, vp in ipairs({ S_REF[2], S_EXTRA[1], S_REF[4] }) do
		setVp(vp)
		Hud.cancelRoll(gui)
		Hud.playRoll(gui, rollPayload())
		GAME.step(0.4)
		-- 원복 트윈 중간 상태를 만든다: 롤 종료 표시 + 아직 커진 배율(모형 트윈은 즉시 끝나므로 직접 놓는다)
		gui.barEnlarged = false
		gui.slotScale.Scale = 1.3
		Hud.applyLayout(gui, Vector2.new(vp.w, vp.h), vp.touch)
		local M = gui.metrics
		if gui.slotScale.Scale ~= 1 then
			stuckOk = false
			stuckDetail = vp.name .. " 배율 " .. gui.slotScale.Scale
		end
		for _, pair in ipairs({ { "banner", M.bannerY }, { "centerInfo", M.centerY }, { "comboBox", M.comboY } }) do
			local r = rectOf(gui[pair[1]])
			if math.abs(r.y - vp.inset - pair[2]) > 0.01 then
				stuckOk = false
				stuckDetail = string.format("%s %s y=%.1f want=%.1f", vp.name, pair[1], r.y - vp.inset, pair[2])
			end
		end
		GAME.step(5)
		Hud.cancelRoll(gui)
	end
	check("S28 롤 종료(barEnlarged=false) 뒤 리사이즈: 슬롯 바 1배 · 배너/중앙 문구/콤보가 제자리(M.*Y)", stuckOk, stuckDetail)

	-- S29: KO 칩 글자 위계 — 주(KO)가 보조(순위)보다 작아지지 않는다
	local rankOk, rankDetail = true, ""
	for _, vp in ipairs(S_WIDE) do
		setVp(vp)
		Hud.update(gui, {
			mode = "ffa", rollIn = 12, count = 24, board = {},
			me = { alive = true, hp = 80, maxHp = 100, ultGauge = 10, ko = 15, streak = 3, rank = 24,
				slots = { kitIds[1], kitIds[2], kitIds[3] }, activeSlot = 1, skillCd = { 0, 0, 0 }, synergy = {} },
		})
		if gui.koLabel.TextSize < gui.rankLabel.TextSize then
			rankOk = false
			rankDetail = string.format("%s KO=%d 순위=%d", vp.name, gui.koLabel.TextSize, gui.rankLabel.TextSize)
		end
	end
	setVp(S_REF[4])
	Hud.update(gui, {
		mode = "ffa", rollIn = 12, count = 24, board = {},
		me = { alive = true, hp = 80, maxHp = 100, ultGauge = 10, ko = 15, streak = 3, rank = 24,
			slots = { kitIds[1], kitIds[2], kitIds[3] }, activeSlot = 1, skillCd = { 0, 0, 0 }, synergy = {} },
	})
	check(string.format("S29 koChip 글자 위계: KO >= 순위 (모든 화면, 640x360 KO=%d 순위=%d)", gui.koLabel.TextSize, gui.rankLabel.TextSize), rankOk, rankDetail)

	-- S30: 긴 키 이름도 키캡 폭이 버튼 지름·카드 절반을 넘지 않는다
	local capW, capWDetail = true, ""
	for _, vp in ipairs(S_WIDE) do
		if not vp.touch then
			setVp(vp)
			Hud.setKeycaps(gui, { attackButton = "Right Shift", skillButton = "RightControl", ultButton = "Backspace",
				guardButton = "LeftAlt", dashButton = "Return", slot1 = "Right Shift", slot2 = "RightControl", slot3 = "Backspace" })
			for _, key in ipairs(BUTTONS) do
				local b = gui[key]
				if b.keycap.Size.X.Offset > b.size + 0.01 then
					capW = false
					capWDetail = string.format("%s %s 키캡 %d > D %d", vp.name, key, b.keycap.Size.X.Offset, b.size)
				end
			end
			for i, c in ipairs(gui.slotCards) do
				if c.keycap.Size.X.Offset > math.max(28, math.floor(c.cardW / 2 + 0.5) - 12) + 0.01 then
					capW = false
					capWDetail = string.format("%s 카드%d 키캡 %d", vp.name, i, c.keycap.Size.X.Offset)
				end
			end
			Hud.setKeycaps(gui, { attackButton = "LMB", skillButton = "E", ultButton = "R", guardButton = "F", dashButton = "Q", slot1 = "1", slot2 = "2", slot3 = "3" })
		end
	end
	check("S30 setKeycaps: 긴 키 이름에서도 키캡 폭 <= 버튼 지름 D · 카드 폭의 절반", capW, capWDetail)

	-- S31: 슬롯 잠금 토글 — 보이는 아이콘은 18x18, 누르는 투명 TextButton 은 >= 36x36 으로 분리.
	-- 390px 폭 포함 모든 화면에서 아이콘이 카드 안 다른 요소와 겹치지 않고, 히트박스끼리·다른 카드 내용과도 겹치지 않는다.
	local SL = Config.Hud.SlotLock
	local function lockBoxes(vp)
		setVp(vp)
		local out = {}
		for i, c in ipairs(gui.slotCards) do
			local card = rectOf(c.button)
			local parts = { reel = c.reel, skill = c.skill, rarity = c.rarity, odds = c.odds, codePill = c.codePill, synergyPill = c.synergyPill }
			if c.keycap.Visible then
				parts.keycap = c.keycap
			end
			local boxes = {}
			for name, inst in pairs(parts) do
				boxes[name] = rectOf(inst)
			end
			out[i] = { card = card, icon = rectOf(c.lockIcon), hit = rectOf(c.lockHit), parts = boxes, c = c }
		end
		return out
	end
	local function strictOverlap(a, b)
		return a.x < b.x + b.w - 0.001 and b.x < a.x + a.w - 0.001 and a.y < b.y + b.h - 0.001 and b.y < a.y + a.h - 0.001
	end
	local lockOk, lockDetail, lockN = true, "", 0
	local function lockFail(vp, i, why)
		if lockOk then
			lockDetail = string.format("%s 카드%d %s", vp.name, i, why)
		end
		lockOk = false
	end
	for _, vp in ipairs(S_WIDE) do
		local boxes = lockBoxes(vp)
		for i, b in ipairs(boxes) do
			lockN = lockN + 1
			if math.abs(b.icon.w - SL.Icon) > 0.01 or math.abs(b.icon.h - SL.Icon) > 0.01 then
				lockFail(vp, i, string.format("아이콘 %.1fx%.1f != %dx%d", b.icon.w, b.icon.h, SL.Icon, SL.Icon))
			end
			if b.hit.w < SL.MinHit - 0.01 or b.hit.h < SL.MinHit - 0.01 then
				lockFail(vp, i, string.format("히트박스 %.1fx%.1f < %d", b.hit.w, b.hit.h, SL.MinHit))
			end
			if not (b.c.lockHit.ClassName == "TextButton" and b.c.lockHit.BackgroundTransparency == 1 and b.c.lockHit.Text == "") then
				lockFail(vp, i, "히트박스가 투명 TextButton 이 아님")
			end
			-- 아이콘은 히트박스 안에서 가로 중앙
			if b.icon.x < b.hit.x - 0.5 or b.icon.x + b.icon.w > b.hit.x + b.hit.w + 0.5 or b.icon.y < b.hit.y - 0.5
				or b.icon.y + b.icon.h > b.hit.y + b.hit.h + 0.5 then
				lockFail(vp, i, "아이콘이 히트박스 밖")
			end
			-- 아이콘 ↔ 카드 안 다른 요소 겹침 0
			for name, r in pairs(b.parts) do
				if r and overlap(b.icon, r) then
					lockFail(vp, i, "아이콘이 " .. name .. " 와 겹침")
				end
			end
			-- 히트박스는 카드 폭 안, 윗변 위로는 태그 돌출(CardTagLift) 이하만
			if b.hit.x < b.card.x - 0.5 or b.hit.x + b.hit.w > b.card.x + b.card.w + 0.5 then
				lockFail(vp, i, "히트박스가 카드 폭을 벗어남")
			end
			if b.card.y - b.hit.y > Config.Hud.CardTagLift + 0.5 then
				lockFail(vp, i, "히트박스가 윗변 위로 너무 돌출")
			end
			if not inside(b.hit, { x = 0, y = vp.inset, w = vp.w, h = vp.h - vp.inset }) then
				lockFail(vp, i, "히트박스가 화면 밖")
			end
			-- 윗변 위 돌출은 줄 간격(CardGap) 이하: 2+1 세로 폰에서 3번 카드가 윗줄 카드 본체를 1px 도 침범하지 않는다
			if b.card.y - b.icon.y > Config.Hud.CardGap + 0.001 or b.card.y - b.hit.y > Config.Hud.CardGap + 0.001 then
				lockFail(vp, i, "돌출이 CardGap 초과")
			end
			-- 히트박스 ↔ 다른 카드의 내용·히트박스 겹침 0
			for j, o in ipairs(boxes) do
				if j ~= i then
					if strictOverlap(b.icon, o.card) or strictOverlap(b.hit, o.card) then
						lockFail(vp, i, "아이콘/히트박스가 카드" .. j .. " 본체(전체 사각형)를 침범")
					end
					if overlap(b.hit, o.hit) then
						lockFail(vp, i, "히트박스가 카드" .. j .. " 히트박스와 겹침")
					end
					for name, r in pairs(o.parts) do
						if r and overlap(b.hit, r) then
							lockFail(vp, i, "히트박스가 카드" .. j .. " " .. name .. " 침범")
						end
					end
				end
			end
		end
	end
	check(string.format("S31 슬롯 잠금: 14개 화면 + 360x844 — 아이콘 %dx%d · 히트박스 >= %dx%d 투명 TextButton · 아이콘이 카드 안 요소와 겹침 0 · 히트박스 카드 간 겹침 0",
		SL.Icon, SL.Icon, SL.MinHit, SL.MinHit), lockOk and lockN >= 3 * 14, lockDetail .. " n=" .. lockN)

	-- S31a: 390px 폭(모바일 세로) 기준 수치 고정 — 카드 128x72, 히트박스 정확히 36x36, 아이콘 18x18
	local b390 = lockBoxes({ name = "390x844 모바일 세로", w = 390, h = 844, inset = 44, touch = true })
	local fixedOk, fixedDetail = true, ""
	for i, b in ipairs(b390) do
		if math.abs(b.hit.w - 36) > 0.01 or math.abs(b.hit.h - 36) > 0.01 or math.abs(b.icon.w - 18) > 0.01 or b.card.w > 390 then
			fixedOk = false
			fixedDetail = string.format("카드%d hit=%.1fx%.1f icon=%.1fx%.1f card.w=%.1f", i, b.hit.w, b.hit.h, b.icon.w, b.icon.w, b.card.w)
		end
	end
	check("S31a 390px 폭: 카드 3장 모두 히트박스 36x36 · 아이콘 18x18 · 카드가 화면 폭 안", fixedOk and #b390 == 3, fixedDetail)

	-- S31b: 잠금 표시 — 서버 상태(me.lockSlot)를 따라 한 칸만 켜지고, 롤로 해제되면 모두 꺼진다
	setVp({ w = 390, h = 844, inset = 44, touch = true })
	local meBase = { alive = true, hp = 100, maxHp = 100, ultGauge = 0, ko = 0, streak = 0, rank = 1,
		slots = { "elastic_brawler", "nitro_striker", "infinite_void" }, activeSlot = 1, skillCd = { 0, 0, 0 }, synergy = {} }
	local function lockState(slot)
		local me = {}
		for k, v in pairs(meBase) do
			me[k] = v
		end
		me.lockSlot = slot
		Hud.update(gui, { mode = "ffa", rollIn = 20, count = 8, board = {}, me = me })
		local on = {}
		for i, c in ipairs(gui.slotCards) do
			on[i] = c.locked == true and colorEq(c.lockIcon.BackgroundColor3, Hud.SLOT_FRAME_COLORS[3]) and 1 or (c.locked == true and 9 or 0)
		end
		return table.concat(on, "")
	end
	local lockedTwo = lockState(2)
	local lockedNone = lockState(nil)
	local lockedThree = lockState(3)
	check("S31b 잠금 표시: lockSlot=2 → 2번만 금색 · nil → 전부 꺼짐 · 3 → 3번만", lockedTwo == "010" and lockedNone == "000" and lockedThree == "001",
		lockedTwo .. "/" .. lockedNone .. "/" .. lockedThree)
	lockState(nil)

	-- S31c: 입력 — 잠금 버튼은 Action "lock"+슬롯 번호를 보내고, 히트박스 안 눌림은 슬롯 전환으로 새지 않는다
	local rects = {}
	local function syncAbs(c)
		local r = rectOf(c.button)
		c.button.AbsolutePosition = Vector2.new(r.x, r.y)
		c.button.AbsoluteSize = Vector2.new(r.w, r.h)
	end
	for i, c in ipairs(gui.slotCards) do
		rects[i] = rectOf(c.lockHit)
		syncAbs(c)
	end
	local n0 = #sent
	local MB1 = Enum.UserInputType.MouseButton1
	gui.slotCards[3].lockHit.InputBegan:Fire({ UserInputType = MB1 })
	local inHit = Vector2.new(rects[2].x + rects[2].w / 2, rects[2].y + rects[2].h / 2)
	gui.slotBtn2.InputBegan:Fire({ UserInputType = MB1, Position = inHit })
	local outHit = Vector2.new(rects[2].x + rects[2].w / 2, rects[2].y + rects[2].h + 20)
	gui.slotBtn2.InputBegan:Fire({ UserInputType = MB1, Position = outHit })
	local added = {}
	for k = n0 + 1, #sent do
		added[#added + 1] = tostring(sent[k]) .. ":" .. tostring(payloads[k])
	end
	check("S31c 입력: 잠금 누름 → lock:3 · 히트박스 안 눌림은 slot 으로 새지 않음 · 카드 본문 눌림 → slot:2",
		table.concat(added, ",") == "lock:3,slot:2", table.concat(added, ","))
	-- 카드 전체 눌림(pressDepth): 히트박스를 눌러도 face 가 내려가지 않고, 본문을 누르면 내려간다
	local c2 = gui.slotCards[2]
	c2.button.InputEnded:Fire({ UserInputType = MB1 }) -- S31c 의 본문 눌림 해제
	c2.button.InputBegan:Fire({ UserInputType = MB1, Position = inHit })
	local faceDownOnHit = c2.face.Position.Y.Offset ~= 0
	c2.button.InputEnded:Fire({ UserInputType = MB1 })
	c2.button.InputBegan:Fire({ UserInputType = MB1, Position = outHit })
	local faceDownOnBody = c2.face.Position.Y.Offset ~= 0
	c2.button.InputEnded:Fire({ UserInputType = MB1 })
	check("S31d 잠금 히트박스를 눌러도 카드 전체(pressDepth)는 같이 눌려 내려가지 않는다 · 본문은 눌림", faceDownOnHit == false and faceDownOnBody == true,
		tostring(faceDownOnHit) .. "/" .. tostring(faceDownOnBody))

	-- S31e: 롤 중(확대 + 회전 -4~-12°) — 잠금 아이콘·히트박스가 카드와 함께 돌며 다른 카드 본체(회전 사각형)·화면·상단바·HUD 와 겹치지 않는다.
	--       롤 시작 즉시 자물쇠 소거(유지된 칸만 잠긴 아이콘) · 정지 뒤 복귀 · 회전한 히트박스를 pointInLock 이 정확히 판정한다.
	local lockPayload = { slots = { "elastic_brawler", "nitro_striker", "thunder_flash" },
		rarities = { KitTable.get("elastic_brawler").rarity, KitTable.get("nitro_striker").rarity, KitTable.get("thunder_flash").rarity },
		synergy = { kind = "none" }, lockKept = 3 }
	local lockSched = Hud.rollSchedule(lockPayload.slots)
	local function obbOfCard(c)
		local r, u = rectOf(c.button), c.scale.Scale
		return { cx = r.x + r.w / 2, cy = r.y + r.h / 2, w = r.w / u, h = r.h / u, rot = c.button.Rotation }
	end
	local function obbOfPart(c, part)
		-- 목(mock)은 회전을 반영하지 않으므로: 카드 중심에서 부품 중심까지의 (미회전) 오프셋을 카드 회전만큼 돌려 놓는다
		local r, u = rectOf(c.button), c.scale.Scale
		local pr = rectOf(part)
		local th = math.rad(c.button.Rotation)
		local ox, oy = ((pr.x + pr.w / 2) - (r.x + r.w / 2)) / u, ((pr.y + pr.h / 2) - (r.y + r.h / 2)) / u
		local cx, cy = r.x + r.w / 2, r.y + r.h / 2
		return { cx = cx + (ox * math.cos(th) - oy * math.sin(th)) * u, cy = cy + (ox * math.sin(th) + oy * math.cos(th)) * u,
			w = pr.w / u * u, h = pr.h / u * u, rot = c.button.Rotation }
	end
	local rollLockOk, rollLockDetail, rollLockN, maxTilt = true, "", 0, 0
	local function rlFail(vp, t, why)
		if rollLockOk then
			rollLockDetail = string.format("%s t=%.2f %s", vp.name, t, why)
		end
		rollLockOk = false
	end
	local startOk, startDetail = true, ""
	for _, vp in ipairs(S_WIDE) do
		setVp(vp)
		Hud.cancelRoll(gui)
		-- 롤 전: 카드 2번이 잠긴 상태
		Hud.update(gui, { mode = "ffa", rollIn = 20, count = 8, board = {}, me = (function()
			local me = {}
			for k, v in pairs(meBase) do
				me[k] = v
			end
			me.lockSlot = 2
			return me
		end)() })
		local M = gui.metrics
		local fixed = {}
		for _, key in ipairs({ "statusPanel", "koChip", "rollTimer" }) do
			fixed[#fixed + 1] = rectOf(gui[key])
		end
		for _, key in ipairs(BUTTONS) do
			fixed[#fixed + 1] = rectOf(gui[key].button)
		end
		local t0 = GAME.clock()
		Hud.playRoll(gui, lockPayload)
		-- 롤 시작 즉시: 아이콘 소거(유지된 3번만 잠금 아이콘 · 모든 히트박스 꺼짐) — 이전 잠금(2번)의 잔상 0
		for i, c in ipairs(gui.slotCards) do
			local wantIcon = (i == 3)
			if c.lockIcon.Visible ~= wantIcon or c.lockHit.Visible ~= false or (i == 3 and c.locked ~= true) or (i ~= 3 and c.lockKept == true) then
				startOk = false
				startDetail = string.format("%s 카드%d icon=%s hit=%s locked=%s", vp.name, i, tostring(c.lockIcon.Visible), tostring(c.lockHit.Visible), tostring(c.locked))
			end
		end
		for _ = 1, math.floor((lockSched.total + 0.3) / 0.05) do
			GAME.step(0.05)
			local t = GAME.clock() - t0
			local cards = {}
			for i, c in ipairs(gui.slotCards) do
				cards[i] = obbOfCard(c)
				maxTilt = math.max(maxTilt, math.abs(c.button.Rotation))
			end
			for i, c in ipairs(gui.slotCards) do
				for _, part in ipairs({ c.lockIcon, c.lockHit }) do
					rollLockN = rollLockN + 1
					local box = obbOfPart(c, part)
					for j = 1, #cards do
						if j ~= i and Hud.obbGap(box, cards[j]) < -0.01 then
							rlFail(vp, t, string.format("카드%d %s 가 카드%d 본체와 겹침(gap=%.2f rot=%.1f)", i, part.Name, j, Hud.obbGap(box, cards[j]), c.button.Rotation))
						end
					end
					local ex = (box.w / 2) * (math.abs(math.cos(math.rad(box.rot))) + math.abs(math.sin(math.rad(box.rot))))
					if box.cx - ex < -0.01 or box.cx + ex > vp.w + 0.01 or box.cy - ex < vp.inset - 0.01 then
						rlFail(vp, t, string.format("카드%d %s 가 화면/상단바 밖", i, part.Name))
					end
					local ab = { x = box.cx - ex, y = box.cy - ex, w = ex * 2, h = ex * 2 }
					for k, fr in ipairs(fixed) do
						if fr and overlap(ab, fr) and not (k == 3 and i ~= 3) and gui.slotScale.Scale > 1.0001 then
							rlFail(vp, t, string.format("카드%d %s 가 고정 HUD(%d)를 침범", i, part.Name, k))
						end
					end
				end
			end
		end
		GAME.step(2.0)
		Hud.cancelRoll(gui)
	end
	check(string.format("S31e 롤 중(확대·회전 최대 %.0f°) 잠금 아이콘·히트박스: 회전 사각형 기준 다른 카드 본체 겹침 0 · 화면/상단바/HUD 침범 0 (15개 화면, 샘플 %d)", maxTilt, rollLockN),
		rollLockOk and maxTilt >= 11.5 and rollLockN > 2000, rollLockDetail .. string.format(" maxTilt=%.1f n=%d", maxTilt, rollLockN))
	check("S31f 롤 시작 즉시 자물쇠 소거: 이전 잠금 잔상 0 · 모든 히트박스 꺼짐 · 서버가 유지한 칸(lockKept)만 잠긴 아이콘", startOk, startDetail)

	-- S31g: 롤 끝난 뒤: 아이콘·히트박스 복귀(서버 lockSlot 없음 → 전부 열림)
	setVp({ w = 390, h = 844, inset = 44, touch = true })
	Hud.cancelRoll(gui)
	Hud.playRoll(gui, lockPayload)
	GAME.step(lockSched.total + 0.5)
	local me0 = {}
	for k, v in pairs(meBase) do
		me0[k] = v
	end
	Hud.update(gui, { mode = "ffa", rollIn = 20, count = 8, board = {}, me = me0 })
	local backOk = true
	for _, c in ipairs(gui.slotCards) do
		backOk = backOk and c.lockIcon.Visible == true and c.lockHit.Visible == true and c.locked == false and c.lockKept == nil
	end
	check("S31g 롤 종료 뒤 자물쇠 복귀: 아이콘·히트박스 표시 · 전부 열림 · lockKept 해제", backOk)

	-- S31h: 회전한 카드(-4°…-12°)에서 pointInLock 이 회전·돌출을 반영: 히트박스의 회전된 모서리 안쪽은 true, 바깥 3px 은 false
	Hud.cancelRoll(gui)
	Hud.playRoll(gui, { slots = lockPayload.slots, rarities = lockPayload.rarities, synergy = { kind = "none" } })
	local rotSeen, rotOk, rotDetail = 0, true, ""
	for _ = 1, math.floor((lockSched.total + 0.3) / 0.02) do
		GAME.step(0.02)
		for i, c in ipairs(gui.slotCards) do
			local rot = c.button.Rotation
			if not c.spinning and math.abs(rot) > 3 then
				rotSeen = rotSeen + 1
				syncAbs(c)
				local r, u = rectOf(c.button), c.scale.Scale
				local th = math.rad(rot)
				local hp, hs = c.lockHit.Position, c.lockHit.Size
				local function world(lx, ly)
					local kk = r.w / c.cardW -- 슬롯 바 확대 x 카드 펑 배율
					local dx, dy = (lx - c.cardW / 2) * kk, (ly - c.cardH / 2) * kk
					return Vector2.new(r.x + r.w / 2 + dx * math.cos(th) - dy * math.sin(th), r.y + r.h / 2 + dx * math.sin(th) + dy * math.cos(th))
				end
				local x0, y0, x1, y1 = hp.X.Offset, hp.Y.Offset, hp.X.Offset + hs.X.Offset, hp.Y.Offset + hs.Y.Offset
				local inside4 = { world(x0 + 2, y0 + 2), world(x1 - 2, y0 + 2), world(x0 + 2, y1 - 2), world(x1 - 2, y1 - 2), world((x0 + x1) / 2, (y0 + y1) / 2) }
				local outside4 = { world(x0 - 3, (y0 + y1) / 2), world(x1 + 3, (y0 + y1) / 2), world((x0 + x1) / 2, y0 - 3), world((x0 + x1) / 2, y1 + 3) }
				for _, p in ipairs(inside4) do
					if not c.pointInLock(p) then
						rotOk = false
						rotDetail = string.format("카드%d rot=%.1f 안쪽 점이 히트박스 밖으로 판정", i, rot)
					end
				end
				for _, p in ipairs(outside4) do
					if c.pointInLock(p) then
						rotOk = false
						rotDetail = string.format("카드%d rot=%.1f 바깥 점이 히트박스 안으로 판정 (%.1f,%.1f) hit=%.0f,%.0f,%.0f,%.0f", i, rot, p.X, p.Y, x0, y0, x1, y1)
					end
				end
			end
		end
	end
	check("S31h 회전한 카드(|rot|>3°)에서도 pointInLock 이 히트박스 안 5점 true · 바깥 3px 4점 false", rotOk and rotSeen >= 6, rotDetail .. " n=" .. rotSeen)
	GAME.step(2.0)
	Hud.cancelRoll(gui)

	setVp({ w = 390, h = 844, inset = baseInset, touch = true })
	G.GUI_INSET = baseInset
end)()

print("------------------------------------------------------------")
print(string.format("SLOTBRAWL HUD check: %d passed, %d failed", passed, failed))
if failed > 0 then
	error(string.format("%d checks failed", failed))
end
