--!strict
-- Blender choices with no Roblox access, so tests/blender.test.luau can run it offline.

export type Recipe = { Time: number, Ingredients: { { Type: string, Amount: number, Category: string? } } }
export type Goal = { Gear: string, Parts: { [string]: number } }
export type Order = { Recipe: string, StartTime: number, Count: number }

const MAX_DEPTH = 6

--- Most that the ingredients allow when `reserve` of each has to stay.
const function MaxCount(recipe: Recipe, held: { [string]: number? }, reserve: number): number
	local most = math.huge
	for _, part in recipe.Ingredients do
		most = math.min(most, math.floor(((held[part.Type] or 0) - reserve) / part.Amount))
	end
	return if most == math.huge then 0 else math.max(most, 0)
end

--- The next order: the wanted item with the lowest stock below `goal` that can be made.
const function Pick(
	wanted: { [string]: boolean? },
	recipes: { [string]: Recipe? },
	held: { [string]: number? },
	goal: number,
	batch: number,
	reserve: number
): (string?, number)
	local best: string?
	local best_count = 0

	for name, on in wanted do
		const recipe, stock = recipes[name], held[name] or 0
		if not on or not recipe or stock >= goal then
			continue
		end

		const count = math.min(goal - stock, batch, MaxCount(recipe, held, reserve))
		if count < 1 then
			continue
		end

		const best_stock = if best then held[best] or 0 else math.huge
		if stock < best_stock or stock == best_stock and best and name < best then
			best, best_count = name, count
		end
	end
	return best, best_count
end

--- What has to be made for one gear, ingredients before the items made of them.
--- The second value is false when something is missing that the Blender cannot make.
const function Chain(
	parts: { [string]: number },
	recipes: { [string]: Recipe? },
	held: { [string]: number? },
	allowed: { [string]: boolean? },
	reserve: number
): ({ { Name: string, Count: number } }, boolean)
	const pool = table.clone(held)
	const steps: { { Name: string, Count: number } } = {}
	const by_name: { [string]: { Name: string, Count: number } } = {}
	local complete = true

	--what the gear itself costs is set aside first, so that no ingredient is taken out of it
	const missing: { [string]: number } = {}
	for name, amount in parts do
		const have = pool[name] or 0
		pool[name] = math.max(0, have - amount)
		if have < amount then
			missing[name] = amount - have
		end
	end

	const function make(name: string, count: number, depth: number)
		const recipe = recipes[name]
		if not recipe or not allowed[name] or depth > MAX_DEPTH then
			complete = false
			return
		end

		for _, part in recipe.Ingredients do
			const need = part.Amount * count
			--below the reserve this is negative, and the reserve is made as well
			const used = math.min((pool[part.Type] or 0) - reserve, need)
			pool[part.Type] = (pool[part.Type] or 0) - used
			if used < need then
				make(part.Type, need - used, depth + 1)
			end
		end

		const step = by_name[name]
		if step then
			step.Count += count
		else
			const new = { Name = name, Count = count }
			by_name[name] = new
			table.insert(steps, new)
		end
	end

	const names = {}
	for name in missing do
		table.insert(names, name)
	end
	table.sort(names)
	for _, name in names do
		make(name, missing[name], 1)
	end
	return steps, complete
end

--- The next order for the gear in `goals`, which are in the order of the route.
--- Gear that can be finished comes first; for the rest the Blender makes what it can.
--- `caps` is the most that the bag holds of an item, for items with a limit.
const function PickForGear(
	goals: { Goal },
	recipes: { [string]: Recipe? },
	held: { [string]: number? },
	allowed: { [string]: boolean? },
	batch: number,
	reserve: number,
	caps: { [string]: number? }?
): (string?, number, string?)
	for _, only_complete in { true, false } do
		for _, goal in goals do
			const _, complete = Chain(goal.Parts, recipes, held, allowed, reserve)
			if complete ~= only_complete then
				continue
			end

			--one batch of each part at a time: otherwise the ingredients for all of them come first, for days
			const round: { [string]: number } = {}
			for name, amount in goal.Parts do
				round[name] = math.min(amount, (held[name] or 0) + batch)
			end
			const steps = Chain(round, recipes, held, allowed, reserve)

			const used: { [string]: number } = {}
			for _, step in steps do
				const recipe = recipes[step.Name]
				for _, part in if recipe then recipe.Ingredients else {} do
					used[part.Type] = (used[part.Type] or 0) + part.Amount * step.Count
				end
			end

			const spare = table.clone(held)
			for name, amount in goal.Parts do
				--when the bag cannot hold both, the ingredients go first and the gear's own share is saved up last
				const cap = if caps then caps[name] else nil
				if not cap or not used[name] or amount + used[name] + reserve <= cap then
					spare[name] = (spare[name] or 0) - amount
				end
			end
			for _, step in steps do
				const recipe = recipes[step.Name]
				const count = if recipe then math.min(step.Count, batch, MaxCount(recipe, spare, reserve)) else 0
				if count >= 1 then
					return step.Name, count, goal.Gear
				end
			end
		end
	end
	return nil, 0, nil
end

--- Royal Jelly that is missing for `count` of a recipe.
const function JellyFor(recipe: Recipe?, count: number, held: { [string]: number? }, reserve: number): number
	for _, part in if recipe then recipe.Ingredients else {} do
		if part.Type == "RoyalJelly" then
			return math.max(0, count * part.Amount + reserve - (held.RoyalJelly or 0))
		end
	end
	return 0
end

--- Seconds until an order is finished. The blender runs on the play time of the account.
const function TimeLeft(order: Order, recipe: Recipe, playtime: number): number
	return math.max(0, order.StartTime + order.Count * recipe.Time - playtime)
end

return {
	MaxCount = MaxCount,
	Pick = Pick,
	Chain = Chain,
	PickForGear = PickForGear,
	JellyFor = JellyFor,
	TimeLeft = TimeLeft,
}
