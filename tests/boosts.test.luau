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

print("boosts: all passed")
process.exit(0)
