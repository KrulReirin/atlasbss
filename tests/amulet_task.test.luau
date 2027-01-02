-- lune run tests/amulet_task.test.luau
-- A main task that returns false ends the round, so nothing below it runs. This one must always let the round go on.
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local source = fs.readFile("src/tasks/main/amulet.luau")
source = source:gsub("%f[%w_]const function", "local function"):gsub("%f[%w_]const ", "local ")

local run
local answered = 0
local config = { amulet_snail = false, amulet_snail_old = false }
local modules = {
	["@s/core/manager"] = { Add = function(_, fn) run = fn end, EnabledTasks = {} },
	["@s/core/config"] = { State = config },
	["@s/features/amulets"] = function(group)
		assert(group == "Shell")
		answered += 1
		return true
	end,
}
local now = 100
luau.load(source, {
	debugName = "amulet",
	environment = { require = function(name) return assert(modules[name], name) end, os = { clock = function() return now end } },
})()

assert(run() == true and answered == 0, "off")
config.amulet_snail = true
now = 200
assert(run() == true and answered == 1, "on")
assert(run() == true and answered == 1, "waits between two looks")
print("amulet task: all passed")
