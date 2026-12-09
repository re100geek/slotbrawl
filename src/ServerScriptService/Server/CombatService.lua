--[[
	SLOTBRAWL · 서버 권위 전투 (기획안 4장)

	공격(3연타·마지막 넉백) / 가드(퍼펙트 가드) / 대시(짧은 무적).
	타격으로 움직이는 코인은 Roster.stealAmount 로 정하고 Roster.transfer 로만 옮긴다(제로섬).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

local Roster = require(script.Parent:WaitForChild("Roster"))
local SpinService = require(script.Parent:WaitForChild("SpinService"))
local Net = require(script.Parent:WaitForChild("Net"))

local CombatService = {}

CombatService.BASE_WALKSPEED = 16

local function lookVector(actor, fallbackTarget)
	local pos = Roster.position(actor)
	if actor.isBot then
		local look = actor.bot and actor.bot.look
		if look and look.Magnitude > 0.05 then
			return look.Unit, pos
		end
		local vel = actor.bot and actor.bot.vel or Vector3.new(0, 0, 0)
		if vel.Magnitude > 0.05 then
			return vel.Unit, pos
		end
	else
		local character = actor.player and actor.player.Character
		local hrp = character and character:FindFirstChild("HumanoidRootPart")
		if hrp then
			local ok, vec = pcall(function()
				return hrp.CFrame.LookVector
			end)
			if ok and vec then
				return vec, pos
			end
		end
	end
	if fallbackTarget then
		local dir = fallbackTarget - pos
		if dir.Magnitude > 0.01 then
			return dir.Unit, pos
		end
	end
	return Vector3.new(0, 0, 1), pos
end

local function setPlayerVelocity(actor, velocity)
	if actor.isBot then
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

function CombatService.canAct(actor)
	local now = Roster.now()
	if not actor or not actor.alive then
		return false, "dead"
	end
	if now < actor.stunUntil then
		return false, "stun"
	end
	if now < actor.spinUntil then
		return false, "spinning"
	end
	return true
end

function CombatService.attack(actor)
	local ok, reason = CombatService.canAct(actor)
	if not ok then
		return false, reason
	end
	local now = Roster.now()
	if now < actor.attackReadyAt then
		return false, "cooldown"
	end

	if now <= actor.comboAt + Config.Combat.ComboWindow then
		actor.combo = actor.combo + 1
		if actor.combo > Config.Combat.ComboHits then
			actor.combo = 1
		end
	else
		actor.combo = 1
	end
	actor.comboAt = now
	actor.attackReadyAt = now + Config.Combat.AttackCooldown

	local pos = Roster.position(actor)
	local facing = lookVector(actor, nil)
	local best, bestDist = nil, math.huge
	for _, other in ipairs(Roster.aliveActors()) do
		if other ~= actor then
			local delta = Roster.position(other) - pos
			local dist = delta.Magnitude
			if dist <= Config.Combat.Range and dist > 0.01 then
				local dot = facing:Dot(delta.Unit)
				if dot >= Config.Combat.FacingDot and dist < bestDist then
					best, bestDist = other, dist
				end
			end
		end
	end

	if not best then
		Net.fireAll("Fx", { kind = "swing", id = actor.id })
		return true, nil
	end

	local isFinal = actor.combo >= Config.Combat.ComboHits
	local result = CombatService.applyHit(actor, best, isFinal)
	return true, result
end

function CombatService.applyHit(attacker, victim, isFinal)
	local now = Roster.now()
	if not victim or not victim.alive then
		return "miss"
	end
	if now < victim.invulnUntil then
		return "miss"
	end

	local pos = Roster.position(victim)
	local stats = Roster.effective(attacker)

	-- 퍼펙트 가드 (0.25초 이내)
	if Roster.isGuarding(victim) then
		local perfect = (now - victim.guardStart) <= Config.Combat.PerfectGuardWindow
		if perfect then
			attacker.stunUntil = now + Config.Combat.StunTime
			attacker.attackReadyAt = now + Config.Combat.StunTime
			-- 공격자 코인에서 먼저 이전하고, 모자란 만큼만 보전한다(공격자 0코인 예외).
			local moved = Roster.transfer(
				attacker,
				victim,
				math.min(attacker.coin, Config.Combat.PerfectGuardCoins),
				"perfect_guard"
			)
			local shortfall = Config.Combat.PerfectGuardCoins - moved
			if shortfall > 0 then
				Roster.gain(victim, shortfall, "perfect_guard")
			end
			victim.perfectGuards = (victim.perfectGuards or 0) + 1
			SpinService.charge(victim, Config.Spin.Charge.perfectGuard)
			SpinService.grantToken(victim, "perfect_guard")
			Net.fireAll("Fx", {
				kind = "perfect",
				attacker = attacker.id,
				victim = victim.id,
				position = { pos.X, pos.Y, pos.Z },
			})
			return "perfect"
		end
		attacker.attackReadyAt = now + 0.2
		Net.fireAll("Fx", {
			kind = "block",
			attacker = attacker.id,
			victim = victim.id,
			position = { pos.X, pos.Y, pos.Z },
		})
		return "block"
	end

	local ranks = Roster.ranks(true)
	local isLeader = victim.rank == 1
	local victimStats = Roster.effective(victim)
	local protect = math.min(1, victimStats.guardLoss)
	local amount = Roster.transfer(victim, attacker, Roster.stealAmount(victim, isLeader, protect), "steal")
	if amount > 0 and stats.burn > 0 then
		amount = amount + Roster.transfer(victim, attacker, stats.burn, "burn")
	end

	SpinService.charge(attacker, Config.Spin.Charge.hit)
	SpinService.charge(victim, Config.Spin.Charge.victim)

	-- 무피격 3연속 타격 → 리롤 토큰
	attacker.flawless = (attacker.flawless or 0) + 1
	if attacker.flawless >= Config.Combat.FlawlessHitsForToken then
		attacker.flawless = 0
		SpinService.grantToken(attacker, "flawless")
	end

	-- 적의 스핀 중 타격 → 스핀 방해, 리롤 토큰
	if victim.spinUntil > now then
		local pending = victim.pendingSpin
		if pending and not pending.interrupted then
			pending.interrupted = true
			SpinService.grantToken(attacker, "spin_break")
		end
	end

	victim.invulnUntil = now + 0.25

	local dir = (Roster.position(victim) - Roster.position(attacker))
	dir = dir.Magnitude > 0.01 and dir.Unit or Vector3.new(0, 0, 1)
	local power = isFinal and Config.Combat.KnockbackFinal or Config.Combat.Knockback
	power = power * (1 + stats.knockback)
	if isLeader then
		power = power + Config.Combat.KnockbackLeaderBonus
	end
	local vertical = isFinal and 18 or 10
	if isFinal and stats.blast then
		vertical = vertical + 14
	end

	if victim.isBot then
		victim.bot.vel = (dir * power + Vector3.new(0, vertical * 0.5, 0)) * Config.Bot.KnockbackResist
	else
		setPlayerVelocity(victim, dir * power + Vector3.new(0, vertical, 0))
	end

	Net.fireAll("Fx", {
		kind = isFinal and "hit_final" or "hit",
		attacker = attacker.id,
		victim = victim.id,
		amount = amount,
		position = { pos.X, pos.Y, pos.Z },
	})

	if isFinal and stats.blast then
		for _, other in ipairs(Roster.aliveActors()) do
			if other ~= attacker and other ~= victim then
				local d = (Roster.position(other) - pos).Magnitude
				if d <= 9 then
					local push = (Roster.position(other) - pos)
					push = push.Magnitude > 0.01 and push.Unit or Vector3.new(0, 0, 1)
					if other.isBot then
						other.bot.vel = push * 30
					else
						setPlayerVelocity(other, push * 30 + Vector3.new(0, 10, 0))
					end
				end
			end
		end
		Net.fireAll("Fx", { kind = "blast", position = { pos.X, pos.Y, pos.Z } })
	end

	return amount
end

function CombatService.guard(actor, pressed)
	local ok = CombatService.canAct(actor)
	if not ok then
		return false
	end
	local now = Roster.now()
	if pressed then
		actor.guardStart = now
		actor.guardUntil = now + Config.Combat.GuardMaxHold
	else
		actor.guardUntil = 0
	end
	return true
end

function CombatService.dash(actor, direction)
	local ok = CombatService.canAct(actor)
	if not ok then
		return false
	end
	local now = Roster.now()
	if now < actor.dashReadyAt then
		return false, "cooldown"
	end
	local stats = Roster.effective(actor)
	actor.dashReadyAt = now + Config.Combat.DashCooldown * (1 - stats.dashCd)
	actor.invulnUntil = now + Config.Combat.DashInvuln

	local dir = direction
	if type(dir) ~= "table" then
		dir = lookVector(actor, nil)
	else
		dir = Vector3.new(dir[1] or 0, 0, dir[3] or 0)
		if dir.Magnitude < 0.05 then
			dir = lookVector(actor, nil)
		else
			dir = dir.Unit
		end
	end

	if actor.isBot then
		actor.bot.vel = dir * Config.Combat.DashPower
	else
		setPlayerVelocity(actor, dir * Config.Combat.DashPower + Vector3.new(0, Config.Combat.DashVertical, 0))
	end
	Net.fireAll("Fx", { kind = "dash", id = actor.id })
	return true
end

-- 낙하·속도 적용·경직 정리
function CombatService.update(dt)
	local now = Roster.now()
	for _, actor in ipairs(Roster.all()) do
		if actor.alive then
			local pos = Roster.position(actor)
			if pos.Y < Config.Arena.VoidY then
				Roster.gain(actor, -math.min(actor.coin, Config.Combat.VoidPenalty), "void")
				if actor.isBot then
					actor.bot.pos = Vector3.new(0, Config.Arena.FloorY + 4, 0)
					actor.bot.vel = Vector3.new(0, 0, 0)
				else
					local character = actor.player and actor.player.Character
					local hrp = character and character:FindFirstChild("HumanoidRootPart")
					if hrp then
						pcall(function()
							hrp.CFrame = CFrame.new(0, Config.Arena.FloorY + 6, 0)
						end)
					end
				end
				Net.fireAll("Fx", { kind = "fall", id = actor.id })
			end

			if not actor.isBot then
				local character = actor.player and actor.player.Character
				local humanoid = character and character:FindFirstChild("Humanoid")
				if humanoid then
					local stats = Roster.effective(actor)
					local speed = CombatService.BASE_WALKSPEED * (1 + stats.speed)
					if Roster.isGuarding(actor) then
						speed = speed * 0.6
					end
					if now < actor.stunUntil then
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

function CombatService.reset()
	for _, actor in ipairs(Roster.all()) do
		actor.combo = 0
		actor.flawless = 0
		actor.guardUntil = 0
		actor.stunUntil = 0
		actor.attackReadyAt = 0
		actor.dashReadyAt = 0
	end
end

return CombatService
