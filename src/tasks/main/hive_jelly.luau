const StateConfig = require("@s/core/config").State
const State = require("@s/state")

const Services = require("@s/services")
const ReplicatedStorage = Services.ReplicatedStorage
const Remotes = require("@s/remotes")
const Shops = require("@s/movement/shops")
const Reach = require("@s/features/reach")

const Hive = require("@s/features/hive")
const Core = require("@s/features/hive_core")
const HiveTask = require("@s/features/hive_task")

const ItemPackages: any = require(ReplicatedStorage:WaitForChild("ItemPackages") :: ModuleScript)
const Event: any = Remotes.Event
const JELLY = "RoyalJelly"

const function package(amount: number): { [string]: any }
	return { Category = "Eggs", Type = JELLY, Amount = amount }
end

--- Slots where these rolls brought the bee that is there now, by the bee they started with.
const ours: { [string]: boolean? } = {}
const warned: { [string]: boolean? } = {}
local old_settings: { [string]: any } = {}

local jelly: HiveTask.Work

--- The Royal Jelly package to buy now, nil when there is enough jelly or too little honey.
const function to_buy(): number?
	if not StateConfig.hive_rj_buy or Hive.Held(JELLY) > 0 then
		return nil
	end
	const data: any = Remotes.Cache()
	const ok, cost = pcall(Remotes.SecureCall, ItemPackages.GetCost, ReplicatedStorage.ItemPackages, package(1), data)
	if not ok or type(cost) ~= "table" or cost.Category ~= "Honey" or type(cost.Amount) ~= "number" then
		return nil
	end
	return Core.JellyPackage(data.Honey, StateConfig.hive_rj_keep * 1e9, cost.Amount, jelly.Limit() - jelly.Spent)
end

jelly = {
	Setting = "hive_rj",
	Spent = 0,
	Reset = function()
		table.clear(ours)
		table.clear(warned)
	end,
	Limit = function()
		return StateConfig.hive_rj_limit * 1000
	end,
	Next = function()
		const want = StateConfig.hive_rj_bee
		if not want or not Hive.Rarity(want) or (Hive.Held(JELLY) < 1 and not to_buy()) then
			return nil
		end

		for _, slot in HiveTask.Slots(jelly, StateConfig.hive_rj_slots) do
			const bee = Hive.Bee(slot)
			const key = `{slot.X},{slot.Y}`
			if not bee then
				continue
			end

			const action = Core.Jelly(
				bee,
				Hive.Rarity(bee.Type),
				want,
				StateConfig.hive_rj_gifted,
				StateConfig.hive_rj_mythic,
				ours[key] == true
			)
			if action == "roll" then
				return slot
			elseif action == "keep" and not warned[key] then
				warned[key] = true
				assert(State.Console).Warn("Kept the", HiveTask.TextOf(bee), "in slot", key)
			end
		end
		return nil
	end,
	Empty = function()
		return Hive.Held(JELLY) < 1
	end,
	Supply = function(context)
		const amount = to_buy()
		if not amount then
			return nil
		end

		const console = assert(State.Console)
		console.Status(nil, "Buying", amount, "Royal Jelly")
		if not Reach(Shops.RoyalJellyShop, "Royal Jelly Shop") or context.Cancelled then
			return false
		end
		if Event.ItemPackageEvent("Purchase", package(amount)) ~= true then
			console.Warn("Could not buy Royal Jelly - trying again in 10 minutes")
			return false
		end
		console.Log("Bought", amount, "Royal Jelly")
		task.wait(1)
		return true
	end,
	Begin = function()
		old_settings = Hive.SetJelly({
			RollToBeeType = StateConfig.hive_rj_bee,
			RollToGifted = StateConfig.hive_rj_gifted,
			RollToBeeTypeStopRarity = "Legendary",
		})
	end,
	End = function()
		Hive.SetJelly(old_settings)
	end,
	Step = function(slot)
		const used = Hive.Feed(slot, "RoyalJelly")
		if used then
			ours[`{slot.X},{slot.Y}`] = true
			const bee = Hive.Bee(slot)
			assert(State.Console).Status(true, "Royal Jelly:", jelly.Spent + used, "used, now", HiveTask.TextOf(bee))
			if bee and bee.Type == StateConfig.hive_rj_bee and (not StateConfig.hive_rj_gifted or Core.IsGifted(bee)) then
				assert(State.Console).Log("Rolled a", HiveTask.TextOf(bee), "in slot", `{slot.X},{slot.Y}`)
			end
		end
		return used
	end,
}
HiveTask.Add("hive_jelly", jelly)

return nil
