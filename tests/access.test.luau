-- lune run tests/access.test.luau
-- A route must never go through a closed gate or use a cannon the player has not unlocked.
local fs = require("@lune/fs")
local process = require("@lune/process")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local DIR = "src/movement/pathfinding/"
local function load(path: string)
	local source = fs.readFile(DIR .. path)
	source = source:gsub("%f[%w_]const function", "local function"):gsub("%f[%w_]const ", "local ")
	local env = { Vector3 = Vector3, vector = vector, _G = {}, next = next, math = math, table = table }
	env.require = function() return {} end
	return luau.load(source, { debugName = path, environment = env })()
end

local Waypoints = load("mesh_data/waypoints.luau")
local Walking = load("mesh_data/connections.luau")
local Cannons = load("mesh_data/cannonlinks.luau")
local Search = load("search.luau")
local Core = load("access_core.luau")

-- doors read from the live game, 2026-12-28: bees needed, position, turn (cos, sin), size
local DOORS = {
	{ 5, Vector3.new(-4.5, 32.3, 58.1), 1, 0, Vector3.new(40.7, 30.5, 6) },
	{ 10, Vector3.new(229.3, 80.3, -70.9), 1, 0, Vector3.new(40.7, 30.5, 3.9) },
	{ 15, Vector3.new(-240.5, 77.3, -68.3), 1, 0, Vector3.new(40.7, 30.5, 3.9) },
	{ 20, Vector3.new(56, 39.7, 446.6), -0.8749, -0.4843, Vector3.new(32.4, 24.3, 3.1) },
	{ 25, Vector3.new(97.5, 188.3, -96.9), 1, 0, Vector3.new(40.7, 30.5, 3.9) },
	{ 30, Vector3.new(38.4, 204.1, -256.1), 1, 0, Vector3.new(79.1, 79.3, 3.9) },
	{ 35, Vector3.new(-379.4, 61.4, 393.9), -0.5334, 0.8459, Vector3.new(40.7, 30.5, 6) },
}
local PLACES = {
	["Black Bear"] = { Vector3.new(-256, 2, 297), 0 },
	["Mother Bear"] = { Vector3.new(-179, 2, 87), 0 },
	["Panda Bear"] = { Vector3.new(104, 32, 48), 5 },
	["Science Bear"] = { Vector3.new(269, 99, 20), 10 },
	["Mountaintop"] = { Vector3.new(-19, 177, -160), 25 },
	["Onett"] = { Vector3.new(-9, 229, -521), 30 },
	["Spirit Bear"] = { Vector3.new(-366, 95, 479), 35 },
}
local HIVE = Vector3.new(-5, 5, 330)

local function nearest(point)
	local best, distance = nil, math.huge
	for id, position in Waypoints do
		local d = (position - point).Magnitude
		if d < distance then best, distance = id, d end
	end
	return best
end

local crossing = {}
for i, door in DOORS do
	local at, cos, sin = door[2], door[3], door[4]
	local frame = CFrame.new(at.X, at.Y, at.Z, cos, 0, sin, 0, 1, 0, -sin, 0, cos)
	crossing[i] = Core.DoorEdges(Waypoints, Walking, Cannons, frame, door[5])
	print(`{door[1]} bee gate: {#crossing[i]} edges`)
end

local failed = 0
local function check(ok: boolean, message: string)
	if not ok then failed += 1 print("WRONG", message) end
end

for bees = 0, 35, 5 do
	local blocked, links = {}, {}
	for i, door in DOORS do
		if bees < door[1] then
			check(#crossing[i] > 0, `{door[1]} bee gate blocks nothing`)
			for _, edge in crossing[i] do
				blocked[edge.From] = blocked[edge.From] or {}
				blocked[edge.From][edge.To] = true
			end
		end
	end
	for name, place in PLACES do
		local from, to = nearest(HIVE), nearest(place[1])
		local path = Search(Waypoints, Walking, from, to, HIVE, place[1], nil, nil, { Edges = blocked })
		check((path ~= nil) == (bees >= place[2]), `{name} with {bees} bees: {if path then "reachable" else "not reachable"}`)
	end
end

assert(Core.CanUseJumpLinks(77, 192.5) and Core.CanUseJumpLinks(75, 192.5) and not Core.CanUseJumpLinks(55, 192.5))
assert(Core.ToyFor("Pine Tree Forest") == "Red Cannon" and Core.ToyFor("Slingshot") == "Slingshot")
print(if failed == 0 then "access: ok" else `access: {failed} wrong`)
process.exit(if failed == 0 then 0 else 1)
