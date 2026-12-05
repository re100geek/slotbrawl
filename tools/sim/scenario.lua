--[[
	SLOTBRAWL · 서버 로직 헤드리스 시나리오 (Roblox 없이 실행)

	검증 범위
	  A. 부팅: 아레나·원격 이벤트·로비
	  B. 코인: 필드 코인 줍기 / 중앙 머신 점령 / 낙하 패널티
	  C. 전투: 코인 강탈 / 쿨다운 / 3연타 넉백 / 퍼펙트 가드 / 일반 가드
	  D. 스핀 확률: 순위 구간별 별 가중치 → 잭팟 분포
	  E. 스핀 동작: 게이지 소모 / 심볼 효과 / 꽝 환급 / 리롤 토큰 / 스핀 방해
	  F. 매치: 라운드 → 정산(하위 2명) → 결승 → 결과 / 동률 규칙 / HUD 스냅샷
]]

local G = _G
local GAME = G.GAME

local RS = GAME.ReplicatedStorage
local SS = GAME.ServerScriptService
local ServerFolder = SS:WaitForChild("Server")

local Config = require(RS.Shared.Config)
local SpinTable = require(RS.Shared.SpinTable)
local Roster = require(ServerFolder.Roster)
local Net = require(ServerFolder.Net)
local ArenaBuilder = require(ServerFolder.ArenaBuilder)
local CoinService = require(ServerFolder.CoinService)
local CombatService = require(ServerFolder.CombatService)
local SpinService = require(ServerFolder.SpinService)
local BotService = require(ServerFolder.BotService)
local MatchService = require(ServerFolder.MatchService)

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

local function fireCount(name)
	local n = 0
	for _, entry in ipairs(G.FIRE_LOG or {}) do
		if entry.remote == name then
			n = n + 1
		end
	end
	return n
end

local function lastFire(name)
	for i = #(G.FIRE_LOG or {}), 1, -1 do
		local entry = G.FIRE_LOG[i]
		if entry.remote == name then
			return entry
		end
	end
	return nil
end

local function fireWithTarget(name, target)
	for i = #(G.FIRE_LOG or {}), 1, -1 do
		local entry = G.FIRE_LOG[i]
		if entry.remote == name and entry.target == target then
			return entry
		end
	end
	return nil
end

local function advance(seconds, stepSize)
	local step = stepSize or 0.1
	local left = seconds
	while left > 0 do
		local dt = math.min(step, left)
		GAME.step(dt)
		MatchService.update(dt)
		left = left - dt
	end
end

local function hrpOf(player)
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart")
end

local function place(player, position, lookAt)
	local hrp = hrpOf(player)
	if hrp then
		if lookAt then
			hrp.CFrame = CFrame.new(position, lookAt)
		else
			hrp.CFrame = CFrame.new(position)
		end
	end
end

print("=== SLOTBRAWL boot ===")
GAME.runMain()
GAME.step(0.2)
GAME.step(0.2)

-- A. 부팅 -------------------------------------------------------------
local arena = workspace:FindFirstChild("SLOTBRAWL_Arena")
check("A1 아레나 폴더 생성", arena ~= nil)
check("A2 바닥 파트", arena and arena:FindFirstChild("Floor") ~= nil)
check("A3 코인 머신", arena and arena:FindFirstChild("CoinMachine") ~= nil)
check("A4 스폰 위치", arena and arena:FindFirstChild("SpawnLocation") ~= nil)
local padCount = 0
if arena then
	local children = arena:GetChildren()
	for _, child in ipairs(children) do
		if string.sub(child.Name, 1, 3) == "Pad" then
			padCount = padCount + 1
		end
	end
end
check("A5 스폰 패드 8개", padCount == Config.Match.MaxActors, padCount)

local remotesFolder = RS:FindFirstChild("Remotes")
check("A6 Remotes 폴더", remotesFolder ~= nil)
local allRemotes = true
for _, name in ipairs(Net.NAMES) do
	if not (remotesFolder and remotesFolder:FindFirstChild(name)) then
		allRemotes = false
	end
end
check("A7 원격 이벤트 5종", allRemotes)
check("A8 초기 페이즈 lobby", MatchService.phase == "lobby", MatchService.phase)

-- 참가자 -------------------------------------------------------------
local p1 = G.ADD_PLAYER("Tester1", 1001)
local p2 = G.ADD_PLAYER("Tester2", 1002)
GAME.step(0.1)
GAME.step(0.6) -- 캐릭터 스폰 지연(0.15s) 텔레포트를 먼저 흘려보낸다

local a1 = Roster.actorForPlayer(p1)
local a2 = Roster.actorForPlayer(p2)
check("A9 플레이어 명부 등록", a1 ~= nil and a2 ~= nil)
check("A10 시작 코인 0", a1 and a1.coin == 0, a1 and a1.coin)

-- B. 코인 -------------------------------------------------------------
local startCoin = a1.coin
place(p1, Vector3.new(10, 3, 10))
CoinService.spawnAt(Vector3.new(10, 1.6, 10), 1, 30, "field")
CoinService.update(0.05)
check("B1 필드 코인 줍기", a1.coin == startCoin + 1, a1.coin)
check("B2 줍기 스핀 충전", a1.gauge >= Config.Coin.SpinChargeOnPickup - 0.001, a1.gauge)

a1.coin = 0
place(p1, Vector3.new(0, 3, 0))
CoinService.update(1.05)
check("B3 중앙 머신 +1/s", a1.coin >= 1, a1.coin)
place(p1, Vector3.new(30, 3, 30))
CoinService.update(0.5)
local machineCoins = a1.coin
CoinService.update(1.2)
check("B4 머신 밖에서는 보너스 없음", a1.coin == machineCoins, a1.coin)

a1.coin = 10
place(p1, Vector3.new(10, -30, 10))
advance(0.2)
check("B5 낙하 패널티 -3", a1.coin == 10 - Config.Combat.VoidPenalty, a1.coin)
check("B6 낙하 후 복귀", Roster.position(a1).Y > Config.Arena.VoidY + 2, Roster.position(a1).Y)

-- C. 전투 -------------------------------------------------------------
Roster.clearBots()
place(p2, Vector3.new(-34, 3, -34)) -- 두 번째 플레이어를 사거리 밖으로
local dummy = Roster.addBot("Dummy")
dummy.bot.pos = Vector3.new(10, Config.Arena.FloorY + 1.6, 10)
Roster.setCoin(dummy, 20)
a1.coin = 5
a1.gauge = 0
a1.alive = true
place(p1, Vector3.new(10, 3, 16), Vector3.new(10, 3, 10))
GAME.step(0.4)
a1.attackReadyAt = 0
a1.stunUntil = 0

local ok, amount = CombatService.attack(a1)
check("C1 공격 성공", ok == true, tostring(ok))
check("C2 코인 강탈 2 (20의 10%, 최소1 최대3)", amount == 2, amount)
check("C3 피해자 코인 감소", dummy.coin == 18, dummy.coin)
check("C4 공격자 코인 증가", a1.coin == 7, a1.coin)
check("C5 공격 게이지 +6", a1.gauge >= Config.Spin.Charge.hit - 0.001, a1.gauge)
check("C6 피해자 게이지 +4", dummy.gauge >= Config.Spin.Charge.victim - 0.001, dummy.gauge)

local again = CombatService.attack(a1)
check("C7 쿨다운 중 공격 거부", again == false, tostring(again))

GAME.step(0.4)
local before = dummy.coin
local ok2, amt2 = CombatService.attack(a1)
check("C8 두 번째 타격", ok2 == true and a1.combo == 2, a1.combo)
GAME.step(0.4)
local ok3 = CombatService.attack(a1)
check("C9 세 번째 타격 = 넉백", ok3 == true and a1.combo == 3, a1.combo)

-- 퍼펙트 가드 ---------------------------------------------------------
dummy.bot.pos = Vector3.new(10, Config.Arena.FloorY + 1.6, 10)
a1.coin = 5
dummy.coin = 0
a1.tokens = 0
a1.gauge = 0
a1.alive = true
a1.invulnUntil = 0
place(p1, Vector3.new(10, 3, 16), Vector3.new(10, 3, 10))
CombatService.guard(a1, true)
GAME.step(0.05)
local result = CombatService.applyHit(dummy, a1, false)
check("C10 퍼펙트 가드 판정", result == "perfect", result)
check("C11 퍼펙트 가드 코인 +2", a1.coin == 7, a1.coin)
check("C12 퍼펙트 가드 리롤 토큰", a1.tokens == 1, a1.tokens)
check("C13 퍼펙트 가드 게이지 +20", a1.gauge >= Config.Spin.Charge.perfectGuard - 0.001, a1.gauge)
check("C14 공격자 경직", dummy.stunUntil > Roster.now())

-- 일반 가드 -----------------------------------------------------------
GAME.step(0.6)
CombatService.guard(a1, true)
GAME.step(0.5)
local guardCoins = a1.coin
local blocked = CombatService.applyHit(dummy, a1, false)
check("C15 일반 가드 = 블록", blocked == "block", blocked)
check("C16 블록은 코인 변화 없음", a1.coin == guardCoins, a1.coin)
CombatService.guard(a1, false)
check("C17 가드 해제", Roster.isGuarding(a1) == false)

-- D. 스핀 확률 --------------------------------------------------------
local rng = SpinTable.newRng(20261205)
local stats = {
	top = { jackpot = 0, total = 0 },
	mid = { jackpot = 0, total = 0 },
	low = { jackpot = 0, total = 0 },
}
local badReel = false
local kindCount = { blank = 0, pair = 0, triple = 0, jackpot = 0, mega = 0 }
local ITER = 20000
for _, tier in ipairs({ "top", "mid", "low" }) do
	local weight = (tier == "top" and 0.08) or (tier == "low" and 0.18) or 0.12
	for _ = 1, ITER do
		local outcome = SpinTable.roll(rng, weight)
		stats[tier].total = stats[tier].total + 1
		if outcome.kind == "jackpot" or outcome.kind == "mega" then
			stats[tier].jackpot = stats[tier].jackpot + 1
		end
		if tier == "mid" then
			kindCount[outcome.kind] = (kindCount[outcome.kind] or 0) + 1
		end
		for _, reel in ipairs(outcome.reels) do
			if not SpinTable.Symbols[reel] then
				badReel = true
			end
		end
	end
end
local function pct(a, b)
	return a / b * 100
end
local topRate = pct(stats.top.jackpot, stats.top.total)
local midRate = pct(stats.mid.jackpot, stats.mid.total)
local lowRate = pct(stats.low.jackpot, stats.low.total)
check("D1 릴 심볼 전부 유효", badReel == false)
check("D2 상위권 잭팟 ≈1.8%", topRate > 1.2 and topRate < 2.6, string.format("%.2f%%", topRate))
check("D3 중위권 잭팟 ≈4.0%", midRate > 3.2 and midRate < 5.0, string.format("%.2f%%", midRate))
check("D4 하위권 잭팟 ≈8.6%", lowRate > 7.2 and lowRate < 10.2, string.format("%.2f%%", lowRate))
check("D5 하위권이 상위권보다 잭팟 확률 높음", lowRate > topRate * 2, string.format("%.1f vs %.1f", lowRate, topRate))
local blankRate = pct(kindCount.blank or 0, ITER)
check("D6 중위권 꽝 ≈33%", blankRate > 26 and blankRate < 40, string.format("%.1f%%", blankRate))
check("D7 2개/3개 일치 존재", (kindCount.pair or 0) > 0 and (kindCount.triple or 0) > 0)
check("D8 별 2개는 잭팟", SpinTable.evaluate({ "star", "star", "flame" }).kind == "jackpot")
check("D9 별 3개는 메가", SpinTable.evaluate({ "star", "star", "star" }).kind == "mega")
check("D10 별 1개 + 같은 심볼 2개 = 3개 일치", SpinTable.evaluate({ "star", "flame", "flame" }).kind == "triple")
check("D11 별 0 + 모두 다름 = 꽝", SpinTable.evaluate({ "flame", "speed", "shield" }).kind == "blank")
check("D12 순위 구간 가중치 8/12/18", SpinTable.starWeightFor(1, 8) == 0.08
	and SpinTable.starWeightFor(4, 8) == 0.12
	and SpinTable.starWeightFor(7, 8) == 0.18)

-- E. 스핀 동작 --------------------------------------------------------
local function stepSpin(seconds)
	GAME.step(seconds)
	SpinService.update(0.02)
end

local spinner = Roster.addBot("Spinner")
spinner.bot.pos = Vector3.new(-20, Config.Arena.FloorY + 1.6, 0)
spinner.coin = 0
spinner.gauge = Config.Spin.GaugeMax
spinner.tokens = 0
spinner.alive = true

local didSpin, outcome = SpinService.spin(spinner)
check("E1 게이지 100 → 스핀 가능", didSpin == true, tostring(outcome))
check("E2 스핀 시 게이지 소모", spinner.gauge == 0, spinner.gauge)
check("E3 스핀 중 공격 불가", CombatService.attack(spinner) == false)
check("E4 스핀 중 재스핀 거부", SpinService.spin(spinner) == false)
check("E5 릴 3개", spinner.pendingSpin and #spinner.pendingSpin.reels == 3)

-- 플레이어에게 스핀 결과가 전송되는지 (연출용)
a1.alive = true
a1.spinUntil = 0
a1.gauge = Config.Spin.GaugeMax
SpinService.spin(a1)
local spinFire = lastFire("Spin")
check("E6 클라이언트에 스핀 결과 전송", spinFire ~= nil and spinFire.target == "Tester1")

-- 심볼 효과: 화염 2개 = 공격 +30%, 화상 +1, 8초
spinner.pendingSpin.outcome = { kind = "pair", symbol = "flame", tier = 2, stars = 0 }
spinner.pendingSpin.reels = { "flame", "flame", "speed" }
stepSpin(Config.Spin.Windup + 0.05)
local statsEff = Roster.effective(spinner)
check("E7 화염 2개 → 공격 +30%", math.abs(statsEff.attack - 0.30) < 0.001, statsEff.attack)
check("E8 화염 2개 → 화상 +1", statsEff.burn == 1, statsEff.burn)
check("E9 버프 지속 8초", #spinner.buffs == 1 and spinner.buffs[1].endsAt > Roster.now())

-- 꽝: 3초 기본 효과 + 게이지 50% 환급
spinner.pendingSpin = nil
spinner.buffs = {}
spinner.spinUntil = 0
spinner.gauge = Config.Spin.GaugeMax
SpinService.spin(spinner)
spinner.pendingSpin.outcome = { kind = "blank", symbol = nil, tier = 0, stars = 0 }
spinner.pendingSpin.reels = { "flame", "speed", "shield" }
stepSpin(Config.Spin.Windup + 0.05)
check("E10 꽝 → 게이지 50% 환급", math.abs(spinner.gauge - 50) < 2.5, spinner.gauge)
check("E11 꽝 → 3초 기본 효과", #spinner.buffs >= 1)

-- 잭팟: 골든 모드 (코인 2배, 게이지 +50)
spinner.pendingSpin = nil
spinner.buffs = {}
spinner.spinUntil = 0
spinner.gauge = Config.Spin.GaugeMax
spinner.tokens = 0
SpinService.spin(spinner)
spinner.pendingSpin.outcome = { kind = "jackpot", symbol = "star", tier = 2, stars = 2 }
spinner.pendingSpin.reels = { "star", "star", "flame" }
local coinsBefore = spinner.coin
stepSpin(Config.Spin.Windup + 0.05)
check("E12 잭팟 → 골든 모드", spinner.goldenUntil > Roster.now())
check("E13 골든 → 게이지 +50", spinner.gauge >= 48, spinner.gauge)
Roster.gain(spinner, 1, "test")
check("E14 골든 → 코인 획득 2배", spinner.coin - coinsBefore == 2, spinner.coin - coinsBefore)

-- 리롤 토큰
spinner.pendingSpin = nil
spinner.spinUntil = 0
spinner.gauge = Config.Spin.GaugeMax
spinner.tokens = 1
SpinService.spin(spinner)
stepSpin(Config.Spin.Windup + 0.02)
local reelsBefore = { spinner.pendingSpin.reels[1], spinner.pendingSpin.reels[2], spinner.pendingSpin.reels[3] }
local okReroll = SpinService.reroll(spinner, 1)
check("E15 토큰으로 리롤", okReroll == true)
check("E16 토큰 차감", spinner.tokens == 0, spinner.tokens)
check("E17 릴 1개만 교체", spinner.pendingSpin.reels[2] == reelsBefore[2] and spinner.pendingSpin.reels[3] == reelsBefore[3])
check("E18 토큰 없으면 리롤 불가", SpinService.reroll(spinner, 2) == false)
spinner.tokens = 1
check("E19 잘못된 릴 번호 거부", SpinService.reroll(spinner, 9) == false)
stepSpin(Config.Spin.RerollWindow + 3)
check("E20 리롤 창 만료 후 거부", SpinService.reroll(spinner, 1) == false)

-- 토큰 상한
spinner.tokens = Config.Spin.MaxTokens
local granted = SpinService.grantToken(spinner, "test")
check("E21 토큰 최대 2개", granted == false and spinner.tokens == Config.Spin.MaxTokens, spinner.tokens)

-- 스핀 방해: 스핀 중 피격 → 공격자 리롤 토큰
spinner.tokens = 0
spinner.gauge = Config.Spin.GaugeMax
spinner.spinUntil = 0
spinner.invulnUntil = 0
a1.tokens = 0
a1.alive = true
a1.stunUntil = 0
dummy.bot.pos = Vector3.new(-20, Config.Arena.FloorY + 1.6, 2)
SpinService.spin(spinner)
local beforeTokens = a1.tokens
CombatService.applyHit(a1, spinner, false)
check("E22 스핀 중 피격 → 공격자 리롤 토큰", a1.tokens == beforeTokens + 1, a1.tokens)

Roster.clearBots()
CoinService.reset()

-- F. 매치 -------------------------------------------------------------
MatchService.beginMatch()
GAME.step(0.05)
MatchService.update(0.05)

local actorIds = Roster.all()
check("F1 매치 시작 8명", #actorIds == Config.Match.MaxActors, #actorIds)
local botCount = 0
for _, actor in ipairs(actorIds) do
	if actor.isBot then
		botCount = botCount + 1
	end
end
check("F2 봇 7명 채움", botCount == Config.Match.MaxActors - 2, botCount)
check("F3 R1 시작", MatchService.phase == "round" and MatchService.roundIndex == 1, MatchService.phase)
check("F4 라운드 시간 60초", math.abs(MatchService.timeLeft() - 60) < 1.0, MatchService.timeLeft())

local roundFire = lastFire("Announce")
check("F5 라운드 배너 전송", roundFire ~= nil and roundFire.args and roundFire.args[1].kind == "round")

-- 봇 이동 검증
local botActor = nil
for _, actor in ipairs(Roster.all()) do
	if actor.isBot then
		botActor = actor
		break
	end
end
local beforePos = botActor.bot.pos
advance(1.0)
local moved = (botActor.bot.pos - beforePos).Magnitude
check("F6 봇이 움직인다", moved > 0.5, moved)
local inside = true
for _, actor in ipairs(Roster.all()) do
	if actor.isBot then
		local flat = Vector3.new(actor.bot.pos.X, 0, actor.bot.pos.Z)
		if flat.Magnitude > ArenaBuilder.radius + 1 then
			inside = false
		end
	end
end
check("F7 봇이 아레나 밖으로 나가지 않는다", inside)

-- 라운드 종료 직전에 코인을 결정적으로 세팅 → 하위 2명을 확정
local radiusBefore = ArenaBuilder.radius
advance(MatchService.timeLeft() - 1.5, 0.5)
local rankNow = Roster.ranks(true)
for index, actor in ipairs(rankNow) do
	Roster.setCoin(actor, 200 - index * 10)
end
local expectedA = rankNow[#rankNow]
local expectedB = rankNow[#rankNow - 1]
advance(2.0, 0.5)
check("F8 라운드 종료 → settle", MatchService.phase == "settle", MatchService.phase)
check("F9 정산 5초 카운트다운", MatchService.timeLeft() <= Config.Match.SettleTime + 0.1)
local pending = MatchService.pendingElimination
check("F10 정산 대상 2명", pending and #pending == 2, pending and #pending)
local pendingMatches = false
if pending and #pending == 2 then
	pendingMatches = (pending[1] == expectedA and pending[2] == expectedB)
		or (pending[2] == expectedA and pending[1] == expectedB)
end
check("F11 정산 대상이 코인 하위 2명", pendingMatches)
advance(Config.Match.SettleTime + 0.2, 0.5)
check("F12 하위 2명 탈락", expectedA.alive == false and expectedB.alive == false)
check("F13 생존 6명", Roster.aliveCount() == 6, Roster.aliveCount())
check("F14 R2 시작", MatchService.roundIndex == 2 and MatchService.phase == "round", MatchService.roundIndex)
check("F15 아레나 축소", ArenaBuilder.radius <= radiusBefore, ArenaBuilder.radius)

-- HUD 스냅샷
local snapshot = Roster.snapshot(p1)
check("F16 스냅샷 보드 6명", #snapshot.board == 6, #snapshot.board)
check("F17 스냅샷 내 정보", snapshot.me ~= nil and snapshot.me.coin == a1.coin)
check("F18 스냅샷 코인 내림차순", (snapshot.board[1].coin >= snapshot.board[#snapshot.board].coin))
local stateFire = fireWithTarget("State", "Tester1")
check("F19 State 원격 전송", stateFire ~= nil and stateFire.args ~= nil)

-- 동률 규칙: 같은 코인이면 마지막 획득이 늦은 쪽이 아래
local aliveNow = Roster.ranks(true)
if #aliveNow >= 2 then
	local tieA, tieB = aliveNow[1], aliveNow[2]
	tieA.coin, tieA.lastGain = 50, 10
	tieB.coin, tieB.lastGain = 50, 20
	local tieRanks = Roster.ranks(true)
	local rankA, rankB
	for _, actor in ipairs(tieRanks) do
		if actor == tieA then
			rankA = actor.rank
		end
		if actor == tieB then
			rankB = actor.rank
		end
	end
	check("F20 동률은 늦게 획득한 쪽이 아래", rankA ~= nil and rankB ~= nil and rankA < rankB,
		string.format("%s/%s", tostring(rankA), tostring(rankB)))
end

-- R2, R3, 결승 진행
advance(MatchService.timeLeft() + 0.2, 0.5)
advance(Config.Match.SettleTime + 0.2, 0.5)
check("F21 R3 시작 후 생존 4명", Roster.aliveCount() == 4, Roster.aliveCount())
advance(MatchService.timeLeft() + 0.2, 0.5)
advance(Config.Match.SettleTime + 0.2, 0.5)
check("F22 결승 진출 2명", Roster.aliveCount() == 2, Roster.aliveCount())
check("F23 결승 라운드", MatchService.roundIndex == #Config.Match.Rounds, MatchService.roundIndex)

advance(MatchService.timeLeft() + 0.3, 0.5)
check("F24 결과 페이즈", MatchService.phase == "results", MatchService.phase)
local winner = Roster.ranks(true)[1]
check("F25 우승자는 코인 1위", MatchService.winner == winner)
local resultsFire = lastFire("Announce")
check("F26 결과 배너", resultsFire ~= nil and resultsFire.args[1].kind == "results")

advance(Config.Match.ResultsTime + 0.3, 0.5)
advance(Config.Match.LobbyTime + 0.3, 0.5)
check("F27 새 매치 자동 시작", MatchService.roundIndex >= 1 or MatchService.phase == "round", MatchService.phase)
check("F28 재시작 시 전원 생존", Roster.aliveCount() == #Roster.all(), Roster.aliveCount())

-- 플레이어 이탈
G.REMOVE_PLAYER(p2)
GAME.step(0.1)
check("F29 이탈 시 명부 정리", Roster.actorForPlayer(p2) == nil)

print("------------------------------------------------------------")
print(string.format("SLOTBRAWL sim: %d passed, %d failed", passed, failed))
if failed > 0 then
	error(string.format("%d checks failed", failed))
end
