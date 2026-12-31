-- lune run tests/rbc.test.luau
local fs = require("@lune/fs")
local process = require("@lune/process")
local luau = require("@lune/luau")

local source = fs.readFile("src/features/rbc_core.luau")
source = source:gsub("%f[%w_]const function", "local function"):gsub("%f[%w_]const ", "local ")
local Core = luau.load(source, { debugName = "rbc_core" })()

local COLORS = {
	["Pine Tree Forest"] = "Blue", ["Blue Flower Field"] = "Blue", ["Bamboo Field"] = "Blue", ["Stump Field"] = "Blue",
	["Mushroom Field"] = "Red", ["Strawberry Field"] = "Red", ["Rose Field"] = "Red", ["Pepper Patch"] = "Red",
	["Sunflower Field"] = "White", ["Dandelion Field"] = "White", ["Pumpkin Patch"] = "White", ["Spider Field"] = "White",
	["Pineapple Patch"] = "White", ["Coconut Field"] = "White",
	["Cactus Field"] = "Mixed", ["Clover Field"] = "Mixed", ["Mountain Top Field"] = "Mixed",
}
local passed, failed = 0, 0
local function test(name, fn)
	local ok, err = pcall(fn)
	if ok then passed += 1 else failed += 1 print("FAIL", name, err) end
end
local rng = Random and Random.new(7) or nil
math.randomseed(7)

local function random_tasks()
	local zones = {}
	for name in COLORS do table.insert(zones, name) end
	table.sort(zones)
	local list = {}
	for i = 1, math.random(1, 3) do
		local kind = math.random(1, 5)
		local color = ({ "Blue", "Red", "White" })[math.random(1, 3)]
		if kind == 1 then list[i] = { Type = "Collect Pollen", Color = color }
		elseif kind == 2 then list[i] = { Type = "Collect Pollen", Zone = zones[math.random(1, #zones)] }
		elseif kind == 3 then list[i] = { Type = "Collect Goo", Color = if math.random() < 0.5 then color else nil }
		elseif kind == 4 then list[i] = { Type = "Convert Pollen", AtHive = true }
		else list[i] = { Type = "Collect Pollen" } end
	end
	return list
end

test("every plan moves an unfinished task, and a finished quest has no plan", function()
	for _ = 1, 5000 do
		local tasks, done, open = random_tasks(), {}, 0
		for i = 1, #tasks do done[i] = math.random() < 0.4 if not done[i] then open += 1 end end
		local round = math.random(1, 25)
		local target = Core.Plan(tasks, done, round, { Homepage = math.random(0, 3) }, COLORS, math.random(), nil)
		assert((target == nil) == (open == 0), "plan without work, or work without a plan")
		if target then
			assert(not done[target.Task], "works on a finished task")
			local task = tasks[target.Task]
			if target.Kind == "Farm" then
				assert(COLORS[target.Field], tostring(target.Field))
				if task.Zone then assert(task.Zone == target.Field) end
				if task.Color and round > 10 then assert(COLORS[target.Field] == task.Color) end
			end
		end
	end
end)

test("the plan does not walk back and forth", function()
	for _ = 1, 2000 do
		local tasks, done = random_tasks(), { false, false, false }
		local first = Core.Plan(tasks, done, 12, {}, COLORS, 0, nil)
		if first and first.Kind == "Farm" then
			assert(Core.Plan(tasks, done, 12, {}, COLORS, 0, first.Field).Field == first.Field)
		end
	end
end)

test("a full bag is converted only when the quest asks for it", function()
	local ask = { { Type = "Convert Pollen", AtHive = true }, { Type = "Collect Pollen", Color = "Blue" } }
	assert(Core.Plan(ask, { false, false }, 3, {}, COLORS, 0.95, nil).Kind == "Convert")
	assert(Core.Plan(ask, { false, false }, 3, {}, COLORS, 0.5, nil).Kind == "Farm")
	assert(Core.Plan({ ask[2] }, { false }, 3, {}, COLORS, 0.95, nil).Kind == "Farm")
end)

test("a convert quest needs its own amount in the bag, not a full bag", function()
	--round 6 of the first live run: 640K asked, capacity 803M, 1.67M in the bag
	assert(Core.BagShare(1.67e6, 803e6, 640e3) >= 0.9)
	assert(Core.BagShare(0.3e6, 803e6, 640e3) < 0.9)
	--more asked than the bag holds: a full bag has to do
	assert(Core.BagShare(1e6, 1e6, 5e6) >= 0.9)
	assert(Core.BagShare(1e6, 2e6, nil) == 0.5)
end)

test("honey for a quest is made at the hive", function()
	local ask = { { Type = "Make Honey", Amount = 6e6, Farmed = true } }
	assert(Core.Plan(ask, { false }, 7, {}, COLORS, 1, nil).Kind == "Convert")
	assert(Core.Plan(ask, { false }, 7, {}, COLORS, 0.2, nil).Kind == "Farm")
end)

test("robots are fought where the pollen quest moves too", function()
	--round 10 of the second live run
	local spots = { { Field = "Pumpkin Patch", Distance = 31 }, { Field = "Bamboo Field", Distance = 100 }, { Field = "Dandelion Field", Distance = 390 } }
	local tasks = { { Type = "Collect Pollen", Color = "Blue" }, { Type = "Defeat Monsters", MonsterType = "Cogmower" } }
	local colors = { ["Bamboo Field"] = "Blue", ["Pumpkin Patch"] = "White", ["Dandelion Field"] = "White" }
	assert(Core.KillField(spots, tasks, { false, false }, colors) == "Bamboo Field")
	assert(Core.KillField(spots, tasks, { true, false }, colors) == "Pumpkin Patch")
	assert(Core.KillField({}, tasks, { false, false }, colors) == nil)
end)

test("the upgrade screen always ends, and never spends more than there is", function()
	local names = {}
	for name in Core.UPGRADES do table.insert(names, name) end
	table.insert(names, "Virus") table.insert(names, "Malware")
	table.sort(names)
	for _ = 1, 3000 do
		local round, cogs, rerolls, steps = math.random(1, 25), math.random(0, 80), 0, 0
		local levels = {}
		local function roll()
			local options = {}
			for i = 1, 4 do options[i] = { names[math.random(1, #names)], math.random(6, 20), false } end
			return options
		end
		local options = roll()
		while true do
			steps += 1
			assert(steps < 40, "never started the round")
			local cost = Core.RerollCost(rerolls, round)
			local act = Core.PickUpgrade(options, cogs, levels, round, 25, math.random() < 0.5, cost, rerolls, 2)
			if act.Kind == "Start" then break
			elseif act.Kind == "Buy" then
				local option = options[act.Index]
				assert(option[2] <= cogs, "too expensive")
				assert(option[1] ~= "Virus" and option[1] ~= "Malware", "bought a harmful upgrade")
				cogs -= option[2] options[act.Index] = "None"
				levels[option[1]] = (levels[option[1]] or 0) + 1
			elseif act.Kind == "Lock" then assert(not options[act.Index][3]) options[act.Index][3] = true
			else assert(cogs >= cost) cogs -= cost rerolls += 1 local new = roll()
				for i, option in options do if type(option) == "table" and option[3] then new[i] = option end end
				options = new end
		end
	end
end)

test("cogs that pay back are bought early and left alone late", function()
	local function first(name, cost, round)
		return Core.PickUpgrade({ { name, cost, false } }, 30, {}, round, 25, false, 99, 0, 0).Kind
	end
	assert(first("Stack Overflow", 18, 5) == "Buy")
	assert(first("Botnet", 7, 1) == "Buy")
	assert(first("NFT", 14, 25) == "Start")
	assert(first("Pop-Up", 14, 5) == "Start" and first("Pop-Up", 14, 14) == "Buy")
end)

test("quests: blue over red, and a hopeless pair is rerolled only with rerolls left", function()
	local blue = { Tasks = { { Type = "Collect Pollen", Color = "Blue" } }, Reward = 12 }
	local red = { Tasks = { { Type = "Collect Pollen", Color = "Red" }, { Type = "Collect Pollen", Zone = "Rose Field" } }, Reward = 14 }
	assert(Core.PickQuest({ red, blue }, 14, true, 0) == 2)
	local awful = { Tasks = { red.Tasks[1], red.Tasks[2], { Type = "Collect Pollen", Zone = "Pepper Patch" } }, Reward = 15 }
	assert(Core.PickQuest({ awful, awful }, 20, true, 1) == nil)
	assert(Core.PickQuest({ awful, awful }, 20, true, 0) == 1)
end)

test("bees: Tadpole over Diamond, one Buoyant, not a third Music", function()
	assert(Core.PickBee({ "Diamond", "Tadpole", "Honey", "Stubborn" }, {}, 3) == 2)
	assert(Core.PickBee({ "Tadpole", "Buoyant" }, {}, 8) == 2)
	assert(Core.PickBee({ "Tadpole", "Buoyant" }, { Buoyant = 1 }, 8) == 1)
	assert(Core.PickBee({ "Music", "Tadpole" }, { Music = 2 }, 5) == 2)
	assert(Core.PickBee({ "NewBee" }, {}, 5) == 1)
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
