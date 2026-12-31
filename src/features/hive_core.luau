--!strict
-- Choices of the hive features with no Roblox access, so tests/hive.test.luau can run it offline.

export type Slot = { X: number, Y: number }
export type Bee = {
	Type: string,
	Traits: { string }?,
	Mutas: { [string]: number }?,
	Equips: { any }?,
	Radiation: number?,
}

const COLUMNS, ROWS = 5, 10
--- The shop also sells bigger ones, but what is left after the last roll is wasted honey.
const JELLY_PACKAGES = { 1000, 100, 10 }

--- Setting text to the name the game uses in a bee's data.
const MUTATIONS: { [string]: string } = {
	["Ability Rate"] = "AbilityRate",
	["Attack +"] = "AttackAdd",
	["Attack x"] = "AttackMul",
	["Convert Amount +"] = "ConvRateAdd",
	["Convert Amount x"] = "ConvRateMul",
	["Critical Chance"] = "CriticalChance",
	["Energy"] = "Energy",
	["Gather Amount +"] = "GatherAdd",
	["Gather Amount x"] = "GatherMul",
	["Instant Conversion"] = "InstantConversion",
	["Movespeed"] = "Movespeed",
}

--- "4,9 1,10" to slots (column, row). One wrong pair makes the whole text invalid, because a bee cannot be brought back.
const function ParseSlots(text: string?): { Slot }?
	const slots: { Slot }, seen: { [string]: boolean } = {}, {}

	for part in string.gmatch(text or "", "[^%s;]+") do
		const column, row = string.match(part, "^(%d+),(%d+)$")
		const x, y = tonumber(column), tonumber(row)
		if not x or not y or x < 1 or x > COLUMNS or y < 1 or y > ROWS then
			return nil
		end

		const key = `{x},{y}`
		if not seen[key] then
			seen[key] = true
			table.insert(slots, { X = x, Y = y })
		end
	end
	return slots
end

const function IsGifted(bee: Bee): boolean
	return bee.Traits ~= nil and table.find(bee.Traits, "Gifted") ~= nil
end

--- What Royal Jelly may do with a bee: "done" is the wanted bee, "keep" a bee that must not be lost.
--- `ours` is true for a bee that these rolls brought. A gifted mythic is always kept.
const function Jelly(
	bee: Bee,
	rarity: string?,
	want: string,
	gifted: boolean,
	replace_mythic: boolean,
	ours: boolean
): "done" | "keep" | "roll"
	if bee.Type == want and (not gifted or IsGifted(bee)) then
		return "done"
	elseif not rarity or rarity == "Event" or bee.Equips and next(bee.Equips) ~= nil then
		return "keep"
	elseif rarity == "Mythic" then
		return if replace_mythic and not IsGifted(bee) then "roll" else "keep"
	end
	return if IsGifted(bee) and not ours then "keep" else "roll"
end

--- Royal Jelly to buy in one go: the biggest package of the shop that fits the honey above `keep` and
--- the jelly that may still be used. Nil when none fits.
const function JellyPackage(honey: number, keep: number, price: number, left: number): number?
	if price <= 0 then
		return nil
	end
	for _, amount in JELLY_PACKAGES do
		if amount <= left and amount * price <= honey - keep then
			return amount
		end
	end
	return nil
end

--- True when the bee has one of the mutations allowed by the setting.
const function HasMutation(bee: Bee, wanted: { [string]: boolean? }): boolean
	for name, key in MUTATIONS do
		if wanted[name] and bee.Mutas and bee.Mutas[key] then
			return true
		end
	end
	return false
end

return {
	ParseSlots = ParseSlots,
	IsGifted = IsGifted,
	Jelly = Jelly,
	JellyPackage = JellyPackage,
	HasMutation = HasMutation,
}
