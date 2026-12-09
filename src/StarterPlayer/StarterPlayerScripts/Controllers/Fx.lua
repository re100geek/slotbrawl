--[[
	SLOTBRAWL · 연출 (클라이언트)

	서버 Fx/Announce 를 화면 문구·색 플래시로 바꾼다. 판정에는 관여하지 않는다.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Hud = require(script.Parent:WaitForChild("Hud"))

local Fx = {}

function Fx.new(refs)
	local self = { refs = refs }

	local toast = Instance.new("TextLabel")
	toast.Name = "Toast"
	toast.AnchorPoint = Vector2.new(0.5, 0.5)
	toast.Position = UDim2.new(0.5, 0, 0.5, 24)
	toast.Size = UDim2.fromOffset(240, 40)
	toast.BackgroundTransparency = 1
	toast.Font = Enum.Font.FredokaOne
	toast.Text = ""
	toast.TextColor3 = Hud.COLORS.cream
	toast.TextScaled = true
	toast.TextStrokeTransparency = 0.2
	toast.Parent = refs.root
	self.toast = toast

	local flash = Instance.new("Frame")
	flash.Name = "Flash"
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = Color3.fromRGB(255, 80, 80)
	flash.BackgroundTransparency = 1
	flash.BorderSizePixel = 0
	flash.Parent = refs.root
	self.flash = flash

	local toastToken = 0
	function self.say(text, color, seconds)
		toastToken = toastToken + 1
		local token = toastToken
		toast.Text = text
		toast.TextColor3 = color or Hud.COLORS.cream
		toast.TextTransparency = 0
		toast.TextStrokeTransparency = 0.2
		task.delay(seconds or 0.9, function()
			if toastToken ~= token then
				return
			end
			local info = TweenInfo.new(0.35)
			TweenService:Create(toast, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end)
	end

	function self.flashColor(color, strength)
		flash.BackgroundColor3 = color
		flash.BackgroundTransparency = 1 - (strength or 0.25)
		TweenService:Create(flash, TweenInfo.new(0.35), { BackgroundTransparency = 1 }):Play()
	end

	function self.handle(payload)
		if not payload then
			return
		end
		local kind = payload.kind
		if kind == "hit" then
			self.flashColor(Color3.fromRGB(255, 120, 90), 0.18)
			if payload.amount and payload.amount > 0 then
				self.say("-" .. tostring(payload.amount), Hud.COLORS.red, 0.5)
			end
		elseif kind == "hit_final" then
			self.flashColor(Color3.fromRGB(255, 80, 60), 0.3)
			if payload.amount and payload.amount > 0 then
				self.say("-" .. tostring(payload.amount) .. "  KNOCKBACK", Hud.COLORS.red, 0.8)
			end
		elseif kind == "perfect" then
			self.flashColor(Color3.fromRGB(120, 220, 255), 0.28)
			local coins = payload.coins or 0
			self.say(coins > 0 and string.format("PERFECT GUARD  +%d", coins) or "PERFECT GUARD", Hud.COLORS.blue, 0.9)
		elseif kind == "block" then
			self.say("BLOCKED", Hud.COLORS.cream, 0.5)
		elseif kind == "token" then
			self.say("REROLL TOKEN +1", Hud.COLORS.gold, 0.9)
		elseif kind == "jackpot" then
			Hud.banner(refs, string.format("JACKPOT!  %s", payload.name or ""), 2.4, Hud.COLORS.gold)
			self.flashColor(Color3.fromRGB(255, 226, 128), 0.35)
		elseif kind == "mega" then
			Hud.banner(refs, string.format("MEGA JACKPOT!  %s", payload.name or ""), 2.8, Hud.COLORS.gold)
			self.flashColor(Color3.fromRGB(255, 240, 160), 0.45)
		elseif kind == "eliminated" then
			self.say(string.format("%s IS OUT", payload.name or ""), Hud.COLORS.red, 1.6)
		elseif kind == "fall" then
			self.say("RING OUT -3", Hud.COLORS.red, 0.9)
		elseif kind == "blast" then
			Hud.banner(refs, "BLAST!", 0.8, Hud.COLORS.red)
		elseif kind == "onboard_coin" then
			self.say("+" .. tostring(payload.amount or 1), Hud.COLORS.gold, 0.7)
		elseif kind == "pity_spin" then
			self.say("COMEBACK SPIN!", Hud.COLORS.gold, 1.4)
		end
	end

	function self.announce(payload)
		if not payload then
			return
		end
		local kind = payload.kind
		if kind == "round" then
			Hud.banner(refs, string.format("%s  ·  %s", payload.text or "", payload.sub or ""), 1.8, Hud.COLORS.cream)
		elseif kind == "settle" then
			Hud.banner(refs, string.format("%s\n%s", payload.text or "", payload.sub or ""), 2.2, Hud.COLORS.red)
		elseif kind == "results" then
			Hud.banner(refs, string.format("%s\n%s", payload.text or "", payload.sub or ""), 3.0, Hud.COLORS.gold)
		elseif kind == "lobby" then
			-- 로비 배너는 한 줄 문구만(2줄이면 46px 안에서 글자가 너무 작아진다)
			Hud.banner(refs, payload.sub or payload.text or "", 1.6, Hud.COLORS.cream)
		elseif kind == "onboard" then
			Hud.banner(refs, string.format("%s", payload.text or ""), 2.0, Hud.COLORS.gold)
		elseif kind == "event_warn" then
			Hud.banner(refs, string.format("%s", payload.text or ""), 1.4, Hud.COLORS.yellow)
		elseif kind == "event" then
			Hud.banner(refs, string.format("%s!", payload.text or ""), 1.6, Hud.COLORS.yellow)
		end
	end

	return self
end

return Fx
