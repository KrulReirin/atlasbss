const Types = require("@s/types")
const Manager = require("@s/core/manager")
const Config = require("@s/core/config")
const StateConfig = Config.State
const State = require("@s/state")

const Services = require("@s/services")
const Player = Services.LocalPlayer
const ReplicatedStorage = Services.ReplicatedStorage

const Remotes = require("@s/remotes")
const Shops = require("@s/movement/shops")
const Reach = require("@s/features/reach")
const Core = require("@s/features/progression_core")
const Progression = require("@s/features/progression")

const CHECK_SECONDS = 30
const RETRY_SECONDS = 600
const HATCH_TRIES = 4

const Event: any = Remotes.Event

const failed_until: { [string]: number? } = {}
local next_check = 0

const function get_plan(data: any): Core.Plan
	const now = os.clock()
	const view = Progression.GetView(data)
	const cost = view.Cost
	view.Cost = function(step)
		return if (failed_until[step.Type] or 0) > now then nil else cost(step)
	end
	return Core.Next(Core.Blue, view)
end

const function show(plan: Core.Plan)
	const step = plan.Step
	const events = Config.GetEvents("prog_next_item")
	const reqs = Config.GetEvents("prog_reqs")

	if events.Update then
		events.Update(`Next item: {if step then step.Type else "route finished"}`)
	end
	if reqs.Update then
		reqs.Update(`Honey needed: {plan.Honey} | Skipped (materials): {#plan.Skipped}`)
	end
end

const function hatch(context: Types.Context, egg: string): boolean
	if not Reach(Player.SpawnPos.Value.Position, "Hive") then
		return false
	end

	for attempt = 1, HATCH_TRIES do
		const data: any = Remotes.Cache()
		const _, x, y = Progression.ReadHive(data)
		if context.Cancelled or not x or not y or (data.Eggs[egg] or 0) < 1 then
			return false
		end

		const eggs, ok, honeycomb, discovered, uses = Event.ConstructHiveCellFromEgg(x, y, egg)
		if ok then
			const cache: any = require(ReplicatedStorage.ClientStatCache)
			cache:Set({ "Eggs", egg }, eggs)
			cache:Set("DiscoveredBees", discovered)
			cache:Set("Honeycomb", honeycomb)
			cache:Set({ "Totals", "EggUses" }, uses)
			return true
		end
		task.wait(attempt)
	end
	return false
end

Manager.Add("progression", function(context)
	if os.clock() < next_check then
		return true
	end
	next_check = os.clock() + CHECK_SECONDS

	const plan = get_plan(Remotes.Cache())
	show(plan)

	const step = plan.Step
	if not step or not plan.Ready then
		return true
	end

	const console = assert(State.Console)
	const name = step.Type
	local ok = true

	if not plan.Hatch then
		console.Status(nil, "Buying", name)
		ok = Reach(Shops[step.Shop], name) and Event.ItemPackageEvent("Purchase", Progression.Package(step)) == true
		if ok then
			console.Log("Bought", name, "for", plan.Honey, "honey")
			task.wait(1)
		end
	end

	if ok and step.Bees and not context.Cancelled then
		console.Status(nil, "Hatching", name)
		ok = hatch(context, name)
	end

	if context.Cancelled then
		next_check = 0
		return false
	end

	if not ok then
		console.Error("Could not get", name, "- trying again in 10 minutes")
		failed_until[name] = os.clock() + RETRY_SECONDS
	end

	next_check = 0
	return false
end, { "Passive" })

const function refresh()
	next_check = 0
	table.clear(failed_until)
	Manager.Cancel("progression", StateConfig.prog, State.Task1, "Cancelled", true)
end

refresh()
Config.OnChange("prog", refresh)
Config.OnChange("prog_materials", refresh)
Config.OnChange("prog_slots", refresh)

return nil
