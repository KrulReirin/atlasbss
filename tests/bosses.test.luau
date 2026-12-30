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
local task_source = fs.readFile("src/tasks/main/20.bosses.luau")
assert(tonumber(task_source:match("const LOOT_SECONDS = (%d+)")) >= 45, "looting is cut short")
assert(task_source:match('Name = "Tunnel Bear".-LootRange = (%d+)'), "no loot range for Tunnel Bear")

print("bosses: all passed")
