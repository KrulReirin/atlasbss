--!strict
-- Bamboo Shoots choices with no Roblox access, so tests/runes.test.luau can run it offline.

export type Shoot = {
	ID: number,
	--- Grown: it can be stood on.
	Solid: boolean,
	--- Shown, but takes no pollen (the last shoot, until the others are grown).
	Locked: boolean,
	--- The tall one that holds the main reward.
	Last: boolean,
}

export type Rune = {
	Shape: string,
	Closed: boolean?,
	Busy: boolean?,
	LastUsed: number?,
	Cooldown: number?,
	SilentSince: number?,
}

--- What the button of a rune would do now. `cooldown` is the time until it wakes up, `change` the time until a shape
--- that fits no active Hive Combo can be changed (nil when the game has this switched off).
const function Action(rune: Rune, fits: boolean, cooldown: number, change: number?): ("Press" | "Change")?
	if rune.Busy then
		return nil
	elseif not fits then
		return if change == 0 then "Change" else nil
	end
	return if rune.Closed or cooldown > 0 then nil else "Press"
end

-- Balloons and field bonuses stay behind, so the bag can hold little more than half as much in another field.
-- A full bag takes no pollen, and then no shoot grows.
const BAG_START = 0.2

const function BagReady(bag: number, capacity: number): boolean
	return bag <= capacity * BAG_START
end

const RETRY_LAST = 4
-- The next shoot shows up a moment after the reward of the one before it.
const NEXT_SHOOT = 2.5

--- What to do now: stand on a grown shoot for its reward, or farm at the one that still grows.
--- The main reward ends the round, so the last shoot waits until nothing else is left.
--- `climbed` holds when a shoot was last stood on.
const function Next(shoots: { Shoot }, climbed: { [number]: number? }, now: number): ("climb" | "grow" | nil, number?)
	local grow: number?
	local last: Shoot?

	for _, shoot in shoots do
		if shoot.Last then
			last = shoot
		elseif shoot.Solid then
			if not climbed[shoot.ID] then
				return "climb", shoot.ID
			end
		elseif not shoot.Locked and (not grow or shoot.ID < grow) then
			grow = shoot.ID
		end
	end

	if grow then
		return "grow", grow
	end

	for id, at in climbed do
		if at and (not last or id ~= last.ID) and now - at < NEXT_SHOOT then
			return nil, nil
		end
	end

	if last then
		if not last.Solid then
			return if last.Locked then nil else "grow", if last.Locked then nil else last.ID
		end

		--it can still be locked for a moment after the shoot before it is grown
		const at = climbed[last.ID]
		if not at or now - at >= RETRY_LAST then
			return "climb", last.ID
		end
	end
	return nil, nil
end

return {
	Action = Action,
	BagReady = BagReady,
	Next = Next,
}
