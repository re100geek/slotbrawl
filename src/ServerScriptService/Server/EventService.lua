--[[
	SLOTBRAWL · 필드 이벤트 (기획안 7장, R2부터)

	코인 비 / 거대 코인 / 스핀 러시. 3초 예고 후 발동하고 HUD 배너로 알린다.
	(탈락자 응원 투표는 M2 범위 — 지금은 고정 순환으로 돌린다.)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

local Roster = require(script.Parent:WaitForChild("Roster"))
local CoinService = require(script.Parent:WaitForChild("CoinService"))
local SpinService = require(script.Parent:WaitForChild("SpinService"))
local Net = require(script.Parent:WaitForChild("Net"))

local EventService = {}

local ROTATION = { "coin_rain", "giant_coin", "spin_rush" }

EventService.nextAt = 0
EventService.pending = nil
EventService.active = nil
EventService.rotationIndex = 0

local LABELS = {
	coin_rain = "COIN RAIN",
	giant_coin = "GIANT COIN",
	spin_rush = "SPIN RUSH",
}

function EventService.reset()
	EventService.nextAt = 0
	EventService.pending = nil
	EventService.active = nil
	EventService.rotationIndex = 0
end

local function schedule(now)
	local min = Config.Event.Cooldown.min
	local max = Config.Event.Cooldown.max
	EventService.nextAt = now + min + math.random() * (max - min)
end

local function trigger(eventId)
	local now = Roster.now()
	if eventId == "coin_rain" then
		for _ = 1, Config.Event.CoinRain.count do
			local angle = math.random() * math.pi * 2
			local dist = math.sqrt(math.random()) * 28
			CoinService.spawnAt(
				Vector3.new(math.cos(angle) * dist, Config.Arena.FloorY + 6, math.sin(angle) * dist),
				1,
				Config.Event.CoinRain.duration + 10,
				"event"
			)
		end
	elseif eventId == "giant_coin" then
		CoinService.spawnAt(
			Vector3.new(0, Config.Arena.FloorY + 4, 0),
			Config.Event.GiantCoin.value,
			Config.Event.GiantCoin.lifetime,
			"giant"
		)
	elseif eventId == "spin_rush" then
		for _, actor in ipairs(Roster.aliveActors()) do
			SpinService.charge(actor, Config.Event.SpinRush.charge)
		end
	end
	EventService.active = { id = eventId, label = LABELS[eventId] or eventId, at = now }
	Net.fireAll("Announce", { kind = "event", text = LABELS[eventId] or eventId, sub = "FIELD EVENT" })
end

function EventService.update(dt, active, roundIndex)
	if not Config.Event.Enabled or not active then
		return
	end
	-- R1에는 이벤트 없음 (기획안: R2부터)
	if roundIndex < 2 then
		return
	end
	local now = Roster.now()

	if EventService.pending and now >= EventService.pending.at then
		local eventId = EventService.pending.id
		EventService.pending = nil
		trigger(eventId)
		schedule(now)
		return
	end

	if not EventService.pending and EventService.nextAt == 0 then
		schedule(now)
	end

	if not EventService.pending and now >= EventService.nextAt then
		EventService.rotationIndex = EventService.rotationIndex % #ROTATION + 1
		local eventId = ROTATION[EventService.rotationIndex]
		EventService.pending = { id = eventId, at = now + Config.Event.WarnTime }
		Net.fireAll("Announce", {
			kind = "event_warn",
			text = "INCOMING · " .. (LABELS[eventId] or eventId),
			sub = string.format("%ds", Config.Event.WarnTime),
		})
	end
end

function EventService.current()
	if EventService.pending then
		return { label = LABELS[EventService.pending.id] or "EVENT", warning = true }
	end
	if EventService.active then
		return { label = EventService.active.label, warning = false }
	end
	return nil
end

return EventService
