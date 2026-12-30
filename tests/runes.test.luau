-- lune run tests/runes.test.luau
local fs = require("@lune/fs")
local process = require("@lune/process")
local luau = require("@lune/luau")

local source = fs.readFile("src/features/runes_core.luau")
source = source:gsub("%f[%w_]const function", "local function"):gsub("%f[%w_]const ", "local ")
local Core = luau.load(source, { debugName = "runes_core" })()

local failed, passed = 0, 0
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	passed += if ok then 1 else 0
	failed += if ok then 0 else 1
	if not ok then
		print("FAIL", name, err)
	end
end

local function shoot(id: number, solid: boolean, locked: boolean?, last: boolean?)
	return { ID = id, Solid = solid, Locked = locked == true, Last = last == true }
end
local function is(kind, id, want_kind, want_id)
	assert(kind == want_kind and id == want_id, `{kind} {id}, wanted {want_kind} {want_id}`)
end

test("the start of a real round: the tall shoot stands already, the small one has to grow", function()
	local kind, id = Core.Next({ shoot(1, true, true, true), shoot(2, false) }, {}, 0)
	is(kind, id, "grow", 2)
end)

test("a grown shoot is climbed once, before the next one is farmed", function()
	local shoots = { shoot(1, true, true, true), shoot(2, true), shoot(3, false) }
	local kind, id = Core.Next(shoots, {}, 0)
	is(kind, id, "climb", 2)
	kind, id = Core.Next(shoots, { [2] = 0 }, 1)
	is(kind, id, "grow", 3)
end)

test("the main reward comes last and is tried again while it is locked", function()
	local shoots = { shoot(1, true, true, true), shoot(2, true), shoot(3, true) }
	local kind, id = Core.Next(shoots, { [2] = 0, [3] = 1 }, 2)
	is(kind, id, nil, nil)
	kind, id = Core.Next(shoots, { [2] = 0, [3] = 1 }, 4)
	is(kind, id, "climb", 1)
	kind, id = Core.Next(shoots, { [1] = 4, [2] = 0, [3] = 1 }, 5)
	is(kind, id, nil, nil)
	kind, id = Core.Next(shoots, { [1] = 4, [2] = 0, [3] = 1 }, 8)
	is(kind, id, "climb", 1)
end)

test("a last shoot that needs pollen itself is farmed", function()
	local kind, id = Core.Next({ shoot(1, false, false, true) }, {}, 0)
	is(kind, id, "grow", 1)
	kind, id = Core.Next({ shoot(1, false, true, true) }, {}, 0)
	is(kind, id, nil, nil)
end)

test("a round only starts with a bag that stays open away from the home field", function()
	-- main, 2026-12-31: 4.7B of 5.2B in Pine is over the 2.9B it can carry in Bamboo, so no shoot grew
	assert(not Core.BagReady(4656, 5365))
	assert(not Core.BagReady(3820, 4733))
	for capacity = 1000, 10000, 500 do
		for bag = 0, capacity, 50 do
			if Core.BagReady(bag, capacity) then
				assert(bag < capacity * 0.55 / 2, `{bag} of {capacity}`)
			end
		end
		assert(Core.BagReady(0, capacity))
	end
end)

test("no shoots, nothing to do", function()
	assert(Core.Next({}, {}, 0) == nil)
end)

-- Whatever the order in which shoots grow, a player who follows the choices collects every reward,
-- and the main one last.
test("random rounds end with every reward, the main one last", function()
	for seed = 1, 300 do
		local random = seed
		local function roll(n)
			random = (random * 1103515245 + 12345) % 2147483648
			return random % n + 1
		end
		local count = roll(8)
		local shoots, climbed, order = { shoot(1, true, true, true) }, {}, {}
		local spawned = 1
		local now = 0
		while not climbed[1] do
			now += 1
			assert(now < 200, `seed {seed}: never ends`)
			local open = 0
			for _, s in shoots do
				open += if s.Solid then 0 else 1
			end
			if open == 0 and spawned <= count then
				for _ = 1, roll(2) do
					if spawned <= count then
						spawned += 1
						table.insert(shoots, shoot(spawned, false))
					end
				end
			end
			local kind, id = Core.Next(shoots, climbed, now)
			for _, s in shoots do
				if s.ID == id and kind == "grow" then
					s.Solid = true
				end
			end
			if kind == "climb" then
				climbed[id] = now
				table.insert(order, id)
			end
		end
		assert(#order == count + 1 and order[#order] == 1, `seed {seed}: {table.concat(order, " ")} of {count}`)
	end
end)

test("a rune is pressed only when it is awake, open and fits a combo", function()
	for _, busy in { false, true } do
		for _, closed in { false, true } do
			for _, fits in { false, true } do
				for _, cooldown in { 0, 30 } do
					for _, change in { 0, 30, -1 } do
						local action = Core.Action(
							{ Shape = "0:0", Busy = busy, Closed = closed },
							fits,
							cooldown,
							if change < 0 then nil else change
						)
						local wanted = nil
						if not busy and fits and not closed and cooldown == 0 then
							wanted = "Press"
						elseif not busy and not fits and change == 0 then
							wanted = "Change"
						end
						assert(action == wanted, `{busy} {closed} {fits} {cooldown} {change}: {action}`)
					end
				end
			end
		end
	end
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
