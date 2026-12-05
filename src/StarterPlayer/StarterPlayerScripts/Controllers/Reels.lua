--[[
	SLOTBRAWL · 스핀 팝 연출 (클라이언트)

	서버가 정한 결과를 받아 릴을 돌리고, 결과를 하나씩 공개한 뒤
	리롤 토큰이 있으면 "릴 1개 다시 돌리기" 버튼을 잠깐 보여 준다.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local SpinTable = require(Shared:WaitForChild("SpinTable"))

local Reels = {}

local FILLER = { "flame", "speed", "shield", "magnet", "bomb", "star" }

function Reels.new(refs, actionRemote)
	local self = { refs = refs, token = 0, lastSpinId = nil }

	local function setReel(index, symbolId)
		local slot = refs.reels[index]
		if not slot then
			return
		end
		local sym = SpinTable.Symbols[symbolId]
		slot.glyph.Text = sym and sym.glyph or "?"
		if sym and sym.color then
			slot.glyph.TextColor3 = Color3.fromRGB(sym.color[1], sym.color[2], sym.color[3])
		else
			slot.glyph.TextColor3 = Color3.fromRGB(28, 30, 40)
		end
	end

	local function clearReroll()
		refs.rerollRow.Visible = false
	end

	local function showReroll(windowSeconds, tokens)
		if not tokens or tokens <= 0 then
			clearReroll()
			return
		end
		refs.rerollRow.Visible = true
		local token = self.token
		task.delay(windowSeconds, function()
			if self.token == token then
				clearReroll()
			end
		end)
	end

	for index, button in ipairs(refs.rerollButtons or {}) do
		button.Activated:Connect(function()
			actionRemote:FireServer("reroll", index)
			clearReroll()
			refs.resultLabel.Text = "REROLLING…"
		end)
	end

	function self.onSpin(payload)
		if not payload then
			return
		end
		self.token = self.token + 1
		local token = self.token
		clearReroll()
		refs.resultLabel.Text = ""
		refs.resultLabel.TextColor3 = Color3.fromRGB(255, 248, 232)

		task.spawn(function()
			local windup = payload.windup or Config.Spin.Windup
			local elapsed = 0
			while elapsed < windup do
				if self.token ~= token then
					return
				end
				for i = 1, 3 do
					setReel(i, FILLER[math.random(1, #FILLER)])
				end
				task.wait(0.07)
				elapsed = elapsed + 0.07
			end
			if self.token ~= token then
				return
			end
			local reels = payload.reels or { "star", "star", "star" }
			for i = 1, 3 do
				setReel(i, reels[i])
				task.wait(0.11)
				if self.token ~= token then
					return
				end
			end
			refs.resultLabel.Text = payload.blurb or ""
			local kindColor = Color3.fromRGB(255, 248, 232)
			if payload.kind == "jackpot" or payload.kind == "mega" then
				kindColor = Color3.fromRGB(255, 226, 128)
			elseif payload.kind == "blank" then
				kindColor = Color3.fromRGB(190, 196, 210)
			end
			refs.resultLabel.TextColor3 = kindColor
			showReroll(payload.window or Config.Spin.RerollWindow, payload.tokens)
		end)
	end

	function self.onRerollResult(payload)
		if not payload then
			return
		end
		self.token = self.token + 1
		local reels = payload.reels or {}
		for i = 1, 3 do
			setReel(i, reels[i])
		end
		refs.resultLabel.Text = payload.blurb or ""
		clearReroll()
	end

	function self.clear()
		self.token = self.token + 1
		clearReroll()
		refs.resultLabel.Text = ""
		for i = 1, 3 do
			refs.reels[i].glyph.Text = "?"
			refs.reels[i].glyph.TextColor3 = Color3.fromRGB(120, 124, 140)
		end
	end

	return self
end

return Reels
