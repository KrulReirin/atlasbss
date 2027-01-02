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
	-- the order that would be next with endless jelly, and the jelly it is missing
	local plenty = table.clone(held)
	plenty.RoyalJelly = math.huge
	local next_name, next_count = Core.Pick(wanted, recipes, plenty, goal, batch, reserve)
	local need = Core.JellyFor(if next_name then recipes[next_name] else nil, next_count, held, reserve)
	if need > 0 then
		held.RoyalJelly = (held.RoyalJelly or 0) + need
		local _, more = Core.Pick(wanted, recipes, held, goal, batch, reserve)
		assert(more >= next_count, "that jelly is enough")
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
-- gear: orders follow each other until the gear can be bought, ingredients first
local function recipe(parts)
	local list = {}
	for name, amount in parts do table.insert(list, { Type = name, Amount = amount }) end
	return { Time = 300, Ingredients = list }
end
local game_recipes = {
	RedExtract = recipe({ Strawberry = 50, RoyalJelly = 10 }),
	Oil = recipe({ SunflowerSeed = 50, RoyalJelly = 10 }),
	Enzymes = recipe({ Pineapple = 50, RoyalJelly = 10 }),
	TropicalDrink = recipe({ Coconut = 10, Enzymes = 2, Oil = 2 }),
	Glitter = recipe({ MoonCharm = 25, MagicBean = 1 }),
	StarJelly = recipe({ RoyalJelly = 100, Glitter = 3 }),
}
local gears = {
	{ Gear = "Crimson Guard", Parts = { RedExtract = 100, Stinger = 100, Oil = 50, Glitter = 25 } },
	{ Gear = "Coconut Clogs", Parts = { Coconut = 150, TropicalDrink = 50, Oil = 100 } },
	{ Gear = "Petal Belt", Parts = { SpiritPetal = 1, StarJelly = 25, Glitter = 50 } },
}
local raw = { "Strawberry", "SunflowerSeed", "Pineapple", "RoyalJelly", "Coconut", "MoonCharm", "MagicBean", "Stinger", "SpiritPetal" }

local finished, partly = 0, 0
for _ = 1, 3000 do
	local held, allowed = {}, {}
	for _, name in raw do held[name] = math.random(0, 12000) end
	held.SpiritPetal, held.MagicBean = math.random(0, 1), math.random(0, 300)
	for name in game_recipes do
		held[name] = math.random(0, 120)
		allowed[name] = math.random(0, 9) > 0
	end
	local batch, reserve = math.random(1, 100), math.random(0, 50)

	for _, goal in gears do
		local _, complete = Core.Chain(goal.Parts, game_recipes, held, allowed, reserve)
		local bag, orders = table.clone(held), 0
		while true do
			local name, count, gear = Core.PickForGear({ goal }, game_recipes, bag, allowed, batch, reserve)
			if not name then break end
			orders += 1
			assert(orders < 3000, "the orders never end")
			assert(allowed[name] and count >= 1 and count <= batch and gear == goal.Gear, "a bad order")
			for _, part in game_recipes[name].Ingredients do
				local before = bag[part.Type]
				bag[part.Type] = before - part.Amount * count
				assert(bag[part.Type] >= reserve + (goal.Parts[part.Type] or 0), "took what has to stay for " .. goal.Gear)
			end
			bag[name] += count
		end

		local buyable = true
		for name, amount in goal.Parts do buyable = buyable and (bag[name] or 0) >= amount end
		assert(buyable == complete, `{goal.Gear}: complete {complete}, but buyable {buyable}`)
		if complete then finished += 1 elseif orders > 0 then partly += 1 end
	end
end
assert(finished > 500 and partly > 500, "the test covers too little")

-- gear that can be finished goes before earlier gear that cannot
local rich = { Strawberry = 9999, SunflowerSeed = 9999, Pineapple = 9999, RoyalJelly = 9999, Coconut = 0, MoonCharm = 9999, MagicBean = 99, Stinger = 999 }
local all = {}
for name in game_recipes do all[name] = true end
local _, _, first = Core.PickForGear({ gears[2], gears[1] }, game_recipes, rich, all, 50, 0)
assert(first == "Crimson Guard")
local alone, _, second = Core.PickForGear({ gears[2] }, game_recipes, rich, all, 50, 0)
assert(alone and second == "Coconut Clogs", "the rest is made in the meantime")

-- an item that the bag cannot hold enough of is used for the ingredients first and saved up last
local capped = { Gear = "Coconut Belt", Parts = { Coconut = 500, TropicalDrink = 1500 } }
local caps = { Coconut = 500 }
local carry = { Coconut = 149, TropicalDrink = 443, Oil = 99999, Enzymes = 99999 }
for name in game_recipes do carry[name] = carry[name] or 99999 end
for _, name in raw do carry[name] = carry[name] or 99999 end
local drink, drinks = Core.PickForGear({ capped }, game_recipes, carry, all, 50, 0, caps)
assert(drink == "TropicalDrink" and drinks >= 1, "the drinks wait for Coconuts that the bag cannot hold")

local found, rounds = carry, 0
while (found.TropicalDrink < 1500 or found.Coconut < 500) do
	rounds += 1
	assert(rounds < 20000, "the gear is never finished")
	found.Coconut = math.min(found.Coconut + 7, caps.Coconut)
	local name, count = Core.PickForGear({ capped }, game_recipes, found, all, 50, 0, caps)
	if name then
		for _, part in game_recipes[name].Ingredients do
			found[part.Type] -= part.Amount * count
			assert(found[part.Type] >= 0, "used more than there is")
		end
		found[name] += count
	end
end
assert(found.TropicalDrink == 1500, "made more than the gear needs")

-- when both fit in the bag, the cost of the gear still stays
local small = { Gear = "Small", Parts = { Coconut = 100, TropicalDrink = 1 } }
local few = table.clone(carry)
few.Coconut, few.TropicalDrink = 100, 0
assert(Core.PickForGear({ small }, game_recipes, few, all, 50, 0, caps) == nil, "took the Coconuts of the gear")

-- a long order of drinks is made in rounds, not after the Enzymes and Oil for all of them
do
	local bag = table.clone(carry)
	bag.Coconut, bag.TropicalDrink, bag.Enzymes, bag.Oil = 500, 443, 146, 90
	local goal = { Gear = "Coconut Belt", Parts = { TropicalDrink = 1500 } }
	local made = 0
	repeat
		local name, count = Core.PickForGear({ goal }, game_recipes, bag, all, 70, 0, caps)
		assert(name, "nothing to make")
		if name == "TropicalDrink" then break end
		for _, part in game_recipes[name].Ingredients do bag[part.Type] -= part.Amount * count end
		bag[name] += count
		made += count
	until false
	assert(made <= 4 * 70, `{made} ingredients before the first drink`)
end

print("blender: all passed")
