const Manager = require("@s/core/manager")
const Config = require("@s/core/config")
const StateConfig = Config.State
const State = require("@s/state")

const Services = require("@s/services")
const Player = Services.LocalPlayer
const ReplicatedStorage = Services.ReplicatedStorage

const Remotes = require("@s/remotes")
const Reach = require("@s/features/reach")
const Quests = require("@s/features/quests")
const Core = require("@s/features/quests_core")

const CHECK_SECONDS = 15
const RETRY_SECONDS = 600
const TREAT = "Treat"

const Event: any = Remotes.Event

local next_check = 0

--feeds the plain Treats that "Feed Treats" quests ask for
Manager.Add("feedquest", function(context)
	if os.clock() < next_check then
		return true
	end
	next_check = os.clock() + CHECK_SECONDS

	if not StateConfig.quest_enabled then
		return true
	end

	Quests.Refresh()
	const data: any = Remotes.Cache()
	const amount = Core.TreatsToFeed(Quests.State.Priority :: any, data.Eggs[TREAT])
	const x, y = Core.LowestBee(data.Honeycomb)
	if amount < 1 or not x or not y then
		return true
	end

	const console = assert(State.Console)
	console.Status(nil, "Feeding", TREAT, "for a quest")

	local ok = Reach(Player.SpawnPos.Value.Position, "Hive")
	if context.Cancelled then
		next_check = 0
		return false
	end

	if ok then
		const eggs, fed, honeycomb, discovered, uses = Event.ConstructHiveCellFromEgg(x, y, TREAT, amount, false)
		ok = fed
		if fed then
			const cache: any = require(ReplicatedStorage.ClientStatCache)
			cache:Set({ "Eggs", TREAT }, eggs)
			cache:Set("DiscoveredBees", discovered)
			cache:Set("Honeycomb", honeycomb)
			cache:Set({ "Totals", "EggUses" }, uses)
			console.Log("Fed", amount, TREAT, "for a quest")
		end
	end

	if not ok then
		console.Error("Could not feed a bee for a quest - trying again in 10 minutes")
		next_check = os.clock() + RETRY_SECONDS
	end
	return false
end, nil, { "Passive" })

const function refresh()
	next_check = 0
	Manager.Cancel("feedquest", StateConfig.quest_enabled and StateConfig.quest_feed_bees, State.Task1, "Cancelled", true)
end

refresh()
--a setting has one OnChange callback, and other quest tasks need this one too
Config.Subscribe("quest_enabled", refresh)
Config.OnChange("quest_feed_bees", refresh)

return nil
