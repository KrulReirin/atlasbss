const Config = require("@s/core/config")
const Core = require("@s/features/planters_core")
const Remotes = require("@s/remotes")
const Field = require("@s/movement/field")

const NECTARS = { "Comforting", "Motivating", "Satisfying", "Refreshing", "Invigorating" }

--the game replaces this table when a planter is removed, so never cache it
const function live_planters(): { any }
	return debug.getupvalue(Remotes.LocalPlanters, 1) :: any
end

const function Read(id: number): any?
	for _, planter in live_planters() do
		if planter.ActorID == id and planter.Active then
			return planter
		end
	end
	return nil
end

const function get_planted(): { any }
	const planted = {}
	for _, planter in live_planters() do
		if planter.Active and not planter.Collected then
			table.insert(planted, {
				ID = planter.ActorID,
				Type = planter.Type,
				Field = Field.Find(planter.Pos),
				Growth = planter.GrowthPercent,
				Puffshroom = planter.Puffshroom,
			})
		end
	end
	return planted
end

const function NectarHours(): { [string]: number? }
	const hours = {}
	const now = workspace:GetServerTimeNow()
	for _, name in NECTARS do
		const tile = Remotes.GetBuffTile(name .. " Nectar")
		if tile and tile.TimerStart and tile.TimerDur then
			hours[name] = math.max(0, tile.TimerStart + tile.TimerDur - now) / 3600
		end
	end
	return hours
end

const function World(blocked: { [string]: boolean? }): any
	const eggs = Remotes.Cache().Eggs
	const inventory, colors, fields = {}, {}, {}

	for name in Remotes.PlanterTypes do
		inventory[name] = eggs[name .. "Planter"] or 0
	end

	for color, list in { Blue = Field.ListBlue(), Red = Field.ListRed(), White = Field.ListWhite() } do
		for _, name in list do
			colors[name] = color
		end
	end

	for name in Field.FieldNames do
		fields[name] = true
	end

	return {
		Defs = Remotes.PlanterTypes,
		Planted = get_planted(),
		Inventory = inventory,
		Fields = fields,
		FieldColor = colors,
		NectarFields = Remotes.NectarFields,
		NectarHours = NectarHours(),
		Blocked = blocked,
	}
end

const function UpdateLabels(world: any)
	for index = 1, Core.MAX_PLANTED do
		const update = Config.GetUpdateEvent("planters_timer" .. index)
		const planted = world.Planted[index]
		if update then
			update(if planted then Core.FormatTimer(world, planted) else `Planter {index}: empty`)
		end
	end
end

--"Farm In Field": the field of the planter that has the least left to grow
const function FarmField(): string?
	const values = Config.State :: any
	if not values.planters_enabled then
		return nil
	end

	const method = values.planters_method
	if
		not (method == "Nectar" and values.planters_nectar_farm_field)
		and not (method == "Manual" and values.planters_manual_farm_field)
	then
		return nil
	end

	local field: string?
	local growth = -1
	for _, planted in get_planted() do
		if planted.Field and planted.Growth < 1 and planted.Growth > growth then
			growth = planted.Growth
			field = planted.Field
		end
	end
	return field
end

return {
	Read = Read,
	World = World,
	NectarHours = NectarHours,
	UpdateLabels = UpdateLabels,
	FarmField = FarmField,
}
