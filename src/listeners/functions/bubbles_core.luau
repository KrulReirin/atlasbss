--- Bubble tracking rules, free of game access so they can be tested offline.
export type EventData = {
	read Action: string?,
	read ID: number,
	read Pos: Vector3,
	read Gold: boolean?,
	read Dur: number?,
}

export type Bubble = {
	read Position: Vector3,
	read End: number,
	Gold: boolean?,
	Field: string?,
}

--- The game's own default, see ReplicatedStorage.LocalFX.Bubble.
const DEFAULT_DURATION = 4

--- Returns true when a new bubble was added.
--- The game sends no event when a bubble runs out, so every bubble needs an End.
const function Apply(bucket: { [number]: Bubble? }, data: EventData, now: number, track: boolean): boolean
	const action = data.Action or "Spawn"
	const id = data.ID

	if action == "Pop" then
		bucket[id] = nil
	elseif action == "TurnGold" then
		const bubble = bucket[id]
		if bubble then
			bubble.Gold = true
		end
	elseif action == "Spawn" and track then
		bucket[id] = {
			Position = data.Pos,
			End = now + (data.Dur or DEFAULT_DURATION),
			Gold = data.Gold,
		}
		return true
	end

	return false
end

--- Can something at `distance` be reached before it runs out?
const function Reachable(end_time: number, now: number, distance: number, speed: number): boolean
	return speed > 0 and end_time - now >= distance / speed
end

return {
	Apply = Apply,
	Reachable = Reachable,
}
