# 1.4.83: random-suffix items ("of the Tiger") have their own prices, links and tracking
exec(open("sim.py").read().split("A = client(")[0])
A = client("Grimtusk", "WARRIOR", "Orc", 60, "Barrens")
L, G, ns = A
fails = []
def check(label, ok):
    print(("ok  " if ok else "FAIL") + " " + label)
    if not ok: fails.append(label)
M = 'ADDON_NS.Market'
# keys
check("plain item keeps its id", L.eval(M + '.Key(10088, 0)') == 10088)
tiger = L.eval(M + '.Key(10088, 1017)')
bear = L.eval(M + '.Key(10088, 1018)')
neg = L.eval(M + '.Key(10088, -45)')
check("Tiger and Bear get different keys", tiger != bear and tiger > 1000000)
check("split back: Tiger", list(L.eval('{' + M + '.Split(%d)}' % tiger).values()) == [10088, 1017])
check("split back: a negative suffix", list(L.eval('{' + M + '.Split(%d)}' % neg).values()) == [10088, -45])
link = "|cff1eff00|Hitem:10088::::::1017:12345:60::::::|h[Ogre Forearms of the Tiger]|h|r"
G.LINK = link
check("key from a link", L.eval(M + '.KeyOfLink(LINK)') == tiger)
check("a link without suffix: plain id", L.eval(M + '.KeyOfLink("|cffffffff|Hitem:2589::::::::60::::::|h[Linen Cloth]|h|r")') == 2589)
# prices per suffix
L.execute(M + ':Set(%d, 50000, time(), "x"); ' % tiger + M + ':Set(%d, 9000, time(), "x")' % bear)
check("Tiger 5g, Bear 90s apart", L.eval(M + ':Get(%d).v' % tiger) == 50000 and L.eval(M + ':Get(%d).v' % bear) == 9000)
# a link for the key (the game's own, else built from the name)
L.execute(M + '.NoteName(%d, "Ogre Forearms of the Tiger")' % tiger)
L.execute('C_Item.GetItemInfo = function(x) if type(x) == "string" then return nil end return "Ogre Forearms", nil, 2 end')
lk = L.eval(M + '.LinkOf(%d)' % tiger)
print("  link:", lk)
check("link carries the suffix and name", "1017" in str(lk) and "of the Tiger" in str(lk))
# sharing: suffix prices in their own message type
L.execute('''OUT = {} local real = ADDON_NS.Comm.Build
ADDON_NS.Comm.Build = function(self, t, ...) OUT[#OUT+1] = t return real(self, t, ...) end''')
L.execute(M + ':Share({ %d, %d, 2589 })' % (tiger, bear))
L.execute(M + ':Set(2589, 100, time(), "x")')
for _ in range(10): L.globals().ADVANCE(1)
types = L.eval('table.concat(OUT, ",")')
print("  messages:", types)
check("suffix prices go as MU", "MU" in str(types))
# the receiving side takes MQ like MP
def b36(n):
    d = "0123456789abcdefghijklmnopqrstuvwxyz"; o = ""
    while True:
        o = d[n % 36] + o; n //= 36
        if n == 0: return o
k2 = L.eval(M + '.Key(10089, 1017)')
L.execute('ADDON_NS.Comm.handlers["MU"]({ "0", "Kenny", "%s,2s" }, "Kenny-Realm")' % b36(k2))
check("MU received", L.eval(M + ':Get(%d)' % L.eval(M + '.Key(10089, 1017)')) is not None)
errs = list(G.ERRORS.values())
check("no errors " + str(errs[:2]), not errs)
print("FAILS:", fails) if fails else print("OK suffix")
assert not fails
