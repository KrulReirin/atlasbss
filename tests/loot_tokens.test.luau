-- lune run tests/loot_tokens.test.luau
-- Every kind of token the listener stores must be usable by the "token" task, with every loot option.
local fs = require("@lune/fs")
local process = require("@lune/process")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3

local source = fs.readFile("src/tasks/farm/tokens/token.luau")
source = source:gsub("%f[%w_]const function", "local function"):gsub("%f[%w_]const ", "local ")

local field, walked, run = nil, nil, nil
local items = { Field = {}, TokensIdMap = {} }
local modules = {
	["@s/types"] = {},
	["@s/core/manager"] = {
		EnabledTasks = {},
		Add = function(_, fn)
			run = fn
		end,
	},
	["@s/state"] = {
		Root = { Position = Vector3.new(0, 0, 0) },
		Humanoid = { WalkSpeed = 60 },
		FieldName = "Pine",
	},
	["@s/core/config"] = { State = {} },
	["@s/tasks/farm/overlap"] = function()
		return true
	end,
	["@s/tasks/farm/utils/check_range"] = function()
		return true
	end,
	["@s/movement"] = {
		FarmParticle = function(pos)
			walked = pos
			return true
		end,
	},
	["@s/tasks/farm/utils/hit"] = function()
		return false
	end,
	["@s/listeners/state"] = { Items = items },
}

luau.load(source, {
	debugName = "token",
	environment = {
		require = function(name)
			return assert(modules[name], name)
		end,
		typeof = roblox and function(value)
			return if type(value) == "userdata" then "Vector3" else type(value)
		end,
	},
})()

local pos = Vector3.new(10, 0, 0)
local buckets = { "Token", "TokenLink", "PriorityToken", "BuffToken", "Sticker", "TreatToken", "ItemToken" }
local flags = { "LootOnly", "LootTreats", "IgnorePrio", "IgnorePrioBuff", "IgnoreTokenLink", "IgnoreHeight", "NoFarm", "NoField" }

local failed, passed = 0, 0
for _, filled in buckets do
	for mask = 0, 2 ^ #flags - 1 do
		local context = {}
		for i, flag in flags do
			context[flag] = bit32.btest(mask, bit32.lshift(1, i - 1)) or nil
		end

		field = {}
		for _, name in buckets do
			field[name] = {}
		end
		field[filled][1] = if filled == "BuffToken" then { Pos = pos, Name = "Focus" } else pos
		items.Field.Pine = field
		walked = nil

		local ok, err = pcall(run, context)
		if ok and (walked == nil or walked == pos) then
			passed += 1
		else
			failed += 1
			if failed <= 3 then
				print("FAIL", filled, mask, err)
			end
		end
	end
end

print(`{passed} passed, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
