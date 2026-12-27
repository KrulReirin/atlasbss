-- File mailbox that lets a local MCP server read and control Atlas.
-- Every host function is injected, so the same code runs in Roblox and in the offline tests.

export type Host = {
	name: string,
	now: () -> number,
	encode: (any) -> string,
	decode: (string) -> any,

	isfile: (string) -> boolean,
	isfolder: (string) -> boolean,
	makefolder: (string) -> (),
	listfiles: (string) -> { string },
	readfile: (string) -> string,
	writefile: (string, string) -> (),
	delfile: (string) -> (),

	values: { [string]: any },
	defaults: { [string]: any },
	sliders: { [string]: any },
	options: { [string]: any },
	set: (string, any) -> boolean,

	fields: () -> { [string]: boolean? },
	status: () -> { [string]: any },
	list_presets: () -> { string },
	load_preset: (string) -> (boolean, string?),

	log: (number) -> ({ string }, string?),
	tasks: () -> { [string]: any },
	skip: (string, number) -> (),
}

const ROOT = "atlas_mcp"
const MAX_STRING = 200

-- Links and keys never leave the client and cannot be changed from outside.
const SECRET: { [string]: boolean? } = {
	webhook_url = true,
	webhook_graph_url = true,
	webhook_disconnect_id = true,
	dashboard_key = true,
}

const function is_finite(value: number): boolean
	return value == value and value ~= math.huge and value ~= -math.huge
end

--- Returns the names a dropdown accepts, or nil when the list is only known at runtime.
const function allowed_names(option: any): { [string]: boolean }?
	if type(option) ~= "table" or type(option.Values) ~= "table" then
		return nil
	end

	const names = {}
	for key, value in option.Values do
		names[if type(key) == "number" then tostring(value) else tostring(key)] = true
	end

	-- stylua: ignore
	if not next(names) then return nil end

	if type(option.Default) == "string" then
		names[option.Default] = true
	end

	const start = if type(option.Options) == "table" then option.Options.Start else nil
	if type(start) == "string" then
		names[start] = true
	end

	return names
end

const function check(host: Host, id: string, value: any): (boolean, any)
	const default = host.defaults[id]

	if SECRET[id] then
		return false, "is private"
	elseif default == nil then
		return false, "is not a setting"
	elseif type(value) ~= type(default) then
		return false, `needs a {type(default)}, got a {type(value)}`
	end

	const names = allowed_names(host.options[id])

	if type(value) == "number" then
		if not is_finite(value) then
			return false, "needs a finite number"
		end

		const slider = host.sliders[id]
		if slider and (value < slider.Min or value > slider.Max) then
			return false, `must be from {slider.Min} to {slider.Max}`
		end
	elseif type(value) == "string" then
		if #value > MAX_STRING then
			return false, "is too long"
		elseif id == "field" and not host.fields()[value] then
			return false, `has no unlocked field named {value}`
		elseif names and not names[value] then
			return false, `has no option named {value}`
		end
	elseif type(value) == "table" then
		const selected = {}
		for key, on in value do
			if type(key) ~= "string" or type(on) ~= "boolean" then
				return false, "needs an object of name: true or false"
			elseif names and not names[key] then
				return false, `has no option named {key}`
			elseif on then
				selected[key] = true
			end
		end
		return true, selected
	end

	return true, value
end

-- Not `assert`: the release build removes asserts, and these checks must stay.
const function need(ok: any, message: string)
	if not ok then
		error(message, 0)
	end
end

const Ops: { [string]: (Host, any) -> any } = {}

function Ops.get_status(host)
	return host.status()
end

function Ops.get_config(host, args)
	const search = if type(args.search) == "string" then string.lower(args.search) else ""
	const settings = {}

	for id, default in host.defaults do
		if not SECRET[id] and string.find(string.lower(id), search, 1, true) then
			const slider = host.sliders[id]
			settings[id] = {
				value = host.values[id],
				default = default,
				min = if slider then slider.Min else nil,
				max = if slider then slider.Max else nil,
			}
		end
	end

	return settings
end

--- Checks every value first, so a bad one changes nothing.
function Ops.set_config(host, args)
	need(type(args.values) == "table" and next(args.values) ~= nil, "values must be a non-empty object")
	const checked, problems = {}, {}

	for id, value in args.values do
		const ok, result = check(host, tostring(id), value)
		if ok then
			checked[id] = result
		else
			table.insert(problems, `{id} {result}`)
		end
	end

	if #problems > 0 then
		table.sort(problems)
		error(table.concat(problems, "; "), 0)
	end

	const changed = {}
	for id, value in checked do
		if host.set(id, value) then
			table.insert(changed, id)
		end
	end

	table.sort(changed)
	return { changed = changed }
end

function Ops.set_field(host, args)
	return Ops.set_config(host, { values = { field = args.field } })
end

function Ops.pause(host)
	return Ops.set_config(host, { values = { autofarm = false } })
end

function Ops.resume(host)
	return Ops.set_config(host, { values = { autofarm = true } })
end

function Ops.list_presets(host)
	return { presets = host.list_presets() }
end

function Ops.load_preset(host, args)
	need(type(args.name) == "string", "name must be a string")
	need(table.find(host.list_presets(), args.name), `no preset named {args.name}`)

	const ok, err = host.load_preset(args.name)
	need(ok, err or "could not load the preset")
	return { loaded = args.name }
end

function Ops.get_log(host, args)
	const count = if type(args.lines) == "number" and is_finite(args.lines) then math.clamp(args.lines // 1, 1, 200) else 40
	const lines, doing = host.log(count)
	return { lines = lines, doing = doing }
end

--- Seconds 0 lets the task run again.
function Ops.skip_task(host, args)
	need(type(args.task) == "string" and host.tasks()[args.task] ~= nil, `no task named {args.task}`)
	const seconds = if args.seconds == nil then 600 else args.seconds
	need(type(seconds) == "number" and seconds >= 0 and seconds <= 86400, "seconds must be from 0 to 86400")
	host.skip(args.task, seconds)
	return { task = args.task, seconds = seconds }
end

const function ensure_folder(host: Host, path: string)
	if not host.isfolder(path) then
		host.makefolder(path)
	end
end

const function Create(host: Host)
	const inbox = `{ROOT}/cmd/{host.name}`
	const outbox = `{ROOT}/res/{host.name}`
	const status_path = `{ROOT}/status/{host.name}.json`

	for _, path in { ROOT, `{ROOT}/cmd`, `{ROOT}/res`, `{ROOT}/status`, inbox, outbox } do
		ensure_folder(host, path)
	end

	const function run(command: any): { [string]: any }
		const op = if type(command.op) == "string" then Ops[command.op] else nil
		if not op then
			return { ok = false, error = `unknown command {command.op}` }
		end

		const args = if type(command.args) == "table" then command.args else {}
		const ok, result = pcall(op, host, args)
		return if ok then { ok = true, result = result } else { ok = false, error = tostring(result) }
	end

	--- Runs waiting commands, oldest first. Returns how many ran.
	const function Poll(): number
		const waiting = {}
		for _, path in host.listfiles(inbox) do
			const id = string.match(path, "([%w%-]+)%.json$")
			if id then
				table.insert(waiting, id)
			end
		end
		table.sort(waiting)

		local ran = 0
		for _, id in waiting do
			const path = `{inbox}/{id}.json`
			const ok, command = pcall(function()
				return host.decode(host.readfile(path))
			end)

			-- Removed before it runs: a command that crashes the client must not run again on rejoin.
			if not pcall(host.delfile, path) then
				continue
			end

			local response
			if not ok or type(command) ~= "table" then
				response = { ok = false, error = "the command could not be read" }
			elseif type(command.expires) ~= "number" or host.now() > command.expires then
				continue
			else
				response = run(command)
				ran += 1
			end

			host.writefile(`{outbox}/{id}.json`, host.encode(response))
		end

		return ran
	end

	const function WriteStatus()
		const status = host.status()
		status.updated = host.now()
		host.writefile(status_path, host.encode(status))
	end

	return { Poll = Poll, WriteStatus = WriteStatus }
end

return { Create = Create }
