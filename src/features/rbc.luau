const Config = require("@s/core/config")
const StateConfig = Config.State
const Listeners = require("@s/core/listeners")
const State = require("@s/state")

const Remotes = require("@s/remotes")
const Core = require("@s/features/rbc_core")
const AnswerAmulet = require("@s/features/amulets")
const FieldColors = require("@s/movement/field").FieldColors
const FieldNames = require("@s/movement/field").FieldNames

const Services = require("@s/services")
const Player = Services.LocalPlayer
const ReplicatedStorage = Services.ReplicatedStorage

const ScreenGui = Player.PlayerGui.ScreenGui :: any
const LAST_ROUND = 25
--the game ignores clicks right after a screen opens
const CLICK_SECONDS = 0.7

const function challenge(): any
	const data: any = Remotes.Cache()
	const log = data.RoboChallenges
	return if log then log.ActiveChallenge else nil
end

const function log(...: any)
	const console = State.Console
	if console then
		console.Log("RBC:", ...)
	end
end

const function send(name: string, ...: any)
	(Remotes.Event :: any)[name](...)
end

--- A round is being played right now.
const function InRound(): boolean
	const active = challenge()
	const state = if active then active.RoundState else nil
	return state ~= nil and state ~= false and state ~= "Complete" and state ~= "Lost" and active.ActiveQuest ~= nil
end

--- Finished parts of the quest of this round, and whether all of them are.
const function Progress(): ({ any }, { boolean }, boolean)
	const active = challenge()
	const tasks = if active and active.ActiveQuest then active.ActiveQuest.Tasks else nil
	if not tasks then
		return {}, {}, false
	end

	const progress: any = (Remotes :: any).QuestProgress(tasks, Remotes.Cache(), nil, nil)
	const done: { boolean } = {}
	local all = true
	for index in tasks do
		const entry = progress[index]
		done[index] = entry ~= nil and entry[1] >= 1
		all = all and done[index]
	end
	return tasks, done, all
end

const function Done(): boolean
	const _, _, all = Progress()
	return all
end

const function levels(active: any): { [string]: number? }
	const list = {}
	for _, upgrade in active.ActiveUpgrades or {} do
		list[upgrade[1]] = upgrade[2]
	end
	return list
end

const function last_round(): number
	return if StateConfig.rbc_quit_at_round then StateConfig.rbc_disable_at_round_min else LAST_ROUND
end

const function has_goo(): boolean
	const data: any = Remotes.Cache()
	return StateConfig.rbc_goo_method == "Gumdrops" and (data.Eggs.Gumdrops or 0) > 200
end

--- What to do in this round.
const function Target(pollen: number, capacity: number): Core.Target?
	const active = challenge()
	if not active then
		return nil
	end
	const tasks, done = Progress()
	const progress: any = (Remotes :: any).QuestProgress(active.ActiveQuest.Tasks, Remotes.Cache(), nil, nil)
	local missing: number?
	for index, entry in tasks do
		if Core.AtHive(entry) and not done[index] then
			const part = if progress[index] then progress[index][1] else 0
			missing = (tonumber(entry.Amount) or capacity) * (1 - part)
		end
	end
	const bag = Core.BagShare(pollen, capacity, missing)
	const colors: { [string]: string? } = {}
	for name in FieldNames do
		colors[name] = FieldColors[name] or "Mixed"
	end
	return Core.Plan(tasks, done, active.Round, levels(active), colors, bag, State.FieldName)
end

-- Answers to the screens between the rounds

local screen = 0
const function answer(fn: () -> ())
	screen += 1
	const mine = screen
	task.delay(CLICK_SECONDS, function()
		if mine ~= screen or not StateConfig.rbc_enabled then
			return
		end
		const ok, err = pcall(fn)
		if not ok then
			const console = State.Console
			if console then
				console.Error("RBC:", err)
			end
		end
	end)
end

const function on_quests(quests: any, rerolls: number)
	answer(function()
		const active = challenge()
		const left = (tonumber(rerolls) or 0) - (active.QuestRerolls or 0)
		const pick = Core.PickQuest(quests, active.Round, has_goo(), math.floor(left + 0.25))
		if pick then
			const parts = {}
			for _, entry in quests[pick].Tasks do
				table.insert(parts, `{entry.Type} {entry.Zone or entry.Color or entry.MonsterType or ""}`)
			end
			log(`Round {active.Round}:`, table.concat(parts, ", "), "for", quests[pick].Reward, "cogs")
			send("RoboBearQuestSelect", pick)
		else
			log("Asked for other quests")
			send("RoboBearReroll")
		end
	end)
end

const function on_bees(options: any)
	answer(function()
		const active = challenge()
		const data: any = Remotes.Cache()
		const types: { string } = {}
		const flying: { [string]: number? } = {}

		for index, slot in options do
			const bee = (Remotes.StatTools :: any).GetBeeFile(data, slot[1], slot[2])
			types[index] = if bee then bee.Type else "?"
		end
		for x, column in active.ActiveBees or {} do
			for y in column do
				const bee = (Remotes.StatTools :: any).GetBeeFile(data, x, y)
				if bee then
					flying[bee.Type] = (flying[bee.Type] or 0) + 1
				end
			end
		end

		const pick = Core.PickBee(types, flying, active.Round)
		log("Bee:", types[pick], "out of", table.concat(types, ", "))
		send("RoboBearBeeSelect", pick)
	end)
end

local MAX_REROLLS = 2
local on_upgrades: (options: any) -> ()
on_upgrades = function(options: any)
	answer(function()
		const active = challenge()
		const data: any = Remotes.Cache()
		const rerolls = active.RoundUpgradeRerolls or 0
		const round = active.Round
		const act = Core.PickUpgrade(
			options,
			data.Eggs.Cog or 0,
			levels(active),
			round,
			last_round(),
			StateConfig.rbc_goal == "Capacity",
			Core.RerollCost(rerolls, round),
			rerolls,
			MAX_REROLLS
		)

		const option = if act.Index then options[act.Index] else nil
		if act.Kind == "Buy" then
			log("Upgrade:", option[1], "for", option[2], "of", data.Eggs.Cog, "cogs")
			send("RoboBearUpgradeSelect", act.Index)
		elseif act.Kind == "Reroll" then
			send("RoboBearReroll")
		elseif act.Kind == "Lock" then
			option[3] = true
			log("Kept for later:", option[1], option[2])
			send("RoboBearUpgradeLock", act.Index, true)
			--no new screen follows
			on_upgrades(options)
		else
			send("RoboBearRoundStart")
		end
	end)
end

--- Closes the result screen.
const function claim()
	send("RoboBearClaimRewards")
	const gui: any = require(ReplicatedStorage.Gui.RoboBearGui)
	Remotes.SecureCall(gui.ClosePromptBox, ReplicatedStorage.Gui.RoboBearGui)
	const music: any = require(ReplicatedStorage.MusicPlayer)
	Remotes.SecureCall(music.SetClientOverrideSong, ReplicatedStorage.Gui.RoboBearGui, nil)
end

--the question about the new amulet comes up to half a minute after the run
const AMULET_SECONDS = 60
const function answer_amulet(seconds: number)
	const start = os.clock()
	while StateConfig.amulet_cog or StateConfig.amulet_cog_old do
		if AnswerAmulet("Cog", nil, StateConfig.amulet_cog_old) or os.clock() - start >= seconds or not State.Active then
			return
		end
		task.wait(1)
	end
end

const function on_end(result: any)
	const info = result or {}
	log("Run over, rounds completed:", info.RoundsCompleted, "score", info.Score, "cogs", info.ChallengeData and info.ChallengeData.TotalCogs)
	answer(function()
		claim()
		if StateConfig.rbc_one_run then
			Config.Set("rbc_enabled", false)
		end
		answer_amulet(AMULET_SECONDS)
	end)
end

const NAMES = { "rbc_quest", "rbc_bee", "rbc_upgrade", "rbc_end" }
const function Listen(enabled: boolean)
	for _, name in NAMES do
		Listeners.Disconnect(name)
	end
	if not enabled then
		return
	end

	const events: any = Remotes.Events
	Listeners.Add("rbc_quest", events.RoboBearQuestSelect.OnClientEvent:Connect(on_quests))
	Listeners.Add("rbc_bee", events.RoboBearBeeSelect.OnClientEvent:Connect(on_bees))
	Listeners.Add("rbc_upgrade", events.RoboBearUpgradeSelect.OnClientEvent:Connect(on_upgrades))
	Listeners.Add("rbc_end", events.RoboBearChallengeEnd.OnClientEvent:Connect(function(_, result)
		on_end(result)
	end))
end

--- A screen of the challenge is open.
const function Asking(): boolean
	const prompt = ScreenGui:FindFirstChild("RoboBearPrompt")
	return prompt ~= nil and prompt.Visible
end

--- Ends the round; `quit` gives the whole run up.
const function Finish(quit: boolean)
	send("RoboBearRoundEnd", quit)
end

return {
	AnswerAmulet = answer_amulet,
	Challenge = challenge,
	InRound = InRound,
	Progress = Progress,
	Done = Done,
	Target = Target,
	LastRound = last_round,
	Asking = Asking,
	Finish = Finish,
	Listen = Listen,
	Log = log,
}
