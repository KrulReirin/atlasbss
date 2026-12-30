--!strict
-- Dapper Bear shop choice with no Roblox access, so tests/dapper.test.luau can run it offline.

export type Offer = {
	Slot: number,
	Name: string,
	--- 0 to 5, as the shop shows it.
	Potential: number,
	Honey: number,
	Tickets: number,
	--- Changes when the slot gets a new Beequip.
	Cycle: number,
	--- The game says it can be bought now: quests done, enough honey and tickets, not bought yet.
	CanBuy: boolean,
}

export type Limits = {
	Wanted: { [string]: boolean? },
	Slots: number,
	Potential: number,
	Honey: number,
	Tickets: number,
	KeepTickets: number,
}

--- The wanted offer with the highest potential inside every limit, or nil. `failed` holds cycles that did not work.
const function Pick(offers: { Offer }, limits: Limits, failed: { [number]: number? }): Offer?
	local best: Offer?
	for _, offer in offers do
		if
			not offer.CanBuy
			or not limits.Wanted[offer.Name]
			or offer.Slot > limits.Slots
			or offer.Potential < limits.Potential
			or offer.Honey > limits.Honey
			or limits.Tickets - offer.Tickets < limits.KeepTickets
			or failed[offer.Slot] == offer.Cycle
		then
			continue
		end
		if not best or offer.Potential > best.Potential then
			best = offer
		end
	end
	return best
end

return { Pick = Pick }
