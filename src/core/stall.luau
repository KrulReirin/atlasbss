const Core = require("@s/core/stall_core")
const State = require("@s/state")
const Context = State.Context
const StateConfig = require("@s/core/config").State
const Tasks = require("@s/core/tasks")
const Player = require("@s/services").LocalPlayer

const Rbc = require("@s/features/rbc")
const CameraTools = require("@s/remotes").CameraTools

const CHECK_SECONDS = 2

const tracker = Core.New()
const frozen_too_long = Core.NewFrozen()
const ScreenGui: any = Player.PlayerGui.ScreenGui
local stalls = 0

const function cancel(name: string)
	const current = State.Task1
	if current and current.Name == name then
		Context.Cancelled = true
	end
end

--- Leave a task alone for a while and stop it if it is running
const function Skip(name: string, seconds: number)
	tracker.Skip(name, seconds, os.clock())
	cancel(name)
end

const function Blocked(name: string): boolean
	return tracker.Blocked(name, os.clock())
end

const function Info(): { [string]: any }
	return { Tries = tracker.Level(), Stalls = stalls, Skipped = tracker.BlockedList(os.clock()) }
end

--- The farm loop waits while the player is frozen, so a freeze that never ends stops the account
const function release()
	const busy = ScreenGui.NPC.Visible or ScreenGui.MinigameLayer.Visible or Rbc.InRound()
	if not frozen_too_long(os.clock(), CameraTools.PlayerFrozen == true, busy) then
		return
	end

	--the game's function requires a module, which it may only do at the identity of a game script
	const identity = getthreadidentity()
	setthreadidentity(2)
	const free, problem = Core.Release(CameraTools)
	setthreadidentity(identity)

	assert(State.Console).Warn(
		`The game kept the player frozen, {if free then "released" else "could not release"}`,
		problem or ""
	)
	tracker.Clear()
end

const function check(restart: () -> ())
	if not StateConfig.autofarm or not StateConfig.stuck_recovery then
		tracker.Clear()
		return
	end

	release()

	const stats = Player:FindFirstChild("CoreStats")
	if not stats then
		return
	end

	const current = State.Task1
	const action = tracker.Update(os.clock(), {
		Task = if current then current.Name else nil,
		Pollen = stats.Pollen.Value,
		Honey = stats.Honey.Value,
		Timed = Rbc.InRound(),
	})
	if not action then
		return
	end

	stalls += 1
	const console = assert(State.Console)

	if action.Kind == "skip" and action.Task then
		console.Warn(`Nothing earned during "{action.Task}", skipping it for {action.Seconds // 60} minutes`)
		cancel(action.Task)
		return
	end

	console.Warn(`Nothing earned lately, {if action.Kind == "reset" then "resetting" else "restarting the farm loop"}`)
	Context.Cancelled = true
	State.Humanoid.Health = 0
	if action.Kind == "restart" then
		State.Task1, State.Task2 = nil, nil
		restart()
	end
end

const function Start(restart: () -> ())
	Tasks.Add("stall", function()
		while State.Active do
			check(restart)
			task.wait(CHECK_SECONDS)
		end
	end)
end

return { Start = Start, Skip = Skip, Blocked = Blocked, Info = Info }
