-- lune run tests/home.test.luau
-- Session honey counts what was made; buying something never lowers it.
local fs = require("@lune/fs")
local process = require("@lune/process")
local luau = require("@lune/luau")

local source = fs.readFile(process.args[1] or "src/startup/1.home.luau")
source = source:gsub("%f[%w_]const function", "local function"):gsub("%f[%w_]const ", "local ")

local clock, step, honey, shown, reset = 0, 0, { Value = 1000 }, {}, nil
local CHANGES = { 0, 100, 50, -900, 200, 0 } -- 350 made, 900 spent
local loop
local Session: any = { State = { Start = 0, Honey = 0 } }
function Session.Reset()
	Session.State.Start, Session.State.Honey = clock, 0
end
local modules = {
	["@s/services"] = { LocalPlayer = { CoreStats = { Honey = honey } } },
	["@s/core/tasks"] = { Add = function(_, fn) loop = coroutine.create(fn) end },
	["@s/core/config"] = {
		GetUpdateEvent = function(id) return function(text) shown[id] = text end end,
		OnChange = function(_, fn) reset = fn end,
	},
	["@s/features/session"] = Session,
	["@s/utils/format"] = { FormatNum = tostring, FormatTime = tostring },
}
luau.load(source, {
	debugName = "home",
	environment = {
		require = function(name) return modules[name] end,
		workspace = { ServerTime = { Value = 0 } },
		os = { clock = function() return clock end },
		task = { wait = function() coroutine.yield() end },
		math = math, table = table,
	},
})()
for _, change in CHANGES do
	honey.Value += change
	clock += 1
	assert(coroutine.resume(loop))
end
assert(shown.session_honey == "Session Honey: 350", shown.session_honey)
reset()
honey.Value += 7
clock += 1
assert(coroutine.resume(loop))
assert(shown.session_honey == "Session Honey: 7", shown.session_honey)
print("home: all passed")
process.exit(0)
