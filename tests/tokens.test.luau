-- lune run tests/tokens.test.luau
local fs = require("@lune/fs")
local process = require("@lune/process")
local luau = require("@lune/luau")

local function load(path: string)
	local source = fs.readFile(path)
	source = source:gsub("%f[%w_]const function", "local function"):gsub("%f[%w_]const ", "local ")
	source = source:gsub("Vector3", "any")
	return luau.load(source, { debugName = path })()
end

local failed, passed = 0, 0
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	passed += if ok then 1 else 0
	failed += if ok then 0 else 1
	if not ok then
		print("FAIL", name, err)
	end
end

test("the live hook uses the tested bubble rules and the sweeper expires bubbles", function()
	local hook = fs.readFile("src/listeners/functions/particles.luau")
	assert(hook:find("Bubble.Apply(Bubbles", 1, true), "particles.luau does not use bubbles_core")
	local sweep = fs.readFile("src/listeners/hooks.luau"):match("expire_buckets = (%b{})")
	assert(sweep:find("Items.Bubble,", 1, true), "Items.Bubble is never expired")
end)

test("every tracked bubble ends when the game removes it", function()
	local Core = load("src/listeners/functions/bubbles_core.luau")
	math.randomseed(1)
	for id = 1, 200 do
		local bucket = {}
		local dur = if id % 2 == 0 then math.random() * 19 + 1 else nil
		local action = if id % 3 == 0 then nil else "Spawn"
		assert(Core.Apply(bucket, { ID = id, Pos = {}, Action = action, Dur = dur }, 100, true))
		assert(bucket[id].End == 100 + (dur or 4))
	end
end)

test("pop removes, gold marks, unknown ids and untracked spawns are ignored", function()
	local Core = load("src/listeners/functions/bubbles_core.luau")
	local bucket: any = {}
	assert(not Core.Apply(bucket, { ID = 1, Action = "TurnGold" }, 0, true))
	assert(not Core.Apply(bucket, { ID = 1, Action = "Spawn", Pos = {} }, 0, false))
	assert(next(bucket) == nil)
	Core.Apply(bucket, { ID = 1, Action = "Spawn", Pos = {} }, 0, true)
	Core.Apply(bucket, { ID = 1, Action = "TurnGold" }, 0, true)
	assert(bucket[1].Gold)
	Core.Apply(bucket, { ID = 1, Action = "Pop" }, 0, false)
	assert(next(bucket) == nil)
end)

test("a bubble that ends before arrival is not reachable", function()
	local Core = load("src/listeners/functions/bubbles_core.luau")
	assert(Core.Reachable(4, 0, 100, 30))
	assert(not Core.Reachable(3, 0, 100, 30))
	assert(not Core.Reachable(4, 0, 1, 0))
end)

test("priority matches both icon url forms, only for selected names", function()
	local Core = load("src/listeners/functions/tokens_core.luau")
	for name, id in Core.ICONS do
		for _, url in { `rbxassetid://{id}`, `http://www.roblox.com/asset/?id={id}` } do
			assert(Core.IsPriority({ [name] = true }, Core.AssetId(url)), name)
			assert(not Core.IsPriority({}, Core.AssetId(url)), name)
		end
	end
	assert(not Core.IsPriority({ Focus = true }, Core.ICONS["Blue Boost"]))
	assert(not Core.IsPriority({ Focus = true }, Core.AssetId("rbxasset://none")))
end)

test("the token setting exists and the live hook reads it", function()
	assert(fs.readFile("src/ui_schema/2.farming.luau"):find('"priority_tokens"', 1, true), "no setting")
	assert(fs.readFile("src/listeners/functions/tokens.luau"):find("StateConfig.priority_tokens", 1, true), "not read")
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
