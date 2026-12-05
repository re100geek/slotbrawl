--[[
	SLOTBRAWL · 원격 이벤트 허브

	서버가 폴더와 RemoteEvent 를 만들고, 클라이언트는 ReplicatedStorage.Remotes 를 기다린다.
	- Action    : 클라이언트 → 서버 (attack / guard / guardRelease / dash / spin / reroll)
	- State     : 서버 → 클라이언트 (HUD 스냅샷, 초당 5회)
	- Spin      : 서버 → 클라이언트 (릴 결과 + 리롤 상태)
	- Fx        : 서버 → 클라이언트 (타격/코인/탈락 연출)
	- Announce  : 서버 → 클라이언트 (라운드 시작/정산/이벤트 배너)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = {}

Net.NAMES = { "Action", "State", "Spin", "Fx", "Announce" }
Net.remotes = {}

function Net.setup()
	local folder = ReplicatedStorage:FindFirstChild("Remotes")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Remotes"
		folder.Parent = ReplicatedStorage
	end
	for _, name in ipairs(Net.NAMES) do
		local remote = folder:FindFirstChild(name)
		if not remote then
			remote = Instance.new("RemoteEvent")
			remote.Name = name
			remote.Parent = folder
		end
		Net.remotes[name] = remote
	end
	return folder
end

function Net.get(name)
	return Net.remotes[name] or ReplicatedStorage:WaitForChild("Remotes"):FindFirstChild(name)
end

function Net.fireAll(name, payload)
	local remote = Net.get(name)
	if remote then
		remote:FireAllClients(payload)
	end
end

function Net.fire(player, name, payload)
	local remote = Net.get(name)
	if remote and player then
		remote:FireClient(player, payload)
	end
end

return Net
