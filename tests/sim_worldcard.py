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
check("the + / - button shows on the card", L.eval(N + '.frame.wmore:IsShown()'))
# at 60: the menu lists reputations to show, and Hide
L.execute('''
ADDON_NS.Pulse.AtMax = function() return true end
GetNumFactions = function() return 3 end
local F = { { "Alliance", 4, 0, 3000, 0, true }, { "Argent Dawn", 5, 3000, 9000, 4200, false }, { "Timbermaw Hold", 6, 9000, 21000, 12000, false } }
GetFactionInfo = function(i) local x = F[i] return x[1], "", x[2], x[3], x[4], x[5], false, false, x[6], false, false, false, false, i end
MENU = nil local um = ADDON_NS.UI.Menu ADDON_NS.UI.Menu = function(a, items) MENU = items end
''')
L.execute(N + '.frame.wmore:GetScript("OnClick")(' + N + '.frame.wmore)')
items = [L.eval('MENU[%d].text' % i) for i in range(1, L.eval('#MENU') + 1)]
print("  menu:", items)
check("menu: reputations and Hide", any("Argent Dawn" in t for t in items) and any("Timbermaw" in t for t in items) and not any("Alliance" in t for t in items) and items[-1] == "Hide the rep / XP card")
idx = [i for i, t in enumerate(items) if "Timbermaw" in t][0] + 1
L.execute('MENU[%d].func()' % idx); run(2)
hd = L.eval(N + '.frame.head:GetText()')
check("picking one shows it on the card (%s)" % hd, hd and hd.startswith("TIMBERMAW"))
L.execute('MENU[#MENU].func()'); run(2)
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
