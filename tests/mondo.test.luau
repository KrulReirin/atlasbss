-- lune run tests/mondo.test.luau
-- Mondo is fought when due, never forever: too weak accounts give up on it, and the next Mondo starts fresh.
local fs = require("@lune/fs")
local process = require("@lune/process")
local luau = require("@lune/luau")

local function plain(path)
	local source = fs.readFile(path)
	return (source:gsub("%f[%w_]const function", "local function"):gsub("%f[%w_]const ", "local "))
end

local function setup(config, bees)
	config.mondo = true
	local world: any = { now = 0, farms = 0, loots = 0, on_farm = function() end }
	local state: any = { Context = {}, Humanoid = { Health = 100 }, Bees = bees,
		Console = { Status = function() end, Warn = function() end, Log = function() end } }
	local items: any = {}
	local modules: any = {
		["@s/core/manager"] = { Add = function(_, fn) world.task = fn end, Cancel = function() end },
		["@s/core/config"] = { State = config, OnChange = function() end },
		["@s/state"] = state,
		["@s/services"] = { RunService = { Heartbeat = { Wait = function() world.now += 1 return 1 end } },
			LocalPlayer = { CharacterAdded = { Wait = function() state.Humanoid.Health = 100 end } } },
		["@s/listeners/state"] = { Items = items },
		["@s/movement/field"] = { Set = function() end },
		["@s/tasks"] = { Farm = function() world.farms += 1 world.on_farm() end },
		["@s/features/loot"] = function() world.loots += 1 end,
	}
	modules["@s/movement/field"].Set = function() end
	modules["@s/features/boosts"] = { HoldField = function() return "Blue Flower Field" end }
	local tasks = {}
	modules["@s/core/manager"].Add = function(name, fn) tasks[name] = fn end
	modules["@s/core/manager"].EnabledTasks = {}
	local function load(path)
		return luau.load(plain(path), { debugName = path, environment = {
			require = function(name) return assert(modules[name], name) end,
			os = { clock = function() return world.now end },
			task = { wait = function() end },
		} })()
	end
	modules["@s/features/mondo"] = load("src/features/mondo.luau")
	load("src/tasks/main/19.mondo.luau")
	load("src/tasks/main/3.boostfirst.luau")
	world.task = tasks.mondo
	world.boost = tasks.boostfirst
	return world, state, items
end

local failed = 0
local function test(name, fn)
	local ok, err = pcall(fn)
	failed += if ok then 0 else 1
	print(if ok then "ok  " else "FAIL", name, if ok then "" else err)
end

test("kills and loots", function()
	local world, _, items = setup({ mondo_time = 15, mondo_loot = true }, 50)
	local mondo: any = { Parent = true }
	items.Mondo = mondo
	world.on_farm = function() if world.farms == 20 then mondo.Parent = nil end end
	assert(world.task({}) == false and world.farms == 20 and world.loots == 1)
	assert(world.task({}) == true, "a dead Mondo is still a target")
end)

test("a boosted field waits for Mondo", function()
	local world, _, items = setup({ mondo_time = 15 }, 50)
	assert(world.boost({}) == "farm", "no boosted field without Mondo")
	items.Mondo = { Parent = true }
	assert(world.boost({}) == true, "the boosted field keeps us from Mondo")
	local off, _, others = setup({ mondo_time = 15 }, 24)
	others.Mondo = { Parent = true }
	assert(off.boost({}) == "farm", "waits for a Mondo that we do not fight")
end)

test("waits until the chosen time and needs 25 bees", function()
	local world, _, items = setup({ mondo_time = 5 }, 50)
	local mondo: any = { Parent = true }
	items.Mondo = mondo
	assert(world.task({}) == true and world.farms == 0, "too early")
	world.now = 10 * 60
	world.on_farm = function() mondo.Parent = nil end
	assert(world.task({}) == false and world.farms == 1, "not on time")
	local weak, _, others = setup({ mondo_time = 15 }, 24)
	others.Mondo = { Parent = true }
	assert(weak.task({}) == true and weak.farms == 0, "went with 24 bees")
end)

test("gives up after three deaths, fights the next one again", function()
	local world, state, items = setup({ mondo_time = 15 }, 50)
	items.Mondo = { Parent = true }
	world.on_farm = function() state.Humanoid.Health = 0 end
	for _ = 1, 20 do world.task({}) end
	assert(world.farms == 3, `{world.farms} fights`)
	items.Mondo = { Parent = true }
	for _ = 1, 20 do world.task({}) end
	assert(world.farms == 6, "the next Mondo was skipped")
end)

test("a cancel leaves the fight", function()
	local world, state, items = setup({ mondo_time = 15 }, 50)
	items.Mondo = { Parent = true }
	world.on_farm = function() state.Context.Cancelled = true end
	assert(world.task({}) == false and world.farms == 1)
end)

print(if failed == 0 then "all passed" else `{failed} failed`)
process.exit(if failed == 0 then 0 else 1)
