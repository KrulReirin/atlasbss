-- lune run tests/visits.test.luau
-- Mob visits and looting: a death or a cancel ends the visit, whenever it arrives.
local fs = require("@lune/fs")
local process = require("@lune/process")
local luau = require("@lune/luau")

type Case = { event: string, at: number, during: "farm" | "wait" }

local mobs_core = fs.readFile("src/features/mobs_core.luau")
mobs_core = mobs_core:gsub("%f[%w_]const function", "local function"):gsub("%f[%w_]const ", "local ")
local MobsCore = luau.load(mobs_core, { debugName = "mobs_core" })()
local Outings, Settled = MobsCore.Outings, MobsCore.Settled

-- Runs one visit in a world where nothing ever dies and one token always lies in the field.
local function run(path: string, case: Case)
	local source = fs.readFile(path)
	source = source:gsub("%f[%w_]const function", "local function"):gsub("%f[%w_]const ", "local ")

	local clock, step, fired = 1000, nil, false
	local context: any = {}
	local config: any = { autofarm = true, ladybug = true, mobs_every = 0 }
	local state: any
	state = {
		Active = true, Context = context, Humanoid = { Health = 100 }, Root = { Position = 0 }, Task1 = nil,
		Console = { Status = function() end, Warn = function() end, Log = function() end, Error = function() end },
	}
	local contexts = {}
	local function fire(during: string)
		if fired or during ~= case.during or clock - 1000 < case.at then
			return
		end
		fired = true
		if case.event == "die" then
			state.Humanoid = { Health = 0 }
			context.Cancelled = true
		elseif case.event == "cancel" then
			context.Cancelled = true
		elseif case.event == "off" then
			-- the switch cancels the running tasks too
			config.autofarm = false
			context.Cancelled = true
		end
	end
	local asked = {}
	local modules = {
		["@s/state"] = state,
		["@s/core/config"] = { State = config, OnChange = function() end, Subscribe = function() end },
		["@s/core/manager"] = { Add = function(_, fn) step = fn end, Cancel = function() end },
		["@s/services"] = {
			LocalPlayer = {
				Name = "me",
				CharacterAdded = { Wait = function()
					clock += 5
					state.Humanoid = { Health = 100 }
				end },
			},
			RunService = { Heartbeat = { Wait = function()
				clock += 0.1
				fire("wait")
				return 0.1
			end } },
		},
		["@s/listeners/state"] = { Items = { Mob = {}, Field = { Field = { Sticker = {}, ItemToken = { [1] = true } } } } },
		["@s/movement/field"] = { Set = function() end, Find = function() return nil end, FieldNames = {} },
		["@s/tasks"] = { Farm = function(with)
			table.clear(context)
			table.insert(contexts, with)
			if not config.autofarm then
				return false
			end
			clock += 0.1
			fire("farm")
			return true
		end },
		["@s/remotes"] = { IsMobReady = function() return true end },
		["@s/features/loot"] = function() return true end,
		["@s/features/keep_away"] = function() return true end,
		["@s/features/mobs_core"] = { Outings = Outings, Settled = Settled, Next = function(_, _, _, blocked)
			table.insert(asked, blocked)
			return if blocked.A then nil else { Field = "Field", Spawners = { "A" } }
		end, WantedMobs = function() return {} end },
		["@s/features/quests_core"] = { WantedMobs = function() return {} end },
	}
	local loaded = luau.load(source, {
		debugName = path,
		environment = {
			require = function(name) return modules[name] or {} end,
			os = { clock = function() return clock end }, task = { wait = function(s) clock += s end },
			table = table, assert = assert, next = next, workspace = {},
		},
	})()
	local begin = clock
	if step then
		step(context)
	else
		loaded("Field", 3, 20)
	end
	return {
		seconds = clock - begin,
		contexts = contexts,
		again_after = function(seconds: number): boolean
			clock += seconds
			local before = #contexts
			table.clear(context)
			fired = true
			step(context)
			return #contexts > before
		end,
	}
end

local MOBS, LOOT = "src/tasks/main/mobs.luau", "src/features/loot.luau"
for _, path in { MOBS, LOOT } do
	for _, event in { "die", "cancel", "off" } do
		for _, during in { "farm", "wait" } do
			for _, at in { 0, 1, 4 } do
				local result = run(path, { event = event, at = at, during = during } :: any)
				assert(result.seconds < at + 7, `{path}: {event} during {during} at {at} s ended after {result.seconds} s`)
				for _, with in result.contexts do
					assert(with.SkipSprinklers or with.NoFarm, `{path}: no sprinklers for a short visit`)
				end
			end
		end
	end
end

for _, during in { "farm", "wait" } do
	local result = run(MOBS, { event = "die", at = 2, during = during } :: any)
	assert(not result.again_after(600), `died during {during}: walked straight back`)
	assert(result.again_after(400), "tries again after a while")
end

print("visits: all passed")
process.exit(0)
