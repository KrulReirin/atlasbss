const StateConfig = require("@s/core/config").State
const State = require("@s/state")

const Hive = require("@s/features/hive")
const Core = require("@s/features/hive_core")
const HiveTask = require("@s/features/hive_task")

const BERRIES = 10

local mutations: HiveTask.Work
mutations = {
	Setting = "hive_mutations",
	Spent = 0,
	Limit = function()
		return StateConfig.hive_berry_limit
	end,
	Next = function()
		const wanted: any = StateConfig.hive_mutation_types
		if next(wanted) == nil or Hive.Held("Bitterberry") < BERRIES then
			return nil
		end

		for _, slot in HiveTask.Slots(mutations, StateConfig.hive_mutations_slots) do
			const bee = Hive.Bee(slot)
			if bee and not Core.HasMutation(bee, wanted) then
				return slot
			end
		end
		return nil
	end,
	Step = function(slot)
		const bee = Hive.Bee(slot)
		--a radioactive bee mutates ten times as often
		if StateConfig.hive_neonberry and bee and (bee.Radiation or 0) <= 0 and Hive.Held("Neonberry") > 0 then
			if not Hive.Feed(slot, "Neonberry", 1) then
				return nil
			end
		end

		const used = Hive.Feed(slot, "Bitterberry", BERRIES)
		if used then
			assert(State.Console).Status(true, "Mutations:", mutations.Spent + used, "Bitterberries used")
			const now = Hive.Bee(slot)
			if now and Core.HasMutation(now, StateConfig.hive_mutation_types :: any) then
				assert(State.Console).Log("Mutated the", HiveTask.TextOf(now), "in slot", `{slot.X},{slot.Y}`)
			end
		end
		return used
	end,
}
HiveTask.Add("hive_mutations", mutations)

return nil
