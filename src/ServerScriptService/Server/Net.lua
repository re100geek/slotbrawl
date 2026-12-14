--[[
	SLOTBRAWL · 원격 이벤트 허브

	서버가 폴더와 RemoteEvent 를 만들고, 클라이언트는 ReplicatedStorage.Remotes 를 기다린다.
	- Action    : 클라이언트 → 서버 (attack / skill / ult / slot / lock / guard / guard_off / dash)
	- State     : 서버 → 클라이언트 (HUD 스냅샷, 초당 5회)
	- Spin      : 서버 → 클라이언트 (V1 릴 결과. Step 3 서바이벌용으로 보존)
	- Fx        : 서버 → 클라이언트 (타격/가드/대시/KO 연출)
	- Announce  : 서버 → 클라이언트 (슬롯 롤 결과·잭팟 등 배너)
	- Cutscene  : 서버 → 클라이언트 (궁극기 컷씬 시작/중단. 판정은 서버가 impactTime 에 확정)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = {}

Net.NAMES = { "Action", "State", "Spin", "Fx", "Announce", "Cutscene" }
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
