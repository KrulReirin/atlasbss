-- lune run tests/blender.test.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local source = fs.readFile("src/features/blender_core.luau")
source = source:gsub("%f[%w_]const function", "local function"):gsub("%f[%w_]const ", "local ")
local Core = luau.load(source, { debugName = "blender_core" })()

local recipes = {
	Oil = { Time = 300, Ingredients = { { Type = "SunflowerSeed", Amount = 50 }, { Type = "RoyalJelly", Amount = 10 } } },
	Glue = { Time = 300, Ingredients = { { Type = "Gumdrops", Amount = 50 }, { Type = "RoyalJelly", Amount = 10 } } },
	Gumdrops = { Time = 300, Ingredients = { { Type = "Blueberry", Amount = 3 } } },
}

for _ = 1, 5000 do
	local wanted, held = {}, {}
	for name in recipes do
		wanted[name] = math.random(0, 1) == 1
	end
	for _, item in { "Oil", "Glue", "Gumdrops", "SunflowerSeed", "RoyalJelly", "Blueberry" } do
		held[item] = if math.random(0, 4) > 0 then math.random(0, 3000) else nil
	end
	local goal, batch, reserve = math.random(1, 1000), math.random(1, 100), math.random(0, 500)
	local name, count = Core.Pick(wanted, recipes, held, goal, batch, reserve)

	if name then
		assert(wanted[name] and count >= 1 and count <= batch and (held[name] or 0) + count <= goal)
		for _, part in recipes[name].Ingredients do
			assert((held[part.Type] or 0) - part.Amount * count >= reserve, "the reserve stays")
		end
	end
	local need = Core.JellyNeed(wanted, recipes, held, goal, batch, reserve)
	if need > 0 then
		held.RoyalJelly = (held.RoyalJelly or 0) + need
		local _, more = Core.Pick(wanted, recipes, held, goal, batch, reserve)
		assert(more >= 1 and Core.JellyNeed(wanted, recipes, held, goal, batch, reserve) == 0, "that jelly is enough")
		held.RoyalJelly -= need
	end
	for other, recipe in recipes do
		local possible = wanted[other] and (held[other] or 0) < goal and Core.MaxCount(recipe, held, reserve) >= 1
		if possible then
			assert(name and (held[name] or 0) <= (held[other] or 0), "the lowest stock comes first")
		end
	end
end

local order = { Recipe = "Oil", StartTime = 1000, Count = 2 }
assert(Core.TimeLeft(order, recipes.Oil, 1000) == 600)
assert(Core.TimeLeft(order, recipes.Oil, 1599) == 1)
assert(Core.TimeLeft(order, recipes.Oil, 9999) == 0)
print("blender: all passed")
