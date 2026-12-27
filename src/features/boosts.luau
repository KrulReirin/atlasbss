const StateConfig = require("@s/core/config").State
const Remotes = require("@s/remotes")
const State = require("@s/state")
const Core = require("@s/features/boosts_core")

--- Field to farm instead of the chosen one because its boost is better, or nil.
const function FarmField(): string?
	if not StateConfig.boosters_enabled or not StateConfig.boosters_farm then
		return nil
	end

	const data: any = Remotes.Cache()
	const blocked: any = StateConfig.boosters_fields_bl
	return Core.Pick(
		data.Modifiers.PollenBonus or {},
		workspace:GetServerTimeNow(),
		StateConfig.boosters_min,
		StateConfig.field,
		State.FieldName,
		function(field)
			return not blocked[field]
		end
	)
end

return {
	FarmField = FarmField,
}
