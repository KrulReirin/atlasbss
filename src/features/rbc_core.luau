--!strict
-- Choices of the Robo Bear Challenge with no Roblox access (tests/rbc.test.luau).

export type Task = { Type: string, Amount: any, Zone: string?, Color: string?, AtHive: boolean?, MonsterType: string? }
export type Quest = { Tasks: { Task }, Reward: number? }
export type Upgrade = { any } --name, cost, locked
export type Target = { Kind: "Farm" | "Convert" | "Kill", Field: string?, Goo: boolean?, Monster: string?, Task: number }
type Levels = { [string]: number? }
type Fields = { [string]: string? } --field -> colour

const HOMEPAGE = { "Blue Flower Field", "Sunflower Field", "Dandelion Field", "Mushroom Field" }

-- Fields for a colour, best first, for a blue hive.
const COLOR_FIELDS: { [string]: { string } } = {
	Blue = { "Pine Tree Forest", "Blue Flower Field", "Bamboo Field" },
	Red = { "Mushroom Field", "Strawberry Field", "Rose Field" },
	White = { "Sunflower Field", "Dandelion Field", "Pumpkin Patch", "Spider Field" },
}
-- Fields with a lot of both colours.
const MIXED: { [string]: { string } } = {
	["Blue+White"] = { "Sunflower Field", "Pumpkin Patch" },
	["Blue+Red"] = { "Cactus Field" },
	["Red+White"] = { "Sunflower Field" },
}
const MIXED_LAST_ROUND = 10

-- How hard a task is for a blue hive, from the community guides.
const FIELD_DIFFICULTY: { [string]: number } = {
	["Pine Tree Forest"] = 2,
	["Blue Flower Field"] = 2,
	["Bamboo Field"] = 2,
	["Stump Field"] = 3,
	["Sunflower Field"] = 3,
	["Dandelion Field"] = 3,
	["Cactus Field"] = 4,
	["Mountain Top Field"] = 4,
	["Pumpkin Patch"] = 4,
	["Coconut Field"] = 4,
	["Clover Field"] = 5,
	["Pineapple Patch"] = 5,
	["Spider Field"] = 5,
	["Mushroom Field"] = 5.5,
	["Strawberry Field"] = 6,
	["Rose Field"] = 6,
	["Pepper Patch"] = 6.5,
}
const COLOR_DIFFICULTY: { [string]: number } = { Blue = 2, White = 3.5, Red = 6 }

const S, A, B, C = 10, 6, 3, 1
-- Worth of an upgrade for a blue hive without a trained Digital Bee.
const UPGRADES: { [string]: number? } = {
	Credit = S,
	["SSD: Blue"] = S,
	Multithread = S,
	Nullify = S,
	["Pop-Up"] = S,
	RGB = S,
	Bluetooth = S,
	["The Cloud"] = S,
	Optimize = S,
	Homepage = S,
	HDD = A,
	Saturate = A,
	Inject = A,
	["Virtual Pet"] = A,
	Bruteforce = A,
	["Fluid Simulation"] = A,
	["Stack Overflow"] = A,
	["Overfit: Blue"] = A,
	["Blue Screen"] = A,
	Expansion = A,
	Reboot = A,
	Torrent = A,
	Router = A,
	["Client-Side"] = A,
	["SSD: Red"] = B,
	["Overfit: White"] = B,
	--four of them were bought in one run and a blue hive gained nothing
	["Overfit: Red"] = C,
	Codec = B,
	Overclock = B,
	Network = B,
	Commit = B,
	["Base-15"] = B,
	Iterate = B,
	["SSD: White"] = B,
	Botnet = B,
	Subscribe = B,
	Corrupt = B,
	Defragment = B,
	F5 = B,
	RAM = B,
	Outsource = C,
	Crypto = C,
	["Pseudo-RNG"] = B,
	Bandwidth = B,
	Wifi = C,
	VPN = C,
	Sharpen = C,
	FOV = C,
	Equalize = C,
	beeBay = C,
	NFT = C,
	Refactor = C,
	GPU = C,
}
-- Cogs an upgrade gives (or costs) every round, per level.
const COGS: { [string]: number? } = {
	Credit = 2,
	["Stack Overflow"] = 10,
	NFT = 4,
	Crypto = 3,
	Botnet = 1,
	RAM = 1,
	Subscribe = 1,
	beeBay = 1,
	["Pop-Up"] = -4,
	F5 = -3,
	GPU = -4,
	Multithread = -1,
}
-- Upgrades that raise the capacity, for a Balloon Blessing after the run.
const CAPACITY: { [string]: number? } = {
	["The Cloud"] = 14,
	HDD = 14,
	["SSD: Blue"] = 13,
	Defragment = 12,
	Expansion = 11,
	Optimize = 11,
	["SSD: White"] = 2,
	Overclock = 0,
	["Overfit: Red"] = 0,
	Sharpen = 0,
	Crypto = 0,
}
const LATE = { ["Pop-Up"] = 12, F5 = 15, GPU = 18 }
const BUY_AT = 3
const COG_WORTH = 0.35
--losing cogs hurts less: by then the best upgrades are bought
const COG_LOSS = 0.1

--- What an upgrade is worth now; under BUY_AT it is not bought.
const function UpgradeValue(name: string, cost: number, level: number, round: number, last: number, capacity: boolean): number
	local value = UPGRADES[name] or 0
	if capacity and CAPACITY[name] then
		value = CAPACITY[name] :: number
	end
	if (LATE :: any)[name] and round < (LATE :: any)[name] then
		return 0
	end
	--the fourth copy of the same colour boost does less good than the first
	if level > 3 and not (capacity and CAPACITY[name]) then
		value *= 3 / level
	end

	const cogs = COGS[name]
	if cogs then
		const total = cogs * math.max(0, last - round + 1)
		value += if cogs > 0 then (total - cost) * COG_WORTH else total * COG_LOSS
	end
	return value
end

export type UpgradeAction = { Kind: "Buy" | "Lock" | "Reroll" | "Start", Index: number? }

--- The next click on the upgrade screen.
const function PickUpgrade(
	options: { any },
	cogs: number,
	levels: Levels,
	round: number,
	last: number,
	capacity: boolean,
	reroll_cost: number,
	rerolls: number,
	max_rerolls: number
): UpgradeAction
	local best, best_value: number?
	local wish, wish_value: number?

	for index, option in options do
		if type(option) ~= "table" then
			continue
		end
		const name, cost, locked = option[1], option[2], option[3]
		const value = UpgradeValue(name, cost, levels[name] or 0, round, last, capacity)
		if value < BUY_AT then
			continue
		end
		if cost <= cogs then
			if not best_value or value > best_value then
				best, best_value = index, value
			end
		elseif value >= A and not locked and (not wish_value or value > wish_value) then
			wish, wish_value = index, value
		end
	end

	if best then
		return { Kind = "Buy", Index = best }
	end
	--only worth it when something can still be bought afterwards
	if rerolls < max_rerolls and cogs >= reroll_cost + 8 then
		return { Kind = if wish then "Lock" else "Reroll", Index = wish }
	end
	if wish then
		return { Kind = "Lock", Index = wish }
	end
	return { Kind = "Start" }
end

-- Bees, best first. Music and Tabby help most while the swarm is small.
const EARLY = {
	"Digital", "Bear", "Vicious", "Tabby", "Music", "Bubble", "Basic", "Bumble", "Bucko", "Tadpole", "Looker",
	"Hasty", "Buoyant", "Commander", "Puppy", "Rad", "Riley", "Shy", "Cool", "Honey", "Stubborn", "Festive", "Gummy", "Diamond",
}
const LATER = {
	"Bear", "Vicious", "Digital", "Bubble", "Basic", "Tabby", "Bucko", "Bumble", "Tadpole", "Music", "Commander",
	"Hasty", "Looker", "Buoyant", "Rad", "Puppy", "Riley", "Shy", "Cool", "Honey", "Stubborn", "Festive", "Gummy", "Diamond",
}
const LATER_ROUND = 10

--- Index of the bee to add. `active` counts the types that already fly.
const function PickBee(types: { string }, active: { [string]: number? }, round: number): number
	const order = if round < LATER_ROUND then EARLY else LATER
	local best, best_rank = 1, math.huge
	for index, name in types do
		local rank: number = table.find(order, name) or #order + 1
		--one gifted Buoyant brings the hive bonus, one Music keeps Focus going
		if name == "Buoyant" and not active.Buoyant and round > 4 then
			rank = 7.5
		elseif name == "Music" and (active.Music or 0) >= 2 then
			rank += 12
		end
		if rank < best_rank then
			best, best_rank = index, rank
		end
	end
	return best
end

--- Needs a trip to the hive.
const function AtHive(task: Task): boolean
	return task.Type == "Convert Pollen" or task.Type == "Make Honey"
end

const function difficulty(task: Task, round: number, goo: boolean): number
	if task.Type == "Collect Goo" then
		if not goo then
			return 9
		end
		return (if task.Color == "Red" then 4 else 1) + (if task.Zone then (FIELD_DIFFICULTY[task.Zone] or 5) / 4 else 0)
	elseif AtHive(task) then
		return if task.Type == "Convert Pollen" and not task.AtHive then 2 elseif round < 11 then 2.5 elseif round < 16 then 4 else 7
	elseif task.Type == "Collect Pollen" then
		if task.Zone then
			return (FIELD_DIFFICULTY[task.Zone] or 6) + (if task.Color == "Red" then 2 else 0)
		end
		return if task.Color then COLOR_DIFFICULTY[task.Color] or 4 else 2
	elseif task.Type == "Defeat Monsters" then
		return 5
	end
	return 8
end

const function QuestScore(quest: Quest, round: number, goo: boolean): number
	local sum = 0
	for _, entry in quest.Tasks do
		sum += difficulty(entry, round, goo)
	end
	--cogs matter while there is a lot left to buy
	const cogs = (quest.Reward or 0) * (if round < 10 then 0.3 else 0.15)
	return cogs - sum
end

const HOPELESS = -11

--- Index of the quest to take, or nil to ask for new ones.
const function PickQuest(quests: { Quest }, round: number, goo: boolean, rerolls: number): number?
	local best, best_score = 1, -math.huge
	for index, quest in quests do
		const score = QuestScore(quest, round, goo)
		if score > best_score then
			best, best_score = index, score
		end
	end
	return if rerolls > 0 and best_score < HOPELESS then nil else best
end

const function advances(task: Task, field: string, colors: Fields): boolean
	if task.Zone then
		return task.Zone == field
	elseif task.Color then
		return colors[field] == task.Color
	end
	return true
end

--- What to do now. `done` says which tasks are finished; `bag` is the filled part of the bag, 0 to 1.
const function Plan(
	tasks: { Task },
	done: { boolean },
	round: number,
	levels: Levels,
	colors: Fields,
	bag: number,
	current: string?
): Target?
	local convert, kill: number?
	const farm: { number } = {}
	const candidates: { string } = {}

	const function add(name: string)
		if not table.find(candidates, name) then
			table.insert(candidates, name)
		end
	end

	const open_colors: { [string]: boolean? } = {}
	for index, entry in tasks do
		if done[index] then
			continue
		end
		if AtHive(entry) then
			convert = index
		elseif entry.Type == "Defeat Monsters" then
			kill = index
		else
			table.insert(farm, index)
			if entry.Color and not entry.Zone then
				open_colors[entry.Color] = true
			end
		end
	end

	if convert and bag >= 0.9 then
		return { Kind = "Convert", Task = convert }
	elseif kill then
		return { Kind = "Kill", Task = kill, Monster = tasks[kill].MonsterType }
	elseif #farm == 0 then
		if convert then
			return { Kind = "Farm", Field = "Pine Tree Forest", Task = convert }
		end
		return nil
	end

	const mixed: { [string]: boolean? } = {}
	if round <= MIXED_LAST_ROUND then
		for pair, names in MIXED do
			const a, b = string.match(pair, "(%a+)%+(%a+)")
			if a and b and open_colors[a] and open_colors[b] then
				for _, name in names do
					mixed[name] = true
					add(name)
				end
			end
		end
	end

	const home = (levels.Homepage or 0) >= 2
	for _, index in farm do
		const entry = tasks[index]
		if entry.Zone then
			add(entry.Zone)
		elseif entry.Color then
			if home then
				for _, name in HOMEPAGE do
					if colors[name] == entry.Color then
						add(name)
					end
				end
			end
			for _, name in COLOR_FIELDS[entry.Color] or {} do
				add(name)
			end
		else
			add("Pine Tree Forest")
		end
	end

	--the field that moves the most tasks; staying put wins a tie
	local best: string?
	local best_count = 0
	for _, name in candidates do
		if not colors[name] then
			continue
		end
		local count = if mixed[name] then 2 else 0
		if not mixed[name] then
			for _, index in farm do
				if advances(tasks[index], name, colors) then
					count += 1
				end
			end
		end
		if name == current then
			count += 0.5
		end
		if count > best_count then
			best, best_count = name, count
		end
	end
	if not best then
		return nil
	end

	local goo = false
	local first = farm[1]
	for _, index in farm do
		if mixed[best] or advances(tasks[index], best, colors) then
			first = index
			goo = goo or tasks[index].Type == "Collect Goo"
		end
	end
	return { Kind = "Farm", Field = best, Goo = goo, Task = first }
end

--- Field for a kill quest. `spots` are the living robots.
const function KillField(
	spots: { { Field: string, Distance: number } },
	tasks: { Task },
	done: { [number]: boolean },
	colors: Fields
): string?
	local best: string?
	local best_way = math.huge
	for _, spot in spots do
		local way = spot.Distance
		for index, entry in tasks do
			if not done[index] and entry.Type == "Collect Pollen" and advances(entry, spot.Field, colors) then
				way *= 0.3
				break
			end
		end
		if way < best_way then
			best, best_way = spot.Field, way
		end
	end
	return best
end

--on the way to the hive bees and tokens convert a part of the bag, which does not count
const SPARE = 1.5

--- How full the bag is for a quest that still needs `missing` pollen converted: 1 is enough to go.
const function BagShare(pollen: number, capacity: number, missing: number?): number
	const wanted = if missing then math.min(capacity, missing * SPARE) else capacity
	return pollen / math.max(1, wanted)
end

const function RerollCost(rerolls: number, round: number): number
	const base = 4 + 8 * (round - 1) / 24
	return math.floor(base + base * 0.5 * rerolls + 0.5)
end

return {
	KillField = KillField,
	AtHive = AtHive,
	BagShare = BagShare,
	UpgradeValue = UpgradeValue,
	PickUpgrade = PickUpgrade,
	PickBee = PickBee,
	PickQuest = PickQuest,
	QuestScore = QuestScore,
	Plan = Plan,
	RerollCost = RerollCost,
	UPGRADES = UPGRADES,
}
