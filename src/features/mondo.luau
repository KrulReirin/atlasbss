const State = require("@s/state")
const StateConfig = require("@s/core/config").State
const Items = require("@s/listeners/state").Items

const DESPAWN_SECONDS = 15 * 60
const MIN_BEES = 25
const MAX_DEATHS = 3

local seen: Model?
local seen_at = 0
local deaths = 0

--Mondo leaves after 15 minutes; "mondo_time" is how many minutes are left when we go
const function Wanted(): Model?
	const mondo = Items.Mondo
	if not mondo or not mondo.Parent or not StateConfig.mondo then
		return nil
	end
	if seen ~= mondo then
		seen = mondo
		seen_at = os.clock()
		deaths = 0
	end
	const due = DESPAWN_SECONDS - (os.clock() - seen_at) <= StateConfig.mondo_time * 60
	return if due and (State.Bees or 0) >= MIN_BEES and deaths < MAX_DEATHS then mondo else nil
end

--true when it killed us too often
const function Died(): boolean
	deaths += 1
	return deaths >= MAX_DEATHS
end

--it also disappears when nobody kills it in time
const function Killed(): boolean
	return os.clock() - seen_at < DESPAWN_SECONDS - 5
end

return { Wanted = Wanted, Died = Died, Killed = Killed }
