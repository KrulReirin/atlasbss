--!strict
-- Which amulet to keep, with no Roblox access, so tests/amulets.test.luau can run it offline.

export type Mod = { Type: string, Value: number, Op: string?, Params: { Color: string?, Tag: string?, Zone: string? }? }
export type Amulet = { Type: string, Mods: { Mod }? }

--- Total of one stat of an amulet.
const function Stat(amulet: Amulet?, name: string): number
	local total = 0
	if amulet and amulet.Mods then
		for _, mod in amulet.Mods do
			if mod.Type == name and type(mod.Value) == "number" then
				total += mod.Value
			end
		end
	end
	return total
end

--- True when the new amulet has more of the stat that matters most, or as much of it and more in total.
const function Better(new: Amulet, old: Amulet?, main: string): boolean
	if not old then
		return true
	end

	const a, b = Stat(new, main), Stat(old, main)
	if math.abs(a - b) > 1e-6 then
		return a > b
	end

	local sum_new, sum_old = 0, 0
	for _, mod in new.Mods or {} do
		sum_new += mod.Value
	end
	for _, mod in old.Mods or {} do
		sum_old += mod.Value
	end
	return sum_new > sum_old
end

--worth of one point of a stat for a blue hive; stats that hardly matter in a blue field count little
const COG_WORTH: { [string]: number } = {
	PollenBonus = 1,
	["PollenBonus Blue"] = 0.5,
	["PollenBonus Bee Gather"] = 0.5,
	["PollenBonus Bubble"] = 0.35,
	["PollenBonus White"] = 0.15,
	["PollenBonus Red"] = 0.05,
	PollenConversion = 0.5,
	["PollenConversion Blue"] = 0.3,
	["PollenConversion Red"] = 0.05,
	SuperCritPower = 0.3,
	BeeAttackMultiplier = 0.1,
	--goo is not what a blue hive lives from
	GooAmount = 0.05,
	--honey per bee, a plain number where a bee converts hundreds
	BaseConversionRate = 0.002,
	--thousands, and the same on every amulet of a tier
	ContainerSpace = 0,
}
const OTHER_WORTH = 0.1
--pollen of one field counts nearly in full where we farm and hardly anywhere else
const OUR_FIELD_WORTH = 0.8
const OTHER_FIELD_WORTH = 0.02

const function CogWorth(amulet: Amulet, field: string?): number
	local worth = 0
	for _, mod in amulet.Mods or {} do
		const kind = if mod.Params then mod.Params.Color or mod.Params.Tag else nil
		const zone = if mod.Params then mod.Params.Zone else nil
		const each = if zone
			then if zone == field then OUR_FIELD_WORTH else OTHER_FIELD_WORTH
			elseif kind then COG_WORTH[`{mod.Type} {kind}`]
			else COG_WORTH[mod.Type]
		worth += (each or OTHER_WORTH) * mod.Value
	end
	return worth
end

const function BetterCog(new: Amulet, old: Amulet?, field: string?): boolean
	return not old or CogWorth(new, field) > CogWorth(old, field)
end

return { Stat = Stat, Better = Better, BetterCog = BetterCog }
