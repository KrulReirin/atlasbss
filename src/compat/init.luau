--!nocheck
--- Lets Atlas run on executors without hookfunction, getconnections, getsenv and debug.getupvalue (Solara and similar).
---
--- * Hooks on event handlers become a second connection to the same event. They see everything, but cannot hide the
---   game's own effect, so the "Hide" and some anti-lag settings do nothing.
--- * "require" gives this executor its own copies of the game's modules. The stat cache copy is updated from the server,
---   and the buff tiles are rebuilt from it.
--- * Functions of these copies fail when they require another module, because the game's "require" refuses this
---   thread. They get the executor's "require" instead, module by module, when it happens.
---
--- Must be loaded before anything else.
local Buffs = require("@s/compat/buffs_core")
local LivePlanters = require("@s/compat/planters")

local genv = getgenv()
local Active = genv.atlas_compat ~= nil
	or type(hookfunction) ~= "function"
	or type(getconnections) ~= "function"
	or type(debug.getupvalue) ~= "function"

if not Active then
	return { Active = false }
end

local UPDATE_SECONDS = 3
local MAX_OPENED = 40

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local VirtualInputManager = game:GetService("VirtualInputManager")
local GuiService = game:GetService("GuiService")
local Player = game:GetService("Players").LocalPlayer

--a reload finds the replaced functions of the last run
local original = genv.atlas_compat or { debug = debug, require = require }
genv.atlas_compat = original
original.run = (original.run or 0) + 1
local run = original.run
local load = original.require

local patched = setmetatable({}, { __mode = "k" })

local function open(module)
	return load(module)
end

--- True when the script this function belongs to now uses the executor's "require".
local function patch(func): boolean
	local ok, env = pcall(getfenv, func)
	if not ok or type(env) ~= "table" or patched[env] or env == genv or env == getfenv(1) then
		return false
	end

	local has_script, owner = pcall(function()
		return env.script
	end)
	if not has_script or typeof(owner) ~= "Instance" then
		return false
	end

	patched[env] = true
	env.require = open
	return true
end

--- Calls a function of the game. When a module on the way cannot load another one, it is patched and the call repeated.
local function Call(func, ...)
	local args = table.pack(...)

	for _ = 1, MAX_OPENED do
		local fixed = false
		local result = table.pack(xpcall(function()
			return func(table.unpack(args, 1, args.n))
		end, function(message)
			if string.find(tostring(message), "Cannot require a non-RobloxScript module", 1, true) then
				for level = 2, 60 do
					local at = debug.info(level, "f")
					if not at then
						break
					elseif debug.info(level, "s") ~= "[C]" and patch(at) then
						fixed = true
						break
					end
				end
			end
			return message
		end))

		if result[1] then
			return table.unpack(result, 2, result.n)
		elseif not fixed then
			error(result[2], 2)
		end
	end

	error("too many modules to open", 2)
end

local function button_of(signal): GuiButton?
	for _, item in Player.PlayerGui:GetDescendants() do
		if item:IsA("GuiButton") and (item.MouseButton1Click == signal or item.Activated == signal) then
			return item
		end
	end
	return nil
end

local function click(signal)
	local button = button_of(signal)
	if not button then
		return
	end

	--mouse events miss while the window is in the background; the enter key presses the selected button anywhere
	local selected, selectable = GuiService.SelectedObject, button.Selectable
	button.Selectable = true
	GuiService.SelectedObject = button
	task.wait()
	VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.Return, false, game)
	task.wait(0.05)
	VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.Return, false, game)
	task.wait()
	button.Selectable = selectable
	GuiService.SelectedObject = if selected and selected.Parent then selected else nil
end

local signals, links = {}, {}
local function nothing() end

local function unhook(func)
	if links[func] then
		links[func]:Disconnect()
		links[func] = nil
	end
end

function genv.getconnections(signal)
	local name = tostring(signal)
	local is_button = string.find(name, "MouseButton1Click", 1, true) or string.find(name, "Activated", 1, true)
	local function handler()
		if is_button then
			click(signal)
		end
	end

	signals[handler] = signal
	return {
		{ Function = handler, Enabled = true, Disable = nothing, Enable = nothing, Disconnect = nothing, Fire = handler },
	}
end

function genv.hookfunction(func, hook)
	local signal = signals[func]
	if signal then
		unhook(func)
		links[func] = signal:Connect(hook)
	end
	return nothing
end

genv.restorefunction = unhook
genv.firesignal = click
--a wrapped function that is connected to an event only runs for the first one on Solara
function genv.newcclosure(func)
	return func
end

genv.setthreadidentity = nothing --a lower identity stops the thread here

function genv.isfunctionhooked(func)
	return links[func] ~= nil
end

local Stats = load(ReplicatedStorage.ClientStatCache)
local BuffTile = load(ReplicatedStorage.Gui.TileDisplay.BuffTile)
local Entities = load(ReplicatedStorage.LocalFlyingEntity)
local Stickers = load(ReplicatedStorage.Stickers.StickerTypes)
local Collectors = load(ReplicatedStorage.Collectors)
local NPCs = load(ReplicatedStorage.NPCs)
local Quests = load(ReplicatedStorage.Quests)
local Planters = load(ReplicatedStorage.LocalPlanters)

local timed, permanent = { TilesByTag = {} }, { TilesByTag = {} }

local function update_tiles()
	local now = workspace:GetServerTimeNow()
	local lists = table.pack(Buffs.Tiles(Stats:Get().Modifiers or {}, now))

	for i, into in { timed.TilesByTag, permanent.TilesByTag } do
		local found = lists[i]
		for name, tile in into do
			if not found[name] then
				tile.Obj:Destroy()
				into[name] = nil
			end
		end

		for name, tile in found do
			local known = into[name]
			if not known then
				--the convert task reads the time left from the bar of the tile
				local obj, bg, bar = Instance.new("Frame"), Instance.new("Frame"), Instance.new("Frame")
				bg.Name, bar.Name = "BG", "Bar"
				bar.Parent, bg.Parent = bg, obj
				known = { Obj = obj, Bar = bar }
				into[name] = known
			end

			known.TimerStart, known.TimerDur, known.Combo = tile.TimerStart, tile.TimerDur, tile.Combo
			known.Bar.Size = UDim2.fromScale(1, math.clamp(1 - (now - tile.TimerStart) / tile.TimerDur, 0, 1))
		end
	end
end

local function by_name(get)
	return setmetatable({}, {
		__index = function(_, name)
			return get(name)
		end,
	})
end

local values = {
	[Stats.Get] = {
		function()
			return Stats:Get()
		end,
	},
	[BuffTile.GetBuffTile] = {
		function()
			return timed
		end,
		function()
			return permanent
		end,
	},
	[Entities.new] = {
		function()
			return {}
		end,
	},
	[Stickers.GetTypes] = { Stickers.GetTypes },
	[Collectors.Get] = {
		function()
			return by_name(Collectors.Get)
		end,
	},
	[NPCs.Get] = {
		function()
			return by_name(NPCs.Get)
		end,
	},
	[Quests.Get] = {
		function()
			return by_name(function(name)
				return Quests:Get(name)
			end)
		end,
	},
	[Planters.CheckForNearbyHarvestablePlanters] = {
		LivePlanters(load, run, function(id)
			return original.run == id
		end),
	},
}

genv.debug = setmetatable({
	getupvalue = function(func, index)
		local getter = values[func] and values[func][index]
		return if getter then Call(getter) else nil
	end,
	getupvalues = function()
		return {}
	end,
	setupvalue = nothing,
}, { __index = original.debug })

Stats:Update()
update_tiles()

task.spawn(function()
	while original.run == run do
		task.wait(UPDATE_SECONDS)
		local ok, err = pcall(function()
			Stats:Update()
			update_tiles()
		end)
		if not ok then
			warn("Atlas compat:", err)
		end
	end
end)

return {
	Active = true,
	Call = Call,
}
