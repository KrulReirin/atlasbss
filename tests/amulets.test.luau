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
print("amulets: all passed")
