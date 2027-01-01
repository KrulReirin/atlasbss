--!strict
-- Where to walk in a boss fight, with no Roblox access, so tests/bosses.test.luau can run it offline.

export type Point = { X: number, Z: number }
--- An oval path through the lair that stays off the walls.
export type Oval = { X: number, Z: number, RadiusX: number, RadiusZ: number }

const LOOK_AHEAD = 0.35 --radians
const SIMULATE_SECONDS = 3
const SIMULATE_STEP = 0.2
--- A turn has to be this much better, so that we do not run back and forth.
const TURN_GAIN = 6

const function gap(a: Point, b: Point): number
	return math.sqrt((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2)
end

const function toward(from: Point, to: Point, step: number): Point
	const share = math.min(1, step / math.max(gap(from, to), 0.01))
	return { X = from.X + (to.X - from.X) * share, Z = from.Z + (to.Z - from.Z) * share }
end

const function ahead(me: Point, oval: Oval, way: number): Point
	const angle = math.atan2((me.Z - oval.Z) / oval.RadiusZ, (me.X - oval.X) / oval.RadiusX) + way * LOOK_AHEAD
	return { X = oval.X + math.cos(angle) * oval.RadiusX, Z = oval.Z + math.sin(angle) * oval.RadiusZ }
end

--- Closest the boss would come in the next seconds when we run this way round.
const function closest(me: Point, boss: Point, oval: Oval, way: number, speed: number, boss_speed: number): number
	local least = math.huge
	for _ = 1, SIMULATE_SECONDS / SIMULATE_STEP do
		me = toward(me, ahead(me, oval, way), speed * SIMULATE_STEP)
		boss = toward(boss, me, boss_speed * SIMULATE_STEP)
		least = math.min(least, gap(me, boss))
	end
	return least
end

--- Runs around a boss that is slower than us: the next point and the way round (1 or -1) to pass in next time.
const function Orbit(
	me: Point,
	boss: Point,
	oval: Oval,
	way: number,
	speed: number,
	boss_speed: number
): (Point, number)
	const same = closest(me, boss, oval, way, speed, boss_speed)
	const other = closest(me, boss, oval, -way, speed, boss_speed)
	if other > same + TURN_GAIN then
		way = -way
	end
	return ahead(me, oval, way), way
end

--- Backs away in a tunnel along X: the X to walk to, or nil to stay. `home` is the open end, which we never pass.
const function Back(me_x: number, boss_x: number, keep: number, home: number, far: number): number?
	const side = if me_x < boss_x then -1 else 1
	const x = math.clamp(boss_x + side * keep, math.min(home, far), math.max(home, far))
	return if math.abs(x - me_x) < 3 then nil else x
end

--- Whether loot that has not run out yet still lies within `range` of `origin`.
const function LootLeft(
	buckets: { { [number]: Point? } },
	ends_at: (id: number) -> number?,
	now: number,
	origin: Point,
	range: number
): boolean
	for _, bucket in buckets do
		for id, point in bucket do
			const ends = ends_at(id)
			const x, z = point.X - origin.X, point.Z - origin.Z
			if ends and ends > now and x * x + z * z <= range * range then
				return true
			end
		end
	end
	return false
end

--- A spot that gets hit `In` seconds from now.
export type Strike = { X: number, Z: number, In: number }

const DODGE_STEP = 9
--- Extra studs around a strike, for the width of the player and a late turn.
const DODGE_MARGIN = 4

--- Where to walk so that every strike misses, inside the oval. Of the safe spots the nearest one away from the boss.
const function Dodge(
	me: Point,
	boss: Point,
	strikes: { Strike },
	radius: number,
	oval: Oval,
	speed: number,
	boss_reach: number
): Point
	local best, best_cost = me, math.huge

	const function try(spot: Point)
		local cost = gap(me, spot) * 0.1 + math.max(0, boss_reach - gap(spot, boss)) * 2
		for _, strike in strikes do
			const there = toward(me, spot, speed * math.max(strike.In, 0))
			const inside = radius + DODGE_MARGIN - gap(there, strike)
			if inside > 0 then
				--a full hit counts far more than brushing the margin
				cost += if inside > DODGE_MARGIN then 1000 + inside * 10 else inside * 5
			end
		end
		if cost < best_cost then
			best, best_cost = spot, cost
		end
	end

	try(me)
	for x = -oval.RadiusX, oval.RadiusX, DODGE_STEP do
		for z = -oval.RadiusZ, oval.RadiusZ, DODGE_STEP do
			if (x / oval.RadiusX) ^ 2 + (z / oval.RadiusZ) ^ 2 <= 1 then
				try({ X = oval.X + x, Z = oval.Z + z })
			end
		end
	end
	return best
end

--- For a boss that lines up with us along X, stops, and then hits its whole lane: always run to the end of the field
--- that is further from it, so that it has just been passed when it stops. Returns the end, 1 or -1, to pass in next time.
const function Sidestep(boss_x: number, middle: number, side: number): number
	const offset = boss_x - middle
	--a few studs of play, so that a boss in the middle does not turn us around all the time
	if math.abs(offset) < 4 then
		return side
	end
	return if offset > 0 then -1 else 1
end

return { LootLeft = LootLeft, Orbit = Orbit, Back = Back, Dodge = Dodge, Sidestep = Sidestep }
