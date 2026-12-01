exec(open("sim_v09.py").read().split("# reaksjon-linje")[0])
LA, GA, nsA = A
run(3)
LA.execute('IN_INSTANCE = true; GetInstanceInfo = function() return "Blackrock Spire", "party", 1, "", 5, 0, false, 229 end; GetSubZoneText = function() return "Hordemar City" end; FIRE("PLAYER_ENTERING_WORLD")'); run(4)
print(LA.eval('tostring(ADDON_NS.Extras:BossDown("Bannok Grimaxe", nil, "x"))'))
print(LA.eval('(function() local o = {} for k in pairs(ADDON_NS.Extras:CurrentRun().killed) do o[#o+1] = k end return table.concat(o, ",") end)()'))
print(LA.eval('tostring(ADDON_NS.Extras:CurrentRun().name)'))
