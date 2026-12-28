-- lune run tests/taskerror.test.luau
-- A task that fails must never end the farm loop, also when it left the thread with a lower identity
-- or when the error cannot be shown.
local fs = require("@lune/fs")
local process = require("@lune/process")
local luau = require("@lune/luau")

local function run(case: { lowers: boolean, notify_fails: boolean })
	local source = fs.readFile("src/tasks/init.luau")
	source = source:gsub("%f[%w_]const function", "local function"):gsub("%f[%w_]const ", "local ")

	local identity, ticks, farmed, shown = 8, 0, 0, 0
	local state: any = { Active = true, Context = {}, Humanoid = { Health = 100 } }
	state.Notify = function()
		assert(identity == 8, "The current thread cannot access 'Instance'")
		assert(not case.notify_fails, "no interface")
		shown += 1
	end

	local STOP = {}
	local loop
	local modules = {
		["@s/types"] = {},
		["@s/state"] = state,
		["@s/core/config"] = { State = { autofarm = true } },
		["@s/core/manager"] = {
			EnabledTasks = { broken = true, farm = true },
			Queue = {
				{ Name = "broken", Priority = 1, FN = function()
					if case.lowers then
						identity = 2
					end
					error("broken task")
				end },
			},
			Fallback = {},
			Priorities = {},
		},
		["@s/remotes"] = { IsPlayerFrozen = function() return false end },
		["@s/core/tasks"] = { Add = function(_, fn) loop = fn end },
		["@s/core/stall"] = { Blocked = function() return false end },
		["@s/services"] = {
			LocalPlayer = {},
			RunService = { Heartbeat = { Wait = function()
				ticks += 1
				farmed += 1
				if ticks > 5 then
					error(STOP)
				end
				return 0.1
			end } },
		},
	}

	local clock = 0
	luau.load(source, {
		debugName = "tasks",
		environment = {
			require = function(name) return assert(modules[name], name) end,
			os = { clock = function() clock += 2 return clock end },
			getthreadidentity = function() return identity end,
			setthreadidentity = function(level) identity = level end,
			warn = function() end,
		},
	})().Start()

	local _, err = pcall(loop)
	return err == STOP and ticks == 6, shown, err
end

local failed = 0
for _, lowers in { false, true } do
	for _, notify_fails in { false, true } do
		local alive, shown, err = run({ lowers = lowers, notify_fails = notify_fails })
		local ok = alive and (notify_fails or shown == 5)
		failed += if ok then 0 else 1
		print(if ok then "ok  " else "FAIL", `lowers={lowers} notify_fails={notify_fails} shown={shown}`, if alive then "" else tostring(err))
	end
end
print(if failed == 0 then "all passed" else `{failed} failed`)
process.exit(if failed == 0 then 0 else 1)
