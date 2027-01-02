-- lune run tests/snowbear.test.luau
-- The switch was in the menu, but nothing summoned or fought the Snowbear.
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local toys = fs.readFile("src/tasks/main/toys.luau")
assert(toys:find("Snowbear = \"snowbear\"", 1, true), "the switch summons it")
assert(fs.readFile("src/features/toys.luau"):find("FightSnowbear()", 1, true), "and we fight it")

local source = fs.readFile("src/features/snowbear.luau")
source = source:gsub("%f[%w_]const function", "local function"):gsub("%f[%w_]const ", "local ")

local function run(comes: boolean, dies_after: number?, loot_passes: number)
	local now, farmed, looted, field = 0, 0, 0, nil
	local bucket = { ItemToken = {}, Sticker = {} }
	local root = { Position = { X = 10, Y = 5, Z = 20 }, IsA = function() return true end }
	local bear = { Name = "Snowbear (Lvl 1)", Parent = true, FindFirstChild = function() return root end }
	local items = { Snowbear = {}, Field = { ["Spider Field"] = bucket } }
	local origin
	local modules = {
		["@s/types"] = {},
		["@s/state"] = { Context = {}, FieldPosition = { Y = 3 }, Console = { Status = function() end, Log = function() end } },
		["@s/listeners/state"] = { Items = items },
		["@s/services"] = {
			RunService = { Heartbeat = { Wait = function() now += 1 end } },
			WaitWhile = function(fn, seconds)
				if comes then items.Snowbear[bear] = true end
				if fn() then now += seconds end
			end,
		},
		["@s/movement/field"] = { Set = function(name) field = name end },
		["@s/tasks"] = { Farm = function(context)
			if context.NoFarm then
				looted += 1
				if looted >= loot_passes then bucket.ItemToken = {} end
				return
			end
			farmed += 1
			origin = context.Origin
			if farmed == dies_after then
				bear.Parent = nil
				bucket.ItemToken = { [1] = true }
			end
		end },
	}
	local fight = luau.load(source, { debugName = "snowbear", environment = {
		require = function(name) return assert(modules[name], name) end,
		os = { clock = function() return now end },
		Vector3 = { new = function(x, y, z) return { X = x, Y = y, Z = z } end },
	} })()
	return fight(), farmed, looted, field, origin
end

local ok, farmed, looted, field, origin = run(true, 5, 4)
assert(ok and farmed == 5 and field == "Spider Field" and origin.X == 10 and origin.Y == 3)
assert(looted >= 4 and looted < 10, "stays for the loot, not longer")
assert(run(false, nil, 0) == false, "did not come")
ok, farmed = run(true, nil, 0)
assert(ok and farmed == 75, "one that will not die does not hold us")
print("snowbear: all passed")
