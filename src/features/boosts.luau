const StateConfig = require("@s/core/config").State
const Remotes = require("@s/remotes")
const State = require("@s/state")
const Field = require("@s/movement/field")
const Core = require("@s/features/boosts_core")

const function running_boosts()
	return Core.FromTiles(Field.FieldNames, Remotes.GetBuffTile :: any)
end

const COCONUTS_FULL = 490 --the bag holds 500
const COCONUT_CHECK = 5
local filling, next_check = false, 0

--- Coconut Field while the Blender needs Coconuts. Never while the crab is there.
const function coconut_field(): string?
	if not StateConfig.coconut_fill then
		filling = false
		return nil
	end

	if os.clock() >= next_check then
		next_check = os.clock() + COCONUT_CHECK
		const count = Remotes.Cache().Eggs.Coconut or 0
		filling = Core.Fill(filling, count, StateConfig.coconut_fill_low, COCONUTS_FULL)
			and not Remotes.IsMobReady("CoconutCrab")
	end
	return if filling then "Coconut Field" else nil
end

--- Field to farm instead of the chosen one: for Coconuts, or because its boost is better. Otherwise nil.
const function FarmField(): string?
	const coconuts = coconut_field()
	if coconuts then
		return coconuts
	end

	if not StateConfig.boosters_enabled or not StateConfig.boosters_farm then
		return nil
	end

	const blocked: any = StateConfig.boosters_fields_bl
	return Core.Pick(
		running_boosts(),
		workspace:GetServerTimeNow(),
		StateConfig.boosters_min,
		StateConfig.field,
		State.FieldName,
		function(field)
			return not blocked[field]
		end
	)
end

--- The field being farmed is boosted, so converting waits.
const function DelayConvert(): boolean
	if not StateConfig.convert_after_boost then
		return false
	end

	const now = workspace:GetServerTimeNow()
	const blessing = Remotes.GetBuffInfo("Balloon Blessing")
	return Core.DelayConvert(
		running_boosts(),
		now,
		State.FieldName,
		if blessing then 3600 - (now - blessing) else nil
	)
end

--- The field to farm before any errand, because it has a strong boost.
const function HoldField(): string?
	if not StateConfig.boosters_enabled or not StateConfig.boosters_first then
		return nil
	end

	const field = FarmField() or StateConfig.field
	return if Core.Hold(running_boosts(), workspace:GetServerTimeNow(), field) then field else nil
end

const function Signature(): string
	return Core.Signature(running_boosts())
end

return {
	BagWatch = Core.BagWatch,
	WaitForConvert = Core.WaitForConvert,
	Signature = Signature,
	HoldField = HoldField,
	DelayConvert = DelayConvert,
	FarmField = FarmField,
}
