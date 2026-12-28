-- lune run tests/condenser.test.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local source = fs.readFile("src/features/condenser_core.luau")
source = source:gsub("%f[%w_]const function", "local function"):gsub("%f[%w_]const ", "local ")
local Core = luau.load(source, { debugName = "condenser_core" })()

local NAMES = { "Comforting", "Motivating", "Satisfying", "Refreshing", "Invigorating" }
local rng = Random and Random.new(1) or nil
local function roll(from: number, to: number): number
	return if rng then rng:NextInteger(from, to) else math.random(from, to)
end

for _ = 1, 5000 do
	local allowed, hours, vials = {}, {}, {}
	for _, name in NAMES do
		allowed[name] = roll(0, 1) == 1
		hours[name] = if roll(0, 3) > 0 then roll(0, 24) else nil
		vials[name] = if roll(0, 3) > 0 then roll(0, 11) else nil
	end
	local keep = roll(0, 12)
	local picked = Core.Pick(allowed, hours, vials, keep)

	local any = false
	for _, name in NAMES do
		local usable = allowed[name] and hours[name] and hours[name] - 12 >= keep and (vials[name] or 0) < 10
		any = any or usable == true
		if picked == name then
			assert(usable, "the picked nectar must be allowed, long enough and not full")
		elseif picked and usable then
			assert((vials[picked] or 0) <= (vials[name] or 0), "the fewest vials come first")
		end
	end
	assert((picked ~= nil) == any, "a usable nectar is always picked")
end

print("condenser: all passed")
