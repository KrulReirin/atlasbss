-- the farming task registered in src/tasks/main must never be blocked by Stuck Recovery
local fs=require("@lune/fs") local luau=require("@lune/luau") local d=require("@lune/process").args[1] or "."
local core=luau.load(luau.compile(fs.readFile(d.."/src/core/stall_core.luau"))) core=core()
local order=luau.load(luau.compile(fs.readFile(d.."/src/tasks/order.luau")))().main local name=order[#order]
assert(fs.readFile(d.."/src/tasks/main/"..name..".luau"):find('Manager.Add("'..name..'"',1,true))
local t=core.New() local now=0
for i=1,2000 do now+=2 local a=t.Update(now,{Task=name,Pollen=if i<100 then i*1e6 else 1e8,Honey=0}) assert(not a or a.Kind~="skip",name.." was skipped") assert(not t.Blocked(name,now)) end
print("ok",name)
