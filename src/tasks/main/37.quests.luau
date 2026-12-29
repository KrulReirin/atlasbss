const Manager = require("@s/core/manager")
const Config = require("@s/core/config")
const StateConfig = Config.State

const State = require("@s/state")
const Field = require("@s/movement/field")
const Quests = require("@s/features/quests")
const Core = require("@s/features/quests_core")
const QuestTasks = Quests.State.Tasks
const Materials = require("@s/features/materials").Run
const IsMobReady = require("@s/remotes").IsMobReady

const REFRESH_SECONDS = 5
local next_refresh = 0

--farms the field that advances the most quests; other quest types are handled by their own tasks
Manager.Add("quests", function(context)
	if os.clock() >= next_refresh then
		next_refresh = os.clock() + REFRESH_SECONDS
		Quests.Refresh()
	end
	table.clear(QuestTasks)

	const field, quest = Core.PickField(Quests.State.List :: any, StateConfig :: any, {
		Blue = Field.ListBlue(),
		Red = Field.ListRed(),
		White = Field.ListWhite(),
	}, State.FieldName, {
		--their bosses kill us there again and again
		["Coconut Field"] = IsMobReady("CoconutCrab") or nil,
		["Stump Field"] = IsMobReady("StumpSnail") or nil,
	})
	if not field or not quest then
		return true
	end

	if field ~= State.FarmingFieldName or field ~= State.FieldName then
		Field.Set(field, true)
	end

	--the petal, bloom and duped token steps read these
	QuestTasks.DupedTokens = quest.Type == "Duped" or nil
	QuestTasks.Petals = quest.Type == "Petals" or nil
	QuestTasks.Blooms = quest.Type == "Petals" and StateConfig.quest_near_blooms or nil

	const console = assert(State.Console)
	console.Status(true, `Quest: {quest.Title} in {field}`)

	if quest.Type == "Goo" and StateConfig.quest_goo_method == "Gumdrops" and Field.Find(State.Root.Position) == field then
		Materials(context, { Skip = true, Gumdrops = true })
	end
	return "farm"
end)

const function refresh()
	next_refresh = 0
	Quests.Reset()
	Manager.Cancel("quests", StateConfig.quest_enabled, State.Task1, "Cancelled", true)
end

const FlowersToggle = require("@s/listeners/events/flowers")
Config.OnChange("quest_ants", FlowersToggle)
FlowersToggle()

const BloomsToggle = require("@s/listeners/functions/blooms")
Config.OnChange("quest_near_blooms", BloomsToggle)
BloomsToggle()

refresh()
Config.OnChange("quest_enabled", refresh)

return nil
