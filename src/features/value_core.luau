--- Scores everything worth walking to in a field, so targets are compared instead of ranked in a
--- fixed order. The unit is "seconds of current income". No game access: tested offline.
---
--- A buff is worth what it adds until it runs out: collecting it also restarts the timer of the whole
--- stack, so a Focus token is worth much more just before the stack drops than right after a refresh.

export type Buff = {
	read Duration: number,
	read Max: number,
	--- Total pollen multiplier at a stack count, 1 at zero.
	read Multiplier: (stacks: number) -> number,
}

export type BuffState = {
	read Stacks: number,
	read Left: number,
}

export type Target = {
	read X: number,
	read Z: number,
	read End: number?,
	read Range: number,
	read Value: number,
}

-- Numbers from the game's BuffDefs, PetalTypes and ability descriptions.
const BUFFS: { [string]: Buff } = {
	["Inspire"] = { Duration = 5, Max = 50, Multiplier = function(s) return 1 + s end },
	["Baby Love"] = { Duration = 30, Max = 1, Multiplier = function(s) return if s > 0 then 2 else 1 end },
	["Blue Boost"] = { Duration = 15, Max = 10, Multiplier = function(s) return 1 + 0.2 * s end },
	["Red Boost"] = { Duration = 15, Max = 10, Multiplier = function(s) return 1 + 0.02 * s end },
	-- +3% critical chance each; about +7.6% mean pollen at the critical power of a late blue hive
	["Focus"] = { Duration = 20, Max = 10, Multiplier = function(s) return 1 + 0.076 * s end },
	["Melody"] = { Duration = 30, Max = 1, Multiplier = function(s) return if s > 0 then 1.12 else 1 end },
	-- Walk speed is not pollen, but every target is reached sooner
	["Haste"] = { Duration = 20, Max = 10, Multiplier = function(s) return 1 + 0.02 * s end },
	["Blue Petal"] = {
		Duration = 8,
		Max = 100,
		Multiplier = function(s) return if s > 0 then 1.25 + 0.75 * (s - 1) / 99 else 1 end,
	},
}

-- Icon asset id of tokens that give a buff
const BUFF_ICONS: { [number]: string? } = {
	[2000457501] = "Inspire",
	[1472256444] = "Baby Love",
	[1442863423] = "Blue Boost",
	[1442859163] = "Red Boost",
	[1629649299] = "Focus",
	[253828517] = "Melody",
	[65867881] = "Haste",
}

const TOKEN_LINK = 1629547638

-- Tokens with an effect other than a buff. Estimates from pollen per tag in our own logs:
-- bubbles make about 70% of the pollen, so tokens that create bubbles count for more.
const TOKENS: { [number]: number? } = {
	[4528414666] = 4, -- Summon Frog: 20 s or more of bubbles
	[8083943936] = 4, -- Surprise Party: gold balloon, turns bubbles gold
	[8083436978] = 2, -- Inflate Balloons
	[1874564120] = 3, -- Festive Gift
	[2319100769] = 1.5, -- Fetch
	[1442725244] = 0.9, -- Bombs: every 25th one spawns 25 bubbles
	[1442764904] = 0.9, -- Bombs+
	[1674871631] = 6, -- Ticket
}

const DEFAULT_TOKEN = 0.6
const RAINBOW_TOKEN = 3
const BUBBLE = 0.35
const GOLD_BUBBLE = 1.4
const OTHER_PETAL = 0.3

-- Turning and slowing down costs time even for a target next to the character
const STOP_COST = 0.25
const ARRIVAL_MARGIN = 0.2
const CLUSTER_RADIUS = 10
const CLUSTER_SHARE = 0.5

--- Gain of adding one stack, in seconds of current income.
const function BuffValue(name: string, state: BuffState?): number
	const buff = BUFFS[name]
	if not buff then
		return 0
	end

	const stacks = if state and state.Left > 0 then math.min(state.Stacks, buff.Max) else 0
	const left = if stacks > 0 and state then math.min(state.Left, buff.Duration) else 0

	const now = buff.Multiplier(stacks)
	const after = buff.Multiplier(math.min(stacks + 1, buff.Max))

	const with = after * buff.Duration
	const without = now * left + (buff.Duration - left)
	return (with - without) / now
end

const function TokenValue(id: number?, rainbow: boolean?, states: (string) -> BuffState?): number
	const buff = if id then BUFF_ICONS[id] else nil
	const value = if buff then BuffValue(buff, states(buff)) else (id and TOKENS[id]) or DEFAULT_TOKEN
	return if rainbow then value + RAINBOW_TOKEN else value
end

const function PetalValue(color: string?, states: (string) -> BuffState?): number
	return if color == "Blue" then BuffValue("Blue Petal", states("Blue Petal")) else OTHER_PETAL
end

const function BubbleValue(gold: boolean?): number
	return if gold then GOLD_BUBBLE else BUBBLE
end

--- Index of the target with the most value per second, or nil. Things next to a target count in part,
--- because the character collects them on the same trip.
const function Best(targets: { Target }, x: number, z: number, speed: number, now: number): number?
	if speed <= 0 then
		return nil
	end

	local best: number?
	local best_rate = 0

	for i, target in targets do
		const dx, dz = target.X - x, target.Z - z
		const travel = math.max(0, math.sqrt(dx * dx + dz * dz) - target.Range) / speed

		if target.End and target.End - now < travel + ARRIVAL_MARGIN then
			continue
		end

		local value = target.Value
		for j, other in targets do
			if j == i or other.End and other.End - now < travel + ARRIVAL_MARGIN then
				continue
			end

			const ox, oz = other.X - target.X, other.Z - target.Z
			if ox * ox + oz * oz <= CLUSTER_RADIUS * CLUSTER_RADIUS then
				value += other.Value * CLUSTER_SHARE
			end
		end

		const rate = value / (travel + STOP_COST)
		if rate > best_rate then
			best = i
			best_rate = rate
		end
	end

	return best
end

return {
	BUFFS = BUFFS,
	BUFF_ICONS = BUFF_ICONS,
	TOKEN_LINK = TOKEN_LINK,

	BuffValue = BuffValue,
	TokenValue = TokenValue,
	PetalValue = PetalValue,
	BubbleValue = BubbleValue,
	Best = Best,
}
