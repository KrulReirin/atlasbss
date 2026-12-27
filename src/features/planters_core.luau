--!strict
-- Planter decisions with no Roblox access, so tests/planters.test.luau can run them offline.

type Def = {
	MaxGrowth: number,
	Reusable: boolean?,
	GrowthMultipliers: { Colors: { [string]: number }?, Zones: { [string]: number }? }?,
	NectarMultipliers: { [string]: number }?,
}

type Planted = {
	ID: number,
	Type: string,
	Field: string?,
	Growth: number,
	Puffshroom: boolean?,
}

type World = {
	Defs: { [string]: Def },
	Planted: { Planted },
	Inventory: { [string]: number? },
	Fields: { [string]: boolean? }, --unlocked fields
	FieldColor: { [string]: string? },
	NectarFields: { [string]: { string } },
	NectarHours: { [string]: number? }, --hours left on each nectar buff
	Blocked: { [string]: boolean? }, --"Type|Field" pairs that just failed
}

-- Kept by the caller between calls.
type Memory = {
	Cycle: number?,
	Draining: boolean?,
	LastField: { [number]: string? }, --manual: last field used by each slot
}

type Action = {
	Kind: "harvest" | "plant",
	Type: string,
	Field: string?,
	ID: number?,
	Slot: number?,
}

type Values = { [string]: any }

const MAX_PLANTED = 3
const NECTARS = { "Comforting", "Motivating", "Satisfying", "Refreshing", "Invigorating" }

-- Most useful first, from the pollen bonus and production mods in NectarTypes.
const PRESETS: { [string]: { string } } = {
	Blue = { "Comforting", "Motivating", "Refreshing", "Satisfying", "Invigorating" },
	Red = { "Invigorating", "Refreshing", "Motivating", "Satisfying", "Comforting" },
	White = { "Satisfying", "Comforting", "Motivating", "Refreshing", "Invigorating" },
}

-- Config stores "Blue Clay Planter"; the game keys planters as "Blue Clay" and "Plenty".
const function TypeOf(name: string): string
	if name == "The Planter Of Plenty" then
		return "Plenty"
	end
	return (string.gsub(name, " Planter$", ""))
end

const function DisplayName(type_name: string): string
	return if type_name == "Plenty" then "The Planter Of Plenty" else type_name .. " Planter"
end

const function GrowthMultiplier(def: Def, field: string?, color: string?): number
	const mults = def.GrowthMultipliers
	if not mults or not field then
		return 1
	end

	const zone = mults.Zones and mults.Zones[field] or 1
	const by_color = if color and mults.Colors then mults.Colors[color] or 1 else 1
	return zone * by_color
end

const function GrownHours(world: World, planted: Planted): number
	const def = world.Defs[planted.Type]
	if not def then
		return 0
	end

	const field = planted.Field
	const speed = GrowthMultiplier(def, field, if field then world.FieldColor[field] else nil)
	return planted.Growth * def.MaxGrowth / speed / 3600
end

const function is_ready(values: Values, prefix: string, world: World, planted: Planted): boolean
	if values[prefix .. "ignore_smoking"] and planted.Puffshroom then
		return false
	end

	--the nectar id is spelled differently; renaming it would break saved presets
	const by_percent = if prefix == "planters_nectar_" then "harvest_atpercentage" else "harvest_at_percentage"

	return planted.Growth >= 1
		or values[prefix .. by_percent] and planted.Growth * 100 >= values[prefix .. "harvest_at"]
		or values[prefix .. "harvest_after_time"] and GrownHours(world, planted) >= values[prefix .. "time_to_harvest"]
		or false
end

const function can_plant(world: World, type_name: string, field: string): boolean
	if
		#world.Planted >= MAX_PLANTED
		or not world.Defs[type_name]
		or not world.Fields[field]
		or world.Blocked[`{type_name}|{field}`]
		or (world.Inventory[type_name] or 0) < 1
	then
		return false
	end

	for _, planted in world.Planted do
		if planted.Type == type_name or planted.Field == field then
			return false
		end
	end
	return true
end

const function harvest(planted: Planted): Action
	return { Kind = "harvest", Type = planted.Type, Field = planted.Field, ID = planted.ID }
end

const function find_planted(world: World, type_name: string): Planted?
	for _, planted in world.Planted do
		if planted.Type == type_name then
			return planted
		end
	end
	return nil
end

const function manual(values: Values, world: World, memory: Memory): Action?
	const plants: { Action } = {}

	for slot = 1, MAX_PLANTED do
		const prefix = `planters_manual_planter{slot}_`
		const type_name = TypeOf(values[prefix .. "planter"] or "None")
		const planted = find_planted(world, type_name)

		if planted then
			if values[prefix .. "harvest"] and is_ready(values, prefix, world, planted) then
				return harvest(planted)
			end
		elseif values[prefix .. "plant"] then
			const fields = {}
			local last = 0
			for i = 1, 4 do
				const field = values[prefix .. "field" .. i]
				if field and field ~= "None" then
					table.insert(fields, field)
					if field == memory.LastField[slot] then
						last = #fields
					end
				end
			end

			for i = 1, #fields do
				const field = fields[(last + i - 1) % #fields + 1]
				if can_plant(world, type_name, field) then
					table.insert(plants, { Kind = "plant", Type = type_name, Field = field, Slot = slot })
					break
				end
			end
		end
	end

	return plants[1]
end

const function cycle_entries(values: Values, index: number): { { Type: string, Field: string } }
	const prefix = `planters_cycles_cycle{index}_`
	const entries = {}
	for i = 1, MAX_PLANTED do
		const name = values[prefix .. "planter" .. i]
		const field = values[prefix .. "field" .. i]
		if name and name ~= "None" and field and field ~= "None" then
			table.insert(entries, { Type = TypeOf(name), Field = field })
		end
	end
	return entries
end

-- The running cycle is read back from what is in the ground, so a rejoin resumes it.
-- A cycle is harvested completely before the next one is planted.
const function cycles(values: Values, world: World, memory: Memory): Action?
	const filled: { number } = {}
	local current: number?
	local best = 0

	for index = 1, 5 do
		const entries = cycle_entries(values, index)
		if #entries == 0 then
			continue
		end
		table.insert(filled, index)

		local score = 0
		for _, entry in entries do
			const planted = find_planted(world, entry.Type)
			if planted and planted.Field == entry.Field then
				score += 1
			end
		end

		if score > best or score > 0 and score == best and index == memory.Cycle then
			best = score
			current = index
		end
	end

	if #filled == 0 then
		return nil
	end

	if current then
		if memory.Cycle ~= current then
			memory.Cycle = current
			memory.Draining = false
		end

		const prefix = `planters_cycles_cycle{current}_`
		for _, entry in cycle_entries(values, current) do
			const planted = find_planted(world, entry.Type)
			if planted and planted.Field == entry.Field and is_ready(values, prefix, world, planted) then
				memory.Draining = true
				return harvest(planted)
			end
		end
	else
		const position = table.find(filled, memory.Cycle or 0)
		if not position then
			memory.Cycle = filled[1]
		elseif memory.Draining then
			memory.Cycle = filled[position % #filled + 1]
		end
		memory.Draining = false
	end

	if not memory.Draining then
		for _, entry in cycle_entries(values, assert(memory.Cycle)) do
			if can_plant(world, entry.Type, entry.Field) then
				return { Kind = "plant", Type = entry.Type, Field = entry.Field }
			end
		end
	end

	-- Planters from outside the cycle hold a slot, so clear them once they are fully grown.
	for _, planted in world.Planted do
		if planted.Growth >= 1 then
			local ours = false
			for _, entry in cycle_entries(values, assert(memory.Cycle)) do
				ours = ours or entry.Type == planted.Type and entry.Field == planted.Field
			end
			if not ours then
				return harvest(planted)
			end
		end
	end
	return nil
end

const function nectar_order(values: Values): { { Name: string, Min: number } }
	const preset = PRESETS[values.planters_nectar_preset]
	const order = {}

	if preset then
		for _, name in preset do
			table.insert(order, { Name = name, Min = values[`planters_nectar_{string.lower(name)}_min`] or 16 })
		end
		return order
	end

	for index, name in NECTARS do
		const key = `planters_nectar_{string.lower(name)}`
		if values[key] then
			table.insert(order, { Name = name, Min = values[key .. "_min"] or 16, Rank = (values[key .. "_p"] or 5) * 10 + index })
		end
	end
	table.sort(order, function(a: any, b: any)
		return a.Rank < b.Rank
	end)
	return order :: any
end

const function best_for(values: Values, world: World, nectar: string): Action?
	const allowed = values.planters_nectar_allowed_planters or {}
	const any_allowed = next(allowed) ~= nil
	const blocked_fields = values.planters_nectar_fields_bl or {}

	local best: Action?
	local best_score = 0

	for type_name, def in world.Defs do
		-- An empty list means "reusable ones": never spend Paper, Ticket or Festive planters unasked.
		const usable = if any_allowed then allowed[DisplayName(type_name)] == true else def.Reusable == true
		if not usable then
			continue
		end

		for _, field in world.NectarFields[nectar] or {} do
			if blocked_fields[field] or not can_plant(world, type_name, field) then
				continue
			end

			const bonus = def.NectarMultipliers and def.NectarMultipliers[nectar] or 1
			const score = bonus * GrowthMultiplier(def, field, world.FieldColor[field])
			const wins = score > best_score
				or best
					and score == best_score
					and `{type_name}|{field}` < `{best.Type}|{best.Field}`

			if wins then
				best_score = score
				best = { Kind = "plant", Type = type_name, Field = field }
			end
		end
	end

	return best
end

const function nectar(values: Values, world: World): Action?
	for _, planted in world.Planted do
		if is_ready(values, "planters_nectar_", world, planted) then
			return harvest(planted)
		end
	end

	if #world.Planted >= MAX_PLANTED then
		return nil
	end

	const growing: { [string]: number? } = {}
	for name, fields in world.NectarFields do
		for _, planted in world.Planted do
			if planted.Field and table.find(fields, planted.Field) then
				growing[name] = (growing[name] or 0) + 1
			end
		end
	end

	-- Nectars below their minimum with nothing growing come first, then the least covered ones.
	const order = nectar_order(values)
	const ranked = {}
	for index, entry in order do
		const hours = world.NectarHours[entry.Name] or 0
		const count = growing[entry.Name] or 0
		const satisfied = if hours >= entry.Min then 1 else 0
		table.insert(ranked, { Name = entry.Name, Key = satisfied * 1000 + count * 100 + index })
	end
	table.sort(ranked, function(a, b)
		return a.Key < b.Key
	end)

	for _, entry in ranked do
		const action = best_for(values, world, entry.Name)
		if action then
			return action
		end
	end
	return nil
end

const function Next(values: Values, world: World, memory: Memory): Action?
	const method = values.planters_method
	if method == "Nectar" then
		return nectar(values, world)
	elseif method == "Cycles" then
		return cycles(values, world, memory)
	end
	return manual(values, world, memory)
end

const function FormatTimer(world: World, planted: Planted): string
	const def = world.Defs[planted.Type]
	const percent = string.format("%.1f%%", planted.Growth * 100)
	if not def then
		return `{planted.Type}: {percent}`
	end

	const field = planted.Field
	const speed = GrowthMultiplier(def, field, if field then world.FieldColor[field] else nil)
	const left = math.max(0, (1 - planted.Growth) * def.MaxGrowth / speed)
	return string.format(
		"%s, %s: %s, %dh %02dm left",
		planted.Type,
		field or "?",
		percent,
		left // 3600,
		left % 3600 // 60
	)
end

return {
	Next = Next,
	TypeOf = TypeOf,
	DisplayName = DisplayName,
	GrowthMultiplier = GrowthMultiplier,
	GrownHours = GrownHours,
	FormatTimer = FormatTimer,
	MAX_PLANTED = MAX_PLANTED,
}
