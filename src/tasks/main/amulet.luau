const Manager = require("@s/core/manager")
const StateConfig = require("@s/core/config").State
const AnswerAmulet = require("@s/features/amulets")

const CHECK_SECONDS = 5
local next_check = 0

--the Stump Snail dies while we farm its field, so nothing else is waiting for its amulet
Manager.Add("amulet", function()
	if os.clock() < next_check or not StateConfig.amulet_snail then
		return false
	end
	next_check = os.clock() + CHECK_SECONDS

	AnswerAmulet("Shell", nil, StateConfig.amulet_snail_old)
	return false
end)

Manager.EnabledTasks.amulet = true
return nil
