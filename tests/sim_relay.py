# 1.4.87: stats travel between friends: B gets X's newest numbers from A while X is offline
exec(open("sim_v09.py").read().split("# reaksjon-linje")[0])
LA, GA, nsA = A; LB, GB, nsB = B
run(3)
fails = []
def check(label, ok):
    print(("ok  " if ok else "FAIL") + " " + label)
    if not ok: fails.append(label)
for c in (A, B): c[0].execute('FIRE("PLAYER_LOGIN")')
run(4)
aName = LA.eval('ADDON_NS.Comm:MyFull()')
bName = LB.eval('ADDON_NS.Comm:MyFull()')
wk = LA.eval('ADDON_NS.WeekKey()')
# X (offline friend) sent A his stats an hour ago: A got them straight from X
LA.execute('''
ADDON_NS.db.roster["Xguy-Realm"] = { pid = "pidxxxxx" }
local p = ADDON_NS:GetPerson("pidxxxxx", true) p.alias = "Xavier" p.main = "Xguy-Realm"
ADDON_NS.Comm.handlers.SS({ "pidxxxxx", "Xguy-Realm", "50000", "%s", "3600", "12", "777000", "2", "90000", "40", "9990000", "7", "", "", "", "", "", "", "" }, "Xguy-Realm", "WHISPER")
ADDON_NS.Comm.handlers.S3({ "pidxxxxx", "100", "200", "0", "1", "2", "3", "4", "123456", "60" }, "Xguy-Realm", "WHISPER")
ADDON_NS.Comm.handlers.AL({ "pidxxxxx", "1", "1", "firstblood,deep" }, "Xguy-Realm", "WHISPER")
''' % wk)
check("A keeps X's own messages", LA.eval('ADDON_NS.Relay.Version("pidxxxxx", "s") > 0') and LA.eval('ADDON_NS.Relay.Version("pidxxxxx", "a") > 0'))
sentAt = LA.eval('ADDON_NS.Relay.Version("pidxxxxx", "s")')
# B knows X, but has old numbers; X is offline for both
LB.execute('''
local p = ADDON_NS:GetPerson("pidxxxxx", true) p.alias = "Xavier" p.main = "Xguy-Realm"
p.stats = { tGold = 5, wk = "%s", wGold = 1 } p.heard = nil
''' % wk)
LA.execute('local p = ADDON_NS.db.people["pidxxxxx"] p.heard = nil')
LB.execute('ADDON_NS.Relay:SendIndex("%s")' % aName)
run(30)
g = LB.eval('ADDON_NS.db.people["pidxxxxx"].stats.tGold')
check("B got X's gold through A (%s)" % g, g == 9990000)
check("B got the detail page", LB.eval('ADDON_NS.db.people["pidxxxxx"].s3 and ADDON_NS.db.people["pidxxxxx"].s3.money') == 123456)
check("B got the achievements", LB.eval('ADDON_NS.db.people["pidxxxxx"].ach and ADDON_NS.db.people["pidxxxxx"].ach.deep') == True)
st = LB.eval('ADDON_NS.db.people["pidxxxxx"].statsAt')
check("stamped with X's time, not now (%s vs %s)" % (st, sentAt), st is not None and abs(st - sentAt) <= 61)
check("B keeps a copy to pass on", LB.eval('ADDON_NS.Relay.Version("pidxxxxx", "s") > 0'))
check("X still offline at B", not LB.eval('ADDON_NS:IsOnline(ADDON_NS.db.people["pidxxxxx"])'))
# a second round sends nothing (B is up to date)
sent = LA.eval('''(function()
  local n = 0 local orig = ADDON_NS.Comm.SendTo
  ADDON_NS.Comm.SendTo = function(...) n = n + 1 return orig(...) end
  local idx = ADDON_NS.Relay.Index()
  local have = {}
  for _, part in ipairs(idx) do end
  ADDON_NS.Comm.SendTo = orig
  return n end)()''')
LA.execute('ADDON_NS.relayCount = 0 local orig = ADDON_NS.Comm.Build ADDON_NS.Comm.Build = function(self, t, ...) if t == "RA" then ADDON_NS.relayCount = ADDON_NS.relayCount + 1 end return orig(self, t, ...) end')
LB.execute('ADDON_NS.Relay:SendIndex("%s")' % aName)
run(20)
n2 = LA.eval('ADDON_NS.relayCount')
check("B up to date: A sends nothing (%s)" % n2, n2 == 0)
# an older copy never replaces a newer one; the owner online wins
LB.execute('local p = ADDON_NS.db.people["pidxxxxx"] p.stats.tGold = 1')
LB.execute('ADDON_NS.db.relay["pidxxxxx"] = nil')
LB.execute('ADDON_NS.db.people["pidxxxxx"].heard = ADDON_NS.Now()')
LB.execute('ADDON_NS.Relay:SendIndex("%s")' % aName)
run(20)
check("owner online: nothing passed along is used", LB.eval('ADDON_NS.db.people["pidxxxxx"].stats.tGold') == 1)
errs = [list(c[1].ERRORS.values()) for c in (A, B) if hasattr(c[1], "ERRORS")]
errs = [e for l in errs for e in l]
check("no errors " + str(errs[:2]), not errs)
print("FAILS:", fails) if fails else print("OK relay")
assert not fails
