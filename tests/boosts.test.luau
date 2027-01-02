-- lune run tests/boosts.test.luau
local fs = require("@lune/fs")
local process = require("@lune/process")
local luau = require("@lune/luau")

local source = fs.readFile("src/features/boosts_core.luau")
source = source:gsub("%f[%w_]const function", "local function"):gsub("%f[%w_]const ", "local ")
local Core = luau.load(source, { debugName = "boosts_core" })()

local PINE, BAMBOO, FLOWER = "Pine Tree Forest", "Bamboo Field", "Blue Flower Field"
-- The shape the server sends; a first stack has no Combo.
local function boosts(list: { [string]: { stacks: number, left: number, removed: boolean? } }): any
	local out: any = {
		["_"] = { Mods = { { Src = "Honeyday Blessing", Op = "Mul", Value = 1.25 } } },
		["Color:Blue,"] = { Mods = { { Src = "Blue Boost", Op = "Mul", Value = 3, Start = 0, Dur = 1e6 } } },
		[`Zone:{PINE},`] = { Mods = { { Src = "Beequip", Op = "Add", Value = 0.12 } } },
	}
	for field, boost in list do
		local bucket = out[`Zone:{field},`] or { Mods = {} }
		table.insert(bucket.Mods, {
			Src = `{field} Boost`,
			Op = "Add",
			Value = boost.stacks,
			Combo = if boost.stacks > 1 then boost.stacks else nil,
			Dur = 900,
			Start = 1000 + boost.left - 900,
			Removed = boost.removed or false,
		})
		out[`Zone:{field},`] = bucket
	end
	return out
end
local function pick(list: any, options: any?): string?
	local o = options or {}
	return Core.Pick(boosts(list), 1000, o.min or 1, PINE, o.current, function(field)
		return field ~= o.blocked
	end)
end

assert(pick({}) == nil, "no boost, stay home")
assert(pick({ [PINE] = { stacks = 1, left = 800 } }) == nil, "home is boosted")
assert(pick({ [BAMBOO] = { stacks = 1, left = 800 } }) == BAMBOO)
assert(pick({ [BAMBOO] = { stacks = 1, left = 800 }, [PINE] = { stacks = 1, left = 100 } }) == nil, "home wins a tie")
assert(pick({ [FLOWER] = { stacks = 3, left = 800 }, [PINE] = { stacks = 1, left = 800 } }) == FLOWER)
assert(pick({ [FLOWER] = { stacks = 3, left = 100 }, [BAMBOO] = { stacks = 1, left = 800 } }) == FLOWER)
assert(pick({ [BAMBOO] = { stacks = 1, left = 800 } }, { min = 2 }) == nil, "too few stacks")
assert(pick({ [FLOWER] = { stacks = 3, left = 800 } }, { blocked = FLOWER }) == nil, "not allowed")
assert(pick({ [BAMBOO] = { stacks = 1, left = 30 } }) == nil, "nearly over")
assert(pick({ [BAMBOO] = { stacks = 1, left = 30 } }, { current = BAMBOO }) == BAMBOO, "stay for the rest")
assert(pick({ [BAMBOO] = { stacks = 1, left = -1 } }, { current = BAMBOO }) == nil, "over")
assert(pick({ [BAMBOO] = { stacks = 1, left = 800, removed = true } }) == nil, "removed")

local function delay(list: any, field: string?, blessing: number?): boolean
	return Core.DelayConvert(boosts(list), 1000, field, blessing)
end
local THREE = { [FLOWER] = { stacks = 3, left = 700 } }
assert(delay(THREE, FLOWER, 3000), "boosted field: keep farming")
assert(delay(THREE, FLOWER, nil), "no blessing to lose")
assert(not delay(THREE, FLOWER, 900), "the blessing would end before the balloon is converted")
assert(not delay(THREE, PINE, 3000), "the boost is on another field")
assert(not delay({}, PINE, 3000), "no boost")
assert(not delay({ [PINE] = { stacks = 1, left = 10 } }, PINE, 3000), "nearly over")

-- Tiles: a first stack may have no Combo, an unboosted field has no tile.
local tiles = {
	[`{FLOWER} Boost`] = { Combo = 3, TimerStart = 800, TimerDur = 900 },
	[`{BAMBOO} Boost`] = { TimerStart = 50, TimerDur = 900 },
	["Blue Boost"] = { Combo = 10, TimerStart = 999, TimerDur = 7.5 },
}
local from = Core.FromTiles({ [PINE] = 1, [BAMBOO] = 1, [FLOWER] = 1 }, function(name)
	return tiles[name]
end)
local seen = Core.Running(from, 1000)
assert(seen[FLOWER].Stacks == 3 and seen[FLOWER].Left == 700)
assert(seen[BAMBOO] == nil and seen[PINE] == nil, "over or never boosted")
assert(Core.Hold(from, 1000, FLOWER), "three stacks come before errands")
assert(not Core.Hold(from, 1690, FLOWER), "nearly over")
assert(not Core.Hold(from, 1000, PINE))
assert(not Core.Hold(boosts({ [PINE] = { stacks = 1, left = 800 } }), 1000, PINE), "one stack does not hold errands")

-- A bag that takes no more pollen must not wait for the boost to end (2026-12-28: 95 s with nothing earned).
local function blocked_after(rows: { { number } }): number?
	local watch = Core.BagWatch()
	for _, row in rows do
		if watch(row[2], 100, row[1]) then
			return row[1]
		end
	end
	return nil
end
local rising, falling, empty, flowing = {}, {}, {}, {}
for t = 1, 60 do
	table.insert(rising, { t, 50 + t * 20 })
	table.insert(falling, { t, 1400 - t })
	table.insert(empty, { t, 40 })
	table.insert(flowing, { t, 1400 - t % 3 }) -- full: drained a little and refilled, nothing real comes in
end
assert(blocked_after(rising) == nil, "past the shown capacity but still filling")
assert(blocked_after(empty) == nil, "no pollen because of an errand, bag not full")
local wiggle = blocked_after(flowing)
assert(wiggle and wiggle <= 10, "a wiggle of 0.1% is not filling")
local at = blocked_after(falling)
assert(at and at <= 10, "a full bag must convert within 10 seconds")

-- Back from an errand with a big bag: nothing is known yet, so it takes a few seconds of watching first.
do
	local watch = Core.BagWatch()
	for t = 1, 5 do
		watch(1000 + t * 50, 100, t)
	end
	assert(not watch(1250, 100, 60), "full right after a gap")
	assert(not watch(1250, 100, 63), "full too soon after a gap")
	assert(watch(1250, 100, 67), "still full after watching it")
end

-- A booster is pressed with an empty bag, but never waits longer than ten minutes.
assert(Core.WaitForConvert(3200, 300, 0), "a bag to convert first")
assert(Core.WaitForConvert(2380, 2500, 0), "nearly full, although under the capacity shown in a field")
assert(not Core.WaitForConvert(0, 300, 0), "just converted")
assert(not Core.WaitForConvert(100, 2500, 0), "a few pollen do not matter")
assert(not Core.WaitForConvert(3200, 300, 601), "waited long enough")

-- The signature changes when a boost starts, gains a stack or is renewed, and only then.
local one = boosts({ [FLOWER] = { stacks = 1, left = 700 } })
assert(Core.Signature({}) ~= Core.Signature(one))
assert(Core.Signature(one) == Core.Signature(boosts({ [FLOWER] = { stacks = 1, left = 700 } })))
assert(Core.Signature(one) ~= Core.Signature(boosts({ [FLOWER] = { stacks = 2, left = 700 } })))
assert(Core.Signature(one) ~= Core.Signature(boosts({ [FLOWER] = { stacks = 1, left = 900 } })))

print("boosts: all passed")
-- Coconuts: starts below the low mark, goes on to the high one, then waits for the low mark again
do
	local on, seen = false, {}
	for _, count in { 300, 249, 300, 489, 490, 480, 250, 249 } do
		on = Core.Fill(on, count, 250, 490)
		table.insert(seen, if on then "1" else "0")
	end
	assert(table.concat(seen) == "01110001", table.concat(seen))
end

process.exit(0)
