-- lune run tests/mobs.test.luau
local fs = require("@lune/fs")
local process = require("@lune/process")
local luau = require("@lune/luau")

local source = fs.readFile("src/features/mobs_core.luau")
source = source:gsub("%f[%w_]const function", "local function"):gsub("%f[%w_]const ", "local ")
local Core = luau.load(source, { debugName = "mobs_core" })()

local failed, passed = 0, 0
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	passed += if ok then 1 else 0
	failed += if ok then 0 else 1
	if not ok then
		print("FAIL", name, err)
	end
end

local function every(_: string)
	return true
end
local function flat(field: string)
	return { X = #field, Z = 0 }
end
local ORIGIN = { X = 0, Z = 0 }

test("every setting id exists in the UI", function()
	local known = fs.readFile("src/core/config.types.luau")
	for spawner, data in Core.SPAWNERS do
		assert(known:find(data.Setting, 1, true), spawner)
	end
end)

test("nothing enabled means nothing to do", function()
	assert(Core.Next({}, {}, every, {}, ORIGIN, flat) == nil)
end)

test("one visit takes every ready mob of the field", function()
	local target = Core.Next({ mantis = true, beetle = true }, {}, function(name)
		return name:find("Pineapple") ~= nil
	end, {}, ORIGIN, flat)
	assert(target.Field == "Pineapple Patch" and #target.Spawners == 2)
end)

test("a quest can ask for a mob whose switch is off", function()
	assert(Core.Next({}, { spider = true }, every, {}, ORIGIN, flat).Field == "Spider Field")
end)

test("nearest field wins; blocked spawners and locked fields are skipped", function()
	local where: any = { ["Clover Field"] = { X = 10, Z = 0 }, ["Strawberry Field"] = { X = 50, Z = 0 } }
	local function pos(field)
		return where[field]
	end
	assert(Core.Next({ ladybug = true }, {}, every, {}, ORIGIN, pos).Field == "Clover Field")
	assert(Core.Next({ ladybug = true }, {}, every, { ["Ladybug Bush"] = true }, ORIGIN, pos).Field == "Strawberry Field")
	where = {}
	assert(Core.Next({ ladybug = true }, {}, every, {}, ORIGIN, pos) == nil)
end)

test("an outing visits every ready field, then waits", function()
	local outings = Core.Outings()
	assert(outings.Go(true, 0, 1200))
	assert(outings.Go(true, 60, 1200), "second field of the same outing")
	assert(not outings.Go(false, 120, 1200), "nothing left")
	assert(not outings.Go(true, 300, 1200), "back after five minutes, still waiting")
	assert(not outings.Go(true, 1319, 1200))
	assert(outings.Go(true, 1320, 1200), "pause over")
end)

test("without a pause a ready mob is fetched at once", function()
	local outings = Core.Outings()
	assert(outings.Go(true, 0, 0))
	assert(not outings.Go(false, 10, 0))
	assert(outings.Go(true, 11, 0))
end)

test("changing a setting starts a new outing", function()
	local outings = Core.Outings()
	outings.Go(true, 0, 1200)
	outings.Go(false, 1, 1200)
	assert(not outings.Go(true, 2, 1200))
	outings.Reset()
	assert(outings.Go(true, 3, 1200))
end)

test("a mob counts as ready a moment after its timer", function()
	local settled = Core.Settled(5)
	assert(not settled("a", true, 0) and not settled("a", true, 4.9) and settled("a", true, 5))
	assert(not settled("b", true, 6), "each mob on its own")
	assert(not settled("a", false, 7) and not settled("a", true, 8) and settled("a", true, 13))
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
