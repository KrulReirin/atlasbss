-- Decides the next purchase of the upgrade route. No game access, so it can be tested offline.

export type Step = {
	Category: string,
	Type: string,
	Shop: string,
	Slot: string?, --gear of the same slot replaces each other, later in the route is better
	Bees: number?, --buy and hatch until the hive holds this many bees
	Cells: number?, --buy hive slots up to this many
}

export type Cost = { Category: string, Type: string?, Amount: number }

export type View = {
	Owned: { [string]: boolean? },
	Bees: number,
	Cells: number,
	MaxCells: number?, --no hive slots are bought above this
	Honey: number,
	Items: { [string]: number? },
	Allowed: { [string]: boolean? }, --materials the user lets the route spend
	Cost: (step: Step) -> { Cost }?,
	Locked: ((step: Step) -> boolean)?, --the shop does not sell it to this account yet, for example too few badges
}

--- Gear that is not owned yet, and what it costs besides honey
export type Goal = { Gear: string, Parts: { [string]: number } }

export type Plan = {
	Step: Step?,
	Honey: number, --price in honey, 0 when an owned egg is used
	Ready: boolean,
	Hatch: boolean?, --an owned egg only needs hatching
	Skipped: { string }, --gear left out because of its materials
}

const function gear(category: string, slot: string, name: string, shop: string): Step
	return { Category = category, Type = name, Shop = shop, Slot = slot }
end

--- A reusable planter. It is an item, and one account can only buy it once.
const function planter(name: string, shop: string): Step
	return { Category = "Eggs", Type = name, Shop = shop, Slot = name }
end

const function eggs(count: number): Step
	return { Category = "Eggs", Type = "Basic", Shop = "BasicEggShop", Bees = count }
end

const function cells(count: number): Step
	return { Category = "HiveSlot", Type = "Hive Slot", Shop = "Mountaintop", Cells = count }
end

-- stylua: ignore
const Blue: { Step } = {
	gear("Collector", "Tool", "Vacuum", "BasicShop"),
	gear("Accessory", "Bag", "Canister", "BasicShop"),
	eggs(10),
	gear("Accessory", "Belt", "Belt Pocket", "BasicShop"),
	gear("Accessory", "Hat", "Helmet", "BasicShop"),
	gear("Accessory", "Bag", "Compressor", "ProShop"),
	gear("Collector", "Tool", "Electro-Magnet", "ProShop"),
	gear("Accessory", "Right Shoulder", "Hasty Guard", "ProShop"),
	eggs(18),
	gear("Accessory", "Bag", "Port-O-Hive", "ProShop"),
	gear("Sprinkler", "Sprinkler", "Basic Sprinkler", "BadgeBearersGuild"),
	gear("Accessory", "Right Shoulder", "Blue Guard", "BlueHQ"),
	gear("Accessory", "Belt", "Belt Bag", "ProShop"),
	eggs(22),
	gear("Accessory", "Hat", "Propeller Hat", "ProShop"),
	gear("Accessory", "Boots", "Hiking Boots", "ProShop"),
	gear("Collector", "Tool", "Bubble Wand", "BlueHQ"),
	gear("Accessory", "Right Shoulder", "Elite Blue Guard", "BlueHQ"),
	eggs(25),
	gear("Accessory", "Bag", "Blue Port-O-Hive", "BlueHQ"),
	gear("Accessory", "Belt", "Mondo Belt Bag", "Mountaintop"),
	cells(27), eggs(27),
	gear("Sprinkler", "Sprinkler", "Silver Soakers", "BadgeBearersGuild"),
	gear("Collector", "Tool", "Golden Rake", "Mountaintop"),
	gear("Accessory", "Boots", "Beekeeper's Boots", "Mountaintop"),
	gear("Accessory", "Hat", "Beekeeper's Mask", "Mountaintop"),
	cells(30), eggs(30),
	gear("Accessory", "Right Shoulder", "Bucko Guard", "BlueHQ"),
	gear("Accessory", "Belt", "Honeycomb Belt", "MasterRoomShop"),
	cells(32), eggs(32),
	gear("Accessory", "Hat", "Bubble Mask", "BlueHQ"),
	gear("Collector", "Tool", "Porcelain Dipper", "Mountaintop"),
	cells(35), eggs(35),
	gear("Accessory", "Bag", "Porcelain Port-O-Hive", "Mountaintop"),
	gear("Sprinkler", "Sprinkler", "Golden Gushers", "BadgeBearersGuild"),
	planter("TackyPlanter", "DapperPlanterShop"),
	planter("Blue ClayPlanter", "BlueHQ"),
	cells(40), eggs(40),
	gear("Accessory", "Right Shoulder", "Cobalt Guard", "MasterRoomShop"),
	gear("Accessory", "Left Shoulder", "Crimson Guard", "MasterRoomShop"),
	cells(42), eggs(42),
	gear("Sprinkler", "Sprinkler", "Diamond Drenchers", "BadgeBearersGuild"),
	cells(44), eggs(44),
	gear("Accessory", "Hat", "Diamond Mask", "DiamondMaskShop"),
	cells(45), eggs(45),
	gear("Accessory", "Boots", "Coconut Clogs", "CoconutShop"),
	gear("Accessory", "Bag", "Coconut Canister", "CoconutShop"),
	gear("Accessory", "Belt", "Petal Belt", "Petal Shop"),
	cells(46), eggs(46),
	gear("Sprinkler", "Sprinkler", "The Supreme Saturator", "BadgeBearersGuild"),
	cells(50), eggs(50),
	gear("Collector", "Tool", "Tide Popper", "BlueHQ"),
	gear("Accessory", "Belt", "Coconut Belt", "CoconutShop"),
}

--- True when the step needs nothing: owned, replaced by better gear, or its count is reached
const function done(route: { Step }, index: number, view: View): boolean
	const step = route[index]

	if step.Cells then
		return view.Cells >= math.min(step.Cells, view.MaxCells or math.huge)
	elseif step.Bees then
		return view.Bees >= step.Bees or view.Bees >= view.Cells
	end

	--a planted planter leaves a count of 0, one that was never bought has no entry
	if step.Category == "Eggs" then
		return view.Items[step.Type] ~= nil
	end

	for i = index, #route do
		const later = route[i]
		if later.Slot == step.Slot and view.Owned[later.Type] then
			return true
		end
	end
	return false
end

const function locked(step: Step, view: View): boolean
	return view.Locked ~= nil and view.Locked(step)
end

const function Next(route: { Step }, view: View): Plan
	const skipped = {}

	for index, step in route do
		if done(route, index, view) then
			continue
		end

		if step.Bees and (view.Items[step.Type] or 0) > 0 then
			return { Step = step, Honey = 0, Ready = true, Hatch = true, Skipped = skipped }
		end

		const costs = if locked(step, view) then nil else view.Cost(step)
		local honey = 0
		local blocked = costs == nil

		for _, cost in costs or {} do
			if cost.Category == "Honey" then
				honey += cost.Amount
			elseif
				not cost.Type
				or not view.Allowed[cost.Type]
				or (view.Items[cost.Type] or 0) < cost.Amount
			then
				blocked = true
			end
		end

		if blocked then
			table.insert(skipped, step.Type)
			continue
		end

		return { Step = step, Honey = honey, Ready = view.Honey >= honey, Skipped = skipped }
	end

	return { Honey = 0, Ready = false, Skipped = skipped }
end

--- The materials of every missing gear in route order. Gear that needs a material the user does not allow is left out.
const function Goals(route: { Step }, view: View): { Goal }
	const goals = {}

	for index, step in route do
		if step.Cells or step.Bees or done(route, index, view) or locked(step, view) then
			continue
		end

		const parts: { [string]: number } = {}
		local allowed = true
		for _, cost in view.Cost(step) or {} do
			if cost.Category == "Honey" then
				continue
			end
			if not cost.Type or not view.Allowed[cost.Type] then
				allowed = false
				break
			end
			parts[cost.Type] = (parts[cost.Type] or 0) + cost.Amount
		end

		if allowed and next(parts) then
			table.insert(goals, { Gear = step.Type, Parts = parts })
		end
	end

	return goals
end

return {
	Blue = Blue,
	Next = Next,
	Goals = Goals,
}
