const Manager = require("@s/core/manager")
const Config = require("@s/core/config")
const StateConfig = Config.State

const State = require("@s/state")
const Context = State.Context

const Services = require("@s/services")
const Player = Services.LocalPlayer
const WaitWhile = Services.WaitWhile

const Remotes = require("@s/remotes")
const Field = require("@s/movement/field")
const Reach = require("@s/features/reach")
const Dialog = require("@s/features/dialog")
const Rbc = require("@s/features/rbc")

const RETRY_SECONDS = 300
local blocked_until = 0

const MODULES: { [string]: string } = {
	Cogmower = "LocalCogmowers",
	["Golden Cogmower"] = "LocalCogmowers",
	Cogturret = "LocalCogturrets",
	Mechsquito = "LocalMechsquitos",
	["Mega Mechsquito"] = "LocalMegaMechsquitos",
}

--where the closest of these robots is
const function find_robot(monster: string?): Vector3?
	const name = MODULES[monster or ""]
	const module = if name then (Remotes.LocalAnimation :: any):FindFirstChild(name) else nil
	if not module then
		return nil
	end

	const list = debug.getupvalue((require(module) :: any).Init, 1)
	const pos = State.Root.Position
	local best: Vector3?
	local best_distance = math.huge
	for _, robot in (if type(list) == "table" then list else {}) :: any do
		const model = robot.Model
		if model and model.Parent then
			const spot = model:GetPivot().Position
			const distance = (spot - pos).Magnitude
			if distance < best_distance then
				best, best_distance = spot, distance
			end
		end
	end
	return best
end

const function closest_field(spot: Vector3): string?
	const inside = Field.Find(spot)
	if inside then
		return inside
	end
	local best: string?
	local best_distance = math.huge
	for name in Field.FieldNames do
		const zone = workspace.FlowerZones:FindFirstChild(name) :: BasePart
		const distance = (zone.Position - spot).Magnitude
		if distance < best_distance then
			best, best_distance = name, distance
		end
	end
	return best
end

const function convert(context): boolean | string
	for _, entry in Manager.Fallback do
		if entry.Name == "convert" then
			entry.FN(context, true)
		end
	end
	return false
end

const function talk(option: string): boolean
	const npc = workspace.NPCs:FindFirstChild("Robo Bear") :: any
	const platform = if npc then npc:FindFirstChild("Platform", true) else nil
	if not platform then
		return false
	end
	if not Reach(platform.Position, "Robo Bear") then
		return false
	end

	Dialog.WantOption(option)
	Remotes.Button("NPCs", nil, Player, npc)
	WaitWhile(function()
		return not Dialog.Gui.Visible
	end, 4)
	Dialog.Run()
	--the server needs a moment before its first question
	return WaitWhile(function()
		return not Rbc.Asking()
	end, 8)
end

const function play(context): boolean | string
	const challenge = Rbc.Challenge()
	const console = assert(State.Console)
	const _, _, all = Rbc.Progress()

	if challenge.Round > Rbc.LastRound() then
		Rbc.Log("Stopped after round", challenge.Round - 1)
		Rbc.Finish(true)
		WaitWhile(Rbc.InRound, 10)
		return false
	elseif all then
		Rbc.Finish(false)
		WaitWhile(Rbc.InRound, 10)
		return false
	end

	const stats = Player.CoreStats
	const target = Rbc.Target(stats.Pollen.Value / math.max(1, stats.Capacity.Value))
	if not target then
		return "farm"
	end

	console.Status(true, `RBC round {challenge.Round}: {target.Kind} {target.Field or target.Monster or ""}`)
	if target.Kind == "Convert" then
		return convert(context)
	end

	local field = target.Field
	if target.Kind == "Kill" then
		const spot = find_robot(target.Monster)
		field = if spot then closest_field(spot) else field or "Pine Tree Forest"
	end
	if field and field ~= State.FieldName then
		Field.Set(field, true, true)
	end
	if target.Goo then
		context.Gumdrops = true
		Manager.EnabledTasks.materials = true
	end
	return "farm"
end

Manager.Add("rbc", function(context)
	if Rbc.Asking() then
		task.wait(0.2)
		return false
	elseif Rbc.InRound() then
		return play(context)
	end

	if os.clock() < blocked_until then
		return true
	end

	const active = Rbc.Challenge()
	if not active and ((Remotes.Cache() :: any).Eggs.RoboPass or 0) < 1 then
		return true
	end

	assert(State.Console).Status(nil, "Going to Robo Bear")
	if not talk(if active then "Start Round" else "Spend 1 Robo Pass") and not Context.Cancelled then
		blocked_until = os.clock() + RETRY_SECONDS
		Rbc.Log("Robo Bear did not answer, trying again in 5 minutes")
	end
	return false
end)

const function refresh()
	blocked_until = 0
	Rbc.Listen(StateConfig.rbc_enabled)
	Manager.Cancel("rbc", StateConfig.rbc_enabled, State.Task1, "Cancelled", true)
end

refresh()
Config.OnChange("rbc_enabled", refresh)

return nil
