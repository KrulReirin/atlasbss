-- lune run tests/dapper.test.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local source = fs.readFile("src/features/dapper_core.luau")
source = source:gsub("%f[%w_]const function", "local function"):gsub("%f[%w_]const ", "local ")
local Core = luau.load(source, { debugName = "dapper_core" })()

local NAMES = { "Candy Ring", "Bandage", "Whistle" }
local picks = 0
for _ = 1, 20000 do
	local wanted, offers, failed = {}, {}, {}
	for _, name in NAMES do
		wanted[name] = math.random(0, 1) == 1 or nil
	end
	for slot = 1, 6 do
		offers[slot] = {
			Slot = slot,
			Name = NAMES[math.random(#NAMES)],
			Potential = math.random(0, 50) / 10,
			Honey = math.random(0, 1000),
			Tickets = math.random(0, 200),
			Cycle = math.random(1, 3),
			CanBuy = math.random(0, 3) > 0,
		}
		failed[slot] = if math.random(0, 3) == 0 then math.random(1, 3) else nil
	end
	local limits = {
		Wanted = wanted,
		Slots = math.random(1, 6),
		Potential = math.random(0, 5),
		Honey = math.random(0, 1000),
		Tickets = math.random(0, 600),
		KeepTickets = math.random(0, 400),
	}
	local function allowed(o)
		return o.CanBuy
			and wanted[o.Name] == true
			and o.Slot <= limits.Slots
			and o.Potential >= limits.Potential
			and o.Honey <= limits.Honey
			and limits.Tickets - o.Tickets >= limits.KeepTickets
			and failed[o.Slot] ~= o.Cycle
	end

	local best = Core.Pick(offers, limits, failed)
	picks += if best then 1 else 0
	assert(not best or allowed(best), "only an offer inside every limit is bought")
	for _, offer in offers do
		if allowed(offer) then
			assert(best and best.Potential >= offer.Potential, "the best allowed offer is picked")
		end
	end
	assert(Core.Pick(offers, { Wanted = {}, Slots = 6, Potential = 0, Honey = 1e9, Tickets = 1e9, KeepTickets = 0 }, {}) == nil, "nothing is bought without a choice")
end
assert(picks > 500, "the test must reach real picks")
print("dapper: all passed")
