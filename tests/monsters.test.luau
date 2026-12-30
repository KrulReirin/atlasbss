-- lune run tests/monsters.test.luau
-- A boss gets its target a moment after it appears; it must still be found, and forgotten when it is gone.
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local source = fs.readFile("src/listeners/events/monsters.luau")
source = source:gsub("%f[%w_]const function", "local function"):gsub("%f[%w_]const ", "local ")

local player = { Name = "me" }
local items = { Mob = {}, StickBug = {}, Snowbear = {}, WindyMob = {}, Commando = {}, Aphid = {} }
local character = { Name = "me" } --the game puts the character in Target
local added, removed

local modules = {
	["@s/core/config"] = { State = {} },
	["@s/listeners/state"] = { Items = items },
	["@s/state"] = { Active = true, Context = {} },
	["@s/core/manager"] = { EnabledTasks = {}, Cancel = function() end, CancelTask1 = function() end, CancelTask2 = function() end },
	["@s/services"] = { LocalPlayer = player },
	["@s/core/listeners"] = { Add = function() end, Get = function() return true end },
	["@s/movement/field"] = { Find = function() end },
}
local function signal(set)
	return { Connect = function(_, fn) set(fn) end }
end

luau.load(source, {
	debugName = "monsters",
	environment = {
		require = function(name) return modules[name] or {} end,
		task = { spawn = function(fn, ...) fn(...) end },
		string = string, tonumber = tonumber, next = next, pairs = pairs,
		workspace = { Monsters = {
			ChildAdded = signal(function(fn) added = fn end),
			ChildRemoved = signal(function(fn) removed = fn end),
			GetChildren = function() return {} end,
		} },
	},
})()

local function boss(name: string, value: any)
	local changed
	local target = { IsA = function() return true end, Value = value, Changed = signal(function(fn) changed = fn end) }
	local model = { Name = name, Parent = true, IsA = function() return true end, WaitForChild = function() return target end }
	return model, function(new)
		target.Value = new
		if changed then changed(new) end
	end
end

local model, set = boss("King Beetle (Lvl 7)", nil)
added(model)
assert(items.KingBeetle == nil)
set({ Name = "someone else" })
assert(items.KingBeetle == nil, "not our boss")
set(character)
assert(items.KingBeetle == model, "the boss turned to us after it appeared")
removed(model)
assert(items.KingBeetle == nil)

local ready = boss("Tunnel Bear (Lvl 9)", character)
added(ready)
assert(items.TunnelBear == ready)
print("monsters: all passed")
