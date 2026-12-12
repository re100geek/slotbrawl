--[[
	Roblox 런타임 최소 모형 (헤드리스 검증용)
	게임 코드가 아니라, 게임 서버 코드를 PC에서 실제로 실행해 보기 위한 스텁이다.
	지원: Vector3/Vector2/CFrame/Color3/UDim2/UDim/NumberRange/NumberSequence/ColorSequence/Enum,
	     Instance(속성/자식 검색/이벤트), game 서비스, task 스케줄러, 가상 시계.
]]

local G = _G

math.clamp = function(v, lo, hi)
	if v < lo then
		return lo
	elseif v > hi then
		return hi
	end
	return v
end

--------------------------------------------------------------------- Vector3
local Vector3 = {}
local function vmag(v)
	return math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
end
Vector3.__index = function(self, k)
	if k == "Magnitude" then
		return vmag(self)
	elseif k == "Unit" then
		local m = vmag(self)
		if m == 0 then
			return Vector3.new(0, 0, 0)
		end
		return Vector3.new(self.X / m, self.Y / m, self.Z / m)
	elseif k == "Dot" then
		return function(a, b)
			return a.X * b.X + a.Y * b.Y + a.Z * b.Z
		end
	elseif k == "Cross" then
		return function(a, b)
			return Vector3.new(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X)
		end
	elseif k == "Lerp" then
		return function(a, b, t)
			return a + (b - a) * t
		end
	end
	return nil
end
Vector3.__add = function(a, b)
	return Vector3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
Vector3.__sub = function(a, b)
	return Vector3.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
end
Vector3.__mul = function(a, b)
	if type(b) == "number" then
		return Vector3.new(a.X * b, a.Y * b, a.Z * b)
	elseif type(a) == "number" then
		return Vector3.new(b.X * a, b.Y * a, b.Z * a)
	end
	return Vector3.new(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
Vector3.__div = function(a, b)
	return Vector3.new(a.X / b, a.Y / b, a.Z / b)
end
Vector3.__unm = function(a)
	return Vector3.new(-a.X, -a.Y, -a.Z)
end
Vector3.__tostring = function(a)
	return string.format("(%.2f, %.2f, %.2f)", a.X, a.Y, a.Z)
end
function Vector3.new(x, y, z)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, Vector3)
end
Vector3.zero = Vector3.new(0, 0, 0)
Vector3.one = Vector3.new(1, 1, 1)
G.Vector3 = Vector3

--------------------------------------------------------------------- Vector2
local Vector2 = {}
Vector2.__index = Vector2
function Vector2.new(x, y)
	return setmetatable({ X = x or 0, Y = y or 0 }, Vector2)
end
G.Vector2 = Vector2

------------------------------------------------------------------------ CFrame
local CFrame = {}
CFrame.__index = function(self, k)
	if k == "Inverse" then
		return CFrame.inverse
	elseif k == "Position" or k == "p" then
		return self._p
	elseif k == "X" then
		return self._p.X
	elseif k == "Y" then
		return self._p.Y
	elseif k == "Z" then
		return self._p.Z
	elseif k == "LookVector" then
		return -self._b
	elseif k == "RightVector" then
		return self._r
	elseif k == "UpVector" then
		return self._u
	end
	return nil
end

local function cfNew(p, r, u, b)
	return setmetatable({ _p = p, _r = r, _u = u, _b = b }, CFrame)
end

local function identity(p)
	return cfNew(p or Vector3.zero, Vector3.new(1, 0, 0), Vector3.new(0, 1, 0), Vector3.new(0, 0, 1))
end

local function mul3(a1, a2, a3, b1, b2, b3)
	local function col(x)
		return Vector3.new(
			a1.X * x.X + a2.X * x.Y + a3.X * x.Z,
			a1.Y * x.X + a2.Y * x.Y + a3.Y * x.Z,
			a1.Z * x.X + a2.Z * x.Y + a3.Z * x.Z
		)
	end
	return col(b1), col(b2), col(b3)
end

CFrame.__mul = function(a, b)
	if getmetatable(b) == CFrame then
		local r, u, bb = mul3(a._r, a._u, a._b, b._r, b._u, b._b)
		local np = a._p
			+ Vector3.new(
				a._r.X * b._p.X + a._u.X * b._p.Y + a._b.X * b._p.Z,
				a._r.Y * b._p.X + a._u.Y * b._p.Y + a._b.Y * b._p.Z,
				a._r.Z * b._p.X + a._u.Z * b._p.Y + a._b.Z * b._p.Z
			)
		return cfNew(np, r, u, bb)
	end
	return Vector3.new(
		a._p.X + a._r.X * b.X + a._u.X * b.Y + a._b.X * b.Z,
		a._p.Y + a._r.Y * b.X + a._u.Y * b.Y + a._b.Y * b.Z,
		a._p.Z + a._r.Z * b.X + a._u.Z * b.Y + a._b.Z * b.Z
	)
end

CFrame.__add = function(a, v)
	return cfNew(a._p + v, a._r, a._u, a._b)
end

CFrame.__sub = function(a, v)
	return cfNew(a._p - v, a._r, a._u, a._b)
end

CFrame.__tostring = function(a)
	return "CFrame" .. tostring(a._p)
end

-- 로컬 좌표계의 역변환(회전 전치 + 위치 반전)
function CFrame.inverse(self)
	local r, u, b = self._r, self._u, self._b
	local p = self._p
	local np = Vector3.new(
		-(r.X * p.X + r.Y * p.Y + r.Z * p.Z),
		-(u.X * p.X + u.Y * p.Y + u.Z * p.Z),
		-(b.X * p.X + b.Y * p.Y + b.Z * p.Z)
	)
	return cfNew(
		np,
		Vector3.new(r.X, u.X, b.X),
		Vector3.new(r.Y, u.Y, b.Y),
		Vector3.new(r.Z, u.Z, b.Z)
	)
end

function CFrame.new(x, y, z)
	if getmetatable(x) == Vector3 then
		if y ~= nil then
			local dir = y - x
			if dir.Magnitude < 0.0001 then
				return identity(x)
			end
			local b = -dir.Unit
			local up = Vector3.new(0, 1, 0)
			local r = Vector3.new(up.Y * b.Z - up.Z * b.Y, up.Z * b.X - up.X * b.Z, up.X * b.Y - up.Y * b.X)
			if r.Magnitude < 0.0001 then
				r = Vector3.new(1, 0, 0)
			end
			r = r.Unit
			local u = Vector3.new(b.Y * r.Z - b.Z * r.Y, b.Z * r.X - b.X * r.Z, b.X * r.Y - b.Y * r.X)
			return cfNew(x, r, u, b)
		end
		return identity(x)
	end
	return identity(Vector3.new(x or 0, y or 0, z or 0))
end

function CFrame.lookAt(from, to)
	return CFrame.new(from, to)
end

function CFrame.Angles(rx, ry, rz)
	local cx, sx = math.cos(rx), math.sin(rx)
	local cy, sy = math.cos(ry), math.sin(ry)
	local cz, sz = math.cos(rz), math.sin(rz)
	local r = Vector3.new(cy * cz, sx * sy * cz + cx * sz, -cx * sy * cz + sx * sz)
	local u = Vector3.new(-cy * sz, -sx * sy * sz + cx * cz, cx * sy * sz + sx * cz)
	local b = Vector3.new(sy, -sx * cy, cx * cy)
	return cfNew(Vector3.zero, r, u, b)
end

function CFrame.fromEulerAnglesXYZ(rx, ry, rz)
	return CFrame.Angles(rx, ry, rz)
end

G.CFrame = CFrame

----------------------------------------------------------------------- Color3
local Color3 = {}
local function newColor(r, g, b)
	return setmetatable({ _r = r, _g = g, _b = b }, Color3)
end
local function colorLerp(self, other, t)
	return newColor(
		self._r + (other._r - self._r) * t,
		self._g + (other._g - self._g) * t,
		self._b + (other._b - self._b) * t
	)
end
Color3.__index = function(self, k)
	if k == "R" then
		return self._r
	elseif k == "G" then
		return self._g
	elseif k == "B" then
		return self._b
	elseif k == "Lerp" then
		return colorLerp
	end
	return nil
end
Color3.__tostring = function(c)
	return string.format(
		"rgb(%d, %d, %d)",
		math.floor(c._r * 255 + 0.5),
		math.floor(c._g * 255 + 0.5),
		math.floor(c._b * 255 + 0.5)
	)
end
function Color3.new(r, g, b)
	return newColor(r or 0, g or 0, b or 0)
end
function Color3.fromRGB(r, g, b)
	return newColor((r or 0) / 255, (g or 0) / 255, (b or 0) / 255)
end
function Color3.fromHSV(h, s, v)
	local i = math.floor(h * 6)
	local f = h * 6 - i
	local p = v * (1 - s)
	local q = v * (1 - f * s)
	local t = v * (1 - (1 - f) * s)
	i = i % 6
	if i == 0 then
		return newColor(v, t, p)
	elseif i == 1 then
		return newColor(q, v, p)
	elseif i == 2 then
		return newColor(p, v, t)
	elseif i == 3 then
		return newColor(p, q, v)
	elseif i == 4 then
		return newColor(t, p, v)
	end
	return newColor(v, p, q)
end
Color3.Lerp = colorLerp
G.Color3 = Color3

------------------------------------------------------------------------- UDim
local UDim = {}
UDim.__index = UDim
function UDim.new(scale, offset)
	return setmetatable({ Scale = scale or 0, Offset = offset or 0 }, UDim)
end
G.UDim = UDim

local UDim2 = {}
UDim2.__index = UDim2
function UDim2.new(xs, xo, ys, yo)
	return setmetatable({ X = UDim.new(xs, xo), Y = UDim.new(ys, yo) }, UDim2)
end
function UDim2.fromScale(x, y)
	return UDim2.new(x, 0, y, 0)
end
function UDim2.fromOffset(x, y)
	return UDim2.new(0, x, 0, y)
end
G.UDim2 = UDim2

------------------------------------------------------------------- sequences
local NumberRange = {}
NumberRange.__index = NumberRange
function NumberRange.new(a, b)
	return setmetatable({ Min = a, Max = b or a }, NumberRange)
end

local NumberSequence = {}
NumberSequence.__index = NumberSequence
function NumberSequence.new(a, b)
	return setmetatable({ a = a, b = b }, NumberSequence)
end

local ColorSequence = {}
ColorSequence.__index = ColorSequence
function ColorSequence.new(a, b)
	return setmetatable({ a = a, b = b }, ColorSequence)
end

-- ColorSequenceKeypoint.new(t, color)
local ColorSequenceKeypoint = {}
function ColorSequenceKeypoint.new(t, color)
	return { Time = t, Value = color }
end

local TweenInfo = {}
TweenInfo.__index = TweenInfo
function TweenInfo.new()
	return setmetatable({}, TweenInfo)
end

G.NumberRange = NumberRange
local NumberSequenceKeypoint = {}
NumberSequenceKeypoint.__index = NumberSequenceKeypoint
function NumberSequenceKeypoint.new(t, value)
	return setmetatable({ Time = t, Value = value }, NumberSequenceKeypoint)
end
G.NumberSequenceKeypoint = NumberSequenceKeypoint

G.NumberSequence = NumberSequence
G.ColorSequence = ColorSequence
G.ColorSequenceKeypoint = ColorSequenceKeypoint
G.TweenInfo = TweenInfo

------------------------------------------------------------------------- Enum
local function enumNamespace(name)
	return setmetatable({}, {
		__index = function(_, key)
			return "Enum." .. name .. "." .. tostring(key)
		end,
	})
end
G.Enum = setmetatable({}, {
	__index = function(_, key)
		return enumNamespace(tostring(key))
	end,
})

----------------------------------------------------------------------- Task
local Clock = 0
local coroutinesList = {}
local Task = {}

local function resumeScheduled()
	local guard = 0
	local resumed = true
	while resumed do
		resumed = false
		guard = guard + 1
		if guard > 10000 then
			error("[task] scheduler runaway")
		end
		local i = 1
		while i <= #coroutinesList do
			local entry = coroutinesList[i]
			if entry.wake <= Clock then
				table.remove(coroutinesList, i)
				local elapsed = Clock - (entry.startedAt or Clock)
				local ok, waitFor
				if entry.args then
					ok, waitFor = coroutine.resume(entry.co, table.unpack(entry.args))
				else
					ok, waitFor = coroutine.resume(entry.co, elapsed)
				end
				if not ok then
					error("[task] coroutine error: " .. tostring(waitFor))
				end
				if coroutine.status(entry.co) == "suspended" then
					table.insert(coroutinesList, {
						co = entry.co,
						wake = Clock + (tonumber(waitFor) or 0),
						startedAt = Clock,
					})
				end
				resumed = true
			else
				i = i + 1
			end
		end
	end
end

function Task.spawn(fn, ...)
	local co = coroutine.create(fn)
	local ok, waitFor = coroutine.resume(co, ...)
	if not ok then
		error("[task.spawn] " .. tostring(waitFor))
	end
	if coroutine.status(co) == "suspended" then
		table.insert(coroutinesList, { co = co, wake = Clock + (tonumber(waitFor) or 0), startedAt = Clock })
	end
end

function Task.defer(fn, ...)
	table.insert(coroutinesList, { co = coroutine.create(fn), wake = Clock, startedAt = Clock, args = { ... } })
end

function Task.delay(seconds, fn, ...)
	table.insert(coroutinesList, {
		co = coroutine.create(fn),
		wake = Clock + (seconds or 0),
		startedAt = Clock + (seconds or 0),
		args = { ... },
	})
end

function Task.wait(seconds)
	if coroutine.isyieldable() then
		return coroutine.yield(seconds or 0)
	end
	Clock = Clock + (seconds or 0)
	return seconds or 0
end

Task.cancel = function() end

G.task = Task
G.wait = Task.wait

local BASE_TIME = 1700000000
local realOs = os
os = {
	time = function()
		return BASE_TIME + math.floor(Clock)
	end,
	clock = function()
		return Clock
	end,
	date = realOs.date,
	difftime = realOs.difftime,
}

--------------------------------------------------------------------- Instance
local CLASS_PARENT = {
	-- GUI 계층(실제 Roblox와 같게): Frame 은 GuiObject 다.
	Frame = "GuiObject",
	TextLabel = "GuiObject",
	TextButton = "GuiObject",
	TextBox = "GuiObject",
	ImageLabel = "GuiObject",
	ImageButton = "GuiObject",
	ScrollingFrame = "GuiObject",
	VideoFrame = "GuiObject",
	ViewportFrame = "GuiObject",
	CanvasGroup = "GuiObject",
	GuiObject = "GuiBase2d",
	ScreenGui = "LayerCollector",
	LayerCollector = "GuiBase2d",
	GuiBase2d = "Instance",
	BillboardGui = "LayerCollector",
	SurfaceGui = "LayerCollector",
	Part = "BasePart",
	WedgePart = "BasePart",
	MeshPart = "BasePart",
	SpawnLocation = "Part",
	HumanoidRootPart = "Part",
	BasePart = "Instance",
	Model = "Instance",
	Folder = "Instance",
	ModuleScript = "Instance",
	Script = "Instance",
	LocalScript = "Instance",
}

local InstanceMT = {}
local METHODS = {}
local newSignal

local function rawData(self)
	return rawget(self, "_d")
end

local function wrap(d)
	local inst = setmetatable({ _d = d }, InstanceMT)
	d.inst = inst
	return inst
end

local function newInstance(class, name, parent)
	local d = {
		class = class,
		name = name or class,
		props = {},
		children = {},
		byName = {},
		attributes = {},
		propertySignals = {},
		parent = nil,
	}
	d.props.Name = d.name
	d.props.ClassName = class
	local inst = wrap(d)
	if parent then
		inst.Parent = parent
	end
	return inst
end

InstanceMT.__index = function(self, k)
	local d = rawData(self)
	if k == "_d" then
		return d
	end
	if k == "Parent" then
		return d.parent and d.parent.inst or nil
	end
	local v = d.props[k]
	if v ~= nil then
		return v
	end
	if k == "Position" and d.props.CFrame then
		return d.props.CFrame.Position
	end
	local extra = d.props.__methods
	if extra and extra[k] then
		local fn = extra[k]
		return function(_, ...)
			return fn(d, ...)
		end
	end
	local m = METHODS[k]
	if m then
		return function(_, ...)
			return m(d, ...)
		end
	end
	return d.byName[k]
end

InstanceMT.__newindex = function(self, k, v)
	local d = rawData(self)
	if k == "Parent" then
		if d.parent then
			for i, child in ipairs(d.parent.children) do
				if child == self then
					table.remove(d.parent.children, i)
					break
				end
			end
			if d.parent.byName[d.name] == self then
				d.parent.byName[d.name] = nil
				for _, other in ipairs(d.parent.children) do
					if rawData(other).name == d.name then
						d.parent.byName[d.name] = other
						break
					end
				end
			end
		end
		d.parent = v and rawData(v) or nil
		if v and d.parent then
			table.insert(d.parent.children, self)
			if not d.parent.byName[d.name] then
				d.parent.byName[d.name] = self
			end
		end
		return
	end
	if k == "Position" and getmetatable(v) == Vector3 then
		d.props.CFrame = CFrame.new(v)
		return
	end
	if k == "Name" then
		local old = d.name
		d.name = v
		d.props.Name = v
		if d.parent then
			if d.parent.byName[old] == self then
				d.parent.byName[old] = nil
				for _, other in ipairs(d.parent.children) do
					if rawData(other).name == old then
						d.parent.byName[old] = other
						break
					end
				end
			end
			if not d.parent.byName[v] then
				d.parent.byName[v] = self
			end
		end
		return
	end
	d.props[k] = v
	local signal = d.propertySignals[k]
	if signal then
		signal:Fire()
	end
end

InstanceMT.__tostring = function(self)
	local d = rawData(self)
	return string.format("%s[%s]", d.name, d.class)
end

function METHODS.FindFirstChild(d, name, recursive)
	local found = d.byName[name]
	if found then
		return found
	end
	if recursive then
		for _, child in ipairs(d.children) do
			local deeper = METHODS.FindFirstChild(rawData(child), name, true)
			if deeper then
				return deeper
			end
		end
	end
	return nil
end

function METHODS.WaitForChild(d, name)
	local found = d.byName[name]
	if not found then
		error("WaitForChild 실패: " .. name .. " (parent=" .. d.name .. ")")
	end
	return found
end

function METHODS.FindFirstChildOfClass(d, class)
	for _, child in ipairs(d.children) do
		if rawData(child).class == class then
			return child
		end
	end
	return nil
end

function METHODS.GetChildren(d)
	local list = {}
	for _, child in ipairs(d.children) do
		table.insert(list, child)
	end
	return list
end

function METHODS.GetDescendants(d)
	local list = {}
	local function rec(node)
		local dd = rawData(node)
		for _, child in ipairs(dd.children) do
			table.insert(list, child)
			rec(child)
		end
	end
	rec(d.inst)
	return list
end

function METHODS.IsA(d, class)
	local current = d.class
	while current do
		if current == class then
			return true
		end
		current = CLASS_PARENT[current]
	end
	return false
end

function METHODS.Destroy(d)
	for i = #d.children, 1, -1 do
		d.children[i]:Destroy()
	end
	if d.inst and d.inst.Parent then
		d.inst.Parent = nil
	end
	d.destroyed = true
end

function METHODS.SetAttribute(d, name, value)
	d.attributes[name] = value
end

function METHODS.GetAttribute(d, name)
	return d.attributes[name]
end

function METHODS.PivotTo(d, cf)
	local base = d.pivot or CFrame.new(0, 0, 0)
	local delta = cf * CFrame.inverse(base)
	local function apply(node)
		for _, child in ipairs(rawData(node).children) do
			local cd = rawData(child)
			if cd.props.CFrame then
				child.CFrame = delta * child.CFrame
			end
			apply(child)
		end
	end
	apply(d.inst)
	d.pivot = cf
end

function METHODS.GetPivot(d)
	return d.pivot or CFrame.new(0, 0, 0)
end

function METHODS.SetPrimaryPartCFrame(d, cf)
	d.pivot = cf
end

-- Model:ScaleTo(factor): 모델 피벗 기준으로 자손 파트의 크기·위치를 함께 줄인다.
-- (실기기 전시대는 buildCrop 결과를 ScaleTo(0.25) 로 줄여 보여 준다 → 시뮬레이터도 같은 결과를 내야 한다)
function METHODS.ScaleTo(d, factor)
	factor = tonumber(factor) or 1
	if factor <= 0 then
		return
	end
	local pivot = d.pivot or CFrame.new(0, 0, 0)
	local inv = CFrame.inverse(pivot)
	local function apply(node)
		for _, child in ipairs(rawData(node).children) do
			local cd = rawData(child)
			if cd.props.CFrame and cd.props.Size then
				local rel = inv * child.CFrame
				local pos = rel.Position * factor
				child.Size = child.Size * factor
				child.CFrame = pivot * (rel - rel.Position) * CFrame.new(pos)
			end
			apply(child)
		end
	end
	apply(d.inst)
end

function METHODS.ClearAllChildren(d)
	for _, child in ipairs(d.children) do
		rawData(child).parent = nil
	end
	d.children = {}
	d.byName = {}
end

function METHODS.Remove(d)
	METHODS.Destroy(d)
end

function METHODS.GetPropertyChangedSignal(d, key)
	if not d.propertySignals[key] then
		d.propertySignals[key] = newSignal()
	end
	return d.propertySignals[key]
end

function METHODS.CaptureFocus(d)
	d.props.Focused = true
end

function METHODS.ReleaseFocus(d)
	if d.props.Focused then
		d.props.Focused = false
		d.props.FocusLost:Fire(false)
	end
end

function METHODS.Play(d)
	d.props.PlayCount = (d.props.PlayCount or 0) + 1
end

function METHODS.Emit(d, count)
	d.props.Emitted = (d.props.Emitted or 0) + count
end

function METHODS.Stop()
end

function METHODS.Pause()
end

function METHODS.Clone(d)
	local copy = newInstance(d.class, d.name, nil)
	for k, v in pairs(d.props) do
		if k ~= "Name" and k ~= "ClassName" then
			copy[k] = v
		end
	end
	for k, v in pairs(d.attributes) do
		copy:SetAttribute(k, v)
	end
	-- 실제 Roblox 처럼 자식도 함께 복제한다(SpecialMesh 템플릿 복제에 필요).
	for _, child in ipairs(d.children) do
		child:Clone().Parent = copy
	end
	return copy
end

newSignal = function()
	local signal = { handlers = {} }
	function signal:Connect(fn)
		local connection = { handler = fn, connected = true }
		table.insert(self.handlers, connection)
		function connection:Disconnect()
			self.connected = false
		end
		return connection
	end
	function signal:Fire(...)
		for _, connection in ipairs(self.handlers) do
			if connection.connected then
				connection.handler(...)
			end
		end
	end
	return signal
end
G.newSignal = newSignal

G.FIRE_LOG = {}

G.Instance = {}
function Instance.new(class, parent)
	local inst = newInstance(class, class, parent)
	if class == "RemoteEvent" then
		inst.OnServerEvent = newSignal()
		inst.OnClientEvent = newSignal()
		inst.__methods = {
			FireClient = function(d, player, ...)
				table.insert(G.FIRE_LOG, { remote = d.name, target = player and player.Name or "*", args = { ... } })
				if d.props.OnClientEvent then
					d.props.OnClientEvent:Fire(...)
				end
			end,
			FireAllClients = function(d, ...)
				table.insert(G.FIRE_LOG, { remote = d.name, target = "*", args = { ... } })
				if d.props.OnClientEvent then
					d.props.OnClientEvent:Fire(...)
				end
			end,
			FireServer = function(d, ...)
				if d.props.OnServerEvent then
					d.props.OnServerEvent:Fire(G.GAME.Players.LocalPlayer, ...)
				end
			end,
		}
	elseif class == "RemoteFunction" then
		inst.__methods = {
			InvokeServer = function(d, ...)
				if d.props.OnServerInvoke then
					return d.props.OnServerInvoke(G.GAME.Players.LocalPlayer, ...)
				end
				return nil
			end,
		}
	elseif class == "TextButton" or class == "ImageButton" then
		inst.MouseButton1Click = newSignal()
		inst.MouseButton2Click = newSignal()
		inst.Activated = newSignal()
		inst.InputBegan = newSignal()
		-- 실제 Roblox GuiObject 와 같이 InputEnded/InputChanged 도 있다(가드 홀드·호버 검사에 필요)
		inst.InputEnded = newSignal()
		inst.InputChanged = newSignal()
	elseif class == "TextBox" then
		inst.FocusLost = newSignal()
		inst.ReturnPressedFromOnScreenKeyboard = newSignal()
	elseif class == "Part" then
		inst.Touched = newSignal()
	elseif class == "ProximityPrompt" then
		inst.Triggered = newSignal()
	elseif class == "SpawnLocation" then
		inst.Triggered = newSignal()
	end
	return inst
end

----------------------------------------------------------------- game 서비스
local services = {}
local game = newInstance("DataModel", "Game", nil)

local function getService(name)
	local svc = services[name]
	if not svc then
		svc = newInstance(name, name, nil)
		svc.Parent = game
		services[name] = svc
	end
	return svc
end

G.game = game
game.GetService = function(_, name)
	return getService(name)
end
game.FindService = function(_, name)
	return services[name]
end

local workspace = getService("Workspace")
workspace.GetServerTimeNow = function() return BASE_TIME + Clock end
G.workspace = workspace
G.Workspace = workspace

-- 카메라(화면 크기): UI reflow 가 ViewportSize 를 읽는다. 시나리오에서 G.SET_VIEWPORT 로 바꿀 수 있다.
local camera = newInstance("Camera", "Camera", workspace)
camera.ViewportSize = Vector2.new(960, 540)
camera.CFrame = CFrame.new(0, 10, 30)
camera.GetPropertyChangedSignal = function()
	return newSignal()
end
workspace.CurrentCamera = camera
G.VIEWPORT_W = 960
G.VIEWPORT_H = 540
G.SET_VIEWPORT = function(w, h)
	camera.ViewportSize = Vector2.new(w, h)
	G.VIEWPORT_W = w
	G.VIEWPORT_H = h
end
-- Roblox 상단바 인셋(기본 ScreenGui 는 IgnoreGuiInset=false 라서 이만큼 아래에서 시작한다)
G.GUI_INSET = 36

local ReplicatedStorage = getService("ReplicatedStorage")
local ServerScriptService = getService("ServerScriptService")
local Lighting = getService("Lighting")
getService("SoundService")

Lighting.ClockTime = 14
Lighting.Brightness = 2
Lighting.Ambient = Color3.fromRGB(0, 0, 0)
Lighting.OutdoorAmbient = Color3.fromRGB(0, 0, 0)
Lighting.FogColor = Color3.fromRGB(0, 0, 0)
Lighting.FogEnd = 1000
Lighting.GlobalShadows = true
Lighting.EnvironmentDiffuseScale = 0
Lighting.EnvironmentSpecularScale = 0

local Players = getService("Players")
local playerList = {}
local playerById = {}
Players.PlayerAdded = newSignal()
Players.PlayerRemoving = newSignal()
Players.GetPlayers = function()
	local copy = {}
	for _, p in ipairs(playerList) do
		table.insert(copy, p)
	end
	return copy
end
Players.GetPlayerByUserId = function(_, id)
	return playerById[id]
end

-- 이름 조회: 실제 API 처럼 pcall 로 감싸 쓸 수 있게 한다. G.NAME_FAIL[userId]=true 면 실패.
Players.GetNameFromUserIdAsync = function(_, id)
	if G.NAME_FAIL and G.NAME_FAIL[id] then
		error("이름 조회 실패(테스트)")
	end
	local player = playerById[id]
	if player then
		return player.Name
	end
	if type(id) ~= "number" or id <= 0 then
		error("잘못된 UserId")
	end
	return "Player" .. tostring(id)
end

Players.GetPlayerFromCharacter = function(_, character)
	for _, player in ipairs(playerList) do
		if player.Character == character then
			return player
		end
	end
	return nil
end

function G.RESPAWN_PLAYER(player)
	if player.Character then
		player.Character:Destroy()
	end
	player.Character = newInstance("Model", player.Name .. "Char", workspace)
	local hrp = newInstance("Part", "HumanoidRootPart", player.Character)
	hrp.CFrame = CFrame.new(0, 3, 18)
	local hum = newInstance("Humanoid", "Humanoid", player.Character)
	hum.Health = 100
	hum.Died = newSignal()
	player.CharacterAdded:Fire(player.Character)
end

function G.ADD_PLAYER(name, userId)
	local player = newInstance("Player", name, nil)
	newInstance("Folder", "PlayerGui", player)
	player.UserId = userId
	player.CharacterAdded = newSignal()
	player.Kick = function(_, message)
		player.KickMessage = message
	end
	G.RESPAWN_PLAYER(player)
	player.Parent = Players
	table.insert(playerList, player)
	playerById[userId] = player
	Players.PlayerAdded:Fire(player)
	return player
end

function G.SET_LOCAL_PLAYER(player)
	Players.LocalPlayer = player
end

function G.REMOVE_PLAYER(player)
	for i, p in ipairs(playerList) do
		if p == player then
			table.remove(playerList, i)
			break
		end
	end
	playerById[player.UserId] = nil
	Players.PlayerRemoving:Fire(player)
	player.Parent = nil
end

-- DataStore 모형: 메모리 테이블에 직렬화 사본을 저장한다.
-- (실제 DataStore 처럼 테이블 참조가 아니라 값 사본이 저장되므로, 저장/복원/오프라인 성장을 검증할 수 있다)
local function deepCopy(v)
	if type(v) ~= "table" then
		return v
	end
	local copy = {}
	for k, val in pairs(v) do
		copy[k] = deepCopy(val)
	end
	return copy
end
local closeCallbacks = {}
game.BindToClose = function(_, callback)
	table.insert(closeCallbacks, callback)
end
function G.CLOSE_SERVER()
	for _, callback in ipairs(closeCallbacks) do
		callback()
	end
end
local nextGuid = 0
getService("HttpService").GenerateGUID = function()
	nextGuid = nextGuid + 1
	return "test-guid-" .. nextGuid
end

G.DATASTORE = {}
G.DATASTORE_META = {}
G.DATASTORE_FAILURES = {}
G.DATASTORE_UPDATES = {}
local DataStoreService = getService("DataStoreService")
DataStoreService.GetRequestBudgetForRequestType = function() return 100 end
DataStoreService.GetDataStore = function(_, name)
	local metadata = G.DATASTORE_META[name] or {}
	G.DATASTORE_META[name] = metadata
	local bucket = G.DATASTORE[name]
	if not bucket then
		bucket = {}
		G.DATASTORE[name] = bucket
	end
	return {
		GetAsync = function(_, key)
			return bucket[key] and deepCopy(bucket[key]) or nil
		end,
		SetAsync = function(_, key, value)
			bucket[key] = deepCopy(value)
		end,
		UpdateAsync = function(_, key, fn)
			if (G.DATASTORE_FAILURES[key] or 0) > 0 then
				G.DATASTORE_FAILURES[key] = G.DATASTORE_FAILURES[key] - 1
				error("테스트 저장 장애")
			end
			local info = {
				GetMetadata = function() return deepCopy(metadata[key] or {}) end,
				GetUserIds = function() return {} end,
			}
			local nv, _, newMetadata = fn(deepCopy(bucket[key]), bucket[key] ~= nil and info or nil)
			if nv ~= nil then
				bucket[key] = deepCopy(nv)
				metadata[key] = deepCopy(newMetadata)
				G.DATASTORE_UPDATES[key] = (G.DATASTORE_UPDATES[key] or 0) + 1
			end
			return deepCopy(nv)
		end,
		RemoveAsync = function(_, key)
			bucket[key] = nil
		end,
	}
end

-- OrderedDataStore 모형: 정수 값과 정렬 조회를 그대로 흉내 낸다.
G.ORDERED = {}
DataStoreService.GetOrderedDataStore = function(_, name)
	local bucket = G.ORDERED[name]
	if not bucket then
		bucket = {}
		G.ORDERED[name] = bucket
	end
	return {
		SetAsync = function(_, key, value)
			assert(type(key) == "string", "OrderedDataStore key 는 문자열")
			assert(type(value) == "number" and value == math.floor(value), "OrderedDataStore 값은 정수")
			bucket[key] = value
		end,
		GetAsync = function(_, key)
			return bucket[key]
		end,
		RemoveAsync = function(_, key)
			bucket[key] = nil
		end,
		GetSortedAsync = function(_, ascending, pageSize)
			local array = {}
			for key, value in pairs(bucket) do
				table.insert(array, { key = key, value = value })
			end
			table.sort(array, function(a, b)
				if a.value == b.value then
					return a.key < b.key
				end
				if ascending then
					return a.value < b.value
				end
				return a.value > b.value
			end)
			local page = {}
			for i = 1, math.min(pageSize or 100, #array) do
				page[i] = array[i]
			end
			return {
				GetCurrentPage = function()
					return page
				end,
			}
		end,
		GetRankAsync = function(_, key, ascending)
			local array = {}
			for k, value in pairs(bucket) do
				table.insert(array, { key = k, value = value })
			end
			table.sort(array, function(a, b)
				if a.value == b.value then
					return a.key < b.key
				end
				if ascending then
					return a.value < b.value
				end
				return a.value > b.value
			end)
			for index, entry in ipairs(array) do
				if entry.key == key then
					return index
				end
			end
			return nil
		end,
	}
end

local MarketplaceService = getService("MarketplaceService")
MarketplaceService.PromptProductPurchase = function(_, player, productId)
	table.insert(G.FIRE_LOG, { remote = "PromptProductPurchase", target = player.Name, args = { productId } })
end
-- 테스트 헬퍼: 결제창을 닫았을 때(구매/취소) 서버에 알린다.
MarketplaceService.PromptProductPurchaseFinished = newSignal()
MarketplaceService._finishPrompt = function(userId, productId, isPurchased)
	MarketplaceService.PromptProductPurchaseFinished:Fire(userId, productId, isPurchased)
end
-- 테스트 헬퍼: 결제가 완료된 것처럼 ProcessReceipt 를 호출한다(실제 Roblox 와 같은 경로).
MarketplaceService._deliverReceipt = function(productId, userId, purchaseId, spent)
	local process = MarketplaceService.ProcessReceipt
	if not process then
		return "no-process-receipt"
	end
	return process({
		PlayerId = userId,
		ProductId = productId,
		PurchaseId = purchaseId,
		CurrencySpent = spent or 19,
		CurrencyType = "Robux",
	})
end

local TweenService = getService("TweenService")
TweenService.Create = function(_, target, _, goals)
	return {
		Play = function()
			for key, value in pairs(goals) do
				target[key] = value
			end
		end,
		Cancel = function() end,
	}
end

-- TextService:GetTextSize 모형: 글자 폭 = 크기 x 0.62(대문자 위주 FredokaOne 를 보수적으로 어림), 줄 높이 = 크기.
-- 단어 단위로 줄바꿈하고, 한 단어가 폭보다 길면 그대로 넘친 폭을 돌려준다(오버플로 검출용).
local TextService = getService("TextService")
G.TEXT_CHAR_W = 0.62
function G.MEASURE_TEXT(text, size, width)
	local cw = size * G.TEXT_CHAR_W
	local lines, cur, maxW = 1, 0, 0
	for word in tostring(text):gmatch("%S+") do
		local ww = #word * cw
		local need = (cur == 0) and ww or (cur + cw + ww)
		if cur > 0 and need > width then
			lines = lines + 1
			cur = ww
		else
			cur = need
		end
		if cur > maxW then
			maxW = cur
		end
	end
	return maxW, lines * size, lines
end
TextService.GetTextSize = function(_, text, size, _, bounds)
	local w, h = G.MEASURE_TEXT(text, size, bounds and bounds.X or 1e9)
	return Vector2.new(w, h)
end

local GuiService = getService("GuiService")
GuiService.GetGuiInset = function() return Vector2.new(0, G.GUI_INSET) end
local UserInputService = getService("UserInputService")
UserInputService.InputBegan = newSignal()
UserInputService.InputEnded = newSignal()

local AssetService = getService("AssetService")
-- SpecialMesh 자연 크기 실측 모형: 실제 API 는 메쉬를 내려받아 정점을 제공한다.
-- 여기서는 (1.15, 0.95, 2.85) 바운딩 박스의 8 모서리 정점을 돌려준다.
local MESH_NATURAL = Vector3.new(1.15, 0.95, 2.85)
local function newMockEditableMesh()
	local ids = {}
	local corners = {}
	local i = 0
	for sx = -1, 1, 2 do
		for sy = -1, 1, 2 do
			for sz = -1, 1, 2 do
				i = i + 1
				ids[i] = i
				corners[i] = Vector3.new(sx * MESH_NATURAL.X / 2, sy * MESH_NATURAL.Y / 2, sz * MESH_NATURAL.Z / 2)
			end
		end
	end
	local mesh = {}
	function mesh.GetVertices()
		return ids
	end
	function mesh.GetVertexPosition(_, id)
		return corners[id]
	end
	function mesh.Destroy()
	end
	return mesh
end
AssetService.CreateEditableMeshAsync = function(_, content, options)
	return newMockEditableMesh()
end

local RunService = getService("RunService")
RunService.IsStudio = function()
	return false
end
RunService.IsServer = function()
	return true
end
RunService.IsClient = function()
	return false
end
RunService.Heartbeat = newSignal()

------------------------------------------------------------ UI 레이아웃 측정
-- UDim2/UIListLayout/UIGridLayout 를 실제 화면 좌표로 풀어 준다.
-- (시뮬레이터에서 "겹침"을 좌표로 검사하기 위한 테스트 헬퍼)

local function udimValue(u, size)
	if not u then
		return 0
	end
	return (u.Scale or 0) * size + (u.Offset or 0)
end

local function isGuiObject(inst)
	local d = rawData(inst)
	return d.props.Size ~= nil and d.props.Position ~= nil
end

local function findLayout(parent)
	local d = rawData(parent)
	for _, c in ipairs(d.children) do
		local cd = rawData(c)
		if cd.class == "UIListLayout" or cd.class == "UIGridLayout" then
			return cd.class, cd
		end
	end
	return nil
end

local function orderedChildren(parent)
	local kids = {}
	local idx = 0
	for _, c in ipairs(rawData(parent).children) do
		local cd = rawData(c)
		if cd.class ~= "UIListLayout" and cd.class ~= "UIGridLayout" and cd.class ~= "UIPadding" then
			idx = idx + 1
			table.insert(kids, { inst = c, order = cd.props.LayoutOrder or 0, idx = idx })
		end
	end
	table.sort(kids, function(a, b)
		if a.order == b.order then
			return a.idx < b.idx
		end
		return a.order < b.order
	end)
	return kids
end

local function enumName(v)
	return tostring(v or "")
end

-- 직접 자식 UIScale 의 Scale(없으면 1)
local function ownUiScale(inst)
	for _, c in ipairs(rawData(inst).children) do
		local cd = rawData(c)
		if cd.class == "UIScale" then
			return cd.props.Scale or 1
		end
	end
	return 1
end

-- 특정 GuiObject 의 화면 사각형 {x, y, w, h} 을 계산한다.
-- UIScale 반영: 객체 자신의 UIScale 은 그 객체의 크기를(앵커 기준 고정), 조상의 UIScale 은 자손의 Offset 값을 곱한다.
-- 회전(Rotation)은 반영하지 않는다(검사 쪽에서 중심·크기로 직접 계산).
function G.UI_RECT(inst)
	local chain = {}
	local node = inst
	while node and rawData(node).class ~= "ScreenGui" do
		table.insert(chain, 1, node)
		node = node.Parent
	end
	if not node then
		return nil
	end
	local inset = (rawData(node).props.IgnoreGuiInset == true) and 0 or G.GUI_INSET
	local rect = { x = 0, y = inset, w = G.VIEWPORT_W, h = G.VIEWPORT_H - inset }
	local parentInst = node
	local k = 1 -- 조상 UIScale 누적(자신 제외)
	for _, child in ipairs(chain) do
		local cd = rawData(child)
		local props = cd.props
		local u = ownUiScale(child)
		local function scaled(udim, size)
			if not udim then
				return 0
			end
			return (udim.Scale or 0) * size + (udim.Offset or 0) * k
		end
		local w = scaled(props.Size and props.Size.X, rect.w) * u
		local h = scaled(props.Size and props.Size.Y, rect.h) * u
		local x = rect.x + scaled(props.Position and props.Position.X, rect.w)
		local y = rect.y + scaled(props.Position and props.Position.Y, rect.h)
		local kind, layout = findLayout(parentInst)
		if kind then
			local ld = layout.props
			local pad = 0
			if ld.Padding and ld.Padding.Offset then
				pad = ld.Padding.Offset
			end
			if kind == "UIListLayout" then
				local horizontal = enumName(ld.FillDirection):find("Horizontal") ~= nil
				local offset = 0
				local siblings = orderedChildren(parentInst)
				for i, entry in ipairs(siblings) do
					local ed = rawData(entry.inst)
					local ew = udimValue(ed.props.Size and ed.props.Size.X, rect.w)
					local eh = udimValue(ed.props.Size and ed.props.Size.Y, rect.h)
					if entry.inst == child then
						break
					end
					offset = offset + ((horizontal and ew or eh) + pad)
				end
				if horizontal then
					x = rect.x + offset
					local va = enumName(ld.VerticalAlignment)
					if va:find("Center") then
						y = rect.y + (rect.h - h) / 2
					elseif va:find("Bottom") then
						y = rect.y + rect.h - h
					else
						y = rect.y
					end
				else
					y = rect.y + offset
					local ha = enumName(ld.HorizontalAlignment)
					if ha:find("Center") then
						x = rect.x + (rect.w - w) / 2
					elseif ha:find("Right") then
						x = rect.x + rect.w - w
					else
						x = rect.x
					end
				end
			elseif kind == "UIGridLayout" then
				local cell = ld.CellSize
				local cw = udimValue(cell and cell.X, rect.w)
				local ch = udimValue(cell and cell.Y, rect.h)
				local padX = ld.CellPadding and udimValue(ld.CellPadding.X, rect.w) or 0
				local padY = ld.CellPadding and udimValue(ld.CellPadding.Y, rect.h) or 0
				local index = 1
				for i, entry in ipairs(orderedChildren(parentInst)) do
					if entry.inst == child then
						index = i
						break
					end
				end
				local cols = math.max(1, math.floor((rect.w + padX) / math.max(1, cw + padX)))
				local col = (index - 1) % cols
				local row = math.floor((index - 1) / cols)
				x = rect.x + col * (cw + padX)
				y = rect.y + row * (ch + padY)
				w = cw
				h = ch
			end
		end
		-- AnchorPoint: Roblox 는 위치 기준점을 요소 크기만큼 당긴다. 모형이 이걸 빼먹어
		-- 중앙 정렬 카드(복귀 카드·수확 카드)가 오른쪽으로 밀려 그려지던 뷰어 결함을 고친다.
		local anchor = props.AnchorPoint
		if anchor then
			x = x - (anchor.X or 0) * w
			y = y - (anchor.Y or 0) * h
		end
		rect = { x = x, y = y, w = w, h = h }
		parentInst = child
		k = k * u
	end
	return rect
end

function G.UI_OVERLAP(a, b)
	if not a or not b then
		return false
	end
	local ax2, ay2 = a.x + a.w, a.y + a.h
	local bx2, by2 = b.x + b.w, b.y + b.h
	return a.x < bx2 and b.x < ax2 and a.y < by2 and b.y < ay2
end

function G.UI_INSIDE(inner, outer, margin)
	margin = margin or 0
	if not inner or not outer then
		return false
	end
	return inner.x >= outer.x + margin
		and inner.y >= outer.y + margin
		and inner.x + inner.w <= outer.x + outer.w - margin
		and inner.y + inner.h <= outer.y + outer.h - margin
end

----------------------------------------------------------------- 모듈 로더
G.MODULE_CACHE = {}
G.MODULE_SOURCES = {}

G.require = function(target)
	if type(target) ~= "table" then
		error("require: 잘못된 대상 " .. tostring(target))
	end
	local cached = G.MODULE_CACHE[target]
	if cached ~= nil then
		return cached
	end
	local path = G.MODULE_SOURCES[target]
	if not path then
		error("require: 소스를 찾을 수 없음 " .. tostring(target))
	end
	local fh = assert(io.open(path, "r"))
	local source = fh:read("a")
	fh:close()
	local env = setmetatable({ script = target }, { __index = G })
	local chunk, err = load(source, "@" .. path, "t", env)
	assert(chunk, err)
	local result = chunk()
	G.MODULE_CACHE[target] = result
	return result
end

G.GAME = {
	services = services,
	workspace = workspace,
	ReplicatedStorage = ReplicatedStorage,
	ServerScriptService = ServerScriptService,
	Lighting = Lighting,
	Players = Players,
	step = function(seconds)
		Clock = Clock + (seconds or 0)
		resumeScheduled()
	end,
	clock = function()
		return Clock
	end,
}

G.warn = function(...)
	local parts = {}
	for i = 1, select("#", ...) do
		table.insert(parts, tostring((select(i, ...))))
	end
	print("[warn] " .. table.concat(parts, " "))
end

print("mock roblox ready")
