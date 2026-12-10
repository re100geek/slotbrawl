--[[
	SLOTBRAWL · 입력 (V2: PC 키보드/마우스 + 모바일 버튼 8개)

	PC   : LMB/Z 공격 · E 스킬 · R 궁극기 · F/X 가드(홀드) · Q/C 대시 · 1/2/3 슬롯
	모바일: ATK · SKILL · ULT · BLOCK(홀드) · DASH · 슬롯 카드 1/2/3 탭
	입력은 서버에 "요청"만 보낸다(가능 여부는 서버가 판정).
]]

local UserInputService = game:GetService("UserInputService")

local Input = {}

local ATTACK_INTERVAL = 0.12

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
			if isPress(input) then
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
	for index = 1, 3 do
		bindHold(refs["slotBtn" .. index], function()
			slot(index)
		end, nil)
	end

	local KEY_ACTIONS = {
		[Enum.KeyCode.Z] = attack,
		[Enum.KeyCode.E] = skill,
		[Enum.KeyCode.R] = ult,
		[Enum.KeyCode.F] = guardOn,
		[Enum.KeyCode.X] = guardOn,
		[Enum.KeyCode.Q] = dash,
		[Enum.KeyCode.C] = dash,
		[Enum.KeyCode.One] = function()
			slot(1)
		end,
		[Enum.KeyCode.Two] = function()
			slot(2)
		end,
		[Enum.KeyCode.Three] = function()
			slot(3)
		end,
	}

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			attack()
			return
		end
		local action = KEY_ACTIONS[input.KeyCode]
		if action then
			action()
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.X then
			guardOff()
		end
	end)

	return {
		send = send,
		guarding = function()
			return guarding
		end,
	}
end

return Input
