-- lune run tests/planters.test.luau
local fs = require("@lune/fs")
local process = require("@lune/process")
local luau = require("@lune/luau")

local source = fs.readFile("src/features/planters_core.luau")
source = source:gsub("%f[%w_]const function", "local function"):gsub("%f[%w_]const ", "local ")
local Core = luau.load(source, { debugName = "planters_core" })()

local failed, passed = 0, 0
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
	else
		failed += 1
		print("FAIL", name, err)
	end
end
local function eq(got: any, want: any, what: string?)
	if got ~= want then
		error(`{what or "value"}: got {got}, want {want}`, 2)
	end
end

local DEFS = {
	Paper = { MaxGrowth = 3600, NectarMultipliers = { Comforting = 0.75 } },
	Plastic = { MaxGrowth = 7200, Reusable = true },
	["Blue Clay"] = {
		MaxGrowth = 21600,
		Reusable = true,
		GrowthMultipliers = { Colors = { Blue = 1.25 } },
		NectarMultipliers = { Refreshing = 1.2, Comforting = 1.2 },
	},
	Tacky = { MaxGrowth = 28800, Reusable = true, NectarMultipliers = { Satisfying = 1.25, Comforting = 1.25 } },
	Candy = { MaxGrowth = 14400, Reusable = true, NectarMultipliers = { Motivating = 1.2 } },
	Plenty = { MaxGrowth = 57600, Reusable = true },
}
local NECTAR_FIELDS = {
	Comforting = { "Pine Tree Forest", "Bamboo Field", "Dandelion Field" },
	Motivating = { "Mushroom Field", "Spider Field", "Rose Field" },
	Refreshing = { "Blue Flower Field", "Coconut Field" },
	Satisfying = { "Sunflower Field", "Pumpkin Patch" },
	Invigorating = { "Clover Field", "Ant Field" },
}

local function world(over: any?): any
	local w = {
		Defs = DEFS,
		Planted = {},
		Inventory = { Paper = 60, Plastic = 1, ["Blue Clay"] = 1, Tacky = 1, Candy = 1 },
		Fields = {},
		FieldColor = { ["Pine Tree Forest"] = "Blue", ["Bamboo Field"] = "Blue", ["Blue Flower Field"] = "Blue" },
		NectarFields = NECTAR_FIELDS,
		NectarHours = {},
		Blocked = {},
	}
	for _, fields in NECTAR_FIELDS do
		for _, field in fields do
			if field ~= "Ant Field" then
				w.Fields[field] = true
			end
		end
	end
	for k, v in over or {} do
		w[k] = v
	end
	return w
end
local function memory(): any
	return { LastField = {} }
end

-- Applies actions like the game would, and checks the game's own limits on every step.
local function apply(w: any, action: any)
	if action.Kind == "harvest" then
		for i, planted in w.Planted do
			if planted.ID == action.ID then
				table.remove(w.Planted, i)
				w.Inventory[planted.Type] = (w.Inventory[planted.Type] or 0) + (if DEFS[planted.Type].Reusable then 1 else 0)
				return
			end
		end
		error("harvested a planter that is not there")
	end

	assert(#w.Planted < 3, "fourth planter")
	assert((w.Inventory[action.Type] or 0) > 0, "not owned: " .. action.Type)
	assert(w.Fields[action.Field], "locked field: " .. tostring(action.Field))
	for _, planted in w.Planted do
		assert(planted.Type ~= action.Type, "same type twice")
		assert(planted.Field ~= action.Field, "same field twice")
	end
	w.Inventory[action.Type] -= 1
	w.NextID = (w.NextID or 0) + 1
	table.insert(w.Planted, { ID = w.NextID, Type = action.Type, Field = action.Field, Growth = 0 })
end
local function settle(values: any, w: any, mem: any): number
	for step = 0, 20 do
		local action = Core.Next(values, w, mem)
		if not action then
			return step
		end
		apply(w, action)
	end
	error("never settles")
end
local function grow(w: any, hours: number)
	for _, planted in w.Planted do
		planted.Growth = math.min(1, planted.Growth + hours * 3600 / DEFS[planted.Type].MaxGrowth)
	end
end

local NECTAR = {
	planters_method = "Nectar",
	planters_nectar_preset = "Blue",
	planters_nectar_harvest_after_time = true,
	planters_nectar_time_to_harvest = 2,
	planters_nectar_harvest_at = 100,
}
local function with(base: any, over: any): any
	local t = table.clone(base)
	for k, v in over do
		t[k] = v
	end
	return t
end

test("names round trip", function()
	for type_name in DEFS do
		eq(Core.TypeOf(Core.DisplayName(type_name)), type_name)
	end
	eq(Core.DisplayName("Plenty"), "The Planter Of Plenty")
end)

test("nectar fills three slots by blue priority without spending disposables", function()
	local w = world()
	settle(NECTAR, w, memory())
	eq(#w.Planted, 3)
	eq(w.Planted[1].Type, "Blue Clay", "best comforting planter in a blue field")
	eq(w.Inventory.Paper, 60, "paper planters")
	eq(table.find(NECTAR_FIELDS.Motivating, w.Planted[2].Field) ~= nil, true, "second is motivating")
	eq(w.Planted[2].Type, "Candy")
	eq(table.find(NECTAR_FIELDS.Satisfying, w.Planted[3].Field) ~= nil, true, "third is satisfying")
end)

test("paper is used only when listed", function()
	local w = world()
	settle(with(NECTAR, { planters_nectar_allowed_planters = { ["Paper Planter"] = true } }), w, memory())
	eq(#w.Planted, 1)
	eq(w.Planted[1].Type, "Paper")
end)

test("a satisfied nectar gives way to a missing one", function()
	local w = world({ NectarHours = { Comforting = 20, Motivating = 20 } })
	local action = Core.Next(NECTAR, w, memory())
	eq(table.find(NECTAR_FIELDS.Satisfying, action.Field) ~= nil, true)
end)

test("nectars above their minimum: the biggest buff per hour wins, not the first in the list", function()
	local values = with(NECTAR, { planters_nectar_comforting_min = 6, planters_nectar_motivating_min = 6 })
	for _, name in { "refreshing", "satisfying", "invigorating" } do
		values[`planters_nectar_{name}_min`] = 6
	end

	-- Comforting is nearly full, so more of it is worth little; Satisfying is half full.
	local w = world({ NectarHours = { Comforting = 23, Motivating = 7, Refreshing = 7, Satisfying = 12, Invigorating = 7 } })
	local action = Core.Next(values, w, memory())
	eq(table.find(NECTAR_FIELDS.Motivating, action.Field) ~= nil, true, "motivating")
	eq(action.Type, "Candy", "best motivating planter")

	-- All low: the most valuable nectar in its fastest field.
	w = world({ NectarHours = { Comforting = 7, Motivating = 7, Refreshing = 7, Satisfying = 7, Invigorating = 7 } })
	action = Core.Next(values, w, memory())
	eq(action.Type, "Blue Clay")
	eq(table.find(NECTAR_FIELDS.Comforting, action.Field) ~= nil, true, "comforting")
end)

test("a week of planters holds the four blue nectars higher than the old order did", function()
	local values = with(NECTAR, { planters_nectar_preset = "Custom", planters_nectar_time_to_harvest = 4 })
	for rank, name in { "comforting", "motivating", "satisfying", "refreshing" } do
		values["planters_nectar_" .. name] = true
		values["planters_nectar_" .. name .. "_min"] = 4
		values["planters_nectar_" .. name .. "_p"] = rank
	end
	local defs = {
		Hydroponic = { MaxGrowth = 43200, Reusable = true, GrowthMultipliers = { Colors = { Blue = 1.5 } }, NectarMultipliers = { Refreshing = 1.4, Comforting = 1.4 } },
		Pesticide = { MaxGrowth = 36000, Reusable = true, GrowthMultipliers = { Zones = { ["Spider Field"] = 1.3 } }, NectarMultipliers = { Motivating = 1.3, Satisfying = 1.3 } },
		Tacky = { MaxGrowth = 28800, Reusable = true, GrowthMultipliers = { Zones = { ["Sunflower Field"] = 1.25 } }, NectarMultipliers = { Comforting = 1.25, Satisfying = 1.25 } },
	}
	local w = world({ Defs = defs, Inventory = { Hydroponic = 1, Pesticide = 1, Tacky = 1 } })
	w.NectarHours = { Comforting = 6, Motivating = 5, Satisfying = 9, Refreshing = 8 }

	local sum, steps = 0, 0
	for step = 1, 7 * 24 * 4 do
		for _ = 1, 6 do
			local action = Core.Next(values, w, memory())
			if not action then
				break
			end
			if action.Kind == "plant" then
				w.Inventory[action.Type] -= 1
				table.insert(w.Planted, { ID = step * 10 + #w.Planted, Type = action.Type, Field = action.Field, Growth = 0 })
			else
				for i, planted in w.Planted do
					if planted.ID == action.ID then
						table.remove(w.Planted, i)
						w.Inventory[planted.Type] += 1
						for name, fields in NECTAR_FIELDS do
							if table.find(fields, planted.Field) then
								local def = defs[planted.Type]
								local gain = planted.Growth * def.MaxGrowth / 3600 * (def.NectarMultipliers[name] or 1)
								w.NectarHours[name] = math.min(24, (w.NectarHours[name] or 0) + gain)
							end
						end
						break
					end
				end
			end
		end
		for _, planted in w.Planted do
			local def = defs[planted.Type]
			planted.Growth = math.min(1, planted.Growth + 900 * Core.GrowthMultiplier(def, planted.Field, w.FieldColor[planted.Field]) / def.MaxGrowth)
		end
		for name, hours in w.NectarHours do
			w.NectarHours[name] = math.max(0, hours - 0.25)
		end
		if step > 3 * 24 * 4 then
			steps += 1
			for _, name in { "Comforting", "Motivating", "Satisfying", "Refreshing" } do
				sum += w.NectarHours[name] / 4
			end
		end
	end
	print(string.format("  mean of the four blue nectars after three days: %.1f h", sum / steps))
	eq(sum / steps > 14, true, "mean hours")
end)

test("a low Satisfying Nectar comes before more Motivating", function()
	-- the main on 2026-12-28: a second planter went to Motivating (9 h) while Satisfying was at 2 h
	local w = world({
		NectarHours = { Comforting = 21, Motivating = 7, Satisfying = 5, Refreshing = 20, Invigorating = 20 },
		Inventory = { Plastic = 1 },
	})
	local values = with(NECTAR, { planters_nectar_preset = "Blue" })
	for _, name in { "comforting", "motivating", "satisfying", "refreshing", "invigorating" } do
		values[`planters_nectar_{name}_min`] = 1
	end
	local action = Core.Next(values, w, memory())
	eq(table.find(NECTAR_FIELDS.Satisfying, action.Field) ~= nil, true, `satisfying, got {action.Field}`)
end)

test("harvest after time counts grown hours, faster fields included", function()
	local planted = { ID = 1, Type = "Blue Clay", Field = "Pine Tree Forest", Growth = 0.4 }
	-- 0.4 * 6 h / 1.25 = 1.92 h
	eq(Core.Next(NECTAR, world({ Planted = { planted } }), memory()).Kind, "plant")
	planted.Growth = 0.42
	eq(Core.Next(NECTAR, world({ Planted = { planted } }), memory()).Kind, "harvest")
end)

test("smoking planters are kept when asked", function()
	local w = world({ Planted = { { ID = 1, Type = "Candy", Field = "Rose Field", Growth = 1, Puffshroom = true } } })
	eq(Core.Next(NECTAR, w, memory()).Kind, "harvest")
	eq(Core.Next(with(NECTAR, { planters_nectar_ignore_smoking = true }), w, memory()).Kind, "plant")
end)

test("blocked pairs and blacklisted fields are avoided", function()
	local values = with(NECTAR, { planters_nectar_fields_bl = { ["Bamboo Field"] = true } })
	local w = world({ Blocked = { ["Blue Clay|Pine Tree Forest"] = true } })
	local action = Core.Next(values, w, memory())
	eq(action.Field == "Bamboo Field", false)
	eq(`{action.Type}|{action.Field}` == "Blue Clay|Pine Tree Forest", false)
end)

test("manual rotates fields and never harvests with auto harvest off", function()
	local values: any = { planters_method = "Manual" }
	values.planters_manual_planter1_planter = "Plastic Planter"
	values.planters_manual_planter1_plant = true
	values.planters_manual_planter1_field1 = "Rose Field"
	values.planters_manual_planter1_field2 = "Clover Field"
	values.planters_manual_planter1_field3 = "None"
	values.planters_manual_planter1_harvest_at = 100

	local w, mem = world(), memory()
	local seen = {}
	settle(values, w, mem)
	w.Planted[1].Growth = 1
	eq(Core.Next(values, w, mem), nil)
	values.planters_manual_planter1_harvest = true
	for i = 1, 4 do
		seen[i] = w.Planted[1].Field
		mem.LastField[1] = seen[i]
		w.Planted[1].Growth = 1
		settle(values, w, mem)
	end
	eq(table.concat(seen, ","), "Rose Field,Clover Field,Rose Field,Clover Field")
end)

test("cycles alternate, finish before switching, and resume after a rejoin", function()
	local values: any = { planters_method = "Cycles" }
	local plan = {
		[2] = { { "Plastic Planter", "Rose Field" }, { "Candy Planter", "Clover Field" } },
		[4] = { { "Tacky Planter", "Sunflower Field" }, { "Plastic Planter", "Spider Field" } },
	}
	for index, entries in plan do
		values[`planters_cycles_cycle{index}_harvest_at`] = 100
		values[`planters_cycles_cycle{index}_harvest_at_percentage`] = true
		for i, entry in entries do
			values[`planters_cycles_cycle{index}_planter{i}`] = entry[1]
			values[`planters_cycles_cycle{index}_field{i}`] = entry[2]
		end
	end

	local w, mem = world(), memory()
	settle(values, w, mem)
	eq(mem.Cycle, 2)
	eq(#w.Planted, 2)

	grow(w, 2) -- Plastic done, Candy half way: harvest one, plant nothing
	settle(values, w, mem)
	eq(#w.Planted, 1)
	grow(w, 2)
	settle(values, w, mem)
	eq(mem.Cycle, 4)
	eq(#w.Planted, 2)

	local fresh = memory()
	settle(values, w, fresh)
	eq(fresh.Cycle, 4, "resumed cycle")
end)

test("any settings and any day keep the game's limits", function()
	local methods = { "Manual", "Nectar", "Cycles" }
	local presets = { "Blue", "Red", "White", "Custom" }
	local names, fields = { "None" }, { "None" }
	for type_name in DEFS do
		table.insert(names, Core.DisplayName(type_name))
	end
	for _, list in NECTAR_FIELDS do
		for _, field in list do
			table.insert(fields, field)
		end
	end
	local function pick(list: { string }): string
		return list[math.random(#list)]
	end

	for seed = 1, 400 do
		math.randomseed(seed)
		local values: any = {
			planters_method = pick(methods),
			planters_nectar_preset = pick(presets),
			planters_nectar_comforting = true,
			planters_nectar_invigorating = math.random() < 0.5,
		}
		for _, prefix in { "planters_nectar_", "planters_manual_planter1_", "planters_manual_planter2_", "planters_manual_planter3_" } do
			values[prefix .. "harvest_at"] = math.random(20, 100)
			values[prefix .. "harvest_at_percentage"] = math.random() < 0.5
			values[prefix .. "harvest_after_time"] = math.random() < 0.5
			values[prefix .. "time_to_harvest"] = math.random(1, 6)
			values[prefix .. "harvest"] = true
			values[prefix .. "plant"] = true
			values[prefix .. "planter"] = pick(names)
			for i = 1, 4 do
				values[prefix .. "field" .. i] = pick(fields)
			end
		end
		for index = 1, 5 do
			local prefix = `planters_cycles_cycle{index}_`
			values[prefix .. "harvest_at"] = math.random(20, 100)
			values[prefix .. "harvest_at_percentage"] = true
			for i = 1, 3 do
				values[prefix .. "planter" .. i] = pick(names)
				values[prefix .. "field" .. i] = pick(fields)
			end
		end

		local w, mem = world(), memory()
		for _ = 1, 30 do
			settle(values, w, mem)
			grow(w, math.random() * 3)
		end
	end
end)

test("every setting it reads exists in the UI", function()
	local known = fs.readFile("src/core/config.types.luau")
	local missing = {}
	local function spy(method: string, preset: string): any
		return setmetatable({}, {
			__index = function(_, key)
				if not known:find(key, 1, true) then
					missing[key] = true
				end
				if key == "planters_method" then
					return method
				elseif key == "planters_nectar_preset" then
					return preset
				elseif key:find("planter%d$") or key:find("_planter$") then
					return "Candy Planter"
				elseif key:find("field%d$") then
					return "Rose Field"
				elseif key:find("harvest_at$") or key:find("time_to_harvest$") or key:find("_min$") or key:find("_p$") then
					return 100
				end
				return nil
			end,
		})
	end

	for _, method in { "Manual", "Nectar", "Cycles" } do
		for _, preset in { "Blue", "Custom" } do
			Core.Next(spy(method, preset), world(), memory())
			local w = world({ Planted = { { ID = 1, Type = "Candy", Field = "Rose Field", Growth = 0.5 } } })
			Core.Next(spy(method, preset), w, memory())
		end
	end

	local names = {}
	for key in missing do
		table.insert(names, key)
	end
	eq(table.concat(names, ","), "")
end)

test("a planter that cannot be reached does not hold up the others", function()
	local values: any = { planters_nectar_preset = "Blue" }
	for slot, name in { "Candy Planter", "Tacky Planter" } do
		values[`planters_manual_planter{slot}_planter`] = name
		values[`planters_manual_planter{slot}_harvest`] = true
	end
	for _, method in { "Manual", "Nectar", "Cycles" } do
		values.planters_method = method
		values.planters_cycles_cycle1_planter1, values.planters_cycles_cycle1_field1 = "Candy Planter", "Rose Field"
		values.planters_cycles_cycle1_planter2, values.planters_cycles_cycle1_field2 = "Tacky Planter", "Pumpkin Patch"
		local action = Core.Next(values, world({
			Planted = {
				{ ID = 1, Type = "Candy", Field = "Rose Field", Growth = 1 },
				{ ID = 2, Type = "Tacky", Field = "Pumpkin Patch", Growth = 1 },
			},
			Blocked = { ["Candy|Rose Field"] = true },
		}), memory())
		eq(action and action.ID, 2, method)
	end
end)

test("a smoking planter from outside the cycle stays when asked", function()
	local values: any = { planters_method = "Cycles" }
	values.planters_cycles_cycle1_planter1, values.planters_cycles_cycle1_field1 = "Candy Planter", "Rose Field"
	for _, keep in { true, false } do
		values.planters_cycles_cycle1_ignore_smoking = keep
		local action = Core.Next(values, world({
			Inventory = {},
			Planted = { { ID = 9, Type = "Tacky", Field = "Pumpkin Patch", Growth = 1, Puffshroom = true } },
		}), memory())
		eq(action == nil, keep, `keep {keep}`)
	end
end)

test("time left counts the planter's length, not only its percentage", function()
	local long = Core.SecondsLeft(world(), { ID = 1, Type = "Plenty", Field = "Rose Field", Growth = 0.9 })
	local short = Core.SecondsLeft(world(), { ID = 2, Type = "Plastic", Field = "Rose Field", Growth = 0.8 })
	assert(short < long, `{short} {long}`)
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
