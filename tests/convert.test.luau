-- lune run tests/convert.test.luau
-- During a field boost only the bag is converted; the hive balloon waits until the boost is over.
local fs = require("@lune/fs")
local process = require("@lune/process")
local luau = require("@lune/luau")

local source = fs.readFile("src/tasks/farm/1.convert.luau")
source = source:gsub("%f[%w_]const function", "local function"):gsub("%f[%w_]const ", "local ")
-- positions do not matter here: the player already stands at the hive
source = source:gsub("%(root%.Position %- Shops%.MasterRoomShop%)%.Magnitude", "999")

-- Seconds at the hive with a bag of 50 s and a balloon of 120 s.
local function run(boosted: boolean): (number, number, number)
	local clock, step = 0, nil
	local pollen, balloon = { Value = 1000 }, 120
	local phase = { Value = "Idle" }
	local function second(dt: number)
		clock += dt
		assert(clock < 1000, "never left the hive")
		if phase.Value == "Idle" then
			return
		elseif pollen.Value > 0 then
			pollen.Value = math.max(0, pollen.Value - 20 * dt)
		else
			balloon = math.max(0, balloon - dt)
			if balloon == 0 then
				phase.Value = "Idle"
			end
		end
	end
	local services = {
		LocalPlayer = {
			CoreStats = { Pollen = pollen, Capacity = { Value = 1000 } },
			SpawnPos = { Value = { Position = 0 } },
			Honeycomb = { Value = { Phase = phase, Platform = { Value = {} } } },
		},
		RunService = { Heartbeat = { Wait = function() second(0.1) return 0.1 end } },
		WaitWhile = function(check, limit)
			local left = limit or 1000
			while left > 0 and check() do
				second(0.1)
				left -= 0.1
			end
			return left > 0
		end,
	}
	local modules = {
		["@s/core/manager"] = { Add = function(_, fn) step = fn end, EnabledTasks = {} },
		["@s/core/config"] = { State = {
			convert_honey = true, convert_honey_at = 95, convert_balloon = true, convert_balloon_bag = true, convert_balloon_at = 45,
			convert_after_boost = true,
		} },
		["@s/remotes"] = {
			Cache = function() return { HiveBalloon = balloon > 0 and {} or nil, PlayerActiveTimes = {}, Eggs = {} } end,
			GetBuffInfo = function(name) return if name == "Balloon Blessing" then clock + 1000 - 600 else nil end,
			Button = function() phase.Value = "Making Honey" end,
		},
		-- the trip starts in the field
		["@s/movement/field"] = { Find = function() return if clock == 0 then "Field" else nil end },
		["@s/features/boosts"] = {
			BagWatch = function() return function() return true end end,
			DelayConvert = function() return boosted end,
		},
		["@s/movement"] = { Move = function() return true end },
		["@s/state"] = { Context = {}, Root = {}, Character = {}, Console = { Status = function() end, Error = function() end } },
		["@s/services"] = services,
	}
	luau.load(source, {
		debugName = "convert",
		environment = {
			require = function(name) return modules[name] or {} end,
			workspace = { GetServerTimeNow = function() return clock + 1000 end },
			os = { clock = function() return clock end }, math = math, assert = assert, task = { wait = second },
		},
	})()
	step({}, nil)
	return clock, pollen.Value, balloon
end

local short, short_bag, short_balloon = run(true)
local full, full_bag, full_balloon = run(false)
assert(short_bag == 0 and full_bag == 0, "the bag is always emptied")
assert(short < 60 and short_balloon > 100, `boosted: stayed {short} s, balloon left {short_balloon}`)
assert(full > 165 and full_balloon == 0, `not boosted: stayed {full} s, balloon left {full_balloon}`)
print("convert: all passed")
process.exit(0)
