const Manager = require("@s/core/manager")
const Config = require("@s/core/config")
const StateConfig = Config.State

const State = require("@s/state")
const Services = require("@s/services")
const Player = Services.LocalPlayer

const Reach = require("@s/features/reach")
const Core = require("@s/features/hive_core")

const CHECK_SECONDS = 10
const RETRY_SECONDS = 600
const VISIT_SECONDS = 90
const FEED_SECONDS = 0.25

export type Work = {
	Setting: string,
	Spent: number,
	Limit: () -> number,
	--- The next slot that needs something.
	Next: () -> Core.Slot?,
	--- One step at the hive. Returns the items used, or nil when it failed.
	Step: (slot: Core.Slot) -> number?,
	--- Gets more items when none are left. Returns nil when there was no need, else if it worked.
	Supply: ((context: any) -> boolean?)?,
	--- True when the items ran out in the middle of a visit, so that `Supply` has to run again.
	Empty: (() -> boolean)?,
	--- Runs when the feature is switched.
	Reset: (() -> ())?,
	Begin: (() -> ())?,
	End: (() -> ())?,
}

--- Switches a feature off, so that a finished or stopped one never starts again by itself.
const function stop(work: Work, ...: any)
	assert(State.Console).Log(...)
	Config.Set(work.Setting, false)
end

const function slots_of(work: Work, text: string?): { Core.Slot }
	const slots = Core.ParseSlots(text)
	if not slots then
		stop(work, "Hive slots must look like 4,9 1,10 (column 1-5, row 1-10):", text)
		return {}
	end
	return slots
end

const function add_task(name: "hive_jelly" | "hive_mutations", work: Work)
	local next_check = 0

	Manager.Add(name, function(context)
		if os.clock() < next_check then
			return true
		end
		next_check = os.clock() + CHECK_SECONDS

		if not work.Next() then
			if StateConfig[work.Setting] then
				stop(work, "Hive: nothing left to do, used", work.Spent)
			end
			return true
		end

		const console = assert(State.Console)
		if work.Spent >= work.Limit() then
			stop(work, "Hive: limit reached, used", work.Spent)
			return true
		end

		const supplied = if work.Supply then work.Supply(context) else nil
		if supplied == false or context.Cancelled then
			next_check = os.clock() + if context.Cancelled then CHECK_SECONDS else RETRY_SECONDS
			return false
		end

		console.Status(true, "Changing the hive")
		if not Reach(Player.SpawnPos.Value.Position, "Hive") then
			next_check = os.clock() + if context.Cancelled then CHECK_SECONDS else RETRY_SECONDS
			return false
		end

		const end_time = os.clock() + VISIT_SECONDS
		if work.Begin then
			work.Begin()
		end

		const ok, err = pcall(function()
			while not context.Cancelled and StateConfig[work.Setting] and os.clock() < end_time do
				const slot = work.Next()
				if not slot then
					break
				end
				if work.Spent >= work.Limit() then
					stop(work, "Hive: limit reached, used", work.Spent)
					break
				elseif work.Empty and work.Empty() then
					next_check = 0
					break
				end

				const used = work.Step(slot)
				if not used then
					console.Error("The server refused to change the hive - trying again in 10 minutes")
					next_check = os.clock() + RETRY_SECONDS
					break
				end
				work.Spent += used
				task.wait(FEED_SECONDS)
			end
		end)

		if work.End then
			work.End()
		end
		if not ok then
			console.Error("Changing the hive failed:", err)
			next_check = os.clock() + RETRY_SECONDS
		end
		return false
	end, { "Passive" })

	const function refresh()
		next_check = 0
		work.Spent = 0
		if work.Reset then
			work.Reset()
		end
		Manager.Cancel(name, StateConfig[work.Setting], State.Task1, "Cancelled", true)
	end

	refresh()
	Config.OnChange(work.Setting, refresh)
end

const function text_of(bee: Core.Bee?): string
	return if not bee then "nothing" else (if Core.IsGifted(bee) then "gifted " else "") .. bee.Type
end

return {
	Add = add_task,
	Slots = slots_of,
	TextOf = text_of,
}
