-- lune run tests/quests.test.luau
local fs = require("@lune/fs")
local process = require("@lune/process")
local luau = require("@lune/luau")

local source = fs.readFile("src/features/quests_core.luau")
source = source:gsub("%f[%w_]const function", "local function"):gsub("%f[%w_]const ", "local ")
local Core = luau.load(source, { debugName = "quests_core" })()

local FIELDS = {
	Blue = { "Blue Flower Field", "Bamboo Field", "Pine Tree Forest" },
	Red = { "Mushroom Field", "Strawberry Field" },
	White = { "Dandelion Field", "Spider Field" },
}
local function field(name: string, theme: string?): any
	return { Type = "Farm", Type2 = "Field", Field = name, Title = name, Theme = theme }
end
local function color(name: string): any
	return { Type = "Farm", Type2 = "Color", Color = name, Title = name }
end
local function pick(list: any, values: any?, current: string?): string?
	return (Core.PickField(list, values or {}, FIELDS, current))
end

assert(pick({}) == nil, "no quests")
assert(pick({ color("Blue") }) == "Pine Tree Forest", "auto blue")
assert(pick({ color("Red") }) == "Strawberry Field", "auto skips locked Rose Field")
assert(pick({ color("Blue") }, { quest_best_blue_field = "Bamboo Field" }) == "Bamboo Field", "chosen field")
assert(pick({ color("Blue") }, { quest_best_blue_field = "Stump Field" }) == "Pine Tree Forest", "chosen but locked")
assert(pick({ field("Spider Field"), color("Blue"), field("Bamboo Field") }) == "Bamboo Field", "two quests at once")
assert(pick({ field("Spider Field"), field("Bamboo Field") }) == "Spider Field", "first on a tie")
assert(pick({ field("Spider Field"), field("Bamboo Field") }, nil, "Bamboo Field") == "Bamboo Field", "stay put")
local xmas = { field("Spider Field"), color("Blue"), field("Bamboo Field"), field("Mushroom Field", "Xmas") }
assert(pick(xmas, { quest_xmas_prio = true }) == "Mushroom Field", "christmas first")
assert(pick(xmas) == "Bamboo Field")

local wanted = Core.WantedMobs({
	{ Type = "Mob", MonsterType = "Rhino Beetle" },
	{ Type = "Mob", MonsterType = "Army Ant" },
	{ Type = "Toy", MonsterType = "Spider" },
})
assert(wanted.beetle and not wanted.spider)

-- Mob ids must be ones the mob task knows.
local mobs = fs.readFile("src/features/mobs_core.luau")
for _, name in { "Ladybug", "Rhino Beetle", "Spider", "Mantis", "Scorpion", "Werewolf" } do
	for id in Core.WantedMobs({ { Type = "Mob", MonsterType = name } }) do
		assert(mobs:find(`Setting = "{id}"`, 1, true), id)
	end
end
print("quests: all passed")
process.exit(0)
