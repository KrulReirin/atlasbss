--!strict
-- Quest farming choices with no Roblox access (tests/quests.test.luau).

type Quest = { Type: string, Type2: string?, Field: string?, Color: string?, Theme: string?, Title: string }
type Fields = { [string]: { string } } --colour -> unlocked fields

-- Best fields first when "Best ... Field" is on Auto.
const AUTO: { [string]: { string } } = {
	Blue = { "Pine Tree Forest", "Stump Field", "Bamboo Field", "Blue Flower Field" },
	Red = { "Rose Field", "Pepper Patch", "Strawberry Field", "Mushroom Field" },
	White = { "Pumpkin Patch", "Coconut Field", "Pineapple Patch", "Spider Field", "Sunflower Field", "Dandelion Field" },
}

const MOBS: { [string]: string } = {
	Ladybug = "ladybug",
	["Rhino Beetle"] = "beetle",
	Spider = "spider",
	Mantis = "mantis",
	Scorpion = "scorpion",
	Werewolf = "werewolf",
}

const function ColorField(color: string, values: { [string]: any }, fields: Fields): string?
	const unlocked = fields[color]
	if not unlocked then
		return nil
	end

	const chosen = values[`quest_best_{string.lower(color)}_field`]
	if chosen and chosen ~= "Auto" and table.find(unlocked, chosen) then
		return chosen
	end

	for _, name in AUTO[color] or {} do
		if table.find(unlocked, name) then
			return name
		end
	end
	return unlocked[1]
end

const function advances(quest: Quest, field: string, fields: Fields): boolean
	if quest.Field then
		return quest.Field == field
	end
	const list = if quest.Color then fields[quest.Color] else nil
	return list ~= nil and table.find(list, field) ~= nil
end

-- The field that moves the most quests at once. The current field wins a tie, so we do not walk
-- back and forth. Christmas quests come first when asked.
const function PickField(
	list: { Quest },
	values: { [string]: any },
	fields: Fields,
	current: string?,
	closed: { [string]: boolean? }?
): (string?, Quest?)
	--a closed field is left out, so a colour quest goes to the next best field
	const open: Fields = {}
	for color, names in fields do
		const list_open = {}
		for _, name in names do
			if not (closed and closed[name]) then
				table.insert(list_open, name)
			end
		end
		open[color] = list_open
	end

	local best_field: string?
	local best_quest: Quest?
	local best_score = 0

	for index, quest in list do
		const field = quest.Field or (if quest.Color then ColorField(quest.Color, values, open) else nil)
		if not field or closed and closed[field] then
			continue
		end

		local score = 0
		for _, other in list do
			if advances(other, field, fields) then
				score += 1
				if values.quest_xmas_prio and other.Theme == "Xmas" then
					score += 100
				end
			end
		end

		score += (if field == current then 0.5 else 0) - index * 0.0001
		if score > best_score then
			best_score = score
			best_field = field
			best_quest = quest
		end
	end

	return best_field, best_quest
end

-- Setting ids of the mobs that active quests still need.
const function WantedMobs(priority: { { Type: string, MonsterType: string? } }): { [string]: boolean? }
	const wanted = {}
	for _, quest in priority do
		if quest.Type == "Mob" and quest.MonsterType then
			const id = MOBS[quest.MonsterType]
			if id then
				wanted[id] = true
			end
		end
	end
	return wanted
end

-- "In Mushroom Field" -> "Mushroom Field". Other tags ("Treat", "Ability") are not about a place.
const function TokenField(tag: any): string?
	return if type(tag) == "string" then string.match(tag, "^In (.+ .+)$") else nil
end

-- How many plain Treats the active quests still need, never more than we hold. Rare treats are never used.
const function TreatsToFeed(priority: { { Type: string, Progress: { number }? } }, held: number?): number
	local needed = 0
	for _, quest in priority do
		const progress = quest.Progress
		if quest.Type == "Feed" and progress then
			needed = math.max(needed, math.ceil((progress[3] or 0) - (progress[2] or 0)))
		end
	end
	return math.min(needed, held or 0)
end

-- Position of the lowest level bee, as numbers.
const function LowestBee(honeycomb: { [string]: { [string]: any } }): (number?, number?)
	local best_x, best_y, best_level
	for column, cells in honeycomb do
		for row, cell in cells do
			if type(cell) == "table" and cell.Type and (not best_level or (cell.Lvl or 1) < best_level) then
				best_x = tonumber(string.sub(column, 2))
				best_y = tonumber(string.sub(row, 2))
				best_level = cell.Lvl or 1
			end
		end
	end
	return best_x, best_y
end

return {
	LowestBee = LowestBee,
	TokenField = TokenField,
	TreatsToFeed = TreatsToFeed,
	ColorField = ColorField,
	PickField = PickField,
	WantedMobs = WantedMobs,
}
