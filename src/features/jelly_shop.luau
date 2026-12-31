const Services = require("@s/services")
const ReplicatedStorage = Services.ReplicatedStorage
const State = require("@s/state")

const Remotes = require("@s/remotes")
const Shops = require("@s/movement/shops")
const Reach = require("@s/features/reach")
const Core = require("@s/features/hive_core")

const ItemPackages: any = require(ReplicatedStorage:WaitForChild("ItemPackages") :: ModuleScript)
const Event: any = Remotes.Event

const function package(amount: number): { [string]: any }
	return { Category = "Eggs", Type = "RoyalJelly", Amount = amount }
end

--- The Royal Jelly package to buy when at most `most` is wanted and `keep` honey has to stay. Nil when none fits.
const function Package(most: number, keep: number): number?
	const data: any = Remotes.Cache()
	const ok, cost = pcall(Remotes.SecureCall, ItemPackages.GetCost, ReplicatedStorage.ItemPackages, package(1), data)
	if not ok or type(cost) ~= "table" or cost.Category ~= "Honey" or type(cost.Amount) ~= "number" then
		return nil
	end
	return Core.JellyPackage(data.Honey, keep, cost.Amount, most)
end

--- Walks to the shop and buys one package. Returns false when it failed.
const function Buy(context: any, amount: number): boolean
	const console = assert(State.Console)
	console.Status(nil, "Buying", amount, "Royal Jelly")
	if not Reach(Shops.RoyalJellyShop, "Royal Jelly Shop") or context.Cancelled then
		return false
	end
	if Event.ItemPackageEvent("Purchase", package(amount)) ~= true then
		console.Warn("Could not buy Royal Jelly - trying again in 10 minutes")
		return false
	end
	console.Log("Bought", amount, "Royal Jelly")
	task.wait(1)
	return true
end

return {
	Package = Package,
	Buy = Buy,
}
