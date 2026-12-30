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

const CHECK_SECONDS = 30
const RETRY_SECONDS = 600
const HATCH_TRIES = 4

const ItemPackages: any = require(ReplicatedStorage:WaitForChild("ItemPackages") :: ModuleScript)
const Event: any = Remotes.Event

const failed_until: { [string]: number? } = {}
local next_check = 0

--one map of everything worn or held; names are unique across gear types
const function owned_gear(data: any): { [string]: boolean? }
	const owned = {}
	for _, list in { data.Accessories, data.Collectors, data.Sprinklers, data.Backpacks } do
		for _, name in list do
			owned[name] = true
		end
	end
	return owned
end

--- Bee count and the first unlocked cell without a bee
const function read_hive(data: any): (number, number?, number?)
	local bees = 0
	local empty_x, empty_y
	const unlocked = data.UnlockedCells

	--cells unlock row by row from the bottom, five to a row
	for index = 0, unlocked - 1 do
		const x, y = index % 5 + 1, index // 5 + 1
		const column = data.Honeycomb[`x{x}`]
		const cell = if column then column[`y{y}`] else nil

		if type(cell) == "table" and cell.Type then
			bees += 1
		elseif not empty_x then
			empty_x, empty_y = x, y
		end
	end
	return bees, empty_x, empty_y
end

const function package(step: Core.Step): { [string]: any }
	return { Category = step.Category, Type = step.Type, Amount = 1 }
end

const function get_plan(data: any): Core.Plan
	const now = os.clock()
	const bees = read_hive(data)

	return Core.Next(Core.Blue, {
		Owned = owned_gear(data),
		Bees = bees,
		Cells = data.UnlockedCells,
		Honey = data.Honey,
		Items = data.Eggs,
		Allowed = StateConfig.prog_materials :: any,
		Cost = function(step)
			if (failed_until[step.Type] or 0) > now then
				return nil
			end

			const item = package(step)
			const ok, can = pcall(Remotes.SecureCall, ItemPackages.CanPurchase, ReplicatedStorage.ItemPackages, item, data)
			if not ok or can == false then
				return nil
			end

			const ok2, cost = pcall(Remotes.SecureCall, ItemPackages.GetCost, ReplicatedStorage.ItemPackages, item, data)
			if not ok2 or type(cost) ~= "table" then
				return nil
			end
			--a single cost comes as one table, several as a list
			return if cost.Category then { cost } else cost
		end,
	})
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
		const _, x, y = read_hive(data)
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
		ok = Reach(Shops[step.Shop], name) and Event.ItemPackageEvent("Purchase", package(step)) == true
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
end, nil, { "Passive" })

const function refresh()
	next_check = 0
	table.clear(failed_until)
	Manager.Cancel("progression", StateConfig.prog, State.Task1, "Cancelled", true)
end

refresh()
Config.OnChange("prog", refresh)
Config.OnChange("prog_materials", refresh)

return nil
