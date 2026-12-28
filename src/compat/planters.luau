--!nocheck
--- The game's list of planters, read from the models in the world. Used when the game's own list cannot be read.
---
--- The models show everything but the id the server wants for a harvest. It comes with the event of a new planter and
--- with every growth update. A planter whose id is not known yet gets a text as id; it is harvested with its prompt.
local Core = require("@s/compat/planters_core")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Events = ReplicatedStorage.Events

local GROW_ANIMATION = 1.4
local SAME_PLACE = 2

return function(load, run, is_current)
	local types = {}
	for name, data in load(ReplicatedStorage.PlanterTypes).GetTypes() do
		--Debug and Test use the pot of the Plastic Planter
		if data.PotModel and name ~= "Debug" and name ~= "Test" then
			types[data.PotModel.Name] = name
		end
	end

	--ids survive a reload; growth updates of a full planter never come again
	local genv = getgenv()
	local ids = genv.atlas_planter_ids or setmetatable({}, { __mode = "k" })
	genv.atlas_planter_ids = ids

	local entries = setmetatable({}, { __mode = "k" })
	local unknown = 0

	local function bulbs()
		local list = {}
		for _, folder in workspace:GetChildren() do
			if folder.Name == "Planters" then
				for _, item in folder:GetChildren() do
					if item.Name == "PlanterBulb" and item:FindFirstChild("GrowthPercent") then
						table.insert(list, item)
					end
				end
			end
		end
		return list
	end

	local function pot_of(bulb)
		local best, nearest = nil, SAME_PLACE
		for _, item in bulb.Parent:GetChildren() do
			if item:IsA("Model") and types[item.Name] then
				local offset = item:GetPivot().Position - bulb.Position
				local distance = math.sqrt(offset.X * offset.X + offset.Z * offset.Z)
				if distance < nearest then
					best, nearest = item, distance
				end
			end
		end
		return best
	end

	local function known(id)
		for bulb, other in ids do
			if other == id and bulb.Parent then
				return true
			end
		end
		return false
	end

	local connections = {}
	local function on(name, fn)
		table.insert(
			connections,
			Events[name].OnClientEvent:Connect(function(...)
				if is_current(run) then
					fn(...)
				else
					for _, connection in connections do
						connection:Disconnect()
					end
				end
			end)
		)
	end

	on("PlanterModelLoad", function(id, _, pos)
		--the model appears a moment later
		for _ = 1, 12 do
			task.wait(0.5)
			for _, bulb in bulbs() do
				local dx, dz = bulb.Position.X - pos.X, bulb.Position.Z - pos.Z
				if dx * dx + dz * dz < SAME_PLACE * SAME_PLACE then
					ids[bulb] = id
					return
				end
			end
		end
	end)

	on("PlanterModelGrow", function(id, growth)
		if not growth or known(id) then
			return
		end

		local list, states = bulbs(), {}
		for i, bulb in list do
			states[i] = { Before = bulb.GrowthPercent.Value }
		end

		task.wait(GROW_ANIMATION)
		for i, bulb in list do
			states[i].Now = bulb.GrowthPercent.Value
			states[i].Known = ids[bulb] ~= nil
		end

		local index = Core.Match(states, growth)
		if index then
			ids[list[index]] = id
		end
	end)

	on("PlanterModelUnload", function(id)
		for bulb, other in ids do
			if other == id then
				ids[bulb] = nil
			end
		end
	end)

	--- Own planters, in the shape of the game's list. An entry stays the same table while its planter stands.
	return function()
		local list = {}
		for _, bulb in bulbs() do
			--only your own planters show their growth in a label
			local pot = if bulb:FindFirstChild("Gui Attach") then pot_of(bulb) else nil
			if not pot then
				continue
			end

			local entry = entries[bulb]
			if not entry then
				unknown += 1
				local _, size = pot:GetBoundingBox()
				entry = {
					Active = true,
					IsMine = true,
					Type = types[pot.Name],
					Pos = pot:GetPivot().Position - Vector3.new(0, 1 + size.Y, 0),
					PotModel = pot,
					BulbPart = bulb,
					Unknown = "unknown" .. unknown,
				}
				entries[bulb] = entry
			end

			entry.ActorID = ids[bulb] or entry.Unknown
			entry.GrowthPercent = bulb.GrowthPercent.Value
			table.insert(list, entry)
		end
		return list
	end
end
