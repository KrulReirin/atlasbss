--- Finds out which planter a growth update belongs to. No game access, so it can be tested offline.

export type Bulb = {
	Before: number, --growth when the update came
	Now: number, --growth when its animation is over
	Known: boolean, --already has an id
}

--- The server sends steps of 0.1%
const TOLERANCE = 0.0004

--- Index of the only bulb that grew to `growth`, or nil when none or several did.
const function Match(bulbs: { Bulb }, growth: number): number?
	local found: number?

	for i, bulb in bulbs do
		if bulb.Known or bulb.Now <= bulb.Before or math.abs(bulb.Now - growth) > TOLERANCE then
			continue
		end
		if found then
			return nil
		end
		found = i
	end

	return found
end

return {
	Match = Match,
}
