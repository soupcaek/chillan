# 1.4.88: wins to Exalted from the last 10 wins, not the all-time average
exec(open("sim_v09.py").read().split("# reaksjon-linje")[0])
LA, GA, nsA = A
run(3)
fails = []
def check(label, ok):
    print(("ok  " if ok else "FAIL") + " " + label)
    if not ok: fails.append(label)
LA.execute('''
C_Reputation = C_Reputation or {}
REPV = 26000
C_Reputation.GetFactionDataByID = function(id) return { name = "Frostwolf Clan", currentStanding = REPV, reaction = 7, currentReactionThreshold = 21000, nextReactionThreshold = 42000 } end
ADDON_NS.db.bgRep = { [729] = { wN = 40, wSum = 40 * 500, lN = 0, lSum = 0 } }
ADDON_NS.db.bgRepLast = { fid = 729, at = ADDON_NS.Now(), game = 0, won = true }
''')
w0 = LA.eval('ADDON_NS.Pulse:BGRep(true).winsLeft')
check("old all-time average (500): 32 wins (%s)" % w0, w0 == 32)
for g in (1500, 1700, 1800):
    LA.execute('ADDON_NS.Pulse.NoteBGRep({ repFid = 729, rep0 = REPV, won = true }) ' if False else 'REPV = REPV + %d ADDON_NS.Pulse.NoteBGRep({ repFid = 729, rep0 = REPV - %d, won = true })' % (g, g))
r = LA.eval('(function() local r = ADDON_NS.Pulse:BGRep(true) return r.winsLeft .. "|" .. r.avgW .. "|" .. tostring(r.avgLast) end)()')
print("  ", r)
w, avg, last = r.split("|")
check("after 3 good wins: from those (avg %s, %s wins left)" % (avg, w), int(avg) == 1666 and last == "3" and int(w) == -(-(42000 - 31000) // 1666))
errs = list(GA.ERRORS.values()) if hasattr(GA, "ERRORS") else []
check("no errors " + str(errs[:2]), not errs)
print("FAILS:", fails) if fails else print("OK bg rep avg")
assert not fails
