--[[
	SLOTBRAWL · 참가자 명부 (플레이어 + 봇)

	V2 FFA: HP/KO/스트릭/궁극기 게이지/3슬롯/컷씬 잠금의 단일 진실 공급원(source of truth).
	(코인/스핀 게이지/버프는 Step 3 서바이벌용으로 보존)
	다른 서비스는 여기 함수로만 값을 바꾼다.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local SpinTable = require(Shared:WaitForChild("SpinTable"))

local Roster = {}

Roster.actors = {}
Roster.order = {}
Roster.matchStartedAt = os.clock()

-- MatchService 가 갱신하는 공유 진행 상태. SpinService/CoinService 는 MatchService 를
-- require 하지 않고(순환 방지) 여기서만 읽는다.
Roster.phase = "lobby"
Roster.roundIndex = 0
Roster.roundStartedAt = 0
Roster.dangerCount = 0

local botIdCounter = 0

function Roster.now()
	return os.clock()
end

function Roster.all()
	local out = {}
	for _, id in ipairs(Roster.order) do
		local actor = Roster.actors[id]
		if actor then
			table.insert(out, actor)
		end
	end
	return out
end

function Roster.aliveActors()
	local out = {}
	for _, actor in ipairs(Roster.all()) do
		if actor.alive then
			table.insert(out, actor)
		end
	end
	return out
end

function Roster.aliveCount()
	local n = 0
	for _, actor in ipairs(Roster.all()) do
		if actor.alive then
			n = n + 1
		end
	end
	return n
end

-- 각성(버서크) 버프 상태: 살아 있고 awakenUntil 이 남아 있을 때만 true(만료·사망·리셋이면 자동 false)
function Roster.awakened(actor)
	return actor ~= nil and actor.alive == true and (actor.awakenUntil or 0) > Roster.now()
end

-- 각성 중 걷기 속도 배율(아니면 1)
function Roster.awakenSpeedMul(actor)
	return Roster.awakened(actor) and (1 + Config.Awaken.SpeedBonus) or 1
end

function Roster.byId(id)
	return Roster.actors[id]
end

function Roster.actorForPlayer(player)
	for _, actor in ipairs(Roster.all()) do
		if actor.player == player then
			return actor
		end
	end
	return nil
end

-- V2 FFA 상태 필드(조인 시 초기값). 리스폰은 슬롯·게이지를 유지하므로 FfaService 가 필요한 것만 되돌린다.
local function ffaFields()
	local maxHp = Config.FFA.MaxHP
	return {
		hp = maxHp,
		maxHp = maxHp,
		ko = 0,
		streak = 0,
		ultGauge = 0,
		slots = {},
		slotRarities = {},
		activeSlot = 1,
		synergy = { kind = nil, kitId = nil },
		skillReadyAt = { 0, 0, 0 },
		slotSwapReadyAt = 0,
		lockSlot = nil, -- 다음 자동 롤에서 유지할 슬롯 번호(롤 한 번에 해제)
		lockReadyAt = 0,
		lockBlockUntil = 0,
		cutsceneUntil = 0,
		castUntil = 0,
		respawnAt = 0,
		lastHitBy = nil,
		lastHitAt = 0,
		pityRolls = 0,
		pendingRoll = nil,
		skipNextRoll = false,
		pendingUlt = nil,
		awakenUntil = 0,
		awakenKitId = nil,
		downAt = 0,
		downUntil = 0,
		mode = Config.DefaultMode,
		ultUsedThisMatch = 0,
	}
end

local function baseActor(name, isBot)
	local actor = ffaFields()
	for key, value in pairs({
		id = nil,
		name = name,
		isBot = isBot,
		player = nil,
		coin = Config.Coin.StartCoins,
		alive = true,
		gauge = 0,
		tokens = 0,
		lastGain = 0,
		rank = 0,
		buffs = {},
		goldenUntil = 0,
		spinUntil = 0,
		spinReadyAt = 0,
		guardStart = 0,
		guardReadyAt = 0,
		cutscenePartner = nil,
		cutsceneCasterId = nil,
		guardUntil = 0,
		attackReadyAt = 0,
		stunUntil = 0,
		invulnUntil = 0,
		combo = 0,
		comboAt = 0,
		flawless = 0,
		pendingSpin = nil,
		dashReadyAt = 0,
		machineTime = 0,
		eliminatedAt = 0,
		rankAtEnd = nil,
		-- 세션 통계(매치가 바뀌어도 유지). DataStore 영속화는 M2 범위라 서버 재접속 시 초기화된다.
		matchesPlayed = 0,
		firstSpinDone = false,
		-- 매치 통계(resetMatch 에서 초기화)
		nonJackpotSpins = 0,
		pityCount = 0,
		perfectGuards = 0,
		onboard = false,
		onboardStep = nil,
		onboardStartedAt = 0,
		onboardCoinFx = false,
		onboardBanner = false,
		joinedAt = Roster.now(),
		bot = nil,
	}) do
		actor[key] = value
	end
	return actor
end

function Roster.addPlayer(player)
	local existing = Roster.actorForPlayer(player)
	if existing then
		return existing
	end
	local actor = baseActor(player.Name, false)
	actor.id = "P:" .. tostring(player.UserId)
	actor.player = player
	Roster.actors[actor.id] = actor
	table.insert(Roster.order, actor.id)
	return actor
end

function Roster.removePlayer(player)
	for i, id in ipairs(Roster.order) do
		local actor = Roster.actors[id]
		if actor and actor.player == player then
			table.remove(Roster.order, i)
			Roster.actors[id] = nil
			return actor
		end
	end
	return nil
end

function Roster.addBot(name)
	botIdCounter = botIdCounter + 1
	local actor = baseActor(name or ("BOT" .. botIdCounter), true)
	actor.id = "B:" .. tostring(botIdCounter)
	actor.bot = {
		pos = Vector3.new(0, Config.Arena.FloorY + 3, 0),
		vel = Vector3.new(0, 0, 0),
		targetId = nil,
		nextThink = 0,
		nextAttack = 0,
		guardUntil = 0,
		model = nil,
		wander = Vector3.new(0, 0, 0),
	}
	Roster.actors[actor.id] = actor
	table.insert(Roster.order, actor.id)
	return actor
end

function Roster.clearBots()
	for i = #Roster.order, 1, -1 do
		local id = Roster.order[i]
		local actor = Roster.actors[id]
		if actor and actor.isBot then
			if actor.bot and actor.bot.model then
				actor.bot.model:Destroy()
			end
			table.remove(Roster.order, i)
			Roster.actors[id] = nil
		end
	end
end

function Roster.resetMatch()
	botIdCounter = 0
	Roster.matchStartedAt = Roster.now()
	for _, actor in ipairs(Roster.all()) do
		actor.coin = Config.Coin.StartCoins
		actor.alive = true
		actor.gauge = 0
		actor.tokens = 0
		actor.lastGain = 0
		actor.rank = 0
		actor.buffs = {}
		actor.goldenUntil = 0
		actor.spinUntil = 0
		actor.guardStart = 0
		actor.guardUntil = 0
		actor.stunUntil = 0
		actor.invulnUntil = 0
		actor.combo = 0
		actor.comboAt = 0
		actor.flawless = 0
		actor.pendingSpin = nil
		actor.dashReadyAt = 0
		actor.lockSlot = nil
		actor.lockReadyAt = 0
		actor.lockBlockUntil = 0
		actor.machineTime = 0
		actor.eliminatedAt = 0
		actor.rankAtEnd = nil
		actor.nonJackpotSpins = 0
		actor.pityCount = 0
		actor.perfectGuards = 0
		actor.onboard = false
		actor.onboardStep = nil
		actor.onboardStartedAt = 0
		actor.onboardCoinFx = false
		actor.onboardBanner = false
	end
end

----------------------------------------------------------------- 코인
function Roster.gain(actor, amount, reason)
	if not actor or not actor.alive or amount == 0 then
		return 0
	end
	local value = amount
	-- 골든 배율은 "새로 생기는" 코인(줍기·머신)에만 적용한다. 타격 이전·퍼펙트 가드 보전은 제외.
	if actor.goldenUntil > Roster.now() and Roster.GOLDEN_REASONS[reason] then
		value = value * Config.Spin.GoldenCoinMul
	end
	if value < 0 then
		value = math.max(value, -actor.coin)
	end
	actor.coin = math.max(0, actor.coin + value)
	if value > 0 then
		actor.lastGain = Roster.now()
	end
	return value
end

Roster.GOLDEN_REASONS = { pickup = true, machine = true }

-- 제로섬 이전: from 이 가진 만큼만 옮기고 합계는 변하지 않는다. 골든 배율 없음.
function Roster.transfer(fromActor, toActor, amount, reason)
	if not fromActor or not toActor then
		return 0
	end
	local actual = math.min(fromActor.coin, math.max(0, math.floor(amount or 0)))
	if actual <= 0 then
		return 0
	end
	fromActor.coin = fromActor.coin - actual
	toActor.coin = toActor.coin + actual
	toActor.lastGain = Roster.now()
	return actual
end

function Roster.setCoin(actor, value)
	actor.coin = math.max(0, math.floor(value))
	actor.lastGain = Roster.now()
end

-- 피격 시 떨구는 코인 수 (기획안 3장: 10%, 히트당 최소1 최대3, 1위는 최대4)
function Roster.stealAmount(victim, isLeader, protect)
	local raw = math.floor(victim.coin * Config.Combat.StealPercent)
	local cap = isLeader and Config.Combat.StealMaxLeader or Config.Combat.StealMax
	local amount = math.clamp(raw, Config.Combat.StealMin, cap)
	amount = math.min(amount, victim.coin)
	if protect and protect > 0 then
		amount = math.floor(amount * (1 - protect) + 0.5)
	end
	return math.max(0, amount)
end

----------------------------------------------------------------- 버프
function Roster.addBuff(actor, symbol, tier, duration, extra)
	local now = Roster.now()
	local buff = {
		symbol = symbol,
		tier = tier,
		endsAt = now + duration,
		kind = extra and extra.kind or "symbol",
	}
	-- 같은 심볼은 새 결과로 교체(중복 누적 방지)
	local replaced = false
	for i, existing in ipairs(actor.buffs) do
		if existing.symbol == symbol then
			actor.buffs[i] = buff
			replaced = true
			break
		end
	end
	if not replaced then
		table.insert(actor.buffs, buff)
	end
	while #actor.buffs > Config.Spin.MaxBuffs do
		table.remove(actor.buffs, 1)
	end
	return buff
end

function Roster.purgeBuffs()
	local now = Roster.now()
	for _, actor in ipairs(Roster.all()) do
		local kept = {}
		for _, buff in ipairs(actor.buffs) do
			if buff.endsAt > now then
				table.insert(kept, buff)
			end
		end
		actor.buffs = kept
		if actor.goldenUntil <= now then
			actor.goldenUntil = 0
		end
	end
end

-- 현재 유효한 버프를 합산한 스탯
function Roster.effective(actor)
	local now = Roster.now()
	local stats = {
		attack = 0,
		burn = 0,
		speed = 0,
		dashCd = 0,
		guardLoss = 0,
		guardRange = 0,
		magnet = 0,
		knockback = 0,
		burst = false,
		dashAttack = false,
		blast = false,
		stealCoin = false,
		golden = actor.goldenUntil > now,
	}
	for _, buff in ipairs(actor.buffs) do
		if buff.endsAt > now and buff.kind == "blank" then
			stats.attack = math.max(stats.attack, 0.15)
		end
		if buff.endsAt > now and buff.kind == "symbol" then
			local sym = SpinTable.Symbols[buff.symbol]
			local effect = sym and (buff.tier >= 3 and sym.triple or sym.pair) or nil
			if effect then
				stats.attack = math.max(stats.attack, effect.attack or 0)
				stats.burn = math.max(stats.burn, effect.burn or 0)
				stats.speed = math.max(stats.speed, effect.speed or 0)
				stats.dashCd = math.max(stats.dashCd, effect.dashCd or 0)
				stats.guardLoss = math.max(stats.guardLoss, effect.guardLoss or 0)
				stats.guardRange = math.max(stats.guardRange, effect.guardRange or 0)
				stats.magnet = math.max(stats.magnet, effect.magnet or 0)
				stats.knockback = math.max(stats.knockback, effect.knockback or 0)
				if effect.burst then
					stats.burst = true
				end
				if effect.dashAttack then
					stats.dashAttack = true
				end
				if effect.blast then
					stats.blast = true
				end
				if effect.stealCoin then
					stats.stealCoin = true
				end
			end
		end
	end
	if stats.golden then
		stats.attack = stats.attack + Config.Spin.GoldenAttack
	end
	return stats
end

----------------------------------------------------------------- 위치
function Roster.position(actor)
	if not actor then
		return Vector3.new(0, 0, 0)
	end
	if actor.isBot then
		return actor.bot and actor.bot.pos or Vector3.new(0, 0, 0)
	end
	local character = actor.player and actor.player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if hrp then
		return hrp.Position
	end
	return Vector3.new(0, Config.Arena.FloorY + 3, 0)
end

function Roster.isGuarding(actor)
	return actor.guardUntil > Roster.now()
end

----------------------------------------------------------------- 순위
-- 코인 내림차순, 동률은 마지막 코인 획득이 늦은 쪽이 아래 (기획안 3장)
function Roster.ranks(aliveOnly)
	local list = aliveOnly and Roster.aliveActors() or Roster.all()
	table.sort(list, function(a, b)
		if a.coin == b.coin then
			if a.lastGain == b.lastGain then
				return a.name < b.name
			end
			return a.lastGain < b.lastGain
		end
		return a.coin > b.coin
	end)
	for index, actor in ipairs(list) do
		actor.rank = index
	end
	return list
end

function Roster.rankOf(actor)
	if not actor or not actor.alive then
		return 0
	end
	Roster.ranks(true)
	return actor.rank
end

-- V2 FFA HUD 스냅샷. rollIn(다음 글로벌 롤까지 초)은 SlotService 소유라 FfaService 가 채운다.
-- FFA 순위표(KO > 스트릭 > 이름). 24명이어도 HUD 틱당 한 번만 정렬하도록 호출부가 결과를 재사용한다.
function Roster.ffaRanking()
	local list = Roster.all()
	table.sort(list, function(a, b)
		if a.ko == b.ko then
			if a.streak == b.streak then
				return a.name < b.name
			end
			return a.streak > b.streak
		end
		return a.ko > b.ko
	end)
	return list
end

-- ranking 을 넘기면 다시 정렬하지 않는다. board 는 상위 Config.FFA.BoardRows 명만 담고,
-- 내 순위/총원은 mine.rank · count 로 따로 준다(클라이언트가 "내 순위" 한 줄로 요약).
function Roster.ffaSnapshot(viewer, ranking)
	local now = Roster.now()
	local list = ranking or Roster.ffaRanking()
	local rows = Config.FFA.BoardRows or 5
	local board = {}
	local myRank = nil
	for index, actor in ipairs(list) do
		local isMe = viewer ~= nil and actor.player == viewer
		if isMe then
			myRank = index
		end
		if index <= rows then
			table.insert(board, {
				name = actor.name,
				ko = actor.ko,
				streak = actor.streak,
				isBot = actor.isBot,
				isMe = isMe,
			})
		end
	end
	local me = viewer and Roster.actorForPlayer(viewer) or nil
	local mine = nil
	if me then
		local cds = {}
		for i = 1, Config.SlotRoll.SlotCount do
			cds[i] = math.max(0, (me.skillReadyAt[i] or 0) - now)
		end
		mine = {
			alive = me.alive,
			hp = math.floor(me.hp + 0.5),
			maxHp = me.maxHp,
			ultGauge = math.floor(me.ultGauge),
			ko = me.ko,
			streak = me.streak,
			slots = me.slots,
			activeSlot = me.activeSlot,
			lockSlot = me.lockSlot,
			skillCd = cds,
			synergy = me.synergy,
			inCutscene = now < me.cutsceneUntil,
			awaken = math.max(0, (me.awakenUntil or 0) - now),
			awakenKitId = me.awakenKitId,
			respawnIn = me.alive and 0 or math.max(0, me.respawnAt - now),
			rank = myRank,
		}
	end
	return {
		mode = "ffa",
		count = #list,
		board = board,
		me = mine,
	}
end

-- 클라이언트 HUD용 스냅샷
function Roster.snapshot(viewer)
	local ranked = Roster.ranks(true)
	local board = {}
	for index, actor in ipairs(ranked) do
		table.insert(board, {
			name = actor.name,
			coin = actor.coin,
			rank = index,
			isBot = actor.isBot,
			isMe = viewer ~= nil and actor.player == viewer,
		})
	end
	local me = viewer and Roster.actorForPlayer(viewer) or nil
	-- 위험 구간 최상단(= 탈락권 중 가장 위) 코인. dangerCount 0 이면 선이 없다.
	local dangerLine = 0
	local danger = Roster.dangerCount
	if danger > 0 and #ranked >= danger then
		dangerLine = ranked[#ranked - danger + 1].coin
	end
	local stats = me and Roster.effective(me) or nil
	local buffs = {}
	if me then
		local now = Roster.now()
		for _, buff in ipairs(me.buffs) do
			if buff.endsAt > now then
				local sym = SpinTable.Symbols[buff.symbol]
				table.insert(buffs, {
					symbol = buff.symbol,
					glyph = sym and sym.glyph or "?",
					tier = buff.tier,
					left = math.max(0, math.floor(buff.endsAt - now + 0.5)),
				})
			end
		end
	end
	return {
		board = board,
		aliveCount = #ranked,
		me = me and {
			coin = me.coin,
			rank = me.rank,
			gauge = math.floor(me.gauge),
			tokens = me.tokens,
			alive = me.alive,
			golden = me.goldenUntil > Roster.now(),
			buffs = buffs,
			speed = stats and stats.speed or 0,
			onboardStep = me.onboardStep,
		} or nil,
		dangerCount = Roster.dangerCount,
		dangerLine = dangerLine,
	}
end

return Roster
