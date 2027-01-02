-- lune run tests/set_field.test.luau
-- With "Train Stump Snail" on: go to its field while it lives, and stay a while after the kill for the loot.
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local source = fs.readFile("src/tasks/main/set_field.luau")
source = source:gsub("%f[%w_]const function", "local function"):gsub("%f[%w_]const ", "local ")

local run
local now, alive, boosted = 100, false, nil
local config = { field = "Pine Tree Forest", snail = true }
local state = { Console = { Log = function() end, Status = function() end }, Notify = function() return function() end end }
local modules = {
	["@s/core/manager"] = { Add = function(_, fn) run = fn end, EnabledTasks = {} },
	["@s/state"] = state,
	["@s/core/config"] = { State = config },
	["@s/features/boosts"] = { FarmField = function() return boosted end },
	["@s/movement/field"] = { Set = function(name) state.FieldName = name end },
	["@s/remotes"] = { IsMobReady = function(mob) return mob == "StumpSnail" and alive end },
}
luau.load(source, { debugName = "set_field", environment = {
	require = function(name) return assert(modules[name], name) end,
	os = { clock = function() return now end },
} })()

local function field(): string
	assert(run() == "farm")
	return state.FieldName
end
assert(field() == "Pine Tree Forest", "no loot wait without a kill")
alive, boosted = true, "Coconut Field"
assert(field() == "Stump Field", "the snail comes first")
alive, now = false, now + 1
assert(field() == "Stump Field", "stays for the loot")
now += 15
assert(field() == "Stump Field")
now += 30
assert(field() == "Coconut Field", "then goes on")
boosted = nil
assert(field() == "Pine Tree Forest")
config.snail, alive = false, true
assert(field() == "Pine Tree Forest")
config.field = "Stump Field"
assert(field() == "Pine Tree Forest", "not trained: keep away")
print("set_field: all passed")
