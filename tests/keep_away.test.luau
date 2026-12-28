-- lune run tests/keep_away.test.luau
-- A player who runs between random tokens must never come into reach of a mob that walks around in the field.
local fs = require("@lune/fs")
local process = require("@lune/process")
local luau = require("@lune/luau")

local source = fs.readFile("src/features/keep_away_core.luau")
source = source:gsub("%f[%w_]const function", "local function"):gsub("%f[%w_]const ", "local ")
local Core = luau.load(source, { debugName = "keep_away_core" })()

--a small generator of our own: the same fights on every machine
local function generator(seed)
	local value = seed * 7919 + 17
	return function()
		value = (value * 16807) % 2147483647
		return value / 2147483647
	end
end

local CENTER, SIZE = { X = 78, Z = -165 }, { X = 98, Z = 111 }
local RADIUS, MOB_RANGE, HIT_RANGE = 40, 28, 12
local FRAME = 1 / 20

local function spot(random)
	return {
		X = CENTER.X + (random() - 0.5) * (SIZE.X - 8),
		Z = CENTER.Z + (random() - 0.5) * (SIZE.Z - 8),
	}
end

local function distance(a, b)
	return Core.Closest(a, a, b)
end

local function step(from, to, length)
	local d = distance(from, to)
	if d <= length then
		return { X = to.X, Z = to.Z }
	end
	return { X = from.X + (to.X - from.X) / d * length, Z = from.Z + (to.Z - from.Z) / d * length }
end

--the check when a token is chosen: from inside of the circle every way out is allowed
local function allowed(me, target, mob)
	return distance(target, mob) >= RADIUS
		and (distance(me, mob) <= RADIUS or Core.Closest(me, target, mob) >= RADIUS)
end

local function fight(seed, speed, guarded)
	local random = generator(seed)
	local me, mob = spot(random), spot(random)
	while distance(me, mob) < RADIUS + 5 do
		me = spot(random)
	end
	local mob_goal, target, escaping = spot(random), nil, false
	local nearest, tokens, idle = math.huge, 0, 0
	local goal

	for _ = 1, 120 / FRAME do
		if distance(mob, mob_goal) < 1 then
			mob_goal = spot(random)
		end
		mob = step(mob, mob_goal, 19 * FRAME)

		local before = me
		if guarded and target and Core.Closest(me, target, mob) < MOB_RANGE then
			target = nil
		end
		if guarded and not target then
			escaping = distance(me, mob) < (if escaping then RADIUS + 3 else RADIUS)
		end
		if guarded and not target and escaping then
			local seen = step(mob, mob_goal, 19 * 0.7)
			if not goal or not Core.Good(me, goal, seen, RADIUS) then
				goal = Core.Escape(me, seen, CENTER, SIZE, RADIUS + 3)
			end
			me = step(me, goal, speed * FRAME)
		else
			goal = nil
			for _ = 1, 20 do
				local try = target or spot(random)
				if target or allowed(me, try, mob) then
					target = try
					break
				end
			end
			if target then
				me = step(me, target, speed * FRAME)
				if distance(me, target) < 4 then
					target = nil
					tokens += 1
				end
			end
		end
		if distance(before, me) == 0 then
			idle += 1
		end
		nearest = math.min(nearest, distance(me, mob))
	end
	return nearest, tokens, idle * FRAME
end

local failed = 0
local function test(name, fn)
	local ok, err = pcall(fn)
	failed += if ok then 0 else 1
	print(if ok then "ok  " else "FAIL", name, if ok then "" else err)
end

for _, speed in { 72, 31 } do
	test("never in reach at speed " .. speed, function()
		local hits, old_hits, worst, tokens, old_tokens, idle = 0, 0, math.huge, 0, 0, 0
		for seed = 1, 60 do
			local near, got, stood = fight(seed, speed, true)
			local old_near, old_got = fight(seed, speed, false)
			worst = math.min(worst, near)
			hits += if near < HIT_RANGE then 1 else 0
			old_hits += if old_near < HIT_RANGE then 1 else 0
			tokens += got
			old_tokens += old_got
			idle += stood
		end
		print(string.format(
			"     fights with a hit %d (without the guard %d) of 60, nearest %.0f, tokens %d (%d), idle %.0f s of 7200",
			hits, old_hits, worst, tokens, old_tokens, idle
		))
		assert(old_hits > 30, "the test no longer shows the problem")
		assert(hits == 0, hits .. " fights with a hit")
		assert(tokens > old_tokens * 0.6, "collects too little")
	end)
end

test("a way out that leads through the mob is not taken", function()
	local mob = { X = 77, Z = -161 }
	local me = { X = 77, Z = -140 }
	local out = Core.Escape(me, mob, CENTER, SIZE, 43)
	assert(out.Z > me.Z and distance(out, mob) >= 43, out.X .. ", " .. out.Z)
end)

test("closest point of a way", function()
	assert(Core.Closest({ X = 0, Z = 0 }, { X = 10, Z = 0 }, { X = 5, Z = 3 }) == 3)
	assert(Core.Closest({ X = 0, Z = 0 }, { X = 10, Z = 0 }, { X = -4, Z = 3 }) == 5)
	assert(Core.Closest({ X = 1, Z = 1 }, { X = 1, Z = 1 }, { X = 1, Z = 3 }) == 2)
end)

process.exit(if failed > 0 then 1 else 0)
