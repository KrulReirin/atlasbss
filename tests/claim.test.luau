-- lune run tests/claim.test.luau
local fs = require("@lune/fs")
local process = require("@lune/process")
local luau = require("@lune/luau")

local source = fs.readFile("src/features/claim_core.luau")
source = source:gsub("%f[%w_]const function", "local function"):gsub("%f[%w_]const ", "local ")
local Core = luau.load(source, { debugName = "claim_core" })()

assert(Core.SettingName("Bee Bear 2026") == "Bee Bear")
assert(Core.SettingName("Black Bear") == "Black Bear")

local gives = { { NPC = "Onett", Tasks = { { Type = "Collect Pollen" }, { Type = "Obtain To Give" } } } }
assert(Core.TakesItems("Onett", gives))
assert(not Core.TakesItems("Black Bear", gives))
assert(Core.TakesItems("Bee Bear 2026", { { NPC = "Bee Bear 2026", Tasks = { { Type = "Obtain To Give" } } } }))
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
		assert(Core.TakesItems("X", { { NPC = "X", Tasks = { { Type = task_type } } } }), task_type)
	end
end
assert(seen > 0, "no OnComplete found: the game changed how it takes items")
print(`claim: all passed ({seen} hand-over types seen)`)
process.exit(0)
