--[[
	SLOTBRAWL · HUD 레이아웃 검사 (헤드리스)

	Hud.build 를 실제로 실행해 화면 좌표를 계산하고
	  1) 요소가 화면 안에 있는지
	  2) 버튼끼리 겹치지 않는지
	  3) 터치 최소 크기(44px)를 지키는지
	  4) 패널(코인 칩·타이머·보드·스핀 패널)끼리 겹치지 않는지
	를 세 화면 크기에서 확인한다.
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

-- 모듈 등록 (하네스가 src 파일을 그대로 읽도록) ------------------------
local function registerModule(name, path, parent)
	local inst = Instance.new("ModuleScript", parent)
	inst.Name = name
	G.MODULE_SOURCES[inst] = path
	return inst
end

local SharedFolder = Instance.new("Folder", RS)
SharedFolder.Name = "Shared"
registerModule("Config", "src/ReplicatedStorage/Shared/Config.lua", SharedFolder)
registerModule("SpinTable", "src/ReplicatedStorage/Shared/SpinTable.lua", SharedFolder)

local Controllers = Instance.new("Folder", SS)
Controllers.Name = "ClientControllers"
registerModule("Hud", "src/StarterPlayer/StarterPlayerScripts/Controllers/Hud.lua", Controllers)

local Config = require(SharedFolder.Config)
local Hud = require(Controllers.Hud)

local player = G.ADD_PLAYER("UIViewer", 2001)
local gui = Hud.build(player.PlayerGui)
check("U1 HUD 생성", gui ~= nil and gui.root ~= nil)

local function rectOf(inst)
	if not inst then
		return nil
	end
	return G.UI_RECT(inst)
end

local IK = { "attackButton", "spinButton", "guardButton", "dashButton" }
local PANELS = { "rankChip", "timer", "board", "spinPanel" }

local viewports = {
	{ name = "390x844 세로", w = 390, h = 844 },
	{ name = "844x390 가로", w = 844, h = 390 },
	{ name = "360x640 작은 폰", w = 360, h = 640 },
}

for _, vp in ipairs(viewports) do
	G.SET_VIEWPORT(vp.w, vp.h)
	Hud.applyLayout(gui, Vector2.new(vp.w, vp.h))
	local label = vp.name

	-- 화면 안
	local inside = true
	local detail = ""
	for _, key in ipairs(IK) do
		local r = rectOf(gui[key])
		if not r then
			inside = false
			detail = key .. " 없음"
		elseif r.x < -0.5 or r.y < -0.5 or r.x + r.w > vp.w + 0.5 or r.y + r.h > vp.h + 0.5 then
			inside = false
			detail = string.format("%s %.0f,%.0f %.0fx%.0f", key, r.x, r.y, r.w, r.h)
		end
	end
	check(string.format("U2 [%s] 버튼이 화면 안", label), inside, detail)

	-- 터치 최소 크기
	local minSize = true
	local minDetail = ""
	for _, key in ipairs(IK) do
		local r = rectOf(gui[key])
		if r and (r.w < 44 or r.h < 44) then
			minSize = false
			minDetail = string.format("%s %.0fx%.0f", key, r.w, r.h)
		end
	end
	check(string.format("U3 [%s] 버튼 44px 이상", label), minSize, minDetail)

	-- 버튼끼리 겹침
	local overlap = nil
	for i = 1, #IK do
		for j = i + 1, #IK do
			local a, b = rectOf(gui[IK[i]]), rectOf(gui[IK[j]])
			if a and b and G.UI_OVERLAP(a, b) then
				overlap = IK[i] .. " x " .. IK[j]
			end
		end
	end
	check(string.format("U4 [%s] 버튼끼리 안 겹침", label), overlap == nil, overlap)

	-- 패널끼리 겹침
	local panelOverlap = nil
	local panelRects = {}
	for _, key in ipairs(PANELS) do
		panelRects[key] = rectOf(gui[key])
	end
	panelRects.coinChip = rectOf(gui.coinValue.Parent)
	for i = 1, #PANELS do
		for j = i + 1, #PANELS do
			local a, b = panelRects[PANELS[i]], panelRects[PANELS[j]]
			if a and b and G.UI_OVERLAP(a, b) then
				panelOverlap = PANELS[i] .. " x " .. PANELS[j]
			end
		end
		if panelRects[PANELS[i]] and panelRects.coinChip and G.UI_OVERLAP(panelRects[PANELS[i]], panelRects.coinChip) then
			panelOverlap = PANELS[i] .. " x coinChip"
		end
	end
	check(string.format("U5 [%s] 패널끼리 안 겹침", label), panelOverlap == nil, panelOverlap)

	-- 버튼 vs 패널
	local crossOverlap = nil
	for _, key in ipairs(IK) do
		local b = rectOf(gui[key])
		for _, panelKey in ipairs(PANELS) do
			local p = panelRects[panelKey]
			if b and p and G.UI_OVERLAP(b, p) then
				crossOverlap = key .. " x " .. panelKey
			end
		end
	end
	check(string.format("U6 [%s] 버튼이 패널을 덮지 않음", label), crossOverlap == nil, crossOverlap)

	-- 모든 요소가 화면 안 (패널 포함)
	local panelInside = true
	local panelDetail = ""
	for _, key in ipairs(PANELS) do
		local r = panelRects[key]
		if r and (r.x < -0.5 or r.y < -0.5 or r.x + r.w > vp.w + 0.5 or r.y + r.h > vp.h + 0.5) then
			panelInside = false
			panelDetail = string.format("%s %.0f,%.0f %.0fx%.0f", key, r.x, r.y, r.w, r.h)
		end
	end
	check(string.format("U7 [%s] 패널이 화면 안", label), panelInside, panelDetail)
end

-- HUD 상태 갱신 ------------------------------------------------------
G.SET_VIEWPORT(390, 844)
local state = {
	phase = "round",
	timeLeft = 43.2,
	roundLabel = "ROUND 2",
	roundIndex = 2,
	aliveCount = 6,
	board = {
		{ rank = 1, name = "Sparky", coin = 120, isBot = true, isMe = false },
		{ rank = 2, name = "Tester1", coin = 96, isBot = false, isMe = true },
		{ rank = 3, name = "Cog", coin = 80, isBot = true, isMe = false },
	},
	me = { coin = 96, rank = 2, gauge = 74, tokens = 1, alive = true, golden = false },
	event = { label = "COIN RAIN", warning = false },
}
local ok = pcall(function()
	Hud.update(gui, state)
end)
check("U8 HUD 갱신 예외 없음", ok)
check("U9 코인 표시", gui.coinValue.Text == "96", gui.coinValue.Text)
check("U10 순위 표시", gui.rankLabel.Text == "2 / 6", gui.rankLabel.Text)
check("U11 타이머 표시", gui.timerLabel.Text == "0:44", gui.timerLabel.Text)
check("U12 게이지 표시", gui.gaugeText.Text == "74%", gui.gaugeText.Text)
check("U13 토큰 표시", gui.tokenLabel.Text == "◆ 1", gui.tokenLabel.Text)
check("U14 보드 1위 표시", string.find(gui.boardRows[1].Text, "Sparky") ~= nil, gui.boardRows[1].Text)
check("U15 내 행 강조", gui.boardRows[2].TextColor3 ~= nil)
check("U16 이벤트 칩", gui.eventChip.Visible == true)
check("U17 스핀 버튼 문구", gui.spinButton.Text == "SPIN", gui.spinButton.Text)

local spinReady = {
	me = { coin = 10, rank = 1, gauge = 100, tokens = 2, alive = true, golden = true },
	aliveCount = 3,
	board = { { rank = 1, name = "Tester1", coin = 10, isMe = true } },
	phase = "round",
	timeLeft = 12,
	roundLabel = "FINAL",
	event = nil,
}
Hud.update(gui, spinReady)
check("U18 게이지 100 → SPIN! 표시", gui.spinButton.Text == "SPIN!", gui.spinButton.Text)
check("U19 정산 카운트다운 문구", (function()
	Hud.update(gui, { phase = "settle", timeLeft = 3, aliveCount = 4, board = {}, me = nil })
	return string.find(gui.centerInfo.Text, "FLOOR OPENS IN 3") ~= nil
end)(), gui.centerInfo.Text)

print("------------------------------------------------------------")
print(string.format("SLOTBRAWL HUD check: %d passed, %d failed", passed, failed))
if failed > 0 then
	error(string.format("%d checks failed", failed))
end
