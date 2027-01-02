const Manager = require("@s/core/manager")
const State = require("@s/state")
const StateConfig = require("@s/core/config").State
const Boosts = require("@s/features/boosts")

const Field = require("@s/movement/field")
const IsMobReady = require("@s/remotes").IsMobReady

--the loot of the Stump Snail lies all over its field
const LOOT_SECONDS = 40
local snail_lived = false
local loot_until = 0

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
	--the snail keeps its lost health, so we stay until it is dead
	const training = StateConfig.snail and IsMobReady("StumpSnail")
	if snail_lived and not training and StateConfig.snail then
		loot_until = os.clock() + LOOT_SECONDS
	end
	snail_lived = training
	const looting = os.clock() < loot_until

	const wanted = StateConfig.field
	local safe_field, reason = avoid_boss(wanted)
	if looting then
		safe_field, reason = "Stump Field", "collecting the loot of the Stump Snail"
	end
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

	const field = (not training and not looting and Boosts.FarmField()) or safe_field
	if field ~= State.FieldName then
		Field.Set(field, true, true)
	end

	console.Status(true, `Farming {field}`)
	return "farm"
end)

Manager.EnabledTasks.set_field = true
return nil
