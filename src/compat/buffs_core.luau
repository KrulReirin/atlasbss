--- Rebuilds the buff tiles from the player's modifiers, for executors that cannot read the game's own tile list.
--- No game access, so it can be tested offline.

export type Tile = {
	TimerStart: number,
	TimerDur: number,
	Combo: number,
}

export type Mod = {
	Src: string?,
	Start: number?,
	Dur: number?,
	Combo: number?,
	Removed: boolean?,
}

export type Modifiers = { [string]: { [string]: { Mods: { Mod }? } } }

--- Timed buffs that still run and buffs without a timer, both by name.
const function Tiles(modifiers: Modifiers, now: number): ({ [string]: Tile }, { [string]: Tile })
	const timed: { [string]: Tile } = {}
	const permanent: { [string]: Tile } = {}

	for _, groups in modifiers do
		for _, group in groups do
			for _, mod in group.Mods or {} do
				const name = mod.Src
				if not name or mod.Removed then
					continue
				end

				const start, dur = mod.Start or now, mod.Dur
				if dur and start + dur <= now then
					continue
				end

				const into = if dur then timed else permanent
				const known = into[name]

				--one buff changes several stats; the modifiers can disagree while the game updates them
				if not known or start + (dur or 0) > known.TimerStart + known.TimerDur then
					into[name] = { TimerStart = start, TimerDur = dur or math.huge, Combo = mod.Combo or 1 }
				end
			end
		end
	end

	return timed, permanent
end

return {
	Tiles = Tiles,
}
