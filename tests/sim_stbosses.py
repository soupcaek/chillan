# 1.4.88: Sunken Temple – Ogom (no encounter) and Hazzas (dies as combat ends / looted after) count
exec(open("sim_v09.py").read().split("# reaksjon-linje")[0])
LA, GA, nsA = A
run(3)
fails = []
def check(label, ok):
    print(("ok  " if ok else "FAIL") + " " + label)
    if not ok: fails.append(label)
LA.execute('IN_INSTANCE = true; GetInstanceInfo = function() return "Sunken Temple", "party", 1, "", 5, 0, false, 109 end; FIRE("PLAYER_ENTERING_WORLD")'); run(4)
def killed():
    return LA.eval('(function() local o = {} for k in pairs(ADDON_NS.Extras:CurrentRun().killed) do o[#o+1] = k end table.sort(o) return table.concat(o, ",") end)()')
# Ogom: his corpse targeted, no fight seen
LA.execute('''UnitGUID = function(u) if u == "target" then return "Creature-0-1-2-3-5711-00001" end return nil end
UnitIsDead = function(u) return u == "target" end
FIRE("PLAYER_TARGET_CHANGED")''')
check("Ogom (no encounter) counts from his corpse: " + killed(), "Ogom the Wretched" in killed())
# Hazzas: the fight ends, then his nameplate goes (combat already over)
LA.execute('FIRE("PLAYER_REGEN_DISABLED")'); run(10)
LA.execute('FIRE("PLAYER_REGEN_ENABLED")'); run(4)
LA.execute('''UnitGUID = function(u) if u == "nameplate5" then return "Creature-0-1-2-3-5722-00002" end return nil end
UnitIsDead = function(u) return u == "nameplate5" end
FIRE("NAME_PLATE_UNIT_REMOVED", "nameplate5")''')
check("Hazzas counts when his nameplate goes just after the fight: " + killed(), "Hazzas" in killed())
# Morphaz: looted a minute after the fight
LA.execute('''GetNumLootItems = function() return 1 end
GetLootSourceInfo = function() return "Creature-0-1-2-3-5719-00003", 1 end
FIRE("LOOT_READY")''')
check("Morphaz counts from his loot after the fight: " + killed(), "Morphaz" in killed())
errs = list(GA.ERRORS.values()) if hasattr(GA, "ERRORS") else []
check("no errors " + str(errs[:2]), not errs)
print("FAILS:", fails) if fails else print("OK st bosses")
assert not fails
