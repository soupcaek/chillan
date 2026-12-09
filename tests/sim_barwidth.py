# 1.5.7: with the chat detached, the bar has its own width grip; attached, the chat's width rules
exec(open("sim_v09.py").read().split("# reaksjon-linje")[0])
L, G, ns = A
fails = []
def check(label, ok):
    print(("ok  " if ok else "FAIL") + " " + label)
    if not ok: fails.append(label)
run(4)
L.execute('ADDON_NS.db.settings.evDocked = false ADDON_NS.db.settings.barW = 480 ADDON_NS.Overlays:FitMinibar() ADDON_NS.Overlays:UpdateGroup()')
check("detached: the bar takes the width you dragged (%s)" % L.eval('ADDON_NS.Overlays:BaseWidth()'), L.eval('ADDON_NS.Overlays:BaseWidth()') >= 480)
check("the grip shows when unlocked", L.eval('ADDON_NS.Overlays.minibar.wgrip ~= nil'))
L.execute('ADDON_NS.db.settings.barW = 9999')
check("never wider than the limit", L.eval('ADDON_NS.Overlays:BaseWidth()') <= 700)
errs = list(G.ERRORS.values()) if hasattr(G, "ERRORS") else []
check("no errors " + str(errs[:2]), not errs)
print("FAILS:", fails) if fails else print("OK barwidth")
assert not fails
