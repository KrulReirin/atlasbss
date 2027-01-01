const Manager = require("@s/core/manager")
const KeepAway = require("@s/features/keep_away")
const Rbc = require("@s/features/rbc")
const Robots = require("@s/features/rbc_robots")

--hits land at about 5 studs; staying further away than this left no time to collect
--a Cogmower takes about 30 of 100 health; a death costs the bag, the buffs and a minute of the round
const RADIUS = 12
const PASS_RANGE = 9

Manager.Add("avoid_robots", function(context)
	if not Rbc.InRound() then
		return true
	end

	const mobs: { [BasePart]: number } = {}
	for _, model in Robots("Cogmower") do
		const part = model.PrimaryPart
		if part then
			mobs[part] = PASS_RANGE
		end
	end
	if not next(mobs) then
		return true
	end

	context.PassRange = mobs
	return KeepAway(mobs, RADIUS)
end, { "NoField" })

Manager.EnabledTasks.avoid_robots = true
return nil
