# 1.4.86: rares (no encounter) count from their nameplate going, their corpse, or their loot
exec(open("sim_v09.py").read().split("# reaksjon-linje")[0])
LA, GA, nsA = A; LB, GB, nsB = B
run(3)
fails = []
def check(label, ok):
    print(("ok  " if ok else "FAIL") + " " + label)
    if not ok: fails.append(label)
LA.execute('IN_INSTANCE = true; GetInstanceInfo = function() return "Blackrock Spire", "party", 1, "", 5, 0, false, 229 end; GetSubZoneText = function() return "Hordemar City" end; FIRE("PLAYER_ENTERING_WORLD")'); run(4)
def killed():
    return LA.eval('(function() local o = {} for k in pairs(ADDON_NS.Extras:CurrentRun().killed) do o[#o+1] = k end table.sort(o) return table.concat(o, ",") end)()')
# 1) a nameplate goes as Bannok dies (npc 9596)
LA.execute('''UnitGUID = function(u) if u == "nameplate3" then return "Creature-0-1-2-3-9596-00001" end return nil end
UnitIsDead = function(u) return u == "nameplate3" end
FIRE("NAME_PLATE_UNIT_REMOVED", "nameplate3")''')
check("Bannok counts when his nameplate goes dead: " + killed(), "Bannok Grimaxe" in killed())
# 2) looting Crystal Fang's corpse (npc 10376)
LA.execute('''GetNumLootItems = function() return 1 end
GetLootSourceInfo = function() return "Creature-0-1-2-3-10376-00002", 1 end
FIRE("LOOT_READY")''')
check("Crystal Fang counts from his loot: " + killed(), "Crystal Fang" in killed())
# 3) a rare's corpse targeted later (Ghok Bashguud 9718), no fight seen
LA.execute('''UnitGUID = function(u) if u == "target" then return "Creature-0-1-2-3-9718-00003" end return nil end
UnitIsDead = function(u) return u == "target" end
FIRE("PLAYER_TARGET_CHANGED")''')
check("Ghok counts from his corpse: " + killed(), "Ghok Bashguud" in killed())
# a main boss's old corpse without a fight still does NOT count (Omokk 9196)
LA.execute('''UnitGUID = function(u) if u == "target" then return "Creature-0-1-2-3-9196-00004" end return nil end
FIRE("PLAYER_TARGET_CHANGED")''')
check("an old main-boss corpse doesn't count", "Highlord Omokk" not in killed())
# looting a normal mob: nothing
LA.execute('GetLootSourceInfo = function() return "Creature-0-1-2-3-1234-00005", 1 end FIRE("LOOT_READY")')
cnt = LA.eval('(function() local n, t, _, x = ADDON_NS.Bosses:Count("Blackrock Spire", ADDON_NS.Extras:CurrentRun().killed) return ADDON_NS.Bosses.CountText(n, t, x) end)()')
check("3 rares: 0 / 9 (+3) " + str(cnt), cnt == "0 / 9 (+3)")
errs = list(GA.ERRORS.values()) if hasattr(GA, "ERRORS") else []
check("no errors " + str(errs[:2]), not errs)
print("FAILS:", fails) if fails else print("OK rare kills")
assert not fails
