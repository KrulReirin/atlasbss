--!strict
-- Rules for talking to quest givers, with no Roblox access (tests/claim.test.luau).

type QuestTask = { Type: string }
type Quest = { NPC: string?, Tasks: { QuestTask } }

-- workspace NPC names carry a version ("Bee Bear 2026"); the setting lists the plain name.
const function SettingName(npc: string): string
	return (string.gsub(npc, " %d+$", ""))
end

-- Finishing a quest with this task type takes the item away. Star Treats and stickers are among
-- them, so a script never hands anything over: the player does it by hand.
const function TakesItems(npc: string, active: { Quest }): boolean
	for _, quest in active do
		if quest.NPC and SettingName(quest.NPC) == SettingName(npc) then
			for _, quest_task in quest.Tasks do
				if string.find(quest_task.Type, "Give", 1, true) then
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

return {
	SettingName = SettingName,
	TakesItems = TakesItems,
	ShouldTalk = ShouldTalk,
}
