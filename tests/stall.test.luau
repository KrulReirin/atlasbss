-- lune run tests/stall.test.luau
-- A stuck account is noticed within minutes; normal farming never is.
local fs = require("@lune/fs")
local process = require("@lune/process")
local luau = require("@lune/luau")

local source = fs.readFile("src/core/stall_core.luau")
source = source:gsub("%f[%w_]const function", "local function"):gsub("%f[%w_]const ", "local ")
local Core = luau.load(source, { debugName = "stall_core" })()

local failed = 0
local function check(ok: boolean, message: string)
	if not ok then failed += 1 print("WRONG", message) end
end

-- step(t) -> task, pollen per second, honey per second. Returns the actions with their time.
local function run(minutes: number, step, tracker)
	tracker = tracker or Core.New()
	local pollen, honey, actions = 0, 1e12, {}
	for t = 0, minutes * 60, 2 do
		local name, p, h = step(t, tracker)
		pollen += p * 2
		honey += h * 2
		local action = tracker.Update(t, { Task = name, Pollen = pollen, Honey = honey })
		if action then
			table.insert(actions, { t, action })
		end
	end
	return actions, tracker
end

-- farm 10 minutes, convert 3.5, walk 1: small, middle and big accounts, honey in one lump or none
for _, scale in { 100, 5e4, 4e7 } do
	local actions = run(300, function(t)
		local at = t % 870
		if at < 600 then return "set_field", scale, 0 end
		if at < 810 then return "set_field", 0, scale * 15 end
		return "quests", 0, 0
	end)
	check(#actions == 0, `normal farming at {scale} was called stuck {#actions} times`)
end

-- a five minute boss fight is not a stall, an endless one is
local function fight(seconds)
	return function(t, tracker)
		if t > 1200 and t < 1200 + seconds and not tracker.Blocked("mobs", t) then return "mobs", 0, 0 end
		return "set_field", 1000, 0
	end
end
check(#run(60, fight(300)) == 0, "a five minute fight was skipped")
check(#run(60, fight(3000)) >= 1, "an endless fight was not noticed")


-- Robo Bear: rounds have their own clock and earn next to nothing, the walks between them earn nothing
local function challenge(timed)
	local pollen = 0
	local tracker, stopped = Core.New(), 0
	for t = 0, 3600, 2 do
		local playing = t > 1200 and t < 3000
		if not playing then pollen += 2e9 end
		local in_round = playing and t % 360 < 290
		local action = tracker.Update(t, {
			Task = if playing then "rbc" else "set_field",
			Pollen = pollen,
			Honey = 0,
			Timed = timed and in_round,
		})
		if action then stopped += 1 end
	end
	return stopped
end
check(challenge(true) == 0, "a Robo Bear Challenge was called stuck")
check(challenge(false) >= 1, "a Robo Bear Challenge that hangs between rounds was not noticed")
-- the real case: one task that never ends. Farming must continue for nearly all of the time.
local lost = 0
local actions = run(600, function(t, tracker)
	if tracker.Blocked("toys", t) then return "set_field", 1000, 0 end
	lost += 2
	return "toys", 0, 0
end)
check(actions[1] and actions[1][1] <= 180 and actions[1][2].Kind == "skip", "a stuck task was not skipped within 3 minutes")
check(lost / 36000 < 0.05, `a stuck task cost {math.floor(lost / 360)}% of ten hours`)

-- farming itself is stuck: reset first, then restart the loop, never skip farming
local kinds = {}
for _, entry in run(10, function() return "set_field", 0, 0 end) do table.insert(kinds, entry[2].Kind) end
check(kinds[1] == "reset" and kinds[2] == "restart" and not table.find(kinds, "skip"), "wrong order: " .. table.concat(kinds, " "))

-- a skipped task that does not stop leads to a restart
kinds = {}
for _, entry in run(8, function() return "quests", 0, 0 end) do table.insert(kinds, entry[2].Kind) end
check(kinds[1] == "skip" and table.find(kinds, "restart") ~= nil, "a task that ignores the skip was left running")

-- crossing a field on the way (1% of the usual rate) is not progress; paused time does not count
actions = run(60, function(t) if t < 1800 then return "set_field", 1000, 0 end return "claim", 10, 0 end)
check(#actions > 0, "walking around was taken for farming")
local tracker = Core.New()
for t = 0, 3600, 2 do tracker.Clear() check(tracker.Update(t, { Task = "set_field", Pollen = 0, Honey = 0 }) == nil, "paused") end

-- frozen for a minute with no window open: released once a minute, and never during a cutscene or dialog
local function released(seconds: number, step): number
	local count, too_long = 0, Core.NewFrozen()
	for t = 0, seconds, 2 do
		if too_long(t, step(t)) then count += 1 end
	end
	return count
end
check(released(58, function() return true, false end) == 0, "released too early")
check(released(62, function() return true, false end) == 1, "a freeze that never ends was kept")
check(released(600, function(t) return t % 40 < 30, false end) == 0, "short cutscenes were cut off")
check(released(600, function() return true, true end) == 0, "a dialog was cut off")
check(released(600, function() return false, false end) == 0, "released while not frozen")

-- the game counts freezes, and its function can fail after letting go; neither may end the watcher
local held = 3
local camera = { PlayerFrozen = true }
function camera.EnablePlayerMovement()
	held -= 1
	if held <= 0 then camera.PlayerFrozen = false error("Cannot require a non-RobloxScript module") end
end
local ran, free, problem = pcall(Core.Release, camera)
check(ran and free == true and held == 0 and problem ~= nil, "an error while releasing ended the watcher")

print(if failed == 0 then "stall: ok" else `stall: {failed} wrong`)
process.exit(if failed == 0 then 0 else 1)
