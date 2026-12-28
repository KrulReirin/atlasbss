const Manager = require("@s/core/manager")
const Config = require("@s/core/config")
const StateConfig = Config.State

const State = require("@s/state")
const Context = State.Context

const Services = require("@s/services")
const RunService = Services.RunService
const Player = Services.LocalPlayer

const Mondo = require("@s/features/mondo")
const Field = require("@s/movement/field")
const Farm = require("@s/tasks").Farm
const Loot = require("@s/features/loot")

const FIELD = "Mountain Top Field"

Manager.Add("mondo", function(context)
	const mondo = Mondo.Wanted()
	if not mondo then
		return true
	end

	const console = assert(State.Console)
	console.Status(nil, "Killing Mondo Chick")
	Field.Set(FIELD)

	while mondo.Parent and RunService.Heartbeat:Wait() do
		if State.Humanoid.Health == 0 then
			console.Warn(if Mondo.Died() then "Died to Mondo Chick too often, leaving it alone" else "Died to Mondo Chick")
			Player.CharacterAdded:Wait()
			task.wait(1)
			return false
		end

		Farm({ IgnoreConvert = true })
		if Context.Cancelled then
			return false
		end
	end

	if Mondo.Killed() then
		console.Log("Mondo Chick is dead")
		if StateConfig.mondo_loot then
			Loot(FIELD, 40, 4)
		end
	end
	return false
end)

const function refresh()
	Manager.Cancel("mondo", StateConfig.mondo, State.Task1, "Cancelled", true)
end

refresh()
Config.OnChange("mondo", refresh)

return nil
