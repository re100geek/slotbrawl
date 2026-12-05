--[[
	src/ 파일 목록(Python 에서 FILE_LIST 문자열로 주입)을 Roblox 인스턴스 트리로 만들고,
	서버 스크립트(Main)를 실행한다.
]]

local G = _G

local function ensureDir(parent, name)
	local folder = parent:FindFirstChild(name)
	if not folder then
		folder = Instance.new("Folder", parent)
		folder.Name = name
	end
	return folder
end

local function split(path)
	local out = {}
	for piece in string.gmatch(path, "[^/]+") do
		table.insert(out, piece)
	end
	return out
end

local roots = {}
local mainScript = nil

for rel in string.gmatch(FILE_LIST, "[^\n]+") do
	local parts = split(rel)
	local top = parts[1]
	local node = roots[top]
	if not node then
		node = game:GetService(top)
		roots[top] = node
	end
	for i = 2, #parts - 1 do
		node = ensureDir(node, parts[i])
	end
	local filename = parts[#parts]
	local class = "ModuleScript"
	local name = filename
	if string.sub(filename, -11) == ".server.lua" then
		class = "Script"
		name = string.sub(filename, 1, #filename - 11)
	elseif string.sub(filename, -11) == ".client.lua" then
		class = "LocalScript"
		name = string.sub(filename, 1, #filename - 11)
	else
		name = string.sub(filename, 1, #filename - 4)
	end
	local inst = Instance.new(class, node)
	inst.Name = name
	MODULE_SOURCES[inst] = "src/" .. rel
	if class == "Script" then
		mainScript = inst
	end
end

print("tree built, main script: " .. tostring(mainScript))

local fh = assert(io.open(MODULE_SOURCES[mainScript], "r"))
local source = fh:read("a")
fh:close()
local env = setmetatable({ script = mainScript }, { __index = G })
local chunk, err = load(source, "@src/main", "t", env)
assert(chunk, err)

G.GAME.main = mainScript
G.GAME.runMain = function()
	chunk()
end
