-- lune run tests/compat.test.luau
local fs = require("@lune/fs")
local process = require("@lune/process")
local luau = require("@lune/luau")

local source = fs.readFile("src/compat/buffs_core.luau")
source = source:gsub("%f[%w_]const function", "local function"):gsub("%f[%w_]const ", "local ")
local Core = luau.load(source, { debugName = "buffs_core" })()

local failed = 0
local function test(name, fn)
	local ok, err = pcall(fn)
	failed += if ok then 0 else 1
	print(if ok then "ok  " else "FAIL", name, if ok then "" else err)
end

test("only running buffs are listed, whatever the order", function()
	math.randomseed(1)
	for _ = 1, 500 do
		local mods, expected, now = {}, {}, 1000
		for i = 1, 20 do
			local start, dur, removed = 1000 - math.random(0, 60), math.random(1, 60), math.random() < 0.2
			mods[i] = { Src = "B" .. i, Start = start, Dur = dur, Combo = i, Removed = removed }
			if not removed and start + dur > now then expected["B" .. i] = i end
		end
		for i = 20, 2, -1 do
			local j = math.random(1, i)
			mods[i], mods[j] = mods[j], mods[i]
		end
		local timed, permanent = Core.Tiles({ Stat = { _ = { Mods = mods } } }, now)
		for name, combo in expected do assert(timed[name] and timed[name].Combo == combo, name) end
		for name in timed do assert(expected[name], name .. " is over") end
		assert(next(permanent) == nil)
	end
end)

test("the newest timer wins when stats disagree; no timer means permanent", function()
	local old, new = { Src = "Focus", Start = 90, Dur = 20, Combo = 3 }, { Src = "Focus", Start = 99, Dur = 20, Combo = 4 }
	for _, order in { { old, new }, { new, old } } do
		local timed, permanent = Core.Tiles({
			A = { _ = { Mods = { order[1] } } },
			B = { _ = { Mods = { order[2], { Src = "Polar Power", Combo = 726 } } }, Empty = {} },
		}, 100)
		assert(timed.Focus.Combo == 4 and timed.Focus.TimerStart == 99)
		assert(permanent["Polar Power"].Combo == 726 and not timed["Polar Power"])
	end
end)

test("the compat layer loads before everything else and wrapped handlers are bypassed", function()
	local main = fs.readFile("src/main.luau")
	local first = main:match('require%("(@s/[^"]+)"%)')
	assert(first == "@s/compat", tostring(first))
	assert(fs.readFile("src/compat/init.luau"):find("function genv.newcclosure", 1, true), "newcclosure handlers die after one event")
end)

print(if failed == 0 then "all passed" else `{failed} failed`)
process.exit(if failed == 0 then 0 else 1)
