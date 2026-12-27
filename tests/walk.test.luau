-- lune run tests/walk.test.luau
-- A route step must climb a ladder at any frame rate, and give up at a real wall.
local fs = require("@lune/fs")
local process = require("@lune/process")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3

local source = fs.readFile("src/movement/walk.luau")
source = source:gsub("%f[%w_]const function", "local function"):gsub("%f[%w_]const ", "local ")

local LADDER, TOP, SPEED = 10, 26, 30

-- Walks +Z. At LADDER there is a ladder of height TOP; the character only catches it after
-- `pause` seconds of pushing, or in the air when `needs_jump`. A wall never lets go.
local function run(fps: number, kind: string, pause: number): (boolean, number)
	local dt = 1 / fps
	local root = { Position = Vector3.new(0, 0, 0) }
	local clock, pushed, climbing, dir = 0, 0, false, Vector3.zero
	local humanoid
	humanoid = setmetatable({ Health = 100 }, {
		__index = {
			GetState = function() return "Running" end,
			Move = function(_, d) dir = d end,
		},
		__newindex = function(_, key)
			if key == "Jump" and kind == "needs_jump" then
				climbing = true
			end
		end,
	})

	local function frame()
		clock += dt
		if clock > 60 then
			error("never gave up")
		end
		local p = root.Position
		if p.Z < LADDER or p.Y >= TOP then
			root.Position = p + dir * SPEED * dt
			if p.Z < LADDER and root.Position.Z > LADDER then
				root.Position = Vector3.new(p.X, p.Y, LADDER)
			end
		elseif climbing then
			root.Position = p + Vector3.new(0, 10 * dt, 0)
		else
			pushed += dt
			climbing = kind == "ladder" and pushed >= pause
		end
		return dt
	end

	local modules = {
		["@s/state"] = { Context = {}, Humanoid = humanoid },
		["@s/services"] = {
			UserInputService = {},
			RunService = { Heartbeat = { Wait = frame }, PreRender = { Wait = function() return frame() end } },
		},
	}
	local Walk = luau.load(source, {
		debugName = "walk",
		environment = {
			require = function(name) return modules[name] end,
			Vector3 = Vector3, os = { clock = function() return clock end }, table = table,
			getconnections = function() return {} end,
			Enum = { HumanoidStateType = { Freefall = "Freefall", Landed = "Landed" } },
		},
	})()

	local target = Vector3.new(0, TOP, 20)
	local step = Walk.WalkRoute or function(h, r, t, n, y) return Walk.WalkTo(h, r, t, 4, false, n, y) end
	return step(humanoid, root, target, nil, 0), clock
end

local failed = 0
for _, fps in { 7, 10, 15, 30, 60, 144 } do
	for _, case in { { "ladder", 0.09, true }, { "needs_jump", 0, true }, { "wall", 0, false } } do
		local ok, reached, seconds = pcall(run, fps, case[1], case[2])
		if not ok or reached ~= case[3] or (case[1] == "wall" and seconds > 10) then
			failed += 1
			print(`walk: {case[1]} at {fps} fps gave {reached} after {seconds}`)
		end
	end
end

print(if failed == 0 then "walk: ok" else `walk: {failed} wrong`)
process.exit(if failed == 0 then 0 else 1)
