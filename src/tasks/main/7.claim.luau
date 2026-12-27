const Manager = require("@s/core/manager")
const Config = require("@s/core/config")
const StateConfig = Config.State

const State = require("@s/state")

const Services = require("@s/services")
const Player = Services.LocalPlayer
const WaitWhile = Services.WaitWhile

const Remotes = require("@s/remotes")
const Reach = require("@s/features/reach")
const Core = require("@s/features/claim_core")

const MenuTask = require("@s/tasks/main/2.menus")
const DoDialog = MenuTask.DoDialog
const Dialog = MenuTask.Dialog

const CHECK_SECONDS = 20
const RETRY_SECONDS = 600
const PRESENT_YEAR = 2026

const blocked_until: { [string]: number? } = {}
const warned: { [string]: boolean? } = {}
const interrupted: { [string]: number? } = {}
local next_check = 0

--active quests with every task done, so the next talk would hand them in
const function finished_quests(data: any): { any }
	const finished = {}
	for _, active in data.Quests.Active do
		const quest = (Remotes.QuestData :: any)[active.Name]
		if not quest or not quest.NPC then
			continue
		end

		local tasks = quest.Tasks
		if type(tasks) == "function" then
			const ok, resolved = pcall(Remotes.SecureCall, tasks, Services.ReplicatedStorage.Quests, data)
			tasks = if ok then resolved else nil
		end

		const ok, progress = pcall(Remotes.QuestProgress, quest.Tasks, data, active.StartValues, active.Name)
		if type(tasks) ~= "table" or not ok or type(progress) ~= "table" then
			--unknown state: treat it like one that takes items, so nothing is given away by accident
			table.insert(finished, { NPC = quest.NPC, Tasks = { { Type = "Unknown, may Give" } } })
			continue
		end

		local done = true
		for _, entry in progress do
			done = done and entry[1] >= 1
		end
		if done then
			table.insert(finished, { NPC = quest.NPC, Tasks = tasks })
		end
	end
	return finished
end

const function find_npc(): (Instance?, BasePart?, boolean?)
	const data: any = Remotes.Cache()
	const finished = finished_quests(data)

	--a Present goes first: ornaments work from the moment they are on the tree
	const receiver = Core.NextPresent(
		StateConfig.quest_presents :: any,
		data.Eggs.Present,
		PRESENT_YEAR,
		data.Flags or {},
		function(name)
			return (blocked_until[name] or 0) > os.clock()
				or not workspace.NPCs:FindFirstChild(name)
				or Core.TakesItems(name, finished)
		end
	)
	if receiver then
		const npc = workspace.NPCs:FindFirstChild(receiver)
		const platform = npc and npc:FindFirstChild("Platform")
		if npc and platform and platform:IsA("BasePart") then
			return npc, platform, true
		end
	end

	const allowed = StateConfig.quest_claim :: any
	const from = State.Root.Position
	const now = os.clock()

	local best, best_platform
	local best_distance = math.huge

	for _, npc in workspace.NPCs:GetChildren() do
		const value = npc:FindFirstChild("NPC")
		const platform = npc:FindFirstChild("Platform")
		const available = npc:FindFirstChild("Available")
		if
			not value
			or not value:IsA("StringValue")
			or not platform
			or not platform:IsA("BasePart")
			or available and available:IsA("BoolValue") and not available.Value
		then
			continue
		end

		const name = value.Value
		if not allowed[Core.SettingName(name)] then
			continue
		end

		const ok, alert = pcall(Remotes.GetNPCAlert, name, data)
		const takes = Core.TakesItems(name, finished)
		const blocked = (blocked_until[name] or 0) > now

		if takes and ok and alert and not warned[name] then
			warned[name] = true
			const console = assert(State.Console)
			console.Warn("Not claiming", name, "- the quest would take items. Claim it by hand")
		end

		if Core.ShouldTalk(name, allowed, if ok then alert else nil, takes, blocked) then
			const distance = (platform.Position - from).Magnitude
			if distance < best_distance then
				best_distance = distance
				best = npc
				best_platform = platform
			end
		end
	end

	return best, best_platform
end

Manager.Add("claim", function(context)
	if os.clock() < next_check then
		return true
	end
	next_check = os.clock() + CHECK_SECONDS

	const npc, platform, present = find_npc()
	if not npc or not platform then
		return true
	end

	const console = assert(State.Console)
	const name = (npc:FindFirstChild("NPC") :: StringValue).Value
	console.Status(nil, "Talking to", name)

	--one try per visit; a new quest from the same NPC is picked up in the same dialog
	blocked_until[name] = os.clock() + RETRY_SECONDS

	if not Reach(platform.Position, npc.Name) then
		if context.Cancelled then
			const times = (interrupted[name] or 0) + 1
			interrupted[name] = times
			blocked_until[name] = os.clock() + Core.InterruptedDelay(times)
		else
			console.Error("Could not reach", name)
		end
		return false
	end

	interrupted[name] = nil

	Remotes.Button("NPCs", nil, Player, npc)
	const opened = WaitWhile(function()
		return not Dialog.Visible
	end, 4)
	if not opened then
		console.Error("Dialog did not open for", name)
		return false
	end

	const before = (Remotes.Cache() :: any).Eggs.Present or 0
	if DoDialog(if present then "Give Present" else nil) then
		if present then
			const given = WaitWhile(function()
				return ((Remotes.Cache() :: any).Eggs.Present or 0) >= before
			end, 5)
			if given then
				console.Log("Gave a Present to", name)
			else
				console.Error(name, "did not take the Present")
				next_check = 0
				return false
			end
		end
		console.Log("Talked to", name)
		blocked_until[name] = os.clock() + 60
	end

	next_check = 0
	return false
end, nil, { "Passive" })

const function refresh()
	next_check = 0
	table.clear(blocked_until)
	table.clear(interrupted)
	const list = StateConfig.quest_claim :: any
	const claims = type(list) == "table" and next(list) ~= nil
	const presents = StateConfig.quest_presents ~= "Off"
	Manager.Cancel("claim", claims or presents, State.Task1, "Cancelled", true)
end

refresh()
Config.OnChange("quest_claim", refresh)
Config.OnChange("quest_presents", refresh)

return nil
