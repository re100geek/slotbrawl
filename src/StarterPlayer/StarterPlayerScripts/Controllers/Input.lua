--[[
	SLOTBRAWL · 입력 (V2: PC 키보드/마우스 + 모바일 버튼 8개)

	PC 기본키 : LMB/Z 공격 · E 스킬 · R 궁극기 · F/X 가드(홀드) · Q/C 대시 · 1/2/3 슬롯
	            (HUD ⚙ 패널에서 전부 바꿀 수 있다. 액션마다 키 2칸, 같은 키를 두 액션에 쓸 수 없다)
	모바일    : ATK · SKILL · ULT · BLOCK(홀드) · DASH · 슬롯 카드 1/2/3 탭
	입력은 서버에 "요청"만 보낸다(가능 여부는 서버가 판정).

	키 값은 문자열 토큰이다: 키보드는 KeyCode 이름("Z", "One"), 마우스는 "MouseButton1/2/3".
	토큰 로직(충돌 검사·초기화·라벨)은 UI 와 분리돼 있어 헤드리스 테스트가 그대로 검사한다.
]]

local UserInputService = game:GetService("UserInputService")

local Input = {}

local ATTACK_INTERVAL = 0.12

----------------------------------------------------------------- 키 설정(토큰)
-- 액션 정의. keycapRef 는 HUD 에서 키캡 배지를 달고 있는 요소 이름이다.
Input.ACTIONS = {
	{ id = "attack", label = "공격", keycapRef = "attackButton" },
	{ id = "skill", label = "스킬", keycapRef = "skillButton" },
	{ id = "ult", label = "궁극기", keycapRef = "ultButton" },
	{ id = "guard", label = "가드(홀드)", keycapRef = "guardButton" },
	{ id = "dash", label = "대시", keycapRef = "dashButton" },
	{ id = "slot1", label = "슬롯 1", keycapRef = "slot1" },
	{ id = "slot2", label = "슬롯 2", keycapRef = "slot2" },
	{ id = "slot3", label = "슬롯 3", keycapRef = "slot3" },
}

-- 액션당 2칸. 빈 칸은 "" 이다.
Input.DEFAULTS = {
	attack = { "MouseButton1", "Z" },
	skill = { "E", "" },
	ult = { "R", "" },
	guard = { "F", "X" },
	dash = { "Q", "C" },
	slot1 = { "One", "" },
	slot2 = { "Two", "" },
	slot3 = { "Three", "" },
}

-- 이동·채팅·메뉴와 겹치는 키는 막는다
local RESERVED = {
	W = true, A = true, S = true, D = true, Space = true, Escape = true,
	Up = true, Down = true, Left = true, Right = true, Tab = true, Slash = true,
	Unknown = true, Return = true,
}

local LABELS = {
	MouseButton1 = "LMB", MouseButton2 = "RMB", MouseButton3 = "MMB",
	One = "1", Two = "2", Three = "3", Four = "4", Five = "5", Six = "6", Seven = "7", Eight = "8", Nine = "9", Zero = "0",
	LeftShift = "LShift", RightShift = "RShift", LeftControl = "LCtrl", RightControl = "RCtrl",
	LeftAlt = "LAlt", RightAlt = "RAlt", Backspace = "BkSp", CapsLock = "Caps", BackSlash = "\\",
	Backquote = "`", Minus = "-", Equals = "=", LeftBracket = "[", RightBracket = "]", Semicolon = ";",
	Quote = "'", Comma = ",", Period = ".",
	KeypadOne = "Num1", KeypadTwo = "Num2", KeypadThree = "Num3", KeypadFour = "Num4", KeypadFive = "Num5",
	KeypadSix = "Num6", KeypadSeven = "Num7", KeypadEight = "Num8", KeypadNine = "Num9", KeypadZero = "Num0",
}

local state = { bindings = {}, lookup = {}, listeners = {}, capture = nil, paused = false }

local function copyDefaults()
	local out = {}
	for id, keys in pairs(Input.DEFAULTS) do
		out[id] = { keys[1], keys[2] }
	end
	return out
end

local function rebuildLookup()
	state.lookup = {}
	for _, action in ipairs(Input.ACTIONS) do
		for _, token in ipairs(state.bindings[action.id]) do
			if token ~= "" then
				state.lookup[token] = action.id
			end
		end
	end
end

local function notify()
	for _, fn in ipairs(state.listeners) do
		pcall(fn)
	end
end

state.bindings = copyDefaults()
rebuildLookup()

function Input.keyLabel(token)
	if token == nil or token == "" then
		return "—"
	end
	local label = LABELS[token] or token
	return #label > 6 and string.sub(label, 1, 6) or label -- 키캡 폭 상한
end

function Input.getKey(actionId, slot)
	local keys = state.bindings[actionId]
	return keys and keys[slot] or ""
end

-- 키캡 배지에 쓰는 대표 키(1번 칸). 비어 있으면 2번 칸.
function Input.primaryToken(actionId)
	local keys = state.bindings[actionId]
	if not keys then
		return ""
	end
	return keys[1] ~= "" and keys[1] or keys[2]
end

function Input.keycapLabels()
	local out = {}
	for _, action in ipairs(Input.ACTIONS) do
		out[action.keycapRef] = Input.keyLabel(Input.primaryToken(action.id))
	end
	return out
end

function Input.isReserved(token)
	return RESERVED[token] == true
end

-- 이 토큰을 이미 쓰는 다른 액션(자기 자신의 다른 칸은 제외). 없으면 nil.
function Input.findConflict(token, actionId, slot)
	for _, action in ipairs(Input.ACTIONS) do
		for index, key in ipairs(state.bindings[action.id]) do
			if key == token and not (action.id == actionId and index == slot) then
				return action.id
			end
		end
	end
	return nil
end

-- 키 설정. 성공하면 true. 실패하면 false, 이유("reserved"|"conflict"|"empty"|"invalid"), 충돌 액션 id.
-- 1번 칸은 비울 수 없다(액션이 키 없이 남지 않게). 같은 칸에 같은 키를 다시 넣으면 그대로 성공.
function Input.setKey(actionId, slot, token)
	local keys = state.bindings[actionId]
	if not keys or (slot ~= 1 and slot ~= 2) or type(token) ~= "string" then
		return false, "invalid"
	end
	if token == "" then
		if slot == 1 then
			return false, "empty"
		end
		keys[slot] = ""
		rebuildLookup()
		notify()
		return true
	end
	if RESERVED[token] then
		return false, "reserved"
	end
	local conflict = Input.findConflict(token, actionId, slot)
	if conflict then
		return false, "conflict", conflict
	end
	keys[slot] = token
	rebuildLookup()
	notify()
	return true
end

function Input.resetDefaults()
	state.bindings = copyDefaults()
	rebuildLookup()
	notify()
end

function Input.onChanged(fn)
	table.insert(state.listeners, fn)
end

function Input.actionForToken(token)
	return state.lookup[token]
end

----------------------------------------------------------------- 캡처(키 설정 패널)
-- 다음 키/마우스 입력을 한 번 가로채 callback(token) 으로 넘긴다. Escape 는 취소(callback(nil)).
function Input.beginCapture(callback)
	state.capture = callback
end

function Input.cancelCapture()
	local cb = state.capture
	state.capture = nil
	if cb then
		pcall(cb, nil)
	end
end

function Input.isCapturing()
	return state.capture ~= nil
end

-- 설정 패널이 열려 있는 동안 게임 키가 공격/스킬로 새지 않게 한다
function Input.setPaused(paused)
	state.paused = paused == true
	if state.paused and state.releaseGuard then
		pcall(state.releaseGuard) -- 눌러 둔 가드를 놓는다
	end
end

function Input.isPaused()
	return state.paused
end

----------------------------------------------------------------- 입력 → 토큰
local function nameOf(value)
	local ok, name = pcall(function()
		return value.Name
	end)
	if ok and type(name) == "string" then
		return name
	end
	return (tostring(value):match("([^%.]+)$"))
end

-- InputObject → 토큰. 지원하지 않는 입력(터치, 게임패드 등)은 nil
function Input.tokenOf(input)
	local kind = input.UserInputType
	if kind == Enum.UserInputType.MouseButton1 then
		return "MouseButton1", true
	elseif kind == Enum.UserInputType.MouseButton2 then
		return "MouseButton2", true
	elseif kind == Enum.UserInputType.MouseButton3 then
		return "MouseButton3", true
	elseif kind == Enum.UserInputType.Keyboard then
		return nameOf(input.KeyCode), false
	end
	-- 하네스/구버전 호환: UserInputType 없이 KeyCode 만 오는 경우
	if input.KeyCode ~= nil and kind == nil then
		return nameOf(input.KeyCode), false
	end
	return nil
end

local function isPress(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

function Input.new(refs, actionRemote, getMoveDirection)
	local lastAttack = 0
	local guarding = false

	local function send(action, payload)
		actionRemote:FireServer(action, payload)
	end

	local function attack()
		local now = os.clock()
		if now - lastAttack < ATTACK_INTERVAL then
			return
		end
		lastAttack = now
		send("attack")
	end

	local function skill()
		send("skill")
	end

	local function ult()
		send("ult")
	end

	local function dash()
		local direction = getMoveDirection and getMoveDirection() or { 0, 0, 0 }
		send("dash", direction)
	end

	local function slot(index)
		send("slot", index)
	end

	local function guardOn()
		if guarding then
			return
		end
		guarding = true
		send("guard")
	end

	local function guardOff()
		if not guarding then
			return
		end
		guarding = false
		send("guard_off")
	end

	local function bindHold(button, onDown, onUp)
		if not button then
			return
		end
		button.InputBegan:Connect(function(input)
			-- 설정 패널이 열려 있으면 HUD 버튼도 눌리지 않는다(패널 위에서 공격/스킬이 나가지 않게)
			if isPress(input) and not state.paused then
				onDown()
			end
		end)
		button.InputEnded:Connect(function(input)
			if isPress(input) and onUp then
				onUp()
			end
		end)
	end

	-- HUD 는 버튼을 {button=..., label=..., veil=...} 묶음으로 넘긴다(구 버전 호환도 유지)
	local function rawButton(ref)
		if ref and ref.button then
			return ref.button
		end
		return ref
	end

	bindHold(rawButton(refs.attackButton), attack, nil)
	bindHold(rawButton(refs.skillButton), skill, nil)
	bindHold(rawButton(refs.ultButton), ult, nil)
	bindHold(rawButton(refs.guardButton), guardOn, guardOff)
	bindHold(rawButton(refs.dashButton), dash, nil)
	-- 잠금 히트박스 안에서 시작한 눌림은 슬롯 전환으로 넘기지 않는다(자식 버튼이 입력을 먹지 못하는 경우 대비)
	local function inLockHit(card, input)
		local hit = card and card.lockHit
		local pos = input and input.Position
		if not hit or not pos then
			return false
		end
		local p, s = hit.AbsolutePosition, hit.AbsoluteSize
		return pos.X >= p.X and pos.X <= p.X + s.X and pos.Y >= p.Y and pos.Y <= p.Y + s.Y
	end
	for index = 1, 3 do
		local card = refs.slotCards and refs.slotCards[index]
		local button = refs["slotBtn" .. index]
		if button then
			button.InputBegan:Connect(function(input)
				if isPress(input) and not state.paused and not inLockHit(card, input) then
					slot(index)
				end
			end)
		end
		bindHold(card and card.lockHit, function()
			send("lock", index)
		end, nil)
	end

	local KEY_ACTIONS = {
		attack = attack,
		skill = skill,
		ult = ult,
		guard = guardOn,
		dash = dash,
		slot1 = function()
			slot(1)
		end,
		slot2 = function()
			slot(2)
		end,
		slot3 = function()
			slot(3)
		end,
	}

	UserInputService.InputBegan:Connect(function(input, processed)
		-- 키 설정 캡처가 최우선: 마우스는 GUI 밖 클릭(processed=false)만 받는다(패널 버튼 클릭이 LMB 로 잡히지 않게)
		if state.capture then
			local token, isMouse = Input.tokenOf(input)
			if token == "Escape" then
				Input.cancelCapture()
				return
			end
			if token and not (isMouse and processed) then
				local cb = state.capture
				state.capture = nil
				pcall(cb, token)
			end
			return
		end
		if processed or state.paused then
			return
		end
		local token = Input.tokenOf(input)
		local actionId = token and state.lookup[token]
		local action = actionId and KEY_ACTIONS[actionId]
		if action then
			action()
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		local token = Input.tokenOf(input)
		if token and state.lookup[token] == "guard" then
			guardOff()
		end
	end)

	state.releaseGuard = guardOff

	return {
		send = send,
		guardOff = guardOff,
		guarding = function()
			return guarding
		end,
	}
end

return Input
