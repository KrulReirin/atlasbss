--!strict
-- Notices that an account stopped earning, with no Roblox access (tests/stall.test.luau).
-- Time is cut into pieces. An account is stalled when its last pieces together brought almost
-- nothing compared with the best it did recently.

export type Sample = {
	read Task: string?,
	read Pollen: number,
	read Honey: number,
	--something with its own time limit is running, such as a Robo Bear round
	read Timed: boolean?,
}

export type Action = {
	read Kind: "skip" | "reset" | "restart",
	read Task: string?,
	read Seconds: number,
}

type Piece = { Pollen: number, Honey: number, Spent: boolean, Tasks: { [string]: number } }

const PIECE_SECONDS = 30
const PIECES = 5
const SLOW_PIECES = 12
const SHARE = 0.02
--half of the best value is forgotten after about 25 minutes
const FORGET = 0.986
--longer than any cutscene
const FROZEN_SECONDS = 60

--boss fights and waiting for a sprout earn nothing for minutes
const SLOW: { [string]: boolean? } = { mobs = true, mondo = true, sprouts = true, follow = true, runes = true, rbc = true }
--farming itself; skipping these would stop the account
const CORE: { [string]: boolean? } = { menus = true, set_field = true, passives = true }

const function SkipSeconds(times: number): number
	return math.min(600 * 2 ^ (times - 1), 7200)
end

--- Returns a function that is true when the player was frozen for FROZEN_SECONDS with no window open.
--- The game freezes players for dialogs and cutscenes and can forget to let go, mostly after a slow join.
const function NewFrozen(): (now: number, frozen: boolean, busy: boolean) -> boolean
	local since: number?
	return function(now, frozen, busy)
		if not frozen or busy then
			since = nil
			return false
		end

		const start = since or now
		since = start
		if now - start < FROZEN_SECONDS then
			return false
		end
		since = nil
		return true
	end
end

--- Lets a frozen player go. The game counts freezes, so it can take one call for each of them.
--- An error in the game's function must not end the thread that watches for stalls.
const function Release(camera: { PlayerFrozen: boolean, EnablePlayerMovement: () -> () }): (boolean, string?)
	local problem: string?
	for _ = 1, 10 do
		if not camera.PlayerFrozen then
			break
		end
		const ok, message = pcall(camera.EnablePlayerMovement)
		if not ok then
			problem = tostring(message)
		end
	end
	return not camera.PlayerFrozen, problem
end

const function New()
	local pieces: { Piece } = {}
	local current: Piece?
	local began = 0
	local last_pollen, last_honey
	local best_pollen, best_honey = 0, 0
	local level = 0
	const skips: { [string]: number } = {}
	const blocked_until: { [string]: number } = {}

	const self = {}

	--- Forget the measured time, for example while farming is paused
	function self.Clear()
		pieces = {}
		current = nil
		last_pollen, last_honey = nil, nil
	end

	function self.Skip(name: string, seconds: number, now: number)
		blocked_until[name] = now + seconds
	end

	function self.Blocked(name: string, now: number): boolean
		const time = blocked_until[name]
		return time ~= nil and now < time and not CORE[name]
	end

	function self.BlockedList(now: number): { [string]: number }
		const list = {}
		for name, time in blocked_until do
			if now < time then
				list[name] = math.ceil(time - now)
			end
		end
		return list
	end

	--- Tries in a row that did not bring the account back
	function self.Level(): number
		return level
	end

	const function finish(piece: Piece, now: number): Action?
		table.insert(pieces, piece)
		if #pieces > SLOW_PIECES then
			table.remove(pieces, 1)
		end
		if #pieces < PIECES then
			return nil
		end

		const function sum(count: number): (number, number, boolean, string?)
			local pollen, honey, spent = 0, 0, false
			const tasks: { [string]: number } = {}
			local top: string?
			for i = #pieces - count + 1, #pieces do
				const p = pieces[i]
				pollen += p.Pollen
				honey += p.Honey
				spent = spent or p.Spent
				for name, seen in p.Tasks do
					tasks[name] = (tasks[name] or 0) + seen
					if not top or tasks[name] > tasks[top] then
						top = name
					end
				end
			end
			return pollen, honey, spent, top
		end

		local pollen, honey, spent, name = sum(PIECES)
		best_pollen = math.max(best_pollen * FORGET, pollen)
		best_honey = math.max(best_honey * FORGET, honey)

		if spent or pollen > best_pollen * SHARE or honey > best_honey * SHARE then
			level = 0
			return nil
		end

		if name and SLOW[name] and not self.Blocked(name, now) then
			if #pieces < SLOW_PIECES then
				return nil
			end
			pollen, honey, spent = sum(SLOW_PIECES)
			if spent or pollen > best_pollen * SHARE or honey > best_honey * SHARE then
				return nil
			end
		end

		pieces = {}
		level += 1

		if name and not CORE[name] and not self.Blocked(name, now) then
			const times = (skips[name] or 0) + 1
			skips[name] = times
			const seconds = SkipSeconds(times)
			self.Skip(name, seconds, now)
			return { Kind = "skip" :: "skip", Task = name, Seconds = seconds }
		end
		return { Kind = if level < 2 then "reset" else "restart", Task = name, Seconds = 0 } :: Action
	end

	function self.Update(now: number, sample: Sample): Action?
		if sample.Timed then
			self.Clear()
			return nil
		end

		local piece = current
		if not piece or not last_pollen or not last_honey then
			piece = { Pollen = 0, Honey = 0, Spent = false, Tasks = {} }
			current = piece
			began = now
			last_pollen, last_honey = sample.Pollen, sample.Honey
		end

		piece.Pollen += math.max(0, sample.Pollen - last_pollen)
		piece.Honey += math.max(0, sample.Honey - last_honey)
		piece.Spent = piece.Spent or sample.Honey < last_honey
		last_pollen, last_honey = sample.Pollen, sample.Honey

		const name = sample.Task
		if name then
			piece.Tasks[name] = (piece.Tasks[name] or 0) + 1
		end

		if now - began < PIECE_SECONDS then
			return nil
		end
		began = now
		current = { Pollen = 0, Honey = 0, Spent = false, Tasks = {} }
		return finish(piece, now)
	end

	return self
end

return { New = New, NewFrozen = NewFrozen, Release = Release, SkipSeconds = SkipSeconds }
