-- What an account owns and what the gear of the upgrade route costs it.

const StateConfig = require("@s/core/config").State
const ReplicatedStorage = require("@s/services").ReplicatedStorage
const Remotes = require("@s/remotes")
const Core = require("@s/features/progression_core")

const ItemPackages: any = require(ReplicatedStorage:WaitForChild("ItemPackages") :: ModuleScript)

--one map of everything worn or held; names are unique across gear types
const function owned_gear(data: any): { [string]: boolean? }
	const owned = {}
	for _, list in { data.Accessories, data.Collectors, data.Sprinklers, data.Backpacks } do
		for _, name in list do
			owned[name] = true
		end
	end
	return owned
end

--- Bee count and the first unlocked cell without a bee
const function read_hive(data: any): (number, number?, number?)
	local bees = 0
	local empty_x, empty_y
	const unlocked = data.UnlockedCells

	--cells unlock row by row from the bottom, five to a row
	for index = 0, unlocked - 1 do
		const x, y = index % 5 + 1, index // 5 + 1
		const column = data.Honeycomb[`x{x}`]
		const cell = if column then column[`y{y}`] else nil

		if type(cell) == "table" and cell.Type then
			bees += 1
		elseif not empty_x then
			empty_x, empty_y = x, y
		end
	end
	return bees, empty_x, empty_y
end

const function package(step: Core.Step): { [string]: any }
	return { Category = step.Category, Type = step.Type, Amount = 1 }
end

const function GetView(data: any): Core.View
	const bees = read_hive(data)

	return {
		Owned = owned_gear(data),
		Bees = bees,
		Cells = data.UnlockedCells,
		MaxCells = StateConfig.prog_slots,
		Honey = data.Honey,
		Items = data.Eggs,
		Allowed = StateConfig.prog_materials :: any,
		--the server sells it anyway, only the shop window checks this
		Locked = function(step)
			const args = { ReplicatedStorage.ItemPackages, package(step), data } :: { any }
			const ok, reqs = pcall(Remotes.SecureCall, ItemPackages.PurchaseRequirements, table.unpack(args))
			return ok and reqs ~= nil and not Remotes.StatTools.CheckReqs(data, reqs)
		end,
		Cost = function(step)
			const item = package(step)
			const ok, can = pcall(Remotes.SecureCall, ItemPackages.CanPurchase, ReplicatedStorage.ItemPackages, item, data)
			if not ok or can == false then
				return nil
			end

			const ok2, cost = pcall(Remotes.SecureCall, ItemPackages.GetCost, ReplicatedStorage.ItemPackages, item, data)
			if not ok2 or type(cost) ~= "table" then
				return nil
			end
			--a single cost comes as one table, several as a list
			return if cost.Category then { cost } else cost
		end,
	}
end

return {
	GetView = GetView,
	ReadHive = read_hive,
	Package = package,
}
