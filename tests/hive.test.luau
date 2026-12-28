-- lune run tests/hive.test.luau
-- Rolling must never cost a gifted, event or mythic bee that was there before.
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local source = fs.readFile("src/features/hive_core.luau")
source = source:gsub("%f[%w_]const function", "local function"):gsub("%f[%w_]const ", "local ")
local Core = luau.load(source, { debugName = "hive_core" })()

local slots = Core.ParseSlots("4,9 1,10;4,9")
assert(#slots == 2 and slots[1].X == 4 and slots[1].Y == 9 and slots[2].X == 1 and slots[2].Y == 10)
assert(#Core.ParseSlots("") == 0 and #Core.ParseSlots(nil) == 0)
for _, wrong in { "6,1", "0,1", "1,11", "1", "a,b", "4,9 x", "1,2,3", "4, 9" } do
	assert(Core.ParseSlots(wrong) == nil, wrong)
end

for _, rarity in { "Common", "Rare", "Epic", "Legendary", "Mythic", "Event" } do
	for _, gifted in { false, true } do
		for _, need_gifted in { false, true } do
			for _, mythic in { false, true } do
				for _, ours in { false, true } do
					local bee = { Type = "Other", Traits = if gifted then { "Gifted" } else {} }
					local action = Core.Jelly(bee, rarity, "Diamond", need_gifted, mythic, ours)
					assert(action ~= "done")
					if action == "roll" then
						assert(rarity ~= "Event", "event bees are kept")
						assert(ours or not gifted, "a gifted bee of the hive is kept")
						assert(rarity ~= "Mythic" or mythic and not gifted and not ours, "mythics are kept")
					else
						assert(gifted or rarity == "Mythic" or rarity == "Event", "ordinary bees are rolled")
					end

					bee.Type = "Diamond"
					action = Core.Jelly(bee, "Legendary", "Diamond", need_gifted, mythic, ours)
					assert((action == "done") == (gifted or not need_gifted))
				end
			end
		end
	end
end
assert(Core.Jelly({ Type = "Rad", Equips = { {} } }, "Rare", "Diamond", true, true, false) == "keep")
assert(Core.Jelly({ Type = "New" }, nil, "Diamond", true, true, true) == "keep")

local wanted = { ["Convert Amount x"] = true }
assert(Core.HasMutation({ Type = "Diamond", Mutas = { ConvRateMul = 1.2 } }, wanted))
assert(not Core.HasMutation({ Type = "Diamond", Mutas = { ConvRateAdd = 30 } }, wanted))
assert(not Core.HasMutation({ Type = "Diamond" }, wanted))

print("hive: all passed")
