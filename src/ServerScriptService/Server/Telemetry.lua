--[[
	SLOTBRAWL · 리텐션 계측 (서버 전용)

	이벤트 6종을 메모리 링 버퍼 + 구조화 로그 + AnalyticsService 로 남긴다.
	  onboarding_spin_time / round1_complete / match3_retained
	  spin_result_rank / perfect_guard_count / elimination_quit

	개인정보 금지: 이름·표시명 기록 금지. ko_event 는 Telemetry.anonId 별칭만 쓴다(UserId 직접 기록 금지).
	AnalyticsService 호출은 전부 pcall 로 감싼다 — 헤드리스 하네스·스튜디오에서 없어도 안전하다.
]]

local Telemetry = {}

Telemetry.MAX_EVENTS = 500
Telemetry.EVENTS = {
	"onboarding_spin_time",
	"round1_complete",
	"match3_retained",
	"spin_result_rank",
	"perfect_guard_count",
	"elimination_quit",
}

Telemetry.events = {}
Telemetry.counts = {}

-- 비식별 별칭: actor.id 는 "P:<UserId>" 라 그대로 로그에 쓰면 UserId 가 새므로,
-- 서버가 켜진 뒤 처음 본 순서대로 A1, A2 ... 를 붙인다(UserId 로 되돌릴 수 없다).
local function newAliasTable()
	return setmetatable({}, { __mode = "k" }) -- actor 가 사라지면 별칭도 같이 회수
end

local aliases = newAliasTable()
local aliasCount = 0

function Telemetry.anonId(actor)
	if type(actor) ~= "table" or actor.id == nil then
		return "none"
	end
	local alias = aliases[actor]
	if not alias then
		aliasCount = aliasCount + 1
		alias = "A" .. tostring(aliasCount)
		aliases[actor] = alias
	end
	return alias
end

local function fieldText(data)
	local keys = {}
	for key in pairs(data) do
		table.insert(keys, tostring(key))
	end
	table.sort(keys)
	local parts = {}
	for _, key in ipairs(keys) do
		table.insert(parts, string.format("%s=%s", key, tostring(data[key])))
	end
	return table.concat(parts, " ")
end

-- AnalyticsService 의 value 로 보낼 필드(이벤트마다 의미가 달라 따로 지정한다)
local VALUE_FIELD = {
	onboarding_spin_time = "seconds",
	round1_complete = "rank",
	match3_retained = "matchesPlayed",
	spin_result_rank = "rank",
	perfect_guard_count = "count",
	elimination_quit = "secondsAfterElim",
}

-- 실서버 분석 훅. 인간 플레이어 이벤트만 보낸다(봇 스핀 제외).
local function sendAnalytics(event, data, player)
	if not player then
		return
	end
	pcall(function()
		local service = game:GetService("AnalyticsService")
		local fields = {}
		for key, value in pairs(data) do
			fields[tostring(key)] = tostring(value)
		end
		service:LogCustomEvent(player, event, tonumber(data[VALUE_FIELD[event]]) or 1, fields)
	end)
end

function Telemetry.record(event, data, player)
	data = data or {}
	local entry = { event = event, at = os.clock(), data = data }
	table.insert(Telemetry.events, entry)
	if #Telemetry.events > Telemetry.MAX_EVENTS then
		table.remove(Telemetry.events, 1)
	end
	Telemetry.counts[event] = (Telemetry.counts[event] or 0) + 1
	print(string.format("[TELEMETRY] %s %s", event, fieldText(data)))
	sendAnalytics(event, data, player)
	return entry
end

-- 버퍼에 남아 있는 해당 이벤트 목록
function Telemetry.list(event)
	local out = {}
	for _, entry in ipairs(Telemetry.events) do
		if event == nil or entry.event == event then
			table.insert(out, entry)
		end
	end
	return out
end

function Telemetry.last(event)
	for i = #Telemetry.events, 1, -1 do
		if Telemetry.events[i].event == event then
			return Telemetry.events[i]
		end
	end
	return nil
end

function Telemetry.count(event)
	return Telemetry.counts[event] or 0
end

function Telemetry.clear()
	Telemetry.events = {}
	Telemetry.counts = {}
	aliases = newAliasTable()
	aliasCount = 0
end

return Telemetry
