const Manager = require("@s/core/manager")
const State = require("@s/state")

const Items = require("@s/listeners/state").Items

const AvoidContext = require("@s/tasks/farm/avoid/context")
const KeepAway = require("@s/features/keep_away")
const UseMaterials = require("@s/tasks/farm/avoid/mob_materials")

const RADIUS = 40
--a hit lands at about 12 studs
const PASS_RANGE = 28

local mondo_body: BasePart?

Manager.Add("avoid_mondo", function(context)
	if State.FieldName ~= "Mountain Top Field" then
		mondo_body = nil
		return true
	end

	const mondo = Items.Mondo
	if not mondo then
		Manager.EnabledTasks.avoid_mondo = nil
		mondo_body = nil
		return true
	end

	if not mondo_body or not mondo_body.Parent then
		const body = mondo:FindFirstChild("HumanoidRootPart")
		mondo_body = if body and body:IsA("BasePart") then body else nil
	end

	if not mondo_body then
		return true
	end

	UseMaterials(context, "Mondo Chick")

	const avoid = AvoidContext(context)
	avoid[mondo_body] = RADIUS
	const mobs = { [mondo_body] = PASS_RANGE }
	context.PassRange = mobs

	context.Range = nil
	return KeepAway(mobs, RADIUS)
end, { "NoField" })
return nil
