# 1.6.2: the rep / XP card can be hidden like the Watching box (right-click, or the ... menu)
exec(open("sim_v09.py").read().split("# reaksjon-linje")[0])
L, G, ns = A
fails = []
def check(label, ok):
    print(("ok  " if ok else "FAIL") + " " + label)
    if not ok: fails.append(label)
L.execute('IsShiftKeyDown = IsShiftKeyDown or function() return false end IsInInstance = function() return false, "none" end')
G.FIRE("PLAYER_ENTERING_WORLD", False, True); run(4)
N = 'ADDON_NS.NowCard'
check("out in the world: the card shows", L.eval('ADDON_NS.Pulse:Mode()') == "world" and L.eval(N + '.frame:IsShown()'))
L.execute(N + '.frame:GetScript("OnMouseUp")(' + N + '.frame, "RightButton")')
L.execute(N + ':SetWorldCard(false)'); run(2)
check("hidden", not L.eval(N + '.frame:IsShown()'))
L.execute(N + ':Moment("ding", { level = 41 })'); run(1)
check("a moment still shows", L.eval(N + '.frame:IsShown()'))
L.execute(N + '.moment.untilT = 0'); run(3)
check("and goes again after", not L.eval(N + '.frame:IsShown()'))
L.execute('ADDON_NS.Farm:Start()'); run(2)
check("farm mode shows its card", L.eval(N + '.frame:IsShown()'))
L.execute('ADDON_NS.Farm:Stop(true)'); run(2)
check("farm over: hidden again", not L.eval(N + '.frame:IsShown()'))
L.execute(N + ':SetWorldCard(true)'); run(2)
check("back with the menu option", L.eval(N + '.frame:IsShown()'))
print("FAILS:", fails) if fails else print("OK worldcard")
assert not fails
