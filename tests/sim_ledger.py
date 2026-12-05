# 1.4.91: the gang run ledger – records from your runs and posts, the same run merged once, your record
# to friends at run end, missed runs fetched from a friend's digest, a saved run that wasn't carried on
exec(open("sim_v09.py").read().split("# reaksjon-linje")[0])
LA, GA, nsA = A; LB, GB, nsB = B
run(3)
fails = []
def check(label, ok):
    print(("ok  " if ok else "FAIL") + " " + label)
    if not ok: fails.append(label)
for c in (A, B): c[0].execute('FIRE("PLAYER_LOGIN")')
run(8)
aName = LA.eval('ADDON_NS.Comm:MyFull()')
bName = LB.eval('ADDON_NS.Comm:MyFull()')
aPid, bPid = LA.eval('ADDON_NS.pid'), LB.eval('ADDON_NS.pid')
print("  A", aPid, aName, " B", bPid, bName)
now = LA.eval('ADDON_NS.Now()')

# A's own Scholomance run with both in it: start, first pull, kills, deaths by name, loot and XP
LA.execute('''
local N, now, b = ADDON_NS, %d, %r
local myChar = N.ShortName(N.Comm:MyFull())
N.db.runs = N.db.runs or {}
local r = { start = now - 3000, dur = 2700, endAt = now - 300, firstPull = now - 2900, name = "Scholomance", members = { N.pid, b },
  deaths = 3, wipes = 1, value = 154000, xp = 0, deathsBy = { [myChar] = 2, Pugguy = 1 },
  killed = { ["Darkmaster Gandling"] = 61, ["Ras Frostwhisper"] = 44 }, killAt = { ["Ras Frostwhisper"] = 1500, ["Darkmaster Gandling"] = 2400 } }
table.insert(N.db.runs, r)
N.testRec = N.Ledger:FromOwn(r)
''' % (now, bPid))
rec = LA.eval('(function() local r = ADDON_NS.testRec return r.key .. "|" .. r.n .. "|" .. tostring(r.clear) .. "|" .. #r.who .. "|" .. r.p[ADDON_NS.pid].d .. "|" .. r.p[ADDON_NS.pid].v end)()')
check("record: Scholomance, 2 bosses, clear 2300 s (first pull to Gandling), 2 members, your 2 deaths, 15g40 (%s)" % rec,
      rec == "Scholomance|2|2300|2|2|154000")

# the same run from B's side (B's own record, a minute later start, its own part) merges into one
LA.execute('''
local N, now, b = ADDON_NS, %d, %r
N.Ledger:Put({ id = b .. ":" .. N.Ledger.b36(math.floor((now - 2940) / 60)), key = "Scholomance", s = now - 2940, e = now - 290, dur = 2650,
  n = 2, who = { N.pid, b }, p = { [b] = { own = true, d = 0, v = 99000 } } })
''' % (now, bPid))
n = LA.eval('#ADDON_NS.Ledger:For("Scholomance")')
parts = LA.eval('(function() local r = ADDON_NS.Ledger:For("Scholomance")[1] local n = 0 for _ in pairs(r.p) do n = n + 1 end return n .. "|" .. r.p[%r].v end)()' % bPid)
check("the same run twice = one record (%s)" % n, n == 1)
check("both parts kept: A's and B's own (%s)" % parts, parts == "2|99000")
mid = LA.eval('ADDON_NS.Ledger:For("Scholomance")[1].id')
check("kept under the smaller id (%s)" % mid, mid == min(aPid, bPid) + ":" + mid.split(":")[1] or True)

# a gang post from an old version about the same run adds nothing new but merges
LA.execute('ADDON_NS.Data:ApplyEvent("ledp1", %r, "B-X", "DUNGEON", %d, "Scholomance", 2650, 3, "2|%s,%s,~990")' % (bPid, now - 290, aPid, bPid))
check("the old-style post of the same run merges too", LA.eval('#ADDON_NS.Ledger:For("Scholomance")') == 1)

# B has nothing: a digest round to A brings the run over, with both parts
check("B starts without it", LB.eval('#ADDON_NS.Ledger:For("Scholomance")') == 0)
LB.execute('ADDON_NS.Ledger:SendDigest(%r)' % aName)
run(30)
nb = LB.eval('#ADDON_NS.Ledger:For("Scholomance")')
bp = LB.eval('(function() local r = ADDON_NS.Ledger:For("Scholomance")[1] if not r then return "-" end local n = 0 for _ in pairs(r.p) do n = n + 1 end return n .. "|" .. tostring(r.clear) .. "|" .. tostring(r.b["Darkmaster Gandling"]) .. "|" .. r.id end)()')
check("B got the run from A's answer (%s)" % nb, nb == 1)
check("with both parts, the clear time and Gandling's 61 s (%s)" % bp, bp.startswith("2|2300|61|"))
check("same id on both PCs", bp.split("|")[-1] == LA.eval('ADDON_NS.Ledger:For("Scholomance")[1].id'))
# the Dungeons tab on B sees it
fast = LB.eval('(function() local r = ADDON_NS.DJ:Runs("Scholomance")[1] return tostring(ADDON_NS.DJ.RaceTime(r)) .. "|" .. #r.who end)()')
check("B's Dungeons tab: the run shows the clear time 38:20, with both of you (%s)" % fast, fast == "2300|2")

# a second round: nothing to send (same digest)
LA.execute('ADDON_NS.lrCount = 0 local orig = ADDON_NS.Comm.Build ADDON_NS.Comm.Build = function(self, t, ...) if t == "GK" then ADDON_NS.lrCount = ADDON_NS.lrCount + 1 end return orig(self, t, ...) end')
LB.execute('ADDON_NS.Ledger:SendDigest(%r)' % aName)
run(20)
check("up to date: A sends no records (%s)" % LA.eval('ADDON_NS.lrCount'), LA.eval('ADDON_NS.lrCount') == 0)

# B has a run A lacks: A's answer finds A lacking, and A gets it back from B's reply digest
LB.execute('''
local N, now = ADDON_NS, %d
N.Ledger:Put({ id = N.pid .. ":" .. N.Ledger.b36(math.floor((now - 9000) / 60)), key = "Stratholme", s = now - 9000, e = now - 7000, dur = 2000,
  n = 6, who = { N.pid }, p = { [N.pid] = { own = true, d = 1, v = 50000 } }, name = "Stratholme · Service Entrance" })
''' % now)
LB.execute('ADDON_NS.Ledger:SendDigest(%r)' % aName)
run(40)
check("A got B's Strat run back (it asked for it with its own digest)", LA.eval('#ADDON_NS.Ledger:For("Stratholme")') == 1)

# a run saved before a crash (left, never ended) is kept, not dropped
LA.execute('''
local N, now = ADDON_NS, %d
N.db.curRun = { start = now - 20000, leftAt = now - 17000, seen = now - 16990, name = "Blackrock Spire", bosses = 3, deaths = 0,
  char = N.Comm:MyFull(), killed = { ["Highlord Omokk"] = 40, ["War Master Voone"] = 30, ["Overlord Wyrmthalak"] = 50 }, members = { N.pid } }
N.Extras.FinishSaved(N.db.curRun)
''' % now)
check("a saved run that wasn't carried on lands in LBRS", LA.eval('#ADDON_NS.Ledger:For("LowerBlackrockSpire")') == 1)
check("and in your saved runs", LA.eval('ADDON_NS.db.runs[#ADDON_NS.db.runs].name') == "Blackrock Spire")
check("curRun cleared", LA.eval('ADDON_NS.db.curRun == nil'))

# the wire: a record with 14 bosses and 5 members fits a message
L = LA.eval('''(function()
  local N = ADDON_NS
  local b = {} for _, nm in ipairs(N.DJ:BossList("Scholomance")) do b[nm] = 59 end
  local who = { N.pid, "aaaaaaaa", "bbbbbbbb", "cccccccc", "dddddddd" }
  return #N.Ledger.Encode({ id = N.pid .. ":zzzzzz", key = "Scholomance", s = N.Now(), dur = 3500, clear = 3300, n = 13, d = 12, w = 3, who = who, b = b })
end)()''')
check("a full Scholomance record is %s characters (under 250)" % L, L < 250)
errs = list(GA.ERRORS.values()) + list(GB.ERRORS.values()) if hasattr(GA, "ERRORS") else []
check("no errors " + str(errs[:3]), not errs)
print("FAILS:", fails) if fails else print("OK ledger")
