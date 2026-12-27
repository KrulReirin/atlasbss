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
	current: string?
): (string?, Quest?)
	local best_field: string?
	local best_quest: Quest?
	local best_score = 0

	for index, quest in list do
		const field = quest.Field or (if quest.Color then ColorField(quest.Color, values, fields) else nil)
		if not field then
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

return {
	ColorField = ColorField,
	PickField = PickField,
	WantedMobs = WantedMobs,
}
