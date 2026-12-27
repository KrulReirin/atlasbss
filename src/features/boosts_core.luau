--!strict
-- Which field to farm while field boosts run, with no Roblox access (tests/boosts.test.luau).

type Modifier = {
	Src: string?,
	Op: string?,
	Value: number?,
	Combo: number?,
	Dur: number?,
	Start: number?,
	Removed: boolean?,
}
type Buckets = { [string]: { Mods: { [any]: Modifier } } }

-- Walking to another field for the last seconds of a boost costs more than it gives.
const MIN_SECONDS_LEFT = 60

--- Stacks and seconds left of every running field boost, by field name.
const function Running(pollen_bonus: Buckets, now: number): { [string]: { Stacks: number, Left: number } }
	const running = {}
	for tag, bucket in pollen_bonus do
		const field = string.match(tag, "^Zone:(.-),?$")
		if not field then
			continue
		end
		for _, modifier in bucket.Mods do
			if modifier.Src == `{field} Boost` and not modifier.Removed then
				const left = (modifier.Start or 0) + (modifier.Dur or 0) - now
				if left > 0 then
					running[field] = { Stacks = modifier.Combo or modifier.Value or 1, Left = left }
				end
			end
		end
	end
	return running
end

--- The boosted field worth leaving `home` for, or nil. `home` wins with as many stacks.
const function Pick(
	pollen_bonus: Buckets,
	now: number,
	min_stacks: number,
	home: string,
	current: string?,
	allowed: (field: string) -> boolean
): string?
	const running = Running(pollen_bonus, now)
	const at_home = if running[home] then running[home].Stacks else 0

	local best: string?
	local best_stacks = math.max(at_home, min_stacks - 1)
	local best_left = 0
	for field, boost in running do
		const enough_time = boost.Left >= MIN_SECONDS_LEFT or field == current
		if field == home or not enough_time or not allowed(field) then
			continue
		end
		if boost.Stacks > best_stacks or best and boost.Stacks == best_stacks and boost.Left > best_left then
			best = field
			best_stacks = boost.Stacks
			best_left = boost.Left
		end
	end
	return best
end

-- A full hive balloon takes about five minutes to convert.
const CONVERT_SECONDS = 300

--- Whether converting should wait until the boost on `field` is over. A boosted field gives several times the
--- pollen, and the hive balloon only loses about 8% in ten minutes. An ending Balloon Blessing goes first.
const function DelayConvert(pollen_bonus: Buckets, now: number, field: string?, blessing_left: number?): boolean
	const boost = if field then Running(pollen_bonus, now)[field] else nil
	if not boost or boost.Left < 20 then
		return false
	end
	return not blessing_left or blessing_left > boost.Left + CONVERT_SECONDS
end

return {
	DelayConvert = DelayConvert,
	Running = Running,
	Pick = Pick,
}
