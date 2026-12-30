const Manager = require("@s/core/manager")
const State = require("@s/state")
const Config = require("@s/core/config")
const StateConfig = Config.Values

const Items = require("@s/listeners/state").Items
const Fields = Items.Field
const Bubbles = Items.Bubble
const TokensIdMap = Items.TokensIdMap

const Core = require("@s/features/value_core")
const GetBuffTile = require("@s/remotes").GetBuffTile
const FarmParticle = require("@s/movement").FarmParticle

const GetField = require("@s/tasks/farm/get_field")
const CheckRange = require("@s/tasks/farm/check_range")
const CheckOverlap = require("@s/tasks/farm/avoid/32.overlap")
const Hit = require("@s/utils/hit")

type Entry = {
	read Bucket: any,
	read ID: any,
	read Position: Vector3,
	read Range: number,
}

const TOKEN_RANGE, PETAL_RANGE, BUBBLE_RANGE = 4, 5, 8.5
const LEAF_VALUE = 0.5

--- Balloon and mark zones are refreshed by the "overlap" task, which does not run while this task
--- keeps finding targets.
local overlap: ((any) -> any)?
const function refresh_zones(context: any)
	if not overlap then
		for _, entry in Manager.Fallback do
			if entry.Name == "overlap" then
				overlap = entry.FN
			end
		end
	end

	if overlap then
		overlap(context)
	end
end

Manager.Add("value", function(context)
	const field = State.FieldName
	const bucket = if field then Fields[field] else nil

	if not field or not bucket then
		return false
	elseif context.XFlame then
		return true
	end

	const start_pos = State.Root.Position
	const server_now = workspace:GetServerTimeNow()
	const targets, entries: { Entry } = {}, {}

	const states: { [string]: Core.BuffState? } = {}
	const function state(name: string): Core.BuffState?
		const known = states[name]
		if known then
			return known
		end

		const tile = GetBuffTile(name)
		const found = if tile
			then { Stacks = tile.Combo or 1, Left = tile.TimerDur - (server_now - tile.TimerStart) }
			else { Stacks = 0, Left = 0 }

		states[name] = found
		return found
	end

	const function add(from: any, id: any, pos: Vector3, end_time: number?, range: number, value: number)
		if not CheckRange(pos, context.Origin, context.Range) or context.Avoid and Hit(context.Avoid, start_pos, pos) then
			return
		end

		const index = #targets + 1
		targets[index] = { X = pos.X, Z = pos.Z, End = end_time, Range = range, Value = value }
		entries[index] = { Bucket = from, ID = id, Position = pos, Range = range }
	end

	const zones = not context.Avoid and (StateConfig.balloons or StateConfig.marks)
	local linked = 0

	if zones then
		refresh_zones(context)
	end

	for id, token in TokensIdMap do
		const pos = token.Pos
		if
			token.Field ~= field
			or not token.Bucket1[id]
			or token.Bucket1 == bucket.TreatToken and not StateConfig.honey_tokens
			or not context.IgnoreHeight and math.abs(pos.Y - start_pos.Y) > 6
			or token.Asset == Core.TOKEN_LINK
		then
			continue
		end

		const value = Core.TokenValue(token.Asset, token.Rainbow, state)
		linked += value

		-- Plain tokens are only worth it inside a balloon or mark; the rest are taken anywhere
		if value > 1 or not zones or CheckOverlap(pos) then
			add(token.Bucket1, id, pos, token.End, TOKEN_RANGE, value)
		end
	end

	-- Token Link collects every other ability token on the field
	for id, pos in bucket.TokenLink do
		const token = TokensIdMap[id]
		add(bucket.TokenLink, id, pos, if token then token.End else nil, TOKEN_RANGE, 1 + linked)
	end

	if StateConfig.petals then
		for pos, petal in bucket.Petal do
			const color = petal.Color
			if not color or StateConfig[`petals_{string.lower(color)}`] then
				add(bucket.Petal, pos, pos, petal.End, PETAL_RANGE, Core.PetalValue(color, state))
			end
		end
	end

	if StateConfig.bubbles then
		for id, bubble in Bubbles do
			const pos = bubble.Position
			if GetField(pos, bubble, Bubbles, id) == field then
				add(Bubbles, id, pos, bubble.End, BUBBLE_RANGE, Core.BubbleValue(bubble.Gold))
			end
		end
	end

	if StateConfig.leaves then
		for part, leaf in Items.Leaves do
			const pos = part.Position
			if GetField(pos, leaf, Items.Leaves, part) == field and (not zones or CheckOverlap(pos)) then
				add(Items.Leaves, part, pos, nil, TOKEN_RANGE, LEAF_VALUE)
			end
		end
	end

	const best = Core.Best(targets, start_pos.X, start_pos.Z, State.Humanoid.WalkSpeed, os.clock())
	if not best then
		return true
	end

	const entry = entries[best]
	FarmParticle(entry.Position, entry.Range, entry.Bucket, entry.ID, true)

	-- Start over to compare again; the tasks after this one only run when nothing here is worth a walk
	return false
end, true, { "NoFarm", "IgnorePrio" }, assert(Manager.Priorities.petals) - 1)

const function refresh()
	Manager.EnabledTasks.value = StateConfig.smart_targets == true or nil
end

refresh()
Config.OnChange("smart_targets", refresh)
return nil
