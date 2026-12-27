-- lune run tests/value.test.luau
local fs = require("@lune/fs")
local process = require("@lune/process")
local luau = require("@lune/luau")

local source = fs.readFile("src/features/value_core.luau")
source = source:gsub("%f[%w_]const function", "local function"):gsub("%f[%w_]const ", "local ")
local Core = luau.load(source, { debugName = "value_core" })()

local failed, passed = 0, 0
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	passed += if ok then 1 else 0
	failed += if ok then 0 else 1
	if not ok then
		print("FAIL", name, err)
	end
end
local function at(x, value, finish: number?)
	return { X = x, Z = 0, Range = 4, Value = value, End = finish }
end

test("a buff is never worth less than nothing, and nothing when full and fresh", function()
	for name, buff in Core.BUFFS do
		for stacks = 0, buff.Max do
			for left = 0, buff.Duration do
				assert(Core.BuffValue(name, { Stacks = stacks, Left = left }) >= -1e-9, name)
			end
		end
		assert(math.abs(Core.BuffValue(name, { Stacks = buff.Max, Left = buff.Duration })) < 1e-9, name)
	end
end)

test("a stack about to drop is worth more than a fresh one", function()
	for name, buff in Core.BUFFS do
		for stacks = 1, buff.Max do
			local late = Core.BuffValue(name, { Stacks = stacks, Left = 0.5 })
			local fresh = Core.BuffValue(name, { Stacks = stacks, Left = buff.Duration })
			assert(late > fresh, `{name} {stacks}`)
		end
	end
end)

test("every buff icon has a buff, and an expired tile counts as no stacks", function()
	for _, name in Core.BUFF_ICONS do
		assert(Core.BUFFS[name], name)
	end
	assert(Core.BuffValue("Focus", { Stacks = 10, Left = -3 }) == Core.BuffValue("Focus", nil))
end)

test("the choice is always reachable in time", function()
	math.randomseed(7)
	for _ = 1, 500 do
		local targets = {}
		for i = 1, math.random(1, 30) do
			targets[i] = { X = math.random(-60, 60), Z = math.random(-60, 60), Range = 4, Value = math.random() * 5, End = math.random() * 4 }
		end
		local best = Core.Best(targets, 0, 0, 40, 0)
		if best then
			local t = targets[best]
			assert(math.max(0, math.sqrt(t.X ^ 2 + t.Z ^ 2) - 4) / 40 <= t.End)
		end
	end
end)

test("value per second decides, not distance or value alone", function()
	assert(Core.Best({ at(10, 1), at(50, 1) }, 0, 0, 50, 0) == 1)
	assert(Core.Best({ at(10, 0.5), at(50, 5) }, 0, 0, 50, 0) == 2)
	assert(Core.Best({ at(12, 1), at(60, 1.5) }, 0, 0, 50, 0) == 1)
end)

test("a group beats a lone target of the same value", function()
	assert(Core.Best({ at(-20, 1), at(20, 1), at(24, 1), at(26, 1) }, 0, 0, 50, 0) ~= 1)
end)

test("nothing to choose, or no speed, gives nothing", function()
	assert(Core.Best({}, 0, 0, 50, 0) == nil)
	assert(Core.Best({ at(10, 1) }, 0, 0, 0, 0) == nil)
	assert(Core.Best({ at(10, 0) }, 0, 0, 50, 0) == nil)
end)

test("every Token Link icon goes to its own bucket", function()
	assert(fs.readFile("src/listeners/functions/tokens.luau"):find(tostring(Core.TOKEN_LINK), 1, true))
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
