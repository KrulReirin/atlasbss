-- lune run tests/materials.test.luau
-- Farming never takes a material below its "Keep At Least" number.
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local source = fs.readFile("src/features/materials.luau")
source = source:gsub("%f[%w_]const function", "local function"):gsub("%f[%w_]const ", "local ")

-- What is left of `owned` after `hours` of farming.
local function run(owned: number, values: { [string]: any }, hours: number, options: any?): number
	local now = 0
	local cache = { PlayerActiveTimes = {}, Eggs = { BlueExtract = owned, Enzymes = owned } }
	local modules = {
		["@s/types"] = {},
		["@s/state"] = { Console = { Log = function() end } },
		["@s/core/config"] = { Values = values },
		["@s/remotes"] = {
			Cache = function() return cache end,
			GetBuffInfo = function() return nil end,
			Event = { PlayerActivesCommand = function(data)
				local key = data.Name:gsub(" ", "")
				cache.Eggs[key] -= 1
			end },
		},
	}
	local Materials = luau.load(source, { debugName = "materials", environment = {
		require = function(name) return assert(modules[name], name) end,
		workspace = { GetServerTimeNow = function() return now end },
	} })()
	for minute = 1, hours * 60 do
		now = minute * 60
		Materials.Run(nil, options)
	end
	return if options then cache.Eggs.Enzymes else cache.Eggs.BlueExtract
end

local function config(keep: number?)
	return { materials = true, materials_blueextract = true, materials_blueextract_interval = 10,
		materials_blueextract_after_interval = true, materials_blueextract_keep = keep }
end

assert(run(30, config(nil), 2) == 18, "without a limit: one every 10 minutes")
for keep = 0, 40, 5 do
	for owned = 0, 60, 5 do
		local left = run(owned, config(keep), 24)
		assert(left == math.min(owned, keep), `owned {owned}, keep {keep}: {left} left`)
	end
end
-- a boss fight that asks for Enzymes still gets them
assert(run(5, { materials_enzymes_keep = 100 }, 1, { Enzymes = true }) < 5, "asked-for materials ignore the limit")

print("materials: all passed")
