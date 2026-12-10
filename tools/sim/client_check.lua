--[[
	SLOTBRAWL · V2 HUD 레이아웃/연출 검사 (헤드리스)

	Hud.build 를 실제로 실행해 화면 좌표를 계산하고 3개 화면 크기에서
	  1) 상단 3패널·슬롯 바·전투 버튼 8개가 화면 안인지
	  2) 서로 겹치지 않는지, 터치 44px 이상인지
	  3) 슬롯 프레임 색(흰/파/금)과 상단 중앙 배치가 지켜지는지
	  4) 상태 갱신 문구와 롤 연출(왼쪽부터 순차 정지)이 맞는지
	를 확인한다.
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

local Config = require(SharedFolder.Config)
local KitTable = require(SharedFolder.KitTable)
local Hud = require(Controllers.Hud)

local player = G.ADD_PLAYER("UIViewer", 2001)
local gui = Hud.build(player.PlayerGui)
check("U1 HUD 생성", gui ~= nil and gui.root ~= nil and #gui.slotCards == 3)

local function rectOf(inst)
	return inst and G.UI_RECT(inst) or nil
end

local function inside(r, vp)
	return r and r.x >= -0.5 and r.y >= -0.5 and r.x + r.w <= vp.w + 0.5 and r.y + r.h <= vp.h + 0.5
end

local PANELS = { "statusPanel", "rollTimer", "koChip", "slotBar", "banner", "centerInfo" }
local BUTTONS = { "attackButton", "skillButton", "ultButton", "guardButton", "dashButton" }
local viewports = {
	{ name = "390x844 세로", w = 390, h = 844 },
	{ name = "844x390 가로", w = 844, h = 390 },
	{ name = "360x640 작은 폰", w = 360, h = 640 },
}

for _, vp in ipairs(viewports) do
	G.SET_VIEWPORT(vp.w, vp.h)
	Hud.applyLayout(gui, Vector2.new(vp.w, vp.h))
	local label = vp.name

	-- 모든 요소를 한 목록으로: 패널 4 + 버튼 5 + 슬롯 카드 3
	local items = {}
	for _, key in ipairs(PANELS) do
		items[#items + 1] = { name = key, rect = rectOf(gui[key]), panel = true }
	end
	for _, key in ipairs(BUTTONS) do
		items[#items + 1] = { name = key, rect = rectOf(gui[key]) }
	end
	for i, card in ipairs(gui.slotCards) do
		items[#items + 1] = { name = "slot" .. i, rect = rectOf(card.button), card = true }
	end

	local allInside, insideDetail = true, ""
	for _, item in ipairs(items) do
		if not inside(item.rect, vp) then
			allInside = false
			insideDetail = string.format("%s %s", item.name, item.rect and string.format("%.0f,%.0f %.0fx%.0f", item.rect.x, item.rect.y, item.rect.w, item.rect.h) or "없음")
		end
	end
	check(string.format("U2 [%s] 패널 6·슬롯 3·버튼 5(14개)가 화면 안", label), allInside and #items == 14, insideDetail)

	local minOk, minDetail = true, ""
	for _, item in ipairs(items) do
		if not item.panel and item.rect and (item.rect.w < 44 or item.rect.h < 44) then
			minOk = false
			minDetail = string.format("%s %.0fx%.0f", item.name, item.rect.w, item.rect.h)
		end
	end
	check(string.format("U3 [%s] 터치 대상 44px 이상(슬롯·버튼 8개)", label), minOk, minDetail)

	local overlap = nil
	for i = 1, #items do
		for j = i + 1, #items do
			local a, b = items[i], items[j]
			-- 슬롯 카드는 slotBar 안에 있는 것이 정상
			local nested = (a.card and b.name == "slotBar") or (b.card and a.name == "slotBar")
			if a.rect and b.rect and not nested and G.UI_OVERLAP(a.rect, b.rect) then
				overlap = a.name .. " x " .. b.name
			end
		end
	end
	check(string.format("U4 [%s] 어떤 요소도 서로 겹치지 않음", label), overlap == nil, overlap)

	-- 슬롯 바: 화면 상단 중앙
	local bar = rectOf(gui.slotBar)
	local centerX = bar.x + bar.w / 2
	check(string.format("U5 [%s] 슬롯 UI가 화면 상단 중앙(가로 중앙 ±2px, 상단 1/4 이내)", label),
		math.abs(centerX - vp.w / 2) <= 2 and bar.y <= vp.h * 0.25 and bar.y >= 0, string.format("cx=%.1f y=%.1f", centerX, bar.y))

	-- 슬롯 카드 순서: 왼쪽부터 1·2·3
	local r1, r2, r3 = rectOf(gui.slotCards[1].button), rectOf(gui.slotCards[2].button), rectOf(gui.slotCards[3].button)
	check(string.format("U6 [%s] 슬롯 카드 1·2·3이 왼쪽→오른쪽 순서", label), r1.x < r2.x and r2.x < r3.x)

	-- 상단 한 줄: 같은 y에 상태·타이머·KO
	local s, t, k = rectOf(gui.statusPanel), rectOf(gui.rollTimer), rectOf(gui.koChip)
	check(string.format("U7 [%s] 상단 3패널 가로 한 줄(상태 | 타이머 | KO)", label),
		s.x + s.w <= t.x and t.x + t.w <= k.x and math.abs(s.y - t.y) <= 10 and math.abs(t.y - k.y) <= 10)
end

-- banner / centerInfo 가 어느 화면에서도 서로 겹치지 않고 슬롯 바와도 분리(회귀: 844x390 에서 92% 겹침)
for _, vp in ipairs(viewports) do
	G.SET_VIEWPORT(vp.w, vp.h)
	Hud.applyLayout(gui, Vector2.new(vp.w, vp.h))
	local b, c, bar = rectOf(gui.banner), rectOf(gui.centerInfo), rectOf(gui.slotBar)
	check(string.format("U7b [%s] banner·centerInfo·slotBar 세로로 분리(겹침 0)", vp.name),
		not G.UI_OVERLAP(b, c) and not G.UI_OVERLAP(b, bar) and not G.UI_OVERLAP(c, bar) and b.y < c.y,
		string.format("banner y=%.0f..%.0f center y=%.0f..%.0f", b.y, b.y + b.h, c.y, c.y + c.h))
	local roll, guard = gui.rollTimer, gui.guardButton
	local rr = rectOf(roll)
	check(string.format("U7c [%s] rollTimer 폭 100 이상 · 글자 15 이하(말줄임 여유)", vp.name),
		rr.w >= 100 and gui.rollLabel.TextSize <= 15 and guard.TextSize <= 15)
end

-- 슬롯 카드는 중앙 기준(AnchorPoint 0.5/0.5): 팝인 스케일과 RollBurst 의 중심이 일치
local anchorOk = true
for _, card in ipairs(gui.slotCards) do
	if card.button.AnchorPoint.X ~= 0.5 or card.button.AnchorPoint.Y ~= 0.5 then
		anchorOk = false
	end
end
check("U7d 슬롯 카드 AnchorPoint = (0.5, 0.5)", anchorOk)

-- 슬롯 프레임 색 ---------------------------------------------------------
local function colorEq(a, b)
	return a and b and math.abs(a.R - b.R) < 0.01 and math.abs(a.G - b.G) < 0.01 and math.abs(a.B - b.B) < 0.01
end
local white, blue, gold = Hud.SLOT_FRAME_COLORS[1], Hud.SLOT_FRAME_COLORS[2], Hud.SLOT_FRAME_COLORS[3]
check("U8 슬롯 프레임 색: 흰색 / 파란색 / 금빛 노랑",
	colorEq(gui.slotCards[1].frameStroke.Color, white) and colorEq(gui.slotCards[2].frameStroke.Color, blue)
		and colorEq(gui.slotCards[1].frameColor, white) and colorEq(gui.slotCards[2].frameColor, blue)
		and colorEq(gui.slotCards[3].frameColor, gold)
		and white.R > 0.9 and white.G > 0.9 and white.B > 0.9
		and blue.B > 0.9 and blue.R < 0.4
		and gold.R > 0.95 and gold.G > 0.7 and gold.B < 0.3)
-- 금빛 스트로크는 UIGradient 에 곱해지므로 바탕은 흰색이어야 주황으로 죽지 않는다
local goldStroke = gui.slotCards[3].frameStroke
local goldGradient = goldStroke:FindFirstChildOfClass("UIGradient")
check("U8b 금빛 프레임: UIGradient 가 있으면 스트로크 바탕은 흰색(이중 승산 방지)",
	(goldGradient ~= nil and colorEq(goldStroke.Color, Color3.new(1, 1, 1))) or (goldGradient == nil and colorEq(goldStroke.Color, gold)))
check("U9 세 프레임 색이 서로 확연히 다름", not colorEq(white, blue) and not colorEq(blue, gold) and not colorEq(white, gold))

-- 갱신 -------------------------------------------------------------------
G.SET_VIEWPORT(390, 844)
Hud.applyLayout(gui, Vector2.new(390, 844))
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
check("U12 KO·스트릭 문구", gui.koLabel.Text == "KO 3 · 🔥2", gui.koLabel.Text)
check("U13 HP 바 64% · 문구", math.abs(gui.hpFill.Size.X.Scale - 0.64) < 0.001 and gui.hpText.Text == "HP 64",
	tostring(gui.hpFill.Size.X.Scale))
check("U14 궁 바 40% · ULT 40%", math.abs(gui.ultFill.Size.X.Scale - 0.4) < 0.001 and gui.ultText.Text == "ULT 40%", gui.ultText.Text)
check("U15 슬롯 카드에 키트 이름 표시", gui.slotCards[1].name.Text == "ELASTIC" and gui.slotCards[2].name.Text == "NITRO"
	and gui.slotCards[3].kitId == "infinite_void")
check("U16 키트 희귀도 색은 카드 안쪽 막대(프레임 색과 분리)",
	colorEq(gui.slotCards[3].rarityBar.BackgroundColor3, KitTable.rarityColor("mythic"))
		and colorEq(gui.slotCards[3].frameColor, gold))
check("U17 활성 슬롯 표시(2번) · 스킬 쿨다운 4.2 → 5 표시",
	gui.slotCards[2].active == true and gui.slotCards[1].active == false and gui.slotCards[2].cdText.Text == "5"
		and gui.slotCards[1].cdText.Text == "")
check("U18 활성 스킬 쿨다운이 SKILL 버튼에 표시", string.find(gui.skillButton.Text, "5") ~= nil, gui.skillButton.Text)
check("U19 궁 100 미만이면 ULT 버튼 대기 문구", gui.ultButton.Text == "ULT", gui.ultButton.Text)

state.me.ultGauge = 100
Hud.update(gui, state)
check("U20 궁 100 → ULT! 강조 + ULT READY", gui.ultButton.Text == "ULT!" and gui.ultText.Text == "ULT READY")

state.me.synergy = { kind = "pair", kitId = "elastic_brawler" }
state.me.slots = { "elastic_brawler", "elastic_brawler", "nitro_striker" }
Hud.update(gui, state)
check("U21 페어 시너지: 같은 키트 카드 2장에 x2", gui.slotCards[1].synergy.Text == "x2" and gui.slotCards[2].synergy.Text == "x2"
	and gui.slotCards[3].synergy.Visible == false)

state.rollIn = 3.2
Hud.update(gui, state)
check("U22 롤 5초 이하: 타이머 골드 테두리 강조", gui.rollUrgent == true and colorEq(gui.rollStroke.Color, gold) and gui.rollLabel.Text == "ROLL 0:04")

state.me.alive = false
state.me.respawnIn = 1.5
Hud.update(gui, state)
check("U23 사망 시 RESPAWN 카운트다운 문구", string.find(gui.centerInfo.Text, "RESPAWN 1.5") ~= nil, gui.centerInfo.Text)

-- 롤 연출: 왼쪽부터 순차 정지 ------------------------------------------------
state.me.alive = true
Hud.update(gui, state)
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
local s1 = gui.slotCards[1].spinning
local s2 = gui.slotCards[2].spinning
local s3 = gui.slotCards[3].spinning
check("U25 첫 정지: 왼쪽(1번)만 멈추고 2·3번은 계속 돈다", s1 == false and s2 == true and s3 == true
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

-- 연출 도중 새 롤이 오면 이전 연출 무시
Hud.playRoll(gui, payload)
GAME.step(first + 0.01)
Hud.playRoll(gui, { slots = { "elastic_brawler", "elastic_brawler", "elastic_brawler" }, rarities = { "common", "common", "common" }, synergy = { kind = "triple", kitId = "elastic_brawler" } })
GAME.step(first + gap * 2 + 1.0)
check("U30 롤 도중 재롤 시 이전 연출 취소 · 최종 값만 반영 · 트리플 x3",
	gui.slotCards[1].kitId == "elastic_brawler" and gui.slotCards[3].kitId == "elastic_brawler"
		and gui.slotCards[2].synergy.Text == "x3" and gui.slotCards[3].spinning == false)

-- 스핀 중에는 슬롯 내용을 서버 상태가 덮어쓰지 않는다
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
end

print("------------------------------------------------------------")
print(string.format("SLOTBRAWL HUD check: %d passed, %d failed", passed, failed))
if failed > 0 then
	error(string.format("%d checks failed", failed))
end
