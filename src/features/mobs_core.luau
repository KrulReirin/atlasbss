--!strict
-- Mob choice with no Roblox access, so tests/mobs.test.luau can run it offline.

type Point = { X: number, Z: number }
type MobTarget = { Field: string, Spawners: { string } }

-- Spawner name in workspace.MonsterSpawners -> setting id and the field where the mob is fought.
const SPAWNERS: { [string]: { Setting: string, Field: string } } = {
	MushroomBush = { Setting = "ladybug", Field = "Mushroom Field" },
	["Ladybug Bush"] = { Setting = "ladybug", Field = "Clover Field" },
	["Ladybug Bush 2"] = { Setting = "ladybug", Field = "Strawberry Field" },
	["Ladybug Bush 3"] = { Setting = "ladybug", Field = "Strawberry Field" },
	["Rhino Bush"] = { Setting = "beetle", Field = "Clover Field" },
	["Rhino Cave 1"] = { Setting = "beetle", Field = "Blue Flower Field" },
	["Rhino Cave 2"] = { Setting = "beetle", Field = "Bamboo Field" },
	["Rhino Cave 3"] = { Setting = "beetle", Field = "Bamboo Field" },
	PineappleBeetle = { Setting = "beetle", Field = "Pineapple Patch" },
	PineappleMantis1 = { Setting = "mantis", Field = "Pineapple Patch" },
	ForestMantis1 = { Setting = "mantis", Field = "Pine Tree Forest" },
	ForestMantis2 = { Setting = "mantis", Field = "Pine Tree Forest" },
	["Spider Cave"] = { Setting = "spider", Field = "Spider Field" },
	RoseBush = { Setting = "scorpion", Field = "Rose Field" },
	RoseBush2 = { Setting = "scorpion", Field = "Rose Field" },
	WerewolfCave = { Setting = "werewolf", Field = "Cactus Field" },
}

-- Nearest field with something to kill, with every ready mob of that field in one visit.
-- `wanted` holds setting ids that quests ask for on top of the player's own switches.
const function Next(
	values: { [string]: any },
	wanted: { [string]: boolean? },
	is_ready: (string) -> boolean,
	blocked: { [string]: boolean? },
	from: Point,
	field_position: (string) -> Point?
): MobTarget?
	const by_field: { [string]: { string } } = {}
	for spawner, data in SPAWNERS do
		if (values[data.Setting] == true or wanted[data.Setting]) and not blocked[spawner] and is_ready(spawner) then
			const list = by_field[data.Field] or {}
			by_field[data.Field] = list
			table.insert(list, spawner)
		end
	end

	local best: MobTarget?
	local best_distance = math.huge
	for field, spawners in by_field do
		const pos = field_position(field)
		if pos then
			const dx, dz = pos.X - from.X, pos.Z - from.Z
			const distance = dx * dx + dz * dz
			if distance < best_distance then
				table.sort(spawners)
				best_distance = distance
				best = { Field = field, Spawners = spawners }
			end
		end
	end
	return best
end

--- Groups mob fields into outings: every ready field in one go, then none for a while. Small mobs come back
--- after five minutes, so without a pause the trips never end.
--- `ready` says whether a mob is ready now; returns whether to go.
const function Outings(): { Go: (ready: boolean, now: number, pause_seconds: number) -> boolean, Reset: () -> () }
	local out = false
	local ended: number?

	return {
		Go = function(ready, now, pause_seconds)
			if not ready then
				if out then
					out = false
					ended = now
				end
				return false
			end
			if not out and ended and now - ended < pause_seconds then
				return false
			end
			out = true
			return true
		end,
		Reset = function()
			out = false
			ended = nil
		end,
	}
end

--- A mob needs a moment to appear after its timer ends: ready counts only after `seconds` in a row.
const function Settled(seconds: number): (name: string, ready: boolean, now: number) -> boolean
	const since: { [string]: number? } = {}
	return function(name, ready, now)
		if not ready then
			since[name] = nil
			return false
		end
		const first = since[name] or now
		since[name] = first
		return now - first >= seconds
	end
end

return {
	Settled = Settled,
	SPAWNERS = SPAWNERS,
	Next = Next,
	Outings = Outings,
}
