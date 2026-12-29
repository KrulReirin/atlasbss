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
-- Token quests about a field go to that field; other token quests do not name a place.
assert(Core.TokenField("In Mushroom Field") == "Mushroom Field")
assert(Core.TokenField("In Pine Tree Forest") == "Pine Tree Forest")
for _, tag in { "Treat", "Ability", "Honey In Hub Field", "Planter In Rose Field" } :: { any } do
	assert(Core.TokenField(tag) == nil, tag)
end
assert(Core.TokenField(nil) == nil)

-- Feeding never uses more treats than the quest needs or than we hold.
local function feed(have: number, need: number): any
	return { Type = "Feed", Progress = { have / need, have, need } }
end
assert(Core.TreatsToFeed({}, 100) == 0)
assert(Core.TreatsToFeed({ feed(0, 1) }, 100) == 1)
assert(Core.TreatsToFeed({ feed(0, 1), feed(10, 60) }, 100) == 50, "one feeding counts for all quests")
assert(Core.TreatsToFeed({ feed(0, 60) }, 20) == 20)
assert(Core.TreatsToFeed({ feed(0, 60) }, nil) == 0)
assert(Core.TreatsToFeed({ { Type = "Mob", Progress = { 0, 0, 5 } } }, 100) == 0)

local x, y = Core.LowestBee({ x1 = { y1 = { Type = "Bomber", Lvl = 9 }, y2 = {} }, x5 = { y10 = { Type = "Rad", Lvl = 4 } } })
assert(x == 5 and y == 10)
assert(Core.LowestBee({ x1 = { y1 = {} } }) == nil)

-- Every quest type the scan can give "Feed" to must have a task that acts on it.
assert(fs.readFile("src/features/quests.luau"):find('"Feed Treats"', 1, true), "scan ignores feeding quests")

--a field with a boss in it is left out
do
	local closed = { ["Coconut Field"] = true }
	local fields = { Blue = {}, Red = {}, White = { "Coconut Field", "Spider Field" } }
	local named = { Type = "Pollen", Field = "Coconut Field", Title = "a" }
	local white = { Type = "Pollen", Color = "White", Title = "b" }
	assert(Core.PickField({ named }, {}, fields, nil) == "Coconut Field")
	assert(Core.PickField({ named }, {}, fields, nil, closed) == nil)
	assert(Core.PickField({ named, white }, {}, fields, nil, closed) == "Spider Field")
end

print("quests: all passed")
process.exit(0)
