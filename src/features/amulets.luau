const ReplicatedStorage = require("@s/services").ReplicatedStorage
const Player = require("@s/services").LocalPlayer
const State = require("@s/state")
const StateConfig = require("@s/core/config").State
const Remotes = require("@s/remotes")
const SecureCall = require("@s/remotes/secure_call")
const Core = require("@s/features/amulets_core")

const Amulets = require(ReplicatedStorage.Amulets) :: any

const function find_incoming(data: any, group: string): Core.Amulet?
	for _, amulet in data.IncomingAmulets or {} do
		if type(amulet) == "table" and amulet.Type and Amulets.GetGroup(amulet.Type) == group then
			return amulet
		end
	end
	return nil
end

--- Answers the question about a new amulet, if there is one: takes it when it is better, or always keeps the old one.
--- False when there was no question.
const function Answer(group: string, main_stat: string?, keep_old: boolean): boolean
	const data: any = Remotes.Cache()
	const new = find_incoming(data, group)
	if not new then
		return false
	end

	const event: any = Remotes.Event
	const console = assert(State.Console)
	const old = if data.Amulets then data.Amulets[group] else nil

	const better = if main_stat then Core.Better(new, old, main_stat) else Core.BetterCog(new, old, StateConfig.field)
	if not keep_old and better then
		event.ClientAcceptAmulet(group, new.Type, SecureCall(Amulets.ModsDescription, ReplicatedStorage.Amulets, new))
		console.Log("Took the new", new.Type)
	else
		event.ClientRejectAmulet(group, new.Type)
		console.Log("Kept the old", new.Type)
	end

	--the server forgets the question, the copy of the game on this side does not
	for key, amulet in data.IncomingAmulets do
		if amulet == new then
			data.IncomingAmulets[key] = nil
		end
	end

	const popup = Player.PlayerGui:FindFirstChild("RewardsPopUp", true)
	if popup and popup:IsA("GuiObject") then
		popup.Visible = false
	end
	return true
end

return Answer
