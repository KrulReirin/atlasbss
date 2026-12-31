--!strict
-- Blender choices with no Roblox access, so tests/blender.test.luau can run it offline.

export type Recipe = { Time: number, Ingredients: { { Type: string, Amount: number, Category: string? } } }
export type Order = { Recipe: string, StartTime: number, Count: number }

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

--- Royal Jelly that is missing for the next order when more could be made with it, 0 when jelly is not the limit.
const function JellyNeed(
	wanted: { [string]: boolean? },
	recipes: { [string]: Recipe? },
	held: { [string]: number? },
	goal: number,
	batch: number,
	reserve: number
): number
	const plenty = table.clone(held)
	plenty.RoyalJelly = math.huge
	const name, count = Pick(wanted, recipes, plenty, goal, batch, reserve)
	const recipe = if name then recipes[name] else nil
	if not recipe then
		return 0
	end

	for _, part in recipe.Ingredients do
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
	JellyNeed = JellyNeed,
	TimeLeft = TimeLeft,
}
