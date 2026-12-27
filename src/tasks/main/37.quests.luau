const Manager = require("@s/core/manager")
const Config = require("@s/core/config")
const StateConfig = Config.State

const State = require("@s/state")
const Field = require("@s/movement/field")
const Quests = require("@s/features/quests")
const Core = require("@s/features/quests_core")
const Materials = require("@s/features/materials").Run

const REFRESH_SECONDS = 5
local next_refresh = 0

--farms the field that advances the most quests; other quest types are handled by their own tasks
Manager.Add("quests", function(context)
	if os.clock() >= next_refresh then
		next_refresh = os.clock() + REFRESH_SECONDS
		Quests.Refresh()
	end

	const field, quest = Core.PickField(Quests.State.List :: any, StateConfig :: any, {
		Blue = Field.ListBlue(),
		Red = Field.ListRed(),
		White = Field.ListWhite(),
	}, State.FieldName)
	if not field or not quest then
		return true
	end

	if field ~= State.FarmingFieldName or field ~= State.FieldName then
		Field.Set(field, true)
	end

	const console = assert(State.Console)
	console.Status(true, `Quest: {quest.Title} in {field}`)

	if quest.Type == "Goo" and StateConfig.quest_goo_method == "Gumdrops" and Field.Find(State.Root.Position) == field then
		Materials(context, { Skip = true, Gumdrops = true })
	end
	return "farm"
end)

const function refresh()
	next_refresh = 0
	Manager.Cancel("quests", StateConfig.quest_enabled, State.Task1, "Cancelled", true)
end

refresh()
Config.OnChange("quest_enabled", refresh)

return nil
