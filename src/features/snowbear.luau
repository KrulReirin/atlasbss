const Types = require("@s/types")
const State = require("@s/state")
const Context = State.Context

const Items = require("@s/listeners/state").Items
const Services = require("@s/services")
const Heartbeat = Services.RunService.Heartbeat
const WaitWhile = Services.WaitWhile

const SetField = require("@s/movement/field").Set
const Farm = require("@s/tasks").Farm

const FIELD = "Spider Field"
const SHOW_SECONDS = 10
--it leaves by itself after a minute
const FIGHT_SECONDS = 75
const LOOT_SECONDS = 15
const LOOT_QUIET = 3

const function options(): Types.Context
	return {
		SkipMask = true,
		SkipMats = true,
		SkipConvert = true,
		SkipSprinklers = true,
		SkipAvoidMobs = true,
		SkipStatus = true,
	}
end

const function loot()
	const bucket = assert(Items.Field[FIELD])
	const context = options()
	context.NoFarm = true
	context.LootOnly = true
	context.LootTreats = true

	const start = os.clock()
	local last_seen = start
	while os.clock() - start < LOOT_SECONDS and os.clock() - last_seen < LOOT_QUIET and not Context.Cancelled do
		if next(bucket.ItemToken) or next(bucket.Sticker) then
			last_seen = os.clock()
		end
		Farm(context)
		Heartbeat:Wait()
	end
end

--- Kills the Snowbear that was just summoned and picks up what it drops. False when it did not come or got away.
return function(): boolean
	const console = assert(State.Console)
	SetField(FIELD, true)

	WaitWhile(function()
		return not next(Items.Snowbear) and not Context.Cancelled
	end, SHOW_SECONDS)

	const bear = next(Items.Snowbear)
	if Context.Cancelled or not bear then
		return false
	end

	console.Status(nil, "Killing", bear.Name)
	const field_y = assert(State.FieldPosition).Y
	const context = options()
	context.Range = 30

	const start = os.clock()
	while bear.Parent and os.clock() - start < FIGHT_SECONDS and not Context.Cancelled do
		const root = bear:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			context.Origin = Vector3.new(root.Position.X, field_y, root.Position.Z)
		end
		Farm(context)
		Heartbeat:Wait()
	end

	if Context.Cancelled then
		return false
	end

	console.Log("Fought", bear.Name, "for", math.round(os.clock() - start), "seconds")
	loot()
	return not Context.Cancelled
end
