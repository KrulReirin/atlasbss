-- lune run tests/amulets.test.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local source = fs.readFile("src/features/amulets_core.luau")
source = source:gsub("%f[%w_]const function", "local function"):gsub("%f[%w_]const ", "local ")
local Core = luau.load(source, { debugName = "amulets_core" })()

local function amulet(rate: number, zone: number)
	return { Type = "King Beetle Amulet", Mods = { { Type = "BaseProductionRate", Value = rate }, { Type = "PollenBonus", Value = zone } } }
end
local MAIN = "BaseProductionRate"
assert(Core.Better(amulet(0.3, 0.2), nil, MAIN), "anything beats no amulet")
assert(Core.Better(amulet(0.8, 0.2), amulet(0.79, 1), MAIN))
assert(not Core.Better(amulet(0.78, 1), amulet(0.79, 0.2), MAIN))
assert(Core.Better(amulet(0.79, 0.9), amulet(0.79, 0.8), MAIN))
assert(not Core.Better(amulet(0.79, 0.8), amulet(0.79, 0.8), MAIN), "equal ones are not swapped")
-- The two Bronze Cog Amulets of the first live Robo Bear run.
local function cog(mods)
	local list = { { Type = "ContainerSpace", Value = 23000 } }
	for _, mod in mods do table.insert(list, { Type = mod[1], Value = mod[2], Params = mod[3] }) end
	return { Type = "Bronze Cog Amulet", Mods = list }
end
local old = cog({ { "BeeAttackMultiplier", 0.06 }, { "PollenBonus", 0.09, { Color = "White" } }, { "PollenBonus", 0.05, { Tag = "Bee Gather" } }, { "PollenConversion", 0.02, { Color = "Blue" } } })
local new = cog({ { "BeeAttackMultiplier", 0.03 }, { "PollenBonus", 0.05, { Color = "Blue" } }, { "PollenBonus", 0.03, { Tag = "Event Bee" } }, { "PollenConversion", 0.01, { Color = "Red" } } })
assert(Core.BetterCog(old, new) and not Core.BetterCog(new, old))
assert(Core.BetterCog(new, nil) and not Core.BetterCog(new, new))
assert(Core.BetterCog(cog({ { "PollenBonus", 0.1 } }), old), "pollen of every colour wins")
print("amulets: all passed")
