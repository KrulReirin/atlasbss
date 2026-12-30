const Manager = require("@s/core/manager")
const Config = require("@s/core/config")
const StateConfig = Config.State

const State = require("@s/state")
const Services = require("@s/services")
const ReplicatedStorage = Services.ReplicatedStorage

const Remotes = require("@s/remotes")
const Shops = require("@s/movement/shops")
const Reach = require("@s/features/reach")
const Core = require("@s/features/dapper_core")

const CHECK_SECONDS = 60
const RETRY_SECONDS = 600
const SLOTS = 6

const ItemPackages: any = require(ReplicatedStorage:WaitForChild("ItemPackages") :: ModuleScript)
const Event: any = Remotes.Event

const function package(slot: number): { [string]: any }
	return { Category = "Bundle", Type = `Dapper Bundle {slot}`, Amount = 1 }
end

const function read_offers(data: any): { Core.Offer }
	const tools: any = require(ReplicatedStorage.ShopTools.CyclingShopTools)
	const stock = tools.GetCache()
	const offers = {}

	for slot = 1, SLOTS do
		const bundle = stock[`Dapper Bundle {slot}`]
		const pack = if bundle and bundle.Packs then bundle.Packs[1] else nil
		--an old offer stays in the cache until the server sends the new one
		if not pack or pack.Category ~= "Beequip" or (bundle.NextUpdate or 0) <= workspace:GetServerTimeNow() then
			continue
		end

		local honey, tickets = 0, 0
		for _, cost in bundle.Cost or {} do
			if cost.Category == "Honey" then
				honey += cost.Amount
			elseif cost.Type == "Ticket" then
				tickets += cost.Amount
			end
		end

		const ok, can =
			pcall(Remotes.SecureCall, ItemPackages.CanPurchase, ReplicatedStorage.ItemPackages, package(slot), data)
		table.insert(offers, {
			Slot = slot,
			Name = pack.Type,
			Potential = (pack.Quality or 0) * 5,
			Honey = honey,
			Tickets = tickets,
			Cycle = bundle.PurchaseCycle or 0,
			CanBuy = ok and can == true,
		})
	end
	return offers
end

const failed: { [number]: number? } = {}

const function pick(): Core.Offer?
	const data: any = Remotes.Cache()
	return Core.Pick(read_offers(data), {
		Wanted = StateConfig.dapper_buy :: any,
		Slots = StateConfig.dapper_slots,
		Potential = StateConfig.dapper_potential,
		Honey = StateConfig.dapper_honey * 1e9,
		Tickets = data.Eggs.Ticket or 0,
		KeepTickets = StateConfig.dapper_tickets,
	}, failed)
end

local next_check = 0
Manager.Add("dapper", function(context)
	if os.clock() < next_check then
		return true
	end
	next_check = os.clock() + CHECK_SECONDS

	const offer = pick()
	if not offer then
		return true
	end

	const console = assert(State.Console)
	console.Status(nil, "Buying", offer.Name)
	if not Reach(Shops.DapperBeequipShop, "Dapper Bear's Shop") then
		next_check = os.clock() + if context.Cancelled then CHECK_SECONDS else RETRY_SECONDS
		return false
	end

	--the shop can have changed on the way
	const now = pick()
	if context.Cancelled or not now or now.Slot ~= offer.Slot or now.Cycle ~= offer.Cycle then
		return false
	end

	if Event.ItemPackageEvent("Purchase", package(offer.Slot)) == true then
		console.Log("Bought", offer.Name, string.format("(potential %.1f)", offer.Potential), "for", offer.Tickets, "tickets")
	else
		console.Warn("Could not buy", offer.Name, "- waiting for the next one in this slot")
	end
	--one try per offer, so a slow answer cannot buy twice
	failed[offer.Slot] = offer.Cycle
	return false
end, nil, { "Passive" })

const function refresh()
	next_check = 0
	Manager.Cancel("dapper", StateConfig.dapper, State.Task1, "Cancelled", true)
end

refresh()
Config.OnChange("dapper", refresh)
for _, id in { "dapper_buy", "dapper_slots", "dapper_potential", "dapper_honey", "dapper_tickets" } do
	Config.OnChange(id, refresh)
end

return nil
