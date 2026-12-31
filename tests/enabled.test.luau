-- lune run tests/enabled.test.luau
-- A task that is in the order list but never switched on anywhere silently does nothing.
local fs = require("@lune/fs")
local process = require("@lune/process")

local text, added = {}, {}
local function read(dir)
	for _, name in fs.readDir(dir) do
		local path = dir .. "/" .. name
		if fs.isDir(path) then
			read(path)
		elseif name:match("%.luau$") and not path:match("types") and path ~= "src/tasks/order.luau" and path ~= "src/tasks/setup.luau" then
			local source = fs.readFile(path)
			table.insert(text, source)
			for task_name in source:gmatch('Manager%.Add%("([%w_]+)"') do added[task_name] = path end
		end
	end
end
read("src")
local all = table.concat(text, "\n")

local wrong = {}
for name, path in added do
	local on = all:find("EnabledTasks%." .. name .. "%f[^%w_]%s*=") or all:find('Manager%.%a+%("' .. name .. '"%s*,') and all:find('Manager%.Cancel%(%s*"' .. name .. '"')
	if not on then table.insert(wrong, name .. "  " .. path) end
end
table.sort(wrong)
if #wrong > 0 then print("never switched on:\n  " .. table.concat(wrong, "\n  ")) process.exit(1) end
print("enabled: all passed")
