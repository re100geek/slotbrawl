--[[
	SLOTBRAWL · 서버 권위 전투 (V2 FFA)

	키트 기반 4연타 M1 / 스킬 5아키타입 / 궁극기(컷씬 잠금 + impactTime 지연 판정) / 가드·퍼펙트 블록 / 대시.
	대미지·KO·넉백·무적은 전부 여기서 확정한다. 클라이언트는 Fx/Cutscene 이벤트로 연출만 한다.
	KO 뒤처리(스트릭·회복·리스폰)는 FfaService 가 CombatService.onKo 콜백으로 맡는다(순환 require 방지).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

local Roster = require(script.Parent:WaitForChild("Roster"))
local SlotService = require(script.Parent:WaitForChild("SlotService"))
local Net = require(script.Parent:WaitForChild("Net"))
local Telemetry = require(script.Parent:WaitForChild("Telemetry"))
local ArenaBuilder = require(script.Parent:WaitForChild("ArenaBuilder"))

local CombatService = {}

CombatService.BASE_WALKSPEED = Config.Bot.WalkSpeed
CombatService.onKo = nil

local jobs = {}

-- 가드를 올린 채 공격/스킬/궁극기/대시로 풀 때도 재가드 쿨다운을 건다(퍼펙트 창 반복 우회 방지)
local function dropGuard(actor, now)
	if actor.guardUntil ~= 0 then
		actor.guardReadyAt = now + Config.Combat.GuardCooldown
	end
	actor.guardUntil = 0
end

local function vec(v)
	return { v.X, v.Y, v.Z }
end

local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end

local function flatUnit(v, fallback)
	local f = flat(v)
	if f.Magnitude > 0.01 then
		return f.Unit
	end
	return fallback or Vector3.new(0, 0, 1)
end

-- 지연 실행(스킬 선딜, 궁극기 impactTime). update 에서 시간 순으로 실행한다.
function CombatService.schedule(at, fn)
	table.insert(jobs, { at = at, fn = fn })
end

local function lookVector(actor)
	local pos = Roster.position(actor)
	if actor.isBot then
		local look = actor.bot and actor.bot.look
		if look and look.Magnitude > 0.05 then
			return flatUnit(look), pos
		end
	else
		local character = actor.player and actor.player.Character
		local hrp = character and character:FindFirstChild("HumanoidRootPart")
		if hrp then
			local ok, value = pcall(function()
				return hrp.CFrame.LookVector
			end)
			if ok and value then
				return flatUnit(value), pos
			end
		end
	end
	return Vector3.new(0, 0, 1), pos
end
CombatService.lookVector = lookVector

local function setVelocity(actor, velocity)
	if actor.isBot then
		actor.bot.vel = Vector3.new(velocity.X, 0, velocity.Z)
		actor.bot.vy = velocity.Y
		return
	end
	local character = actor.player and actor.player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if hrp then
		pcall(function()
			hrp.AssemblyLinearVelocity = velocity
		end)
	end
end

-- 위치를 직접 옮긴다(그랩 끌기, 일섬 이동). 회전은 유지.
local function placeActor(actor, position)
	if actor.isBot then
		actor.bot.pos = position
		actor.bot.vel = Vector3.new(0, 0, 0)
		return
	end
	local character = actor.player and actor.player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if hrp then
		pcall(function()
			local rotation = hrp.CFrame - hrp.CFrame.Position
			hrp.CFrame = CFrame.new(position) * rotation
		end)
	end
end
CombatService.placeActor = placeActor

local function addUlt(actor, amount)
	if not actor or not actor.alive then
		return
	end
	actor.ultGauge = math.min(Config.Combat.UltGaugeMax, actor.ultGauge + amount)
end
CombatService.addUlt = addUlt

function CombatService.canAct(actor)
	local now = Roster.now()
	if not actor or not actor.alive then
		return false, "dead"
	end
	if now < actor.stunUntil then
		return false, "stun"
	end
	if now < actor.cutsceneUntil then
		return false, "cutscene"
	end
	if now < actor.castUntil then
		return false, "casting"
	end
	return true
end

-- 시전자 정면의 가장 가까운 적(평면 거리/내적 판정)
local function nearestInCone(actor, range)
	local facing, pos = lookVector(actor)
	local now = Roster.now()
	local best, bestDist = nil, math.huge
	for _, other in ipairs(Roster.aliveActors()) do
		if other ~= actor and now >= other.invulnUntil then
			local delta = flat(Roster.position(other) - pos)
			local dist = delta.Magnitude
			if dist <= range and dist > 0.01 then
				if facing:Dot(delta.Unit) >= Config.Combat.FacingDot and dist < bestDist then
					best, bestDist = other, dist
				end
			end
		end
	end
	return best, bestDist
end

-- 시전자 앞 직선 위의 적들(가까운 순). halfWidth = 선에서 허용되는 옆 거리.
local function enemiesAlongLine(actor, origin, look, range, halfWidth)
	local list = {}
	local now = Roster.now()
	for _, other in ipairs(Roster.aliveActors()) do
		-- 무적(스폰·대시·컷씬) 대상은 선 위에 있어도 건너뛴다: 뒤의 적이 가려지지 않게
		if other ~= actor and now >= other.invulnUntil then
			local rel = flat(Roster.position(other) - origin)
			local along = rel:Dot(look)
			if along >= 0 and along <= range then
				local lateral = (rel - look * along).Magnitude
				if lateral <= halfWidth then
					table.insert(list, { actor = other, along = along })
				end
			end
		end
	end
	table.sort(list, function(a, b)
		return a.along < b.along
	end)
	return list
end

local function facingAttacker(victim, attacker)
	local facing, pos = lookVector(victim)
	local delta = flat(Roster.position(attacker) - pos)
	if delta.Magnitude < 0.01 then
		return true
	end
	return facing:Dot(delta.Unit) >= Config.Combat.FacingDot
end

local function kitIdOf(actor)
	return SlotService.activeKitId(actor)
end

-- 키트/시너지 배율에 각성 버프(대미지 +Config.Awaken.DamageBonus)를 곱한다. 대미지를 정하는 곳은 전부 이 함수를 쓴다.
function CombatService.mods(actor)
	local dmgMul, cdMul = SlotService.mods(actor)
	if Roster.awakened(actor) then
		dmgMul = dmgMul * (1 + Config.Awaken.DamageBonus)
	end
	return dmgMul, cdMul
end

-- 벽 콤보 연출 플래그: 외곽 담장(안쪽면 = 반지름 - 1.5) 가까이에서 맞았는가. 절벽 개구부(담장 없음)는 제외.
-- 연출 전용이다: 대미지·넉백·스턴은 이 값과 무관하다.
local WALL_HALF_THICKNESS = 1.5
local function wallPinned(position)
	local radius = math.sqrt(position.X * position.X + position.Z * position.Z)
	local edge = Config.Arena.FfaRadius - WALL_HALF_THICKNESS
	if radius < edge - Config.Combat.WallPinRange or radius > edge + WALL_HALF_THICKNESS then
		return false
	end
	return not ArenaBuilder.inCliffGap(position.X, position.Z, 3)
end

function CombatService.ko(victim, killer, reason)
	if not victim or not victim.alive then
		return false
	end
	local now = Roster.now()
	local wasInCutscene = victim.cutsceneUntil > now
	local casterId = victim.cutsceneCasterId or victim.id
	local partner = victim.cutscenePartner
	victim.alive = false
	victim.hp = 0
	victim.respawnAt = now + Config.FFA.RespawnTime
	victim.guardUntil = 0
	victim.combo = 0
	victim.pendingUlt = nil
	victim.awakenUntil = 0
	victim.downUntil = 0
	victim.cutsceneUntil = 0
	victim.castUntil = 0
	if wasInCutscene then
		CombatService.releaseCutscene(victim, partner, casterId)
	end
	Net.fireAll("Fx", {
		kind = "ko",
		victim = victim.id,
		killer = killer and killer.id or nil,
		-- 킬캠(KILLED BY): 이름·키트·위치는 서버가 정해 보낸다(클라이언트는 표시만)
		killerName = killer and killer.name or nil,
		killerKit = killer and kitIdOf(killer) or nil,
		killerPosition = killer and vec(Roster.position(killer)) or nil,
		reason = reason or "hit",
		position = vec(Roster.position(victim)),
	})
	if CombatService.onKo then
		CombatService.onKo(victim, killer, reason or "hit")
	end
	return true
end

-- 컷씬 도중 한쪽이 죽거나 나가면 양쪽을 즉시 풀고 클라이언트 카메라도 되돌린다.
-- casterId 는 항상 "시전자" id, victimId 는 그랩 상대 id 로 보내 두 클라이언트가 모두 매칭하게 한다.
function CombatService.releaseCutscene(actor, partner, casterId)
	local now = Roster.now()
	casterId = casterId or actor.cutsceneCasterId or actor.id
	partner = partner or actor.cutscenePartner
	local victimId = nil
	if partner then
		victimId = (casterId == actor.id) and partner.id or actor.id
		if partner.cutscenePartner == actor then
			partner.cutsceneUntil = 0
			partner.invulnUntil = math.min(partner.invulnUntil, now)
			partner.cutscenePartner = nil
			partner.cutsceneCasterId = nil
		end
	end
	actor.cutscenePartner = nil
	actor.cutsceneCasterId = nil
	-- 시전자의 예약된 궁 판정/각성을 취소한다(예약 콜백이 pendingUlt 토큰을 비교해 건너뛴다).
	if actor.id == casterId then
		actor.pendingUlt = nil
	elseif partner and partner.id == casterId then
		partner.pendingUlt = nil
	end
	Net.fireAll("Cutscene", { abort = true, casterId = casterId, victimId = victimId })
end

-- 모든 타격이 지나가는 단일 관문.
-- opts: kind(m1/skill/ult) tier(light/heavy/ult) knock launch stun guardBreak force ignoreGuard direction finisher
function CombatService.damage(attacker, victim, amount, opts)
	opts = opts or {}
	local now = Roster.now()
	if not victim or not victim.alive then
		return "miss"
	end
	if not opts.force and now < victim.invulnUntil then
		return "miss"
	end

	local cfg = Config.Combat
	local victimPos = Roster.position(victim)
	local attackerPos = attacker and Roster.position(attacker) or victimPos
	local direction = opts.direction or flatUnit(victimPos - attackerPos)
	local kind = opts.kind or "m1"
	local tier = opts.tier or "light"
	local reduced = false

	if not opts.ignoreGuard and Roster.isGuarding(victim) and attacker and facingAttacker(victim, attacker) then
		if opts.guardBreak then
			victim.guardUntil = 0
			Net.fireAll("Fx", {
				kind = "guard_break",
				attacker = attacker and attacker.id or nil,
				victim = victim.id,
				position = vec(victimPos),
				direction = vec(direction),
			})
		else
			if (now - victim.guardStart) <= cfg.PerfectGuardWindow then
				attacker.stunUntil = math.max(attacker.stunUntil, now + cfg.PerfectGuardStun)
				attacker.attackReadyAt = math.max(attacker.attackReadyAt, now + cfg.PerfectGuardStun)
				attacker.combo = 0
				addUlt(victim, cfg.UltCharge.perfectGuard)
				victim.perfectGuards = (victim.perfectGuards or 0) + 1
				Net.fireAll("Fx", {
					kind = "perfect",
					attacker = attacker.id,
					victim = victim.id,
					position = vec(victimPos),
					direction = vec(direction),
				})
				return "perfect"
			end
			amount = amount * cfg.GuardDamageMul
			reduced = true
		end
	end

	amount = math.max(1, math.floor(amount + 0.5))
	victim.hp = victim.hp - amount
	victim.combo = 0
	if attacker then
		victim.lastHitBy = attacker.id
		victim.lastHitAt = now
	end

	if attacker and kind ~= "ult" then
		addUlt(attacker, kind == "skill" and cfg.UltCharge.skill or cfg.UltCharge.hit)
	end
	addUlt(victim, cfg.UltCharge.victim)

	if reduced then
		Net.fireAll("Fx", {
			kind = "block",
			attacker = attacker and attacker.id or nil,
			victim = victim.id,
			amount = amount,
			position = vec(victimPos),
			direction = vec(direction),
		})
	else
		local stun = opts.stun or ((tier == "light") and cfg.HitStun or cfg.FinisherStun)
		victim.stunUntil = math.max(victim.stunUntil, now + stun)
		victim.guardUntil = 0
		-- 다운: 4타 피니시/궁 적중이면 기상 대시 창(WakeDash.From~To)이 열린다
		local down = (opts.down or tier == "ult") and true or false
		if down then
			victim.downAt = now
			victim.downUntil = now + stun
		end
		-- 피니셔 그랩: 4타가 대상 HP 를 25% 이하(KO 포함)로 만들었을 때(연출 플래그, 판정 불변)
		local grab = opts.hitIndex == cfg.ComboHits and victim.hp <= victim.maxHp * cfg.FinisherGrabHpRatio
		local knock = opts.knock or cfg.LightKnockback
		local launch = opts.launch or ((tier == "light") and cfg.Launch.light or cfg.Launch.heavy)
		setVelocity(victim, direction * knock + Vector3.new(0, launch, 0))
		Net.fireAll("Fx", {
			kind = "hit",
			tier = tier,
			attacker = attacker and attacker.id or nil,
			victim = victim.id,
			kitId = attacker and kitIdOf(attacker) or nil,
			amount = amount,
			finisher = opts.finisher or false,
			position = vec(victimPos),
			direction = vec(direction),
			v = 2,
			hitIndex = opts.hitIndex,
			down = down,
			grab = grab,
			wallPin = wallPinned(victimPos),
		})
	end

	if victim.hp <= 0 then
		CombatService.ko(victim, attacker, "hit")
		return "ko"
	end
	return reduced and "blocked" or "hit"
end

----------------------------------------------------------------- M1
function CombatService.attack(actor)
	local ok, reason = CombatService.canAct(actor)
	if not ok then
		return false, reason
	end
	local kit = SlotService.activeKit(actor)
	if not kit then
		return false, "no_kit"
	end
	local now = Roster.now()
	if now < actor.attackReadyAt then
		return false, "cooldown"
	end

	local cfg = Config.Combat
	if now <= actor.comboAt + cfg.ComboWindow and actor.combo > 0 then
		actor.combo = actor.combo + 1
		if actor.combo > cfg.ComboHits then
			actor.combo = 1
		end
	else
		actor.combo = 1
	end
	actor.comboAt = now
	local index = actor.combo
	local isFinisher = index >= cfg.ComboHits
	actor.attackReadyAt = now + (isFinisher and cfg.FinisherRecovery or cfg.AttackCooldown)
	dropGuard(actor, now)

	local target = nearestInCone(actor, kit.m1.range)
	local swingLook, origin = lookVector(actor)
	Net.fireAll("Fx", {
		kind = "swing",
		id = actor.id,
		kitId = kit.id,
		index = index,
		finisher = isFinisher,
		position = vec(origin),
		direction = vec(swingLook),
	})
	local result = "miss"
	if target then
		local dmgMul = CombatService.mods(actor)
		result = CombatService.damage(actor, target, kit.m1.dmg[index] * dmgMul, {
			kind = "m1",
			tier = isFinisher and "heavy" or "light",
			finisher = isFinisher,
			hitIndex = index,
			down = isFinisher,
			knock = isFinisher and kit.m1.knock or cfg.LightKnockback,
			launch = isFinisher and cfg.Launch.finisher or cfg.Launch.light,
		})
	end
	if isFinisher then
		actor.combo = 0
	end
	return true, result
end

----------------------------------------------------------------- 스킬 아키타입
-- 선딜 중 스턴/컷씬에 걸리면 예약된 스킬은 발동하지 않는다
local function interrupted(actor)
	local now = Roster.now()
	return not actor.alive or Roster.actors[actor.id] ~= actor or now < actor.stunUntil or now < actor.cutsceneUntil
end

-- 각 함수는 선딜 뒤 실행된다. look 은 시전 시점 방향을 고정해 쓴다.
local ARCHETYPES = {}

local function skillOpts(skill, extra)
	local opts = {
		kind = "skill",
		tier = "heavy",
		guardBreak = skill.guardBreak,
		knock = skill.knock,
		launch = Config.Combat.Launch.skill,
	}
	for key, value in pairs(extra or {}) do
		opts[key] = value
	end
	return opts
end

-- 첫 적중 대상 하나를 맞히는 투사체/펀치 (projectile_snap, projectile_blast)
local function firstHitProjectile(actor, kit, skill, dmgMul, look)
	local origin = Roster.position(actor)
	local hits = enemiesAlongLine(actor, origin, look, skill.range, skill.width)
	local first = hits[1]
	local landed = first and first.actor or nil
	local endAlong = first and first.along or skill.range
	Net.fireAll("Fx", {
		kind = "skill_fx",
		archetype = skill.archetype,
		id = actor.id,
		kitId = kit.id,
		position = vec(origin),
		direction = vec(look),
		length = endAlong,
	})
	if landed then
		CombatService.damage(actor, landed, skill.damage * dmgMul, skillOpts(skill, { direction = look }))
	end
	return landed and 1 or 0
end
ARCHETYPES.projectile_snap = firstHitProjectile
ARCHETYPES.projectile_blast = firstHitProjectile

-- 일직선 초고속 돌진 베기: 경로상 모든 적을 베고 끝점으로 이동
ARCHETYPES.dash_slash = function(actor, kit, skill, dmgMul, look)
	local origin = Roster.position(actor)
	local hits = enemiesAlongLine(actor, origin, look, skill.range, skill.width)
	Net.fireAll("Fx", {
		kind = "skill_fx",
		archetype = skill.archetype,
		id = actor.id,
		kitId = kit.id,
		position = vec(origin),
		direction = vec(look),
		length = skill.range,
	})
	local count = 0
	for _, entry in ipairs(hits) do
		local result = CombatService.damage(actor, entry.actor, skill.damage * dmgMul, skillOpts(skill, { direction = look }))
		if result ~= "miss" then
			count = count + 1
		end
	end
	local limit = Config.Arena.FfaRadius - 3
	local target = origin + look * skill.range
	local planar = flat(target)
	if planar.Magnitude > limit then
		planar = planar.Unit * limit
		target = Vector3.new(planar.X, origin.Y, planar.Z)
	end
	placeActor(actor, target)
	return count
end

-- 돌진 후 반경 폭발 (dash_blast)
ARCHETYPES.dash_blast = function(actor, kit, skill, dmgMul, look)
	local origin = Roster.position(actor)
	local limit = Config.Arena.FfaRadius - 4
	local target = origin + look * skill.range
	local planar = flat(target)
	if planar.Magnitude > limit then
		planar = planar.Unit * limit
		target = Vector3.new(planar.X, origin.Y, planar.Z)
	end
	local travel = skill.travel or Config.Combat.BlastTravel
	setVelocity(actor, look * (skill.range / travel) + Vector3.new(0, Config.Combat.BlastLift, 0))
	Net.fireAll("Fx", {
		kind = "skill_fx",
		archetype = skill.archetype,
		id = actor.id,
		kitId = kit.id,
		position = vec(origin),
		direction = vec(look),
		length = skill.range,
	})
	CombatService.schedule(Roster.now() + travel, function()
		if interrupted(actor) then
			return
		end
		Net.fireAll("Fx", { kind = "blast", position = vec(target), radius = skill.radius, kitId = kit.id })
		for _, other in ipairs(Roster.aliveActors()) do
			if other ~= actor then
				local delta = flat(Roster.position(other) - target)
				if delta.Magnitude <= skill.radius then
					CombatService.damage(actor, other, skill.damage * dmgMul, skillOpts(skill, {
						direction = flatUnit(delta, look),
					}))
				end
			end
		end
	end)
	return 0
end

-- 체인을 던져 첫 적중 대상을 눈앞으로 끌어와 띄운다 (grapple_pull)
ARCHETYPES.grapple_pull = function(actor, kit, skill, dmgMul, look)
	local origin = Roster.position(actor)
	local hits = enemiesAlongLine(actor, origin, look, skill.range, skill.width)
	local first = hits[1]
	Net.fireAll("Fx", {
		kind = "skill_fx",
		archetype = skill.archetype,
		id = actor.id,
		kitId = kit.id,
		position = vec(origin),
		direction = vec(look),
		length = first and first.along or skill.range,
	})
	if not first then
		return 0
	end
	local victim = first.actor
	local guarded = Roster.isGuarding(victim) and facingAttacker(victim, actor) and not skill.guardBreak
	if not guarded and Roster.now() >= victim.invulnUntil then
		local pullTo = origin + look * skill.pullGap
		placeActor(victim, Vector3.new(pullTo.X, Roster.position(victim).Y, pullTo.Z))
	end
	CombatService.damage(actor, victim, skill.damage * dmgMul, skillOpts(skill, { direction = look, launch = Config.Combat.Launch.pull }))
	return 1
end

function CombatService.skill(actor)
	local ok, reason = CombatService.canAct(actor)
	if not ok then
		return false, reason
	end
	local kit = SlotService.activeKit(actor)
	if not kit then
		return false, "no_kit"
	end
	local now = Roster.now()
	local slot = actor.activeSlot
	if now < (actor.skillReadyAt[slot] or 0) then
		return false, "cooldown"
	end
	local skill = kit.skill
	local run = ARCHETYPES[skill.archetype]
	if not run then
		return false, "no_archetype"
	end
	local dmgMul, cdMul = CombatService.mods(actor)
	actor.skillReadyAt[slot] = now + skill.cd * cdMul
	dropGuard(actor, now)
	actor.combo = 0
	local look = lookVector(actor)
	local windup = skill.windup or 0
	actor.castUntil = now + windup
	Net.fireAll("Fx", {
		kind = "skill_cast",
		id = actor.id,
		kitId = kit.id,
		archetype = skill.archetype,
		windup = windup,
		position = vec(Roster.position(actor)),
		direction = vec(look),
	})
	CombatService.schedule(now + windup, function()
		if interrupted(actor) then
			actor.castUntil = 0
			return
		end
		run(actor, kit, skill, dmgMul, look)
	end)
	return true
end

----------------------------------------------------------------- 궁극기
function CombatService.ult(actor)
	local ok, reason = CombatService.canAct(actor)
	if not ok then
		return false, reason
	end
	local kit = SlotService.activeKit(actor)
	if not kit then
		return false, "no_kit"
	end
	if actor.ultGauge < Config.Combat.UltGaugeMax then
		return false, "gauge"
	end
	local ult = kit.ult
	local now = Roster.now()
	local look, origin = lookVector(actor)

	local victim = nil
	if ult.type == "grab" then
		victim = nearestInCone(actor, ult.range)
		if not victim then
			-- 포착 대상이 없으면 게이지를 아끼도록 시전하지 않는다
			return false, "no_target"
		end
	end

	local dmgMul = CombatService.mods(actor)
	actor.ultGauge = 0
	dropGuard(actor, now)
	actor.combo = 0
	actor.cutsceneUntil = now + ult.duration
	actor.invulnUntil = math.max(actor.invulnUntil, now + ult.duration + Config.Combat.UltInvulnPad)
	if victim then
		victim.cutsceneUntil = math.max(victim.cutsceneUntil, now + ult.duration)
		victim.invulnUntil = math.max(victim.invulnUntil, now + ult.duration + Config.Combat.UltInvulnPad)
		victim.guardUntil = 0
		victim.combo = 0
	end
	local pending = { kitId = kit.id, at = now + ult.impactTime }
	actor.pendingUlt = pending
	-- 양방향 파트너 연결 + 관성 제거(넉백 중 컷씬 진입 시 절벽 낙사/원점 이탈 방지)
	actor.cutscenePartner = victim
	actor.cutsceneCasterId = actor.id
	setVelocity(actor, Vector3.new(0, 0, 0))
	if victim then
		victim.cutscenePartner = actor
		victim.cutsceneCasterId = actor.id
		setVelocity(victim, Vector3.new(0, 0, 0))
	end

	Net.fireAll("Cutscene", {
		kitId = kit.id,
		casterId = actor.id,
		victimId = victim and victim.id or nil,
		origin = vec(origin),
		look = vec(look),
		victimPos = victim and vec(Roster.position(victim)) or nil,
		duration = ult.duration,
		impactTime = ult.impactTime,
		beats = ult.beats,
	})

	CombatService.schedule(now + ult.impactTime, function()
		-- 컷씬이 중간에 풀렸으면(releaseCutscene: 피격자 사망/퇴장 등) pendingUlt 가 비워졌거나 다른 값이다.
		-- 그 경우 각성·판정 모두 건너뛴다. 늦게 켜진 각성 버프가 남지 않게 하는 안전장치.
		local cancelled = actor.pendingUlt ~= pending
		if not cancelled then
			actor.pendingUlt = nil
		end
		local hitCount = 0
		-- 시전자가 컷씬 중 나갔거나 죽었으면 판정하지 않는다
		if not cancelled and actor.alive and Roster.actors[actor.id] == actor then
			-- 각성(버서크) 모드 진입: 대미지/이동속도 버프(서버) + 스킬바 4칸 교체(클라 표시, 스냅샷 awaken 으로 전달)
			actor.awakenUntil = now + ult.impactTime + Config.Awaken.Duration
			actor.awakenKitId = kit.id
			Net.fireAll("Fx", {
				kind = "awaken",
				id = actor.id,
				kitId = kit.id,
				position = vec(Roster.position(actor)),
				duration = Config.Awaken.Duration,
			})
			if ult.type == "grab" then
				if victim and victim.alive then
					local direction = flatUnit(Roster.position(victim) - Roster.position(actor), look)
					local result = CombatService.damage(actor, victim, ult.damage * dmgMul, {
						kind = "ult",
						tier = "ult",
						force = true,
						ignoreGuard = true,
						knock = ult.knock,
						launch = Config.Combat.Launch.grab,
						stun = Config.Combat.FinisherStun,
						direction = direction,
					})
					if result ~= "miss" then
						hitCount = 1
					end
				end
			elseif ult.type == "beam" then
				local targets = enemiesAlongLine(actor, origin, look, ult.range, ult.width / 2)
				for _, entry in ipairs(targets) do
					local result = CombatService.damage(actor, entry.actor, ult.damage * dmgMul, {
						kind = "ult",
						tier = "ult",
						ignoreGuard = true,
						knock = ult.knock,
						launch = Config.Combat.Launch.beam,
						stun = Config.Combat.FinisherStun,
						direction = look,
					})
					if result ~= "miss" then
						hitCount = hitCount + 1
					end
				end
			end
		end
		Telemetry.record("ult_cast", {
			userId = actor.player and actor.player.UserId or 0,
			kitId = kit.id,
			rarity = kit.rarity,
			mode = actor.mode,
			hitCount = hitCount,
		}, actor.player)
	end)
	return true, victim
end

----------------------------------------------------------------- 가드 · 대시
function CombatService.guard(actor, pressed)
	local now = Roster.now()
	if not pressed then
		-- 가드를 실제로 올렸다 내릴 때(자연 만료 포함)만 재가드 쿨다운 시작
		dropGuard(actor, now)
		return true
	end
	local ok = CombatService.canAct(actor)
	if not ok then
		return false
	end
	-- 이미 가드 중이면 guardStart 를 갱신하지 않는다(퍼펙트 창 무한 연장 방지)
	if actor.guardUntil > now then
		return true
	end
	if actor.guardUntil ~= 0 then
		-- GuardMaxHold 로 자연 만료된 뒤 다시 누른 경우: 만료 시점부터 쿨다운
		actor.guardReadyAt = math.max(actor.guardReadyAt or 0, actor.guardUntil + Config.Combat.GuardCooldown)
		actor.guardUntil = 0
	end
	if now < (actor.guardReadyAt or 0) then
		return false, "cooldown"
	end
	actor.guardStart = now
	actor.guardUntil = now + Config.Combat.GuardMaxHold
	return true
end

-- 기상 대시 창: 다운(4타 피니시·궁 적중) 시작 후 From~To 초 안에만 열린다. 컷씬/시전 중에는 열리지 않는다.
local function wakeWindowOpen(actor, now)
	local wake = Config.Combat.WakeDash
	if now >= actor.downUntil or now < actor.cutsceneUntil or now < actor.castUntil then
		return false
	end
	local since = now - actor.downAt
	return since >= wake.From and since <= wake.To
end

function CombatService.dash(actor, direction)
	local ok, reason = CombatService.canAct(actor)
	local now = Roster.now()
	local wake = false
	if not ok then
		if reason == "stun" and wakeWindowOpen(actor, now) then
			wake = true
		else
			return false, reason
		end
	end
	if now < actor.dashReadyAt then
		return false, "cooldown"
	end
	actor.dashReadyAt = now + Config.Combat.DashCooldown
	if wake then
		-- 서버 권위: 남은 다운만 Recover 초로 줄인다(무적 없음, 창 밖 입력은 위에서 거부)
		local recover = Config.Combat.WakeDash.Recover
		actor.stunUntil = math.min(actor.stunUntil, now + recover)
		actor.downUntil = 0
		actor.wakeDashes = (actor.wakeDashes or 0) + 1
	else
		actor.invulnUntil = math.max(actor.invulnUntil, now + Config.Combat.DashInvuln)
	end
	dropGuard(actor, now)

	local dir = direction
	if type(dir) ~= "table" then
		dir = lookVector(actor)
	else
		dir = Vector3.new(tonumber(dir[1]) or 0, 0, tonumber(dir[3]) or 0)
		-- NaN 은 모든 비교가 false 라서 "< 0.05" 로는 못 거른다
		if not (dir.Magnitude >= 0.05) or dir.Magnitude == math.huge then
			dir = lookVector(actor)
		else
			dir = dir.Unit
		end
	end
	local power = wake and Config.Combat.DashPower * Config.Combat.WakeDash.Power or Config.Combat.DashPower
	setVelocity(actor, dir * power + Vector3.new(0, Config.Combat.DashVertical, 0))
	Net.fireAll("Fx", {
		kind = "dash",
		id = actor.id,
		position = vec(Roster.position(actor)),
		direction = vec(dir),
		wake = wake,
		ghost = true,
	})
	return true
end

----------------------------------------------------------------- 틱
function CombatService.recentAttacker(actor)
	local now = Roster.now()
	if actor.lastHitBy and now - actor.lastHitAt <= Config.FFA.KoAssistWindow then
		local killer = Roster.byId(actor.lastHitBy)
		if killer ~= actor then
			return killer
		end
	end
	return nil
end

function CombatService.update(dt)
	local now = Roster.now()

	-- 예약된 판정 실행(시간 순). 실행 중 새로 예약된 것은 다음 틱 이후.
	if #jobs > 0 then
		local due, rest = {}, {}
		for _, job in ipairs(jobs) do
			if job.at <= now then
				table.insert(due, job)
			else
				table.insert(rest, job)
			end
		end
		jobs = rest
		table.sort(due, function(a, b)
			return a.at < b.at
		end)
		for _, job in ipairs(due) do
			job.fn()
		end
	end

	for _, actor in ipairs(Roster.all()) do
		if actor.alive then
			local pos = Roster.position(actor)
			if pos.Y < Config.Arena.VoidY then
				CombatService.ko(actor, CombatService.recentAttacker(actor), "void")
			elseif not actor.isBot then
				local character = actor.player and actor.player.Character
				local humanoid = character and character:FindFirstChild("Humanoid")
				if humanoid then
					local speed = CombatService.BASE_WALKSPEED * Roster.awakenSpeedMul(actor)
					if Roster.isGuarding(actor) then
						speed = speed * Config.Combat.GuardWalkMul
					end
					if now < actor.stunUntil or now < actor.cutsceneUntil or now < actor.castUntil then
						speed = 0
					end
					pcall(function()
						humanoid.WalkSpeed = speed
					end)
				end
			end
		end
	end
end

-- 서바이벌(Step 3) 호환: 전투 상태 초기화
function CombatService.reset()
	jobs = {}
	for _, actor in ipairs(Roster.all()) do
		actor.combo = 0
		actor.flawless = 0
		actor.guardUntil = 0
		actor.stunUntil = 0
		actor.attackReadyAt = 0
		actor.dashReadyAt = 0
		actor.cutsceneUntil = 0
		actor.castUntil = 0
		actor.pendingUlt = nil
		actor.awakenUntil = 0
		actor.downUntil = 0
	end
end

return CombatService
