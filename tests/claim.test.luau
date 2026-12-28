-- lune run tests/claim.test.luau
local fs = require("@lune/fs")
local process = require("@lune/process")
local luau = require("@lune/luau")

local source = fs.readFile("src/features/claim_core.luau")
source = source:gsub("%f[%w_]const function", "local function"):gsub("%f[%w_]const ", "local ")
local Core = luau.load(source, { debugName = "claim_core" })()

assert(Core.SettingName("Bee Bear 2026") == "Bee Bear")
assert(Core.SettingName("Black Bear") == "Black Bear")

local function giving(npc: string, item: any): any
	return { { NPC = npc, Tasks = { { Type = "Collect Pollen" }, { Type = "Obtain To Give", Pack = { Category = "Eggs", Type = item, Amount = 5 } } } } }
end
local gives = giving("Onett", "StarTreat")
for _, item in { "Treat", "Blueberry", "Snowflake", "MoonCharm", "Tadpole", { "Pale Heart", "Window" } } do
	assert(not Core.TakesItems("Onett", giving("Onett", item)), "quests may take ordinary items")
end
for _, item in { "Star Treat", "PurplePotionVial", "TicketPlanter", "Festive Planter", { "Treat", "Cloud Vial" } } do
	assert(Core.TakesItems("Onett", giving("Onett", item)), "rare items stay")
end
assert(Core.TakesItems("Onett", { { NPC = "Onett", Tasks = { { Type = "Unknown" } } } }), "cannot be read")
assert(Core.TakesItems("Onett", gives))
assert(not Core.TakesItems("Black Bear", gives))
assert(Core.TakesItems("Bee Bear 2026", giving("Bee Bear 2026", "StarTreat")))
assert(not Core.TakesItems("Onett", { { NPC = "Onett", Tasks = { { Type = "Collect Items" } } } }))

local allowed = { ["Bee Bear"] = true, Onett = true }
assert(Core.ShouldTalk("Bee Bear 2026", allowed, "Exclamation", false, false))
assert(not Core.ShouldTalk("Bee Bear 2026", allowed, nil, false, false), "no alert")
assert(not Core.ShouldTalk("Onett", allowed, "Exclamation", true, false), "takes items")
assert(not Core.ShouldTalk("Onett", allowed, "Exclamation", false, true), "blocked")
assert(not Core.ShouldTalk("Mother Bear", allowed, "Exclamation", false, false), "not allowed")

-- walks that keep getting interrupted (dying on the way) must cost less than 1% of the time
assert(Core.InterruptedDelay(1) == 0)
local walking, total = 0, 0
for times = 1, 50 do
	walking += 20
	total += 20 + Core.InterruptedDelay(times)
end
assert(walking / total < 0.01)

-- Handing in a quest runs each task type's OnComplete, which is where items are taken. Every such
-- type in the game's own files must be caught, including ones a later update adds.
local DIR = "bss/scripts/ReplicatedStorage/Quests/TaskTypes"
local seen = 0
for _, file in fs.readDir(DIR) do
	if fs.readFile(`{DIR}/{file}`):find("OnComplete = function", 1, true) then
		seen += 1
		local task_type = file:gsub("%.luau$", "")
		assert(Core.TakesItems("X", { { NPC = "X", Tasks = { { Type = task_type, Item = "StarTreat" } } } }), task_type)
	end
end
assert(seen > 0, "no OnComplete found: the game changed how it takes items")
assert(not Core.TakesItems("X", { { NPC = "X", Tasks = { { Type = "Give Presents" } } } }), "only counts")

-- Presents: the best ornament for the hive colour first, each NPC once, and never a second choice
-- while the best one is only out of reach for a moment.
local ALL = { "BuckoBeeTranslated", "RileyBeeTranslated", "StickBugTranslated" }
local function free() return false end
assert(Core.NextPresent("Off", 5, 2026, ALL, free) == nil)
assert(Core.NextPresent("Blue Hive", 0, 2026, ALL, free) == nil)
assert(Core.NextPresent("Blue Hive", nil, 2026, ALL, free) == nil)
assert(Core.NextPresent("Blue Hive", 1, 2026, ALL, free) == "Bucko Bee")
assert(Core.NextPresent("Red Hive", 1, 2026, ALL, free) == "Riley Bee")
assert(Core.NextPresent("Blue Hive", 1, 2026, {}, free) == "Black Bear", "Bucko needs a translator")
assert(Core.NextPresent("Blue Hive", 1, 2026, ALL, function(npc) return npc == "Bucko Bee" end) == nil, "wait")

local script = fs.readFile("bss/scripts/ReplicatedStorage/Quests/Beesmas2026Quests.luau")
for _, mode in { "Blue Hive", "Red Hive", "White Hive" } do
	local flags, given = table.clone(ALL), {}
	table.insert(flags, "Gifted Bucko BeeXmas2025")
	while true do
		local npc = Core.NextPresent(mode, 1, 2026, flags, free)
		if not npc then
			break
		end
		assert(not given[npc], npc .. " twice")
		given[npc] = true
		-- the flag name must be the one the game sets
		local flag = `{npc}Xmas2026`
		if not script:find(`GivePresent{flag}"`, 1, true) then
			flag = "Gifted " .. flag
		end
		assert(script:find(`GivePresent{flag}"`, 1, true), npc)
		table.insert(flags, flag)
	end
	local count = 0
	for _ in given do
		count += 1
	end
	assert(count == 12, count)
end
-- Opening a dialog cancels the claim task and the menus task finishes it, so the choice must be left
-- with that file before the button is pressed; an argument would be lost.
local claim = fs.readFile("src/tasks/main/7.claim.luau")
local want = claim:find('WantOption("Give Present")', 1, true)
assert(want and want < claim:find('Button("NPCs"', 1, true), "choice not left before opening the dialog")
print(`claim: all passed ({seen} hand-over types seen)`)
process.exit(0)
