-- lune run tests/unload.test.luau
local fs = require("@lune/fs")
local process = require("@lune/process")
local luau = require("@lune/luau")

local source = fs.readFile("src/features/memory_match.luau")
local block = source:match("(for _, conn in getconnections%(MatchEvent%) do.-\nend)\n")
assert(block, "wrapper block not found")
block = block:gsub("%f[%w_]const ", "local ")

-- One connection list survives every reload, as in the game.
local calls, depth, deepest = 0, 0, 0
local connections: { any } = {}
local event = {
	Connect = function(_, fn)
		local conn: any = { Function = fn }
		function conn.Disconnect()
			table.remove(connections, table.find(connections, conn))
		end
		table.insert(connections, conn)
	end,
}
event:Connect(function()
	calls += 1
end)

local environment = {
	_G = {},
	MatchEvent = event,
	getconnections = function()
		return table.clone(connections)
	end,
	setthreadidentity = function()
		depth += 1
		deepest = math.max(deepest, depth)
	end,
}

for _ = 1, 5 do
	luau.load(block, { debugName = "wrapper", environment = environment })()
end
connections[1].Function({})

local failed = 0
local function check(name: string, ok: boolean)
	if not ok then
		failed += 1
		print("FAIL", name)
	end
end

check("one connection after five loads", #connections == 1)
check("the game's handler runs once", calls == 1)
check(`one wrapper deep, got {deepest}`, deepest == 1)
check("unload closes the websocket", fs.readFile("src/library/init.luau"):find("State.CloseSocket()", 1, true) ~= nil)
print(if failed == 0 then "unload: all passed" else `unload: {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
