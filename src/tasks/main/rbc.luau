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
const Materials = require("@s/features/materials").Run
const Dialog = require("@s/features/dialog")
const Rbc = require("@s/features/rbc")
const Core = require("@s/features/rbc_core")
const Robots = require("@s/features/rbc_robots")

const RETRY_SECONDS = 300
const FIGHT_RANGE = 50
local blocked_until = 0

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

--field of the robot to fight next; a field that also counts for an open pollen quest is worth a longer walk
const function robot_field(monster: string?): string?
	const tasks, done = Rbc.Progress()
	const spots: { { Field: string, Distance: number } } = {}
	const pos = State.Root.Position
	for _, model in Robots(monster) do
		const spot = model:GetPivot().Position
		const field = closest_field(spot)
		if field then
			table.insert(spots, { Field = field, Distance = (spot - pos).Magnitude })
		end
	end
	return Core.KillField(spots, tasks, done, Field.FieldColors)
end

const function robot_near(monster: string?): boolean
	const pos = State.Root.Position
	for _, model in Robots(monster) do
		if (model:GetPivot().Position - pos).Magnitude < FIGHT_RANGE then
			return true
		end
	end
	return false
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
	const target = Rbc.Target(stats.Pollen.Value, stats.Capacity.Value)
	if not target then
		return "farm"
	end

	console.Status(true, `RBC round {challenge.Round}: {target.Kind} {target.Field or target.Monster or ""}`)
	if target.Kind == "Convert" then
		return convert(context)
	end

	local field = target.Field
	if target.Kind == "Kill" then
		field = robot_field(target.Monster) or field or "Pine Tree Forest"
	end
	if target.Kind == "Kill" and StateConfig.rbc_stingers and robot_near(target.Monster) then
		Materials(context, { Skip = true, Stingers = true })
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
--a question left from an earlier run
task.spawn(Rbc.AnswerAmulet, 10)
Config.OnChange("amulet_cog", function()
	Rbc.AnswerAmulet(0)
end)

return nil
