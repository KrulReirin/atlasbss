-- lune run tests/onchange.test.luau
-- Config.OnChange keeps one callback per setting, so two files using the same id silently break one another.
local fs = require("@lune/fs")
local process = require("@lune/process")

local owners: { [string]: string } = {}
local clashes = {}
local function add(id: string, path: string)
	if owners[id] and owners[id] ~= path then
		table.insert(clashes, `{id}: {owners[id]} and {path}`)
	end
	owners[id] = path
end

local function scan(dir: string)
	for _, name in fs.readDir(dir) do
		local path = `{dir}/{name}`
		if fs.isDir(path) then
			scan(path)
		elseif path:match("%.luau$") then
			local source = fs.readFile(path)
			for id in source:gmatch('OnChange%("([%w_]+)"') do
				add(id, path)
			end
			-- 23.toys registers a whole list of ids in a loop
			if source:find("OnChange(key", 1, true) then
				for id in source:gmatch('"(boosters_[%w_]+)"') do
					add(id, path)
				end
			end
		end
	end
end
scan("src/tasks")
scan("src/features")

assert(next(owners), "found no callbacks at all")
assert(#clashes == 0, table.concat(clashes, "; "))
print("onchange: all passed")
process.exit(0)
