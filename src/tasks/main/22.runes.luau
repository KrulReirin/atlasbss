const Manager = require("@s/core/manager")
const Config = require("@s/core/config")
const StateConfig = Config.State

const State = require("@s/state")
const Context = State.Context

const Services = require("@s/services")
const Heartbeat = Services.RunService.Heartbeat
const Player = Services.LocalPlayer
const WaitWhile = Services.WaitWhile

const Remotes = require("@s/remotes")
const Field = require("@s/movement/field")
const Reach = require("@s/features/reach")
const Loot = require("@s/features/loot")
const Lift = require("@s/features/lift")
const Farm = require("@s/tasks").Farm
const Core = require("@s/features/runes_core")
const Listeners = require("@s/core/listeners")
const SecureCall = require("@s/remotes/secure_call")

const ReplicatedStorage = game:GetService("ReplicatedStorage")
const Runes = require(ReplicatedStorage.Runes) :: any
const HiveCombos = require(ReplicatedStorage.HiveCombos) :: any

const FIELD = "Bamboo Field"
const CHECK_SECONDS = 5
const RETRY_SECONDS = 300
const START_SECONDS = 20
const ROUND_SECONDS = 200
const GROW_RANGE = 12
const FULL_SECONDS = 5

--- What the server tells about a rune of this player.
type Entry = Core.Rune & { ID: number, Field: string, CFrame: CFrame }

const LIST_SECONDS = 60
const LIST_WAIT = 3

local entries: { Entry } = {}
local listed_at = -math.huge

const function on_event(kind: string, list: { Entry })
	if kind == "List" then
		entries = list
		listed_at = os.clock()
	else
		--a rune appeared, changed its shape or woke up
		listed_at = -math.huge
	end
end

const function update_entries()
	const before = listed_at
	Remotes.Events.RuneEvent:FireServer("List")
	WaitWhile(function()
		return listed_at == before
	end, LIST_WAIT)
end

--- The Hive Combos that are switched on in the hive of this player.
const function get_combos(): { any }?
	const hive = Runes.GetHive(Player)
	const _, active = HiveCombos.DecodeShown(if hive then hive:GetAttribute("HiveCombos") else nil)
	return active
end

const function call(name: string, ...: any): any
	return SecureCall(Runes[name], ReplicatedStorage.Runes, ...)
end

const function find_ready(): (Entry?, string?)
	const combos = get_combos()
	for _, entry in entries do
		if entry.Field == FIELD then
			const action = Core.Action(
				entry,
				Runes.FindCombo(combos, entry.Shape) ~= nil,
				call("GetCooldownLeft", entry.LastUsed, entry.Cooldown),
				call("GetChangeLeft", entry.SilentSince)
			)
			if action then
				return entry, action
			end
		end
	end
	return nil, nil
end

--- The rune to use now: "Press" starts the round, "Change" gives it a new shape after two hours without a fitting combo.
const function ready_rune(): (Entry?, string?)
	if os.clock() - listed_at > LIST_SECONDS then
		update_entries()
	end
	return find_ready()
end

const function get_folder(): Instance?
	const happenings = workspace:FindFirstChild("Happenings")
	return if happenings then happenings:FindFirstChild("BambooMinigame") else nil
end

const function read_shoots(folder: Instance): ({ Core.Shoot }, { [number]: BasePart })
	const shoots: { Core.Shoot }, platforms: { [number]: BasePart } = {}, {}
	for _, model in folder:GetChildren() do
		const id = model:GetAttribute("ShootID")
		const platform = model:FindFirstChild("Platform")
		if type(id) == "number" and platform and platform:IsA("BasePart") then
			platforms[id] = platform
			table.insert(shoots, {
				ID = id,
				Solid = model:GetAttribute("Solid") == true,
				Locked = model:GetAttribute("Locked") == true,
				Last = model:GetAttribute("TokenShoot") == true,
			})
		end
	end
	return shoots, platforms
end

const function stopped(): boolean
	return Context.Cancelled == true or State.Humanoid.Health <= 0 or not State.Active or not StateConfig.autofarm
end

--the platform is a cylinder on its side, so its height is the X size; standing on it hands out the reward
const function climb(platform: BasePart): boolean
	const root = State.Root
	const top = platform.Position + Vector3.new(0, platform.Size.X / 2, 0)

	if not Lift(Vector3.new(root.Position.X, top.Y + 6, root.Position.Z), stopped) or not Lift(top + Vector3.new(0, 4, 0), stopped) then
		return false
	end

	WaitWhile(function()
		return not stopped()
	end, 1)
	return not stopped()
end

--the round that was left with a full bag; it stays open until its time is over
local left_round = false

const function bag(): (number, number)
	const stats = Player.CoreStats
	return stats.Pollen.Value, stats.Capacity.Value
end

const function play(folder: Instance): boolean
	const start = os.clock()
	const climbed: { [number]: number? } = {}
	local count = 0
	local full_since: number?

	Field.Set(FIELD)

	while folder.Parent and os.clock() - start < ROUND_SECONDS and Heartbeat:Wait() do
		if stopped() then
			return false
		end

		const shoots, platforms = read_shoots(folder)
		const action, id = Core.Next(shoots, climbed, os.clock())

		if action == "climb" and id then
			if not climb(platforms[id]) then
				return false
			end
			count += if climbed[id] then 0 else 1
			climbed[id] = os.clock()
		else
			--nothing grows with a full bag
			const pollen, capacity = bag()
			full_since = if pollen >= capacity then full_since or os.clock() else nil
			if full_since and os.clock() - full_since > FULL_SECONDS then
				left_round = true
				break
			end

			const target = if id then platforms[id] else nil
			Farm({
				SkipConvert = true,
				SkipSprinklers = true,
				SkipMats = true,
				Origin = if target then target.Position else nil,
				Range = if target then GROW_RANGE else nil,
			})
		end
	end

	assert(State.Console).Log("Bamboo Shoots over,", count, "climbed")
	return true
end

local next_check = 0
Manager.Add("runes", function()
	if os.clock() < next_check then
		return true
	end
	next_check = os.clock() + CHECK_SECONDS

	local folder = get_folder()
	if not folder or #folder:GetChildren() == 0 then
		left_round = false
		const rune, action = ready_rune()
		if not rune or not action or action == "Press" and not Core.BagReady(bag()) then
			return true
		end

		assert(State.Console).Status(nil, "Using the Rune at", FIELD)
		Field.Set(FIELD)

		--it is on the wall next to the field, so stand on the ground in front of it
		const frame = rune.CFrame
		const front = frame.Position + Vector3.new(0, 0, 6)
		const ground = workspace:Raycast(front, Vector3.new(0, -30, 0))
		if not Reach(if ground then ground.Position + Vector3.new(0, 3, 0) else front, "Bamboo Rune") then
			next_check = os.clock() + if Context.Cancelled then CHECK_SECONDS else RETRY_SECONDS
			return false
		end

		Remotes.Events.RuneEvent:FireServer(action, rune.ID)
		listed_at = -math.huge

		if action == "Change" then
			--starts nothing, but the new shape may fit
			task.wait(1)
			const _, again = ready_rune()
			next_check = os.clock() + if again == "Change" then RETRY_SECONDS else CHECK_SECONDS
			return false
		end

		WaitWhile(function()
			folder = get_folder()
			return not stopped() and (not folder or #folder:GetChildren() == 0)
		end, START_SECONDS)

		if not folder or #folder:GetChildren() == 0 then
			next_check = os.clock() + RETRY_SECONDS
			return false
		end
	end

	if left_round then
		return true
	end

	assert(State.Console).Status(nil, "Growing Bamboo Shoots")
	if play(folder :: Instance) then
		--berries lie around the field afterwards
		Loot(FIELD, 15, 2)
	end
	return false
end, nil, { "Passive" })

const function refresh()
	next_check = 0
	Listeners.Disconnect("runes")
	if StateConfig.bamboo_shoots then
		Listeners.Add("runes", Remotes.Events.RuneOwnEvent.OnClientEvent:Connect(on_event))
	end
	Manager.Cancel("runes", StateConfig.bamboo_shoots, State.Task1, "Cancelled", true)
end

refresh()
Config.OnChange("bamboo_shoots", refresh)

return nil
