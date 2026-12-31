-- lune run tests/petal_stack.test.luau
local fs = require("@lune/fs")
local process = require("@lune/process")
local luau = require("@lune/luau")

local source = fs.readFile("src/features/petal_stack.luau")
source = source:gsub("%f[%w_]const function", "local function"):gsub("%f[%w_]const ", "local ")
local Core = luau.load(source, { debugName = "petal_stack" })()

local failed, passed = 0, 0
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	passed += if ok then 1 else 0
	failed += if ok then 0 else 1
	if not ok then
		print("FAIL", name, err)
	end
end

test("a growing stack always wants a petal", function()
	for stacks = 1, Core.MAX_STACKS - 1 do
		for left = 0, 8 do
			assert(Core.Due(stacks, left), `{stacks} {left}`)
		end
	end
end)

test("a full stack leaves time for other targets after each petal", function()
	assert(not Core.Due(Core.MAX_STACKS, 8))
	assert(not Core.Due(Core.MAX_STACKS, Core.SAFE_LEFT + 0.1))
end)

test("a full stack survives a wait of 5 seconds for the next bloom", function()
	-- blooms drop petals every "gap" seconds; the petals are taken as soon as the stack is due
	for gap = 1, 5 do
		local left = 8
		for second = 1, 200 do
			left -= 1
			if second % gap == 0 and Core.Due(Core.MAX_STACKS, left) then
				left = 8
			end
			assert(left > 0, `gap {gap} dropped at {second}`)
		end
	end
end)

test("the task runs before stars and tokens", function()
	local text = fs.readFile("src/tasks/farm/particles/petalstack.luau")
	local farm = luau.load(fs.readFile("src/tasks/order.luau"))().farm
	assert(table.find(farm, "petalstack") == table.find(farm, "showers") - 1)
	assert(not text:find("IgnorePrio", 1, true))
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
