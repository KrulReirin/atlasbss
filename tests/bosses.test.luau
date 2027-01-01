-- lune run tests/bosses.test.luau
-- Chased by a boss from anywhere in its lair, the player must get away and stay out of its reach.
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local source = fs.readFile("src/features/bosses_core.luau")
source = source:gsub("%f[%w_]const function", "local function"):gsub("%f[%w_]const ", "local ")
local Core = luau.load(source, { debugName = "bosses_core" })()

local function gap(a, b)
	return math.sqrt((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2)
end

local OVAL = { X = 182, Z = 192, RadiusX = 45, RadiusZ = 30 }

--seconds within reach after the first two, with a boss that always runs straight at us
local function fight(danger, boss_speed, my_speed)
	local angle = math.random() * 2 * math.pi
	local me = { X = OVAL.X + math.cos(angle) * OVAL.RadiusX, Z = OVAL.Z + math.sin(angle) * OVAL.RadiusZ }
	local boss = { X = OVAL.X + math.random(-50, 50), Z = OVAL.Z + math.random(-35, 35) }
	local dt, close, way = 0.1, 0, 1

	for i = 1, 1200 do
		local target
		target, way = Core.Orbit(me, boss, OVAL, way, my_speed, boss_speed)
		local d = gap(me, target)
		local share = math.min(1, my_speed * dt / math.max(d, 0.01))
		me = { X = me.X + (target.X - me.X) * share, Z = me.Z + (target.Z - me.Z) * share }
		d = gap(me, boss)
		if d > 1 then
			boss = { X = boss.X + (me.X - boss.X) / d * boss_speed * dt, Z = boss.Z + (me.Z - boss.Z) / d * boss_speed * dt }
		end
		assert(math.abs(me.X - OVAL.X) <= OVAL.RadiusX + 0.01 and math.abs(me.Z - OVAL.Z) <= OVAL.RadiusZ + 0.01, "left the path")
		if i > 20 and gap(me, boss) <= danger then
			close += dt
		end
	end
	return close
end

local worst = 0
for _ = 1, 300 do
	--King Beetle: reach 17, speed 20; slow accounts walk at about 30
	worst = math.max(worst, fight(17, 20, if math.random() < 0.5 then 31 else 72))
end
assert(worst <= 3, `within reach of the King Beetle for {worst} of 120 seconds`)

--Tunnel Bear: the lunge reaches 15, one hit kills
for _ = 1, 2000 do
	local boss, me = math.random(330, 1000), nil
	repeat
		me = math.random(320, 1000)
	until math.abs(me - boss) > 20
	local x = Core.Back(me, boss, 45, 320, 1000)
	if x then
		assert(x >= 320 and x <= 1000)
		assert((x < boss) == (me < boss) or x == boss, "never walks past the bear")
	else
		assert(math.abs(me - boss) >= 20)
	end
end

-- Looting goes on exactly while something in range has not run out: Tunnel Bear drops a line up to 200 studs long.
for step = 0, 40 do
	local distance = step * 10
	for _, ends in { 5, 15, false } do
		local left = Core.LootLeft({ {}, { [7] = { X = 600 - distance, Z = -46 } } }, function() return ends or nil end, 10, { X = 600, Z = -46 }, 300)
		assert(left == (ends == 15 and distance <= 300), `loot {distance} studs away, ends {ends}`.."")
	end
end
assert(not Core.LootLeft({ {}, {} }, function() return 99 end, 0, { X = 0, Z = 0 }, 300))
-- the task must not stop after a fixed short time or look only next to the boss
local task_source = fs.readFile("src/tasks/main/bosses.luau")
assert(tonumber(task_source:match("const LOOT_SECONDS = (%d+)")) >= 45, "looting is cut short")
assert(task_source:match('Name = "Tunnel Bear".-LootRange = (%d+)'), "no loot range for Tunnel Bear")

-- Coconut Crab: eight strikes of 20 studs, the first at the player, the rest anywhere in the field.
-- One hit takes two thirds of the health, so nearly every strike has to miss, and the edge must stay untouched.
do
	--the same area as in the task, and it has to keep clear of the crab's body (hits up to Z = 472)
	local x, z, rx, rz = fs.readFile("src/tasks/main/bosses.luau"):match("COCONUT_FIELD: Core%.Oval = { X = (%-?%d+), Z = (%d+), RadiusX = (%d+), RadiusZ = (%d+) }")
	local FIELD = { X = tonumber(x), Z = tonumber(z), RadiusX = tonumber(rx), RadiusZ = tonumber(rz) }
	assert(FIELD.Z + FIELD.RadiusZ <= 467, "within reach of the crab's body")
	local SPEED, STEP, ROUNDS = 33, 0.05, 15
	local hits, doubles, total = 0, 0, 0
	for _, every in { 0.3, 0.5, 1 } do
		for _, fall in { 1.5, 2, 3 } do
			for _ = 1, ROUNDS do
				local angle = math.random() * 2 * math.pi
				local me = { X = FIELD.X + math.cos(angle) * 40, Z = FIELD.Z + math.sin(angle) * 14 }
				local boss = { X = FIELD.X, Z = 495 }
				local strikes, made, got, target = {}, 0, 0, me
				for i = 0, (every * 8 + fall) / STEP do
					if made < 8 and i * STEP >= made * every then
						made += 1
						table.insert(strikes, {
							X = if made == 1 then me.X else FIELD.X + math.random(-60, 60),
							Z = if made == 1 then me.Z else 469 + math.random(-31, 31),
							In = fall,
						})
					end
					--the task looks for a new spot ten times a second
					if i % 2 == 0 then target = Core.Dodge(me, boss, strikes, 20, FIELD, SPEED, 30) end
					local d = gap(me, target)
					local share = math.min(1, SPEED * STEP / math.max(d, 0.01))
					me = { X = me.X + (target.X - me.X) * share, Z = me.Z + (target.Z - me.Z) * share }
					assert(((me.X - FIELD.X) / FIELD.RadiusX) ^ 2 + ((me.Z - FIELD.Z) / FIELD.RadiusZ) ^ 2 <= 1.01, "left the safe part of the field")
					for k = #strikes, 1, -1 do
						strikes[k].In -= STEP
						if strikes[k].In <= 0 then
							got += if gap(me, strikes[k]) <= 20 then 1 else 0
							table.remove(strikes, k)
						end
					end
				end
				hits += got
				doubles += if got >= 2 then 1 else 0
				total += 1
			end
		end
	end
	assert(hits / total <= 0.05, `hit {hits} times in {total} coconut attacks`)
	assert(doubles <= 1, `two hits in one attack, {doubles} times`)
end

-- The crab lines up along X, stops for half a second and jabs its lane seven times, three rounds (recorded 2027-01-01).
-- Standing still takes all 21 hits. However wide the lane is, at most two jabs of a round may land.
for _, lane in { 16, 20, 25 } do
	for _ = 1, 200 do
		local me, crab, side, hits = math.random(-45, 45), math.random(-45, 45), 1, 0
		for _ = 1, 3 do
			while math.abs(me - crab) >= 4 do
				side = Core.Sidestep(crab, 0, side)
				me += math.clamp(side * 48 - me, -33 * 0.05, 33 * 0.05)
				crab += math.clamp(me - crab, -26 * 0.05, 26 * 0.05)
			end
			for i = 1, 42 do
				side = Core.Sidestep(crab, 0, side)
				me += math.clamp(side * 48 - me, -33 * 0.05, 33 * 0.05)
				--windup of 0.5 seconds, then a jab every 0.26
				if i >= 10 and (i - 10) % 5 == 0 and math.abs(me - crab) < lane then
					hits += 1
				end
			end
		end
		assert(hits <= 6, `{hits} jabs hit with a lane of {lane}`)
	end
end

--the warning circle of the game runs on Dur; FallDuration is not always sent
local hook = fs.readFile("src/listeners/hooks/particles.luau"):match("CrabCoconuts%[data%.Pos%] = (%b{})")
assert(hook and hook:find("data.Dur", 1, true) and hook:find("or 2.6", 1, true), "crab coconuts have no safe landing time")

--nobody plants or harvests in the Coconut Field while the crab is there
assert(fs.readFile("src/features/planters/init.luau"):match("function is_free.-CrabThere%(field%).-return false"), "planting next to the crab")
assert(fs.readFile("src/features/planters/harvest.luau"):match("function Harvest.-CrabThere%(field%) then%s+return false"), "harvesting next to the crab")

print("bosses: all passed")
