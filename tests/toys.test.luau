-- lune run tests/toys.test.luau
-- "Auto Boosters" must use exactly the free field boosters that are allowed and ready.
-- A toy that cannot be reached must not be tried again and again.
local fs = require("@lune/fs")
local process = require("@lune/process")
local luau = require("@lune/luau")

local BOOSTERS = { "Field Booster", "Blue Field Booster", "Red Field Booster" }

local source = fs.readFile("src/tasks/main/23.toys.luau")
source = source:gsub("%f[%w_]const function", "local function"):gsub("%f[%w_]const ", "local ")

local warned = 0

local function run(values: { [string]: any }, cooldowns: { [string]: number }, seconds: number?): { [string]: number }
	local used, step = {}, nil
	local now = 1
	local platform = { Position = vector.create(1, 0, 0), IsA = function() return true end }
	local toy = { FindFirstChild = function() return platform end }

	local modules = {
		["@s/core/manager"] = { Add = function(_, fn) step = fn end, Cancel = function() end },
		["@s/state"] = { Task1 = {}, Console = { Warn = function() warned += 1 end }, Root = { Position = vector.create(0, 0, 0) } },
		["@s/core/config"] = { State = values, Values = values, OnChange = function() end, Set = function() end },
		["@s/movement/pathfinding"] = { GetPath = function() return {} end },
		["@s/movement/shops"] = { GummyBearShop = vector.create(9999, 0, 0) },
		["@s/remotes"] = { Cache = function() return {} end },
		["@s/features/toys"] = {
			GetCooldown = function(name) return cooldowns[name] or 0 end,
			DoToy = function(name) used[name] = (used[name] or 0) + 1 return seconds == nil end,
		},
	}
	-- vector has no Magnitude field: use the real type's subtraction through a small wrapper
	local text = source:gsub("%(([%w_%.]+ %- [%w_%.]+)%)%.Magnitude", "vector.magnitude(%1)")
	luau.load(text, {
		debugName = "toys",
		environment = {
			require = function(name) return modules[name] or {} end,
			workspace = { Toys = { FindFirstChild = function() return toy end } },
			vector = vector, math = math, os = { clock = function() return now end },
			next = next, assert = assert,
		},
	})()
	for t = 1, seconds or 1 do
		now = t
		step({}, nil)
	end
	return used
end

local failed = 0
for mask = 0, 7 do
	for _, enabled in { true, false } do
		for _, waiting in { "", table.unpack(BOOSTERS) } do
			local allowed = {}
			for i, name in BOOSTERS do
				allowed[name] = bit32.extract(mask, i - 1) == 1 or nil
			end
			local used = run(
				{ toys_enabled = true, boosters_enabled = enabled, boosters_allowed = allowed },
				{ [waiting] = 60 }
			)
			for _, name in BOOSTERS do
				local want = if enabled and allowed[name] and name ~= waiting then 1 else 0
				if (used[name] or 0) ~= want then
					failed += 1
				end
			end
		end
	end
end

-- one hour of failing: about 7 tries, not 3600, and the first retry comes soon
local tries = run({ toys_enabled = true, dispenser_strawberry = true }, {}, 3600)["Strawberry Dispenser"] or 0
if tries < 3 or tries > 10 then
	print(`toys: an unreachable toy was tried {tries} times in one hour`)
	failed += 1
end

if warned ~= tries then
	print(`toys: {tries} failed trips but {warned} warnings`)
	failed += 1
end

-- a field booster is worth the walk: never more than 4 minutes between tries
local booster_tries = run(
	{ toys_enabled = true, boosters_enabled = true, boosters_allowed = { ["Blue Field Booster"] = true } },
	{},
	3600
)["Blue Field Booster"] or 0
if booster_tries < 14 or booster_tries > 20 then
	print(`toys: an unreachable booster was tried {booster_tries} times in one hour`)
	failed += 1
end

-- a trip whose first walk is cut short must find a new way instead of giving up
local feature = fs.readFile("src/features/toys.luau")
feature = feature:gsub("%f[%w_]const function", "local function"):gsub("%f[%w_]const ", "local ")
local function trip(walk: boolean, reach: boolean, cancelled: boolean): (boolean, number)
	local reaches = 0
	local modules = {
		["@s/state"] = { Bees = 50, Context = { Cancelled = cancelled }, Console = { Status = function() end } },
		["@s/movement"] = { Move = function() return walk end },
		["@s/features/reach"] = function()
			reaches += 1
			return reach
		end,
		["@s/listeners/state"] = { Items = {} },
		["@s/services"] = { RunService = {} },
		["@s/remotes"] = { Cache = function() return { ToyTimes = { Toy = 0 } } end },
		["@s/core/config"] = { State = {} },
		["@s/tasks"] = {},
	}
	local Toys = luau.load(feature, {
		debugName = "toys feature",
		environment = {
			require = function(name) return modules[name] or {} end,
			workspace = { GetServerTimeNow = function() return 1 end },
			math = math, os = os, table = table, assert = assert,
		},
	})()
	local cooldown = { Value = 100, IsA = function() return true end }
	local toy = { Position = 0, Instance = { FindFirstChild = function() return cooldown end } }
	return Toys.DoToy("Toy", toy, nil), reaches
end
for _, case in { { true, false, false, true, 0 }, { false, true, false, true, 1 }, { false, false, false, false, 1 }, { false, true, true, false, 0 } } do
	local ok, reaches = trip(case[1], case[2], case[3])
	if ok ~= case[4] or reaches ~= case[5] then
		print(`toys: trip walk={case[1]} reach={case[2]} cancelled={case[3]} gave {ok} after {reaches} new routes`)
		failed += 1
	end
end

print(if failed == 0 then "toys: ok" else `toys: {failed} wrong`)
process.exit(if failed == 0 then 0 else 1)
