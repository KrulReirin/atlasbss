const Manager = require("@s/core/manager")
const Config = require("@s/core/config")
const StateConfig = Config.State

const State = require("@s/state")
const Field = require("@s/movement/field")
const Quests = require("@s/features/quests")
const Core = require("@s/features/quests_core")
const StateQuests = Quests.State
const QuestTasks = StateQuests.Tasks

const FieldAvailable = require("@s/features/field_available")
const FindWinds = require("@s/features/winds")
const PetalFields = require("@s/utils/constants/petal_fields")

const REFRESH_SECONDS = 5
local next_refresh = 0

const function petal_field(color: string): string?
	if color == "Any" then
		return StateConfig.field
	end

	for _, field in PetalFields[color] or {} do
		if FieldAvailable(field) then
			return field
		end
	end
	return nil
end

const function refresh_list()
	if os.clock() < next_refresh then
		return
	end
	next_refresh = os.clock() + REFRESH_SECONDS
	Quests.Refresh()

	for _, quest in StateQuests.List do
		if quest.Type == "Petals" and not quest.Field and quest.Color then
			quest.Field = petal_field(quest.Color)
			quest.Color = nil
		end
	end
end

const function closed_fields(): { [string]: boolean? }
	const closed = {}
	for _, field in { "Coconut Field", "Stump Field", "Mountain Top Field" } do
		closed[field] = not FieldAvailable(field) or nil
	end
	return closed
end

--farms the field that advances the most quests; other quest types are handled by their own tasks
Manager.Add("quests", function(context)
	refresh_list()
	table.clear(QuestTasks)

	if StateConfig.winds_farm and StateConfig.winds_ignore_quests and FindWinds() then
		StateQuests.Current = nil
		return true
	end

	const field, quest = Core.PickField(StateQuests.List :: any, StateConfig :: any, {
		Blue = Field.ListBlue(),
		Red = Field.ListRed(),
		White = Field.ListWhite(),
	}, State.FieldName, closed_fields())
	if not field or not quest then
		StateQuests.Current = nil
		return true
	end

	if field ~= State.FieldName then
		Field.Set(field, true, true)
	end

	--the petal, bloom and duped token steps read these
	QuestTasks.DupedTokens = quest.Type == "Duped" or nil
	QuestTasks.Petals = quest.Type == "Petals" or nil
	QuestTasks.Blooms = quest.Type == "Petals" and StateConfig.quest_near_blooms or nil

	if quest.Type == "Goo" and StateConfig.quest_goo_method == "Gumdrops" then
		context.Gumdrops = true
		Manager.EnabledTasks.materials = true
	end

	StateQuests.Current = quest :: any
	const console = assert(State.Console)
	console.Status(true, `Quest: {quest.Title} in {field}`)
	return "farm"
end)

const FlowersToggle = require("@s/listeners/events/flowers")
Config.OnChange("quest_ants", FlowersToggle)
FlowersToggle()

const BloomsToggle = require("@s/listeners/functions/blooms")
Config.OnChange("quest_near_blooms", BloomsToggle)
BloomsToggle()

const PuffshroomsToggle = require("@s/listeners/events/puffshrooms")
Config.OnChange("quest_puffs", PuffshroomsToggle)
PuffshroomsToggle()

const function refresh()
	next_refresh = 0
	Quests.Reset()
	Manager.Cancel("quests", StateConfig.quest_enabled, State.Task1, "Cancelled", true)
end

for _, name in
	{
		"quest_best_blue_field",
		"quest_best_red_field",
		"quest_best_white_field",
		"quest_goo_method",
		"quest_xmas",
		"quest_xmas_prio",
		"quest_pollen",
		"quest_goo",
		"quest_petals",
	}
do
	Config.OnChange(name, refresh)
end

Config.OnChange("quest_enabled", function()
	refresh()
	PuffshroomsToggle()
end)

refresh()
return nil
