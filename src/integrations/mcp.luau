const State = require("@s/state")
const Config = require("@s/core/config")
const Profiles = require("@s/features/config/files")
const Field = require("@s/movement/field")
const Tasks = require("@s/core/tasks")
const Schema = require("@s/ui_schema")
const ModalSchemas = require("@s/ui_modals").Schemas
const Core = require("@s/integrations/mcp_core")
const Manager = require("@s/core/manager")
const Stall = require("@s/core/stall")

const Services = require("@s/services")
const Player = Services.LocalPlayer
const HttpService = Services.HttpService

const POLL_SECONDS = 1
const STATUS_SECONDS = 5

const function dropdown_options(): { [string]: any }
	const options = {}

	const function read(children: { any })
		for _, item in children do
			if item.Kind == "dropdown" then
				options[item.ID] = item
			elseif item.Children then
				read(item.Children)
			end
		end
	end

	read(Schema :: any)
	read(ModalSchemas :: any)
	return options
end

const function get_status(): { [string]: any }
	const t1, t2 = State.Task1, State.Task2
	const stats = Player:FindFirstChild("CoreStats")
	const stall = Stall.Info()
	const message = Services.GuiService:GetErrorMessage()

	return {
		account = Player.Name,
		place_id = game.PlaceId,
		job_id = game.JobId,
		farming = Config.Values.autofarm == true,
		alive = State.Humanoid.Health > 0,
		bees = State.Bees,
		field = Config.Values.field,
		current_field = State.FieldName,
		task = if t1 then t1.Name else nil,
		step = if t2 then t2.Name else nil,
		preset = State.ActiveConfig,

		honey = if stats then stats.Honey.Value else nil,
		bag = if stats then stats.Pollen.Value else nil,
		capacity = if stats then stats.Capacity.Value else nil,
		disconnected = if message ~= "" then message else nil,
		stuck_tries = stall.Tries,
		stuck_total = stall.Stalls,
		skipped_tasks = stall.Skipped,
	}
end

--- Sliders in the menu only produce whole steps, so values from outside are rounded the same way.
const function set(id: string, value: any): boolean
	const slider = Config.Sliders[id]
	if slider then
		value = Config.GetSliderValue(value, slider.Min, slider.Max, if slider.Options then slider.Options.Step else nil)
	end

	return Config.Set(id, value)
end

const function start()
	const mailbox = Core.Create({
		name = Player.Name,
		now = os.time,
		encode = function(value)
			return HttpService:JSONEncode(value)
		end,
		decode = function(text)
			return HttpService:JSONDecode(text)
		end,

		isfile = isfile,
		isfolder = isfolder,
		makefolder = makefolder,
		listfiles = listfiles,
		readfile = readfile,
		writefile = writefile,
		delfile = delfile,

		values = Config.Values,
		defaults = Config.Defaults,
		sliders = Config.Sliders,
		options = dropdown_options(),
		set = set,

		fields = Field.List,
		status = get_status,
		list_presets = Profiles.ListConfigs,
		load_preset = Profiles.LoadConfig,

		log = function(count)
			return assert(State.Console).Recent(count)
		end,
		tasks = function()
			const tasks = {}
			for _, entry in Manager.Queue do
				tasks[entry.Name] = true
			end
			return tasks
		end,
		skip = Stall.Skip,
	})

	local next_status = 0
	local last_error: string?

	while State.Active do
		const ok, err = pcall(function()
			mailbox.Poll()

			if os.clock() >= next_status then
				next_status = os.clock() + STATUS_SECONDS
				mailbox.WriteStatus()
			end
		end)

		-- Reported once per distinct problem, so a locked file does not flood the console.
		if not ok and err ~= last_error then
			last_error = err
			warn(`Atlas MCP: {err}`)
		end

		task.wait(POLL_SECONDS)
	end
end

return function()
	Tasks.Add("mcp", start)
end
