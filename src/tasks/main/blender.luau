const Manager = require("@s/core/manager")
const Config = require("@s/core/config")
const StateConfig = Config.State

const State = require("@s/state")
const Context = State.Context
const ReplicatedStorage = require("@s/services").ReplicatedStorage

const Remotes = require("@s/remotes")
const Reach = require("@s/features/reach")
const Core = require("@s/features/blender_core")
const JellyShop = require("@s/features/jelly_shop")
const Progression = require("@s/features/progression")
const Route = require("@s/features/progression_core")

const Event: any = Remotes.Event
const Recipes = require(ReplicatedStorage.BlenderRecipes) :: any
const EggTypes = require(ReplicatedStorage.EggTypes) :: any

const CHECK_SECONDS = 30
const RETRY_SECONDS = 600

const by_name: { [string]: Core.Recipe? } = setmetatable({}, {
	__index = function(_, name)
		return Recipes.Get(name)
	end,
}) :: any

--- The most that the bag holds of each item, nil without a limit.
const caps: { [string]: number? } = setmetatable({}, {
	__index = function(_, name)
		const item = EggTypes.Get(name)
		return if item then item.Capacity else nil
	end,
}) :: any

const function stat_cache(): any
	return require(ReplicatedStorage.ClientStatCache)
end

const function playtime(data: any): number?
	if not data.PlaytimeAtLoad or not data.LoadTime then
		return nil
	end
	return data.PlaytimeAtLoad + (data.OfflineProgressTime or 0) + workspace:GetServerTimeNow() - data.LoadTime
end

--- The next order with `held` in the bag, and the gear it is for.
const function pick(data: any, held: { [string]: number? }): (string?, number, string?)
	const batch, reserve = StateConfig.blender_batch, StateConfig.blender_reserve
	if StateConfig.blender_prog then
		const goals = Route.Goals(Route.Blue, Progression.GetView(data))
		const name, count, gear = Core.PickForGear(goals, by_name, held, StateConfig.prog_materials :: any, batch, reserve, caps)
		if name then
			return name, count, gear
		end
	end
	return Core.Pick(StateConfig.blender_items :: any, by_name, held, StateConfig.blender_goal, batch, reserve)
end

--- The Royal Jelly package that the next order is missing, nil when there is no need or too little honey.
const function jelly_to_buy(data: any): number?
	if not StateConfig.blender_rj_buy then
		return nil
	end
	--the order that would be next if jelly was no limit
	const plenty = table.clone(data.Eggs)
	plenty.RoyalJelly = math.huge
	const name, count = pick(data, plenty)
	const need = Core.JellyFor(if name then by_name[name] else nil, count, data.Eggs, StateConfig.blender_reserve)
	--packages are 10, 100 and 1,000: rounded up, so that one walk is enough
	const most = if need > 100 then math.max(need, 1000) elseif need > 0 then 100 else 0
	return if most > 0 then JellyShop.Package(most, StateConfig.blender_rj_keep * 1e9) else nil
end

--- True when the last order still runs, false when its items can be taken, nil without an order.
const function is_running(data: any): boolean?
	const order: Core.Order? = data.BlenderState
	const recipe = if order then by_name[order.Recipe] else nil
	if not order or not recipe then
		return nil
	end

	const now = playtime(data)
	return not now or Core.TimeLeft(order, recipe, now) > 0
end

local next_check = 0
Manager.Add("blender", function()
	if os.clock() < next_check then
		return true
	end
	next_check = os.clock() + CHECK_SECONDS

	local data: any = Remotes.Cache()
	const running = is_running(data)
	const toy = workspace.Toys:FindFirstChild("Blender")
	const platform = if toy then toy:FindFirstChild("Platform") else nil
	const buy = if running then nil else jelly_to_buy(data)
	if running or running == nil and not pick(data, data.Eggs) and not buy or not platform or not platform:IsA("BasePart") then
		return true
	end

	const console = assert(State.Console)
	if buy and not JellyShop.Buy(Context, buy) then
		next_check = os.clock() + if Context.Cancelled then CHECK_SECONDS else RETRY_SECONDS
		return false
	end
	console.Status(true, "Using the Blender")
	if not Reach(platform.Position + Vector3.new(0, 3, 0), "Blender") then
		next_check = os.clock() + if Context.Cancelled then CHECK_SECONDS else RETRY_SECONDS
		return false
	end

	if running == false then
		const order: Core.Order = data.BlenderState
		--this ends the order and hands out what is finished, which is everything
		Event.BlenderCommand("StopOrder")
		stat_cache():Set("BlenderState", nil)
		console.Log("Took", order.Count, order.Recipe, "from the Blender")
		task.wait(1)
		data = Remotes.Cache()
	end

	const name, count, gear = pick(data, data.Eggs)
	if name then
		const order = Event.BlenderCommand("PlaceOrder", { Recipe = name, Count = count })
		if order then
			stat_cache():Set("BlenderState", order)
			console.Log("Making", count, name, if gear then `in the Blender for {gear}` else "in the Blender")
		else
			console.Warn("The Blender refused", count, name, "- trying again in 10 minutes")
			next_check = os.clock() + RETRY_SECONDS
		end
	end
	return false
end, { "Passive" })

const function refresh()
	next_check = 0
	Manager.Cancel("blender", StateConfig.blender, State.Task1, "Cancelled", true)
end

refresh()
Config.OnChange("blender", refresh)
Config.OnChange("blender_items", refresh)
Config.OnChange("blender_prog", refresh)

return nil
