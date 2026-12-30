-- the farming task registered in src/tasks/main must never be blocked by Stuck Recovery
local fs=require("@lune/fs") local luau=require("@lune/luau") local d=require("@lune/process").args[1] or "."
local core=luau.load(luau.compile(fs.readFile(d.."/src/core/stall_core.luau"))) core=core()
local name for _,f in fs.readDir(d.."/src/tasks/main") do if f:find("^39%.") then name=fs.readFile(d.."/src/tasks/main/"..f):match('Manager.Add%("([%w_]+)"') end end
local t=core.New() local now=0
for i=1,2000 do now+=2 local a=t.Update(now,{Task=name,Pollen=if i<100 then i*1e6 else 1e8,Honey=0}) assert(not a or a.Kind~="skip",name.." was skipped") assert(not t.Blocked(name,now)) end
print("ok",name)
