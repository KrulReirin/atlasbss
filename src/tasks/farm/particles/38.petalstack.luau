const Manager = require("@s/core/manager")
const Config = require("@s/core/config")
const StateConfig = Config.Values
const State = require("@s/state")

const Bucket = require("@s/listeners/state").Items.Field
const Due = require("@s/features/petal_stack").Due
const GetBuffTile = require("@s/remotes").GetBuffTile
const FarmParticle = require("@s/movement").FarmParticle

const CheckRange = require("@s/tasks/farm/check_range")
const Hit = require("@s/utils/hit")

--- Blue petals come before stars and tokens while the stack is still growing or about to run out.
Manager.Add("petalstack", function(context)
	const field = State.FieldName
	const bucket = if field then Bucket[field] else nil

	if not bucket or not next(bucket.Petal) then
		return true
	end

	const tile = GetBuffTile("Blue Petal")
	if tile and not Due(tile.Combo or 1, tile.TimerDur - (workspace:GetServerTimeNow() - tile.TimerStart)) then
		return true
	end

	const start_pos = State.Root.Position
	const reach = State.Humanoid.WalkSpeed
	const now = os.clock()

	local nearest: Vector3?
	local nearestd = math.huge

	for pos, petal in bucket.Petal do
		if petal.Color ~= "Blue" then
			continue
		end

		const dx, dz = pos.X - start_pos.X, pos.Z - start_pos.Z
		const distance = math.sqrt(dx * dx + dz * dz)

		if
			distance >= nearestd
			or distance - 5 > reach * (petal.End - now)
			or not CheckRange(pos, context.Origin, context.Range)
			or context.Avoid and Hit(context.Avoid, start_pos, pos)
		then
			continue
		end

		nearest = pos
		nearestd = distance
	end

	if not nearest then
		return true
	end

	FarmParticle(nearest, 5, bucket.Petal, nearest, true)
	return false
end, true, { "NoFarm" }, assert(Manager.Priorities.showers) - 1)

const function refresh()
	Manager.EnabledTasks.petalstack = (StateConfig.petals and StateConfig.petals_first) == true or nil
end

refresh()
Config.OnChange("petals", refresh)
Config.OnChange("petals_first", refresh)
return nil
