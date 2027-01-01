-- lune run tests/routes.test.luau
-- A route with cannons must never take longer than the best walking route.
local fs = require("@lune/fs")
local process = require("@lune/process")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local DIR = "src/movement/pathfinding/"
local function load(path: string)
	local source = fs.readFile(DIR .. path)
	source = source:gsub("%f[%w_]const function", "local function"):gsub("%f[%w_]const ", "local ")
	local env = { Vector3 = roblox.Vector3, vector = vector, _G = {}, next = next, math = math, table = table }
	env.require = function()
		return {}
	end
	return luau.load(source, { debugName = path, environment = env })()
end

local Waypoints = load("mesh_data/waypoints.luau")
local Walking = load("mesh_data/connections.luau")
local Cannons = load("mesh_data/cannonlinks.luau")
local Search = load("search.luau")
local ShortcutCost = load("shortcut_cost.luau")

local SPEED, RED_CANNON = 29, 2798
local function cost(label: string, distance: number): number
	return ShortcutCost(label, distance, SPEED)
end

local Linked = {}
for from, edges in Walking do
	Linked[from] = table.clone(edges)
end
for from, edges in Cannons do
	for to, label in edges do
		Linked[from][to] = label
	end
end

local ids = {}
for id, position in Waypoints do
	ids[tostring(position)] = id
end

local function length(path, from: number): (number, number)
	local total, shots, last = 0, 0, from
	for _, point in path do
		local id = ids[tostring(point.Position)] or last
		local distance = (point.Position - Waypoints[last]).Magnitude
		local links = Cannons[last]
		if links and links[id] and links[id] == point.Label then
			total += cost(point.Label, distance)
			shots += 1
		else
			total += distance
		end
		last = id
	end
	return total, shots
end

-- Portals go one way: a link starts where the portal is entered and ends where it lets out.
local Vector3 = roblox.Vector3
local PORTALS = {
	BluePortal = { Enter = Vector3.new(325, 1, 112), Leave = Vector3.new(-282, 38, 380) },
	RedPortal = { Enter = Vector3.new(-357, 17, 187), Leave = Vector3.new(315, 141, 20) },
}
local portals = 0
for from, links in Cannons do
	for to, label in links do
		local portal = PORTALS[label]
		if portal then
			portals += 1
			assert((Waypoints[from] - portal.Enter).Magnitude < 12, `{label} cannot be entered at {Waypoints[from]}`)
			assert((Waypoints[to] - portal.Leave).Magnitude < 25, `{label} does not let out at {Waypoints[to]}`)
		end
	end
end
assert(portals == 2, `{portals} portal links`)

local places = { [2800] = true }
for to in Cannons[RED_CANNON] do
	places[to] = true
end

local pairs_checked, slower, with_shots = 0, 0, 0
for from in places do
	for to in places do
		if from ~= to then
			local a, b = Waypoints[from], Waypoints[to]
			local walk = Search(Waypoints, Walking, from, to, a, b)
			local fast = Search(Waypoints, Linked, from, to, a, b, Cannons, cost)
			assert(fast, `no route {from} -> {to}`)
			if not walk then
				continue -- only a cannon reaches it
			end
			local walk_length = length(walk, from)
			local fast_length, shots = length(fast, from)
			pairs_checked += 1
			with_shots += if shots > 0 then 1 else 0
			slower += if fast_length > walk_length + 0.01 then 1 else 0
		end
	end
end

print(`{pairs_checked} routes, {with_shots} use a shortcut, {slower} slower than walking`)
if slower > 0 or with_shots == 0 or pairs_checked < 400 then
	process.exit(1)
end
