const Manager = require("@s/core/manager")
const Config = require("@s/core/config")
const StateConfig = Config.State

const State = require("@s/state")
const Context = State.Context
const ReplicatedStorage = require("@s/services").ReplicatedStorage

const Remotes = require("@s/remotes")
const Reach = require("@s/features/reach")
const Core = require("@s/features/blender_core")

const Event: any = Remotes.Event
const Recipes = require(ReplicatedStorage.BlenderRecipes) :: any

const CHECK_SECONDS = 30
const RETRY_SECONDS = 600

const by_name: { [string]: Core.Recipe? } = setmetatable({}, {
	__index = function(_, name)
		return Recipes.Get(name)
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

const function pick(data: any): (string?, number)
	return Core.Pick(
		StateConfig.blender_items :: any,
		by_name,
		data.Eggs,
		StateConfig.blender_goal,
		StateConfig.blender_batch,
		StateConfig.blender_reserve
	)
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
	if running or running == nil and not pick(data) or not platform or not platform:IsA("BasePart") then
		return true
	end

	const console = assert(State.Console)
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

	const name, count = pick(data)
	if name then
		const order = Event.BlenderCommand("PlaceOrder", { Recipe = name, Count = count })
		if order then
			stat_cache():Set("BlenderState", order)
			console.Log("Making", count, name, "in the Blender")
		else
			console.Warn("The Blender refused", count, name, "- trying again in 10 minutes")
			next_check = os.clock() + RETRY_SECONDS
		end
	end
	return false
end, nil, { "Passive" })

const function refresh()
	next_check = 0
	Manager.Cancel("blender", StateConfig.blender, State.Task1, "Cancelled", true)
end

refresh()
Config.OnChange("blender", refresh)
Config.OnChange("blender_items", refresh)

return nil
