# 1.4.82: a boss is seen dying by any sign (encounter, "X dies", unit death, a dead boss on a unit), once
exec(open("sim_v09.py").read().split("# reaksjon-linje")[0])
LA, GA, nsA = A; LB, GB, nsB = B
run(3)
fails = []
def check(label, ok):
    print(("ok  " if ok else "FAIL") + " " + label)
    if not ok: fails.append(label)
LA.execute('''IN_INSTANCE = true; GetInstanceInfo = function() return "Blackrock Spire", "party", 1, "", 5, 0, false, 229 end
GetSubZoneText = function() return "Hall of Binding" end
FIRE("PLAYER_ENTERING_WORLD")'''); run(6)
X = 'ADDON_NS.Extras'
def killed(): return LA.eval('(function() local r = ADDON_NS.Extras:CurrentRun() local o = {} for k, v in pairs(r.killed) do o[#o+1] = k .. "=" .. tostring(v) end table.sort(o) return table.concat(o, ", ") .. " | bosses " .. r.bosses end)()')
# 1. Pyroguard by its encounter
LA.execute('FIRE("ENCOUNTER_START", 3062, "Pyroguard Emberseer", 1, 5)'); run(16)
LA.execute('FIRE("ENCOUNTER_END", 3062, "Pyroguard Emberseer", 1, 5, 1)'); run(2)
# 2. Solakar (no encounter): only the death line, fought for 30 s
LA.execute('FIRE("PLAYER_REGEN_DISABLED")'); run(30)
LA.execute('FIRE("CHAT_MSG_COMBAT_HOSTILE_DEATH", "Solakar Flamewreath dies.")'); LA.execute('FIRE("PLAYER_REGEN_ENABLED")'); run(4)
# 3. Gyth by a unit death with its creature ID; then Rend's encounter credits Gyth again (no double)
LA.execute('FIRE("ENCOUNTER_START", 3063, "Warchief Rend Blackhand", 1, 5); FIRE("UNIT_DIED", "Creature-0-1-229-1-10339-0000AAAA")'); run(20)
LA.execute('FIRE("ENCOUNTER_END", 3063, "Warchief Rend Blackhand", 1, 5, 1)'); run(2)
# 4. The Beast: the encounter never comes; a hidden party kill, the Beast dead on a nameplate
LA.execute('''FIRE("PLAYER_REGEN_DISABLED")
local real = UnitGUID
UnitGUID = function(u) if u == "nameplate3" then return "Creature-0-1-229-1-10430-0000BBBB" end return real(u) end
UnitIsDead = function(u) return u == "nameplate3" end
FIRE("PARTY_KILL", "Player-1", nil)'''); run(2)
# 5. Goraluk: "You have slain" line, then the same death again by unit death (no double)
LA.execute('FIRE("CHAT_MSG_COMBAT_HOSTILE_DEATH", "You have slain Goraluk Anvilcrack!"); FIRE("UNIT_DIED", "Creature-0-1-229-1-10899-0000CCCC")'); run(2)
k = killed(); print("  killed:", k)
for b in ["Pyroguard Emberseer", "Solakar Flamewreath", "Gyth", "Warchief Rend Blackhand", "The Beast", "Goraluk Anvilcrack"]:
    check(b + " counted", b + "=" in k)
check("6 bosses, none twice", k.endswith("bosses 6"))
check("Solakar timed from the fight (~30 s)", "Solakar Flamewreath=3" in k)
check("Pyroguard keeps the encounter's time (16)", "Pyroguard Emberseer=16" in k)
# an old corpse seen out of combat is not a kill
LA.execute('''UnitGUID = function(u) if u == "target" then return "Creature-0-1-229-1-10363-0000DDDD" end return nil end
UnitIsDead = function(u) return u == "target" end
FIRE("PLAYER_REGEN_ENABLED")'''); run(20)
LA.execute('FIRE("PLAYER_TARGET_CHANGED")'); run(1)
check("an old corpse (Drakkisath) out of combat isn't a kill", "General Drakkisath" not in killed())
errs = list(GA.ERRORS.values()) if hasattr(GA, "ERRORS") else []
check("no errors " + str(errs[:2]), not errs)
print("FAILS:", fails) if fails else print("OK boss kills")
assert not fails
