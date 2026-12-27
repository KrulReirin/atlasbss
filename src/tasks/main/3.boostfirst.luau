const Manager = require("@s/core/manager")
const Config = require("@s/core/config")
const StateConfig = Config.State

const State = require("@s/state")
const Field = require("@s/movement/field")
const Boosts = require("@s/features/boosts")

--a strong field boost ends after 15 minutes, while mobs, planters and quests can wait
Manager.Add("boostfirst", function()
	const field = Boosts.HoldField()
	if not field then
		return true
	end

	if field ~= State.FieldName then
		Field.Set(field, true, true)
	end

	const console = assert(State.Console)
	console.Status(true, `Farming boosted {field}`)
	return "farm"
end)

const function refresh()
	Manager.Cancel("boostfirst", StateConfig.boosters_enabled and StateConfig.boosters_first, State.Task1, "Cancelled", true)
end

refresh()
Config.OnChange("boosters_enabled", refresh)
Config.OnChange("boosters_first", refresh)

return nil
