# 1.5.6: one auction house request at a time, channel joins spaced out, and "too fast" messages logged
# with what Chillan did just before
exec(open("sim_v09.py").read().split("# reaksjon-linje")[0])
L, G, ns = A
fails = []
def check(label, ok):
    print(("ok  " if ok else "FAIL") + " " + label)
    if not ok: fails.append(label)
run(3)
check("the gate is open", L.eval('ADDON_NS.AHReady()') == True)
L.execute('ADDON_NS.AHSent("test")')
check("right after a request it's shut", L.eval('ADDON_NS.AHReady()') == False)
run(2)
check("and opens again a moment later", L.eval('ADDON_NS.AHReady()') == True)
L.execute('OPS = {} for i = 1, 3 do ADDON_NS.ChannelOp("op" .. i, function() OPS[#OPS+1] = GetTime() end) end')
run(1)
check("one channel op at once (%d)" % L.eval('#OPS'), L.eval('#OPS') == 1)
run(5)
gaps = L.eval('(OPS[3] or 0) - (OPS[1] or 0)')
check("three ops, 2 s apart (%s)" % gaps, L.eval('#OPS') == 3 and gaps >= 3.9)
L.execute('ADDON_NS.ChannelOp("dup", function() end) ADDON_NS.ChannelOp("dup", function() end)')
L.execute('ADDON_NS.AHSent("background price")'); run(1)
G.FIRE("UI_ERROR_MESSAGE", 1, "You're doing that too fast.")
did = L.eval('ADDON_NS.db.tooFast and ADDON_NS.db.tooFast[#ADDON_NS.db.tooFast].did or ""')
check("a too-fast message is logged with what Chillan did (%s)" % did, "auction house: background price" in did)
G.FIRE("UI_ERROR_MESSAGE", 1, "Not enough rage")
check("other errors aren't", L.eval('#ADDON_NS.db.tooFast') == 1)
L.execute('SlashCmdList.CHILLAN("toofast")')
errs = list(G.ERRORS.values()) if hasattr(G, "ERRORS") else []
check("no errors " + str(errs[:2]), not errs)
print("FAILS:", fails) if fails else print("OK toofast")
assert not fails
