const Manager = require("@s/core/manager")
const State = require("@s/state")
const StateConfig = require("@s/core/config").State
const Boosts = require("@s/features/boosts")

const Field = require("@s/movement/field")
const IsMobReady = require("@s/remotes").IsMobReady

local last_reason: string?
local dismiss: (() -> ())?

const function avoid_boss(field: string): (string, string?)
	if field == "Coconut Field" and IsMobReady("CoconutCrab") then
		return "Spider Field", "Coconut Crab is alive"
	elseif not IsMobReady("StumpSnail") then
		return field, nil
	elseif StateConfig.snail and field ~= "Stump Field" then
		return "Stump Field", "Stump Snail is alive and we train it"
	elseif field == "Stump Field" and not StateConfig.snail then
		return "Pine Tree Forest", "Stump Snail is alive"
	end

	return field, nil
end

Manager.Add("set_field", function()
	const wanted = StateConfig.field
	const safe_field, reason = avoid_boss(wanted)
	const console = assert(State.Console)

	if reason ~= last_reason then
		last_reason = reason

		if dismiss then
			dismiss()
			dismiss = nil
		end

		if reason then
			const message = `Farming {safe_field} instead of {wanted}: {reason}`
			const notify = assert(State.Notify)

			dismiss = notify("Field switched", message, { Persistent = true })
			console.Log(message)
		end
	end

	--the snail keeps its lost health, so we stay until it is dead
	const training = StateConfig.snail and IsMobReady("StumpSnail")
	const field = (not training and Boosts.FarmField()) or safe_field
	if field ~= State.FieldName then
		Field.Set(field, true, true)
	end

	console.Status(true, `Farming {field}`)
	return "farm"
end)

Manager.EnabledTasks.set_field = true
return nil
