--[[
	SLOTBRAWL · 입력 (모바일 버튼 + 키보드)

	버튼 3개(공격·가드·대시) + 스핀. 가드는 누르고 있는 동안 유지된다.
	키보드: Z 공격 / X 가드 / C 대시 / Q 스핀.
]]

local UserInputService = game:GetService("UserInputService")

local Input = {}

local ATTACK_INTERVAL = 0.12

function Input.new(refs, actionRemote, getMoveDirection)
	local lastAttack = 0
	local guarding = false

	local function send(action, payload)
		actionRemote:FireServer(action, payload)
	end

	local function dash()
		local direction = getMoveDirection and getMoveDirection() or { 0, 0, 0 }
		send("dash", direction)
	end

	local function attack()
		local now = os.clock()
		if now - lastAttack < ATTACK_INTERVAL then
			return
		end
		lastAttack = now
		send("attack")
	end

	local function guardOn()
		if guarding then
			return
		end
		guarding = true
		send("guard")
		refs.guardButton.BackgroundColor3 = refs.guardButton.BackgroundColor3:Lerp(Color3.fromRGB(255, 255, 255), 0.35)
	end

	local function guardOff()
		if not guarding then
			return
		end
		guarding = false
		send("guard_off")
	end

	local function bindHold(button, onDown, onUp)
		button.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch
			then
				onDown()
			end
		end)
		button.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch
			then
				if onUp then
					onUp()
				end
			end
		end)
	end

	bindHold(refs.attackButton, attack, nil)
	bindHold(refs.spinButton, function()
		send("spin")
	end, nil)
	bindHold(refs.guardButton, guardOn, guardOff)
	bindHold(refs.dashButton, dash, nil)

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.Z then
			attack()
		elseif input.KeyCode == Enum.KeyCode.X then
			guardOn()
		elseif input.KeyCode == Enum.KeyCode.C then
			dash()
		elseif input.KeyCode == Enum.KeyCode.Q then
			send("spin")
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.X then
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
