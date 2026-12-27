const State = require("@s/state")
const Context = State.Context
const WaitWhile = require("@s/services").WaitWhile
const Move = require("@s/movement").Move

const TRIES = 4

--one walk can fail from bumping into something, so start again from wherever that left us
return function(position: Vector3, name: string?): boolean
	for attempt = 1, TRIES do
		if State.Humanoid.Health > 0 and Move(position, name) then
			return true
		end
		if Context.Cancelled then
			return false
		end

		WaitWhile(function()
			return not Context.Cancelled
		end, 0.5 * attempt)
	end
	return false
end
