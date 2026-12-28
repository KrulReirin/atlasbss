--!strict
-- Rules for talking to quest givers, with no Roblox access (tests/claim.test.luau).

type QuestTask = { Type: string, [any]: any }
type Quest = { NPC: string?, Tasks: { QuestTask } }

-- workspace NPC names carry a version ("Bee Bear 2026"); the setting lists the plain name.
const function SettingName(npc: string): string
	return (string.gsub(npc, " %d+$", ""))
end

-- Quests may take what they ask for, except items that are almost impossible to get back.
const KEEP = { "startreat", "vial", "ticketplanter", "festiveplanter" }

const function names_kept_item(value: any): boolean
	if type(value) == "string" then
		const name = string.lower((string.gsub(value, "[%s_]", "")))
		for _, kept in KEEP do
			if string.find(name, kept, 1, true) then
				return true
			end
		end
	elseif type(value) == "table" then
		for _, inner in value do
			if names_kept_item(inner) then
				return true
			end
		end
	end
	return false
end

-- Whether handing in a finished quest of this NPC costs one of those items. "Unknown" is a quest whose
-- tasks could not be read.
const function TakesItems(npc: string, active: { Quest }): boolean
	for _, quest in active do
		if quest.NPC and SettingName(quest.NPC) == SettingName(npc) then
			for _, quest_task in quest.Tasks do
				--"Give Presents" only counts Presents already given
				const gives = quest_task.Type ~= "Give Presents" and string.find(quest_task.Type, "Give", 1, true)
				if quest_task.Type == "Unknown" or gives and names_kept_item(quest_task) then
					return true
				end
			end
		end
	end
	return false
end

const function ShouldTalk(
	npc: string,
	allowed: { [string]: boolean? },
	alert: string?,
	finishing_takes_items: boolean,
	blocked: boolean
): boolean
	return allowed[SettingName(npc)] == true and alert ~= nil and not finishing_takes_items and not blocked
end

-- Seconds to leave an NPC alone after the walk there was interrupted several times in a row.
-- One interruption is normal; dying on the way every time must not repeat forever.
const function InterruptedDelay(times: number): number
	return if times < 2 then 0 else math.min(600 * 2 ^ (times - 2), 7200)
end

-- Beesmas: every NPC takes one Present per year and gives an ornament in return. Presents are rare, so
-- the ornaments worth most honey come first.
const PRESENTS_REST = {
	"Black Bear",
	"Stick Bug",
	"Spirit Bear",
	"Science Bear",
	"Onett",
	"Brown Bear",
	"Mother Bear",
	"Bucko Bee",
	"Riley Bee",
	"Panda Bear",
	"Polar Bear",
	"Dapper Bear",
}
const PRESENTS_FIRST: { [string]: string? } = {
	["Blue Hive"] = "Bucko Bee",
	["Red Hive"] = "Riley Bee",
	["White Hive"] = "Black Bear",
}
const PRESENT_NAMES: { [string]: string? } = {
	["Bucko Bee"] = "Gifted Bucko Bee",
	["Riley Bee"] = "Gifted Riley Bee",
}
const NEEDS_FLAG: { [string]: string? } = {
	["Bucko Bee"] = "BuckoBeeTranslated",
	["Riley Bee"] = "RileyBeeTranslated",
	["Stick Bug"] = "StickBugTranslated",
}

-- The NPC that should get the next Present, or nil.
const function NextPresent(
	mode: string,
	held: number?,
	year: number,
	flags: { string },
	blocked: (npc: string) -> boolean
): string?
	const first = PRESENTS_FIRST[mode]
	if not first or (held or 0) < 1 then
		return nil
	end

	const function open(npc: string): boolean
		const needs = NEEDS_FLAG[npc]
		const given = `{PRESENT_NAMES[npc] or npc}Xmas{year}`
		return (not needs or table.find(flags, needs) ~= nil) and table.find(flags, given) == nil
	end

	if open(first) then
		--wait for the best one instead of giving the only Present to another NPC
		return if blocked(first) then nil else first
	end
	for _, npc in PRESENTS_REST do
		if open(npc) and not blocked(npc) then
			return npc
		end
	end
	return nil
end

return {
	NextPresent = NextPresent,
	InterruptedDelay = InterruptedDelay,
	SettingName = SettingName,
	TakesItems = TakesItems,
	ShouldTalk = ShouldTalk,
}
