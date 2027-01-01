-- lune run tests/progression.test.luau
-- The route must reach its end from any start, never spend a material that is not allowed,
-- never buy gear that is worse than owned gear, and never plan an egg without a free cell.
local fs = require("@lune/fs")
local process = require("@lune/process")
local luau = require("@lune/luau")

local source = fs.readFile("src/features/progression_core.luau")
source = source:gsub("%f[%w_]const function", "local function"):gsub("%f[%w_]const ", "local ")
local Core = luau.load(source, { debugName = "progression_core" })()

local shops = fs.readFile("src/movement/shops.luau")
for _, step in Core.Blue do
	assert(shops:find(step.Shop, 1, true), `{step.Type}: unknown shop {step.Shop}`)
end

local NEEDS = {
	["Blue Guard"] = { "Blueberry", "RoyalJelly" },
	["Diamond Mask"] = { "Glitter" },
	["Tide Popper"] = { "BlueExtract" },
	["Helmet"] = { "Pineapple" },
}
local function cost(step)
	local list = { { Category = "Honey", Amount = 100 } }
	for _, material in NEEDS[step.Type] or {} do
		table.insert(list, { Category = "Eggs", Type = material, Amount = 5 })
	end
	return list
end

local function rank(name: string): number
	for i, step in Core.Blue do
		if step.Type == name then return i end
	end
	return 0
end

local random = Random and Random.new(7) or nil
local seed = 7
local function chance(p: number): boolean
	if random then return random:NextNumber() < p end
	seed = (seed * 1103515245 + 12345) % 2147483648
	return seed / 2147483648 < p
end

local function own(view, step)
	if step.Category == "Eggs" then
		assert(view.Items[step.Type] == nil, `{step.Type} bought twice`)
		view.Items[step.Type] = 0 --bought and planted
	else
		view.Owned[step.Type] = true
	end
end

for run = 1, 300 do
	local view = {
		Owned = {}, Bees = 1 + run % 40, Cells = 25, Honey = 1e9,
		Items = { Basic = run % 3, Blueberry = 100, RoyalJelly = 100, Glitter = 100, BlueExtract = 100 },
		Allowed = { Blueberry = chance(0.5), RoyalJelly = chance(0.5), BlueExtract = chance(0.5) },
		Cost = cost,
	}
	view.Cells = math.max(25, view.Bees)
	view.MaxCells = if run % 4 == 0 then 25 + run % 26 else nil
	local most = math.max(view.Cells, view.MaxCells or 50)
	for _, step in Core.Blue do
		if step.Slot and chance(0.2) then own(view, step) end
	end
	local before = table.clone(view.Items)

	local finished = false
	for _ = 1, 400 do
		local plan = Core.Next(Core.Blue, view)
		local step = plan.Step
		if not step then finished = true break end
		assert(plan.Ready)

		if step.Bees then
			assert(view.Bees < view.Cells, "egg without a free cell")
			if plan.Hatch then view.Items.Basic -= 1 end
			view.Bees += 1
		elseif step.Cells then
			view.Cells += 1
		else
			for name in view.Owned do
				for _, other in Core.Blue do
					if other.Type == name and other.Slot == step.Slot then
						assert(rank(name) < rank(step.Type), `{step.Type} is worse than {name}`)
					end
				end
			end
			own(view, step)
			for _, entry in cost(step) do
				if entry.Type then view.Items[entry.Type] -= entry.Amount end
			end
		end
	end
	assert(finished, "the route never ends")
	assert(view.Bees == most and view.Cells == most, `the hive has {view.Cells} slots, not {most}`)
	for name, amount in before do
		if name ~= "Basic" and not view.Allowed[name] then
			assert(view.Items[name] == amount, `spent {name} without permission`)
		end
	end
end

-- too little honey: wait for the next step instead of buying something else
-- A planter that stands in a field has a count of 0. It is owned, so it must not be bought again.
do
	local function next_with(items)
		local owned = {}
		for _, step in Core.Blue do
			if step.Category ~= "Eggs" then owned[step.Type] = true end
		end
		return Core.Next(Core.Blue, { Owned = owned, Bees = 50, Cells = 50, Honey = 1e9, Items = items, Allowed = {}, Cost = cost }).Step
	end
	local first = next_with({})
	assert(first and first.Type == "TackyPlanter" and not first.Bees, "a missing planter is bought")
	local second = next_with({ TackyPlanter = 0 })
	assert(second and second.Type == "Blue ClayPlanter", "a planted planter is not bought again")
	assert(next_with({ TackyPlanter = 0, ["Blue ClayPlanter"] = 1 }) == nil, "both owned")
end

local poor = Core.Next(Core.Blue, { Owned = {}, Bees = 1, Cells = 25, Honey = 99, Items = {}, Allowed = {}, Cost = cost })
assert(poor.Step.Type == "Vacuum" and not poor.Ready)

-- goals: only gear that is missing, better than owned gear, and paid with allowed materials
local goals = Core.Goals(Core.Blue, {
	Owned = { ["Diamond Mask"] = true }, Bees = 1, Cells = 25, Honey = 0, Items = {},
	Allowed = { Blueberry = true, RoyalJelly = true, Glitter = true, Pineapple = true }, Cost = cost,
})
assert(#goals == 1 and goals[1].Gear == "Blue Guard" and goals[1].Parts.Blueberry == 5 and goals[1].Parts.RoyalJelly == 5)

-- Gear the account may not buy yet (sprinklers need badges) must not hold the route back or ask for materials.
do
	local owned = {}
	for _, step in Core.Blue do
		if step.Category ~= "Eggs" and step.Type ~= "The Supreme Saturator" and step.Type ~= "Tide Popper" then
			owned[step.Type] = true
		end
	end
	local view = {
		Owned = owned, Bees = 50, Cells = 50, Honey = 150, Items = { TackyPlanter = 0, ["Blue ClayPlanter"] = 0, BlueExtract = 100 },
		Allowed = { BlueExtract = true }, Cost = cost,
		Locked = function(step) return step.Type == "The Supreme Saturator" end,
	}
	local plan = Core.Next(Core.Blue, view)
	assert(plan.Step and plan.Step.Type == "Tide Popper", "locked gear is passed over")
	assert(plan.Skipped[1] == "The Supreme Saturator")
	view.Locked = function() return true end
	assert(Core.Next(Core.Blue, view).Step == nil, "nothing left when all is locked")
	assert(#Core.Goals(Core.Blue, view) == 0, "no materials for locked gear")
end

print("progression: ok")
process.exit(0)
