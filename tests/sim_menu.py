# 1.6.4: the ... menu is a few rows with their values; the choices open to the side on hover
exec(open("sim_v09.py").read().split("# reaksjon-linje")[0])
L, G, ns = A
fails = []
def check(label, ok):
    print(("ok  " if ok else "FAIL") + " " + label)
    if not ok: fails.append(label)
L.execute('IsShiftKeyDown = IsShiftKeyDown or function() return false end')
G.FIRE("PLAYER_ENTERING_WORLD", False, True); run(4)
L.execute('ADDON_NS.Overlays:PulseMenu(ADDON_NS.Overlays.minibar.more)')
M = 'ADDON_NS.UI._menu'
L.execute('MB = {} for _, f in ipairs({ UIParent:GetChildren() }) do end')
# find the menu through a shown button with an item
rows = L.eval('''(function()
  local out = {}
  local m = ADDON_NS.Overlays.minibar.more
  return out end)()''')
# the menu frame is local in Widgets; reach it by opening and reading UI.Menu's upvalue via debug
L.execute('local i = 1 while true do local n, v = debug.getupvalue(ADDON_NS.UI.Menu, i) if not n then break end if n == "menu" then MENU = v end i = i + 1 end')
texts = []
for i in range(1, L.eval('#MENU.buttons') + 1):
    if L.eval('MENU.buttons[%d]:IsShown()' % i):
        texts.append(L.eval('MENU.buttons[%d].item.text' % i))
plain = [t.replace("|cff78808A", "").replace("|r", "") for t in texts]
print("  rows:", plain)
check("a short menu (%d rows)" % len(plain), len(plain) <= 9)
check("rows say their value", plain[0].startswith("Feed: Everything") and plain[1].startswith("Mode: Automatic") and plain[2].startswith("Raid mode:") and plain[3].startswith("Cards:"))
check("farm, watch, move and settings are one click", "Start farming here" in plain and "Choose who to watch…" in plain and "Move things on screen" in plain and "Settings" in plain)
# hover Feed: its choices to the side
L.execute('MENU.buttons[1]:GetScript("OnEnter")(MENU.buttons[1])')
check("hover opens the side menu", L.eval('MENU.sub:IsShown()'))
subs = [L.eval('MENU.sub.buttons[%d].item.text' % i) for i in range(1, 6) if L.eval('MENU.sub.buttons[%d] and MENU.sub.buttons[%d]:IsShown()' % (i, i))]
print("  feed side menu:", subs)
check("feed choices in it", any("Events only" in t for t in subs) and any("Attached" in t for t in subs))
L.execute('MENU.sub.buttons[2]:GetScript("OnClick")(MENU.sub.buttons[2])')
check("a choice works and closes the menu", L.eval('ADDON_NS.db.settings.evFilter') == "ev" and not L.eval('MENU:IsShown()'))
# hovering a plain row closes the side menu
L.execute('ADDON_NS.Overlays:PulseMenu(ADDON_NS.Overlays.minibar.more)')
L.execute('MENU.buttons[2]:GetScript("OnEnter")(MENU.buttons[2])')
check("Mode side menu", L.eval('MENU.sub:IsShown()') and "Always" in (L.eval('MENU.sub.buttons[2].item.text') or ""))
L.execute('MENU.buttons[#MENU.buttons]:GetScript("OnEnter")(MENU.buttons[5])')
check("a plain row closes the side menu", not L.eval('MENU.sub:IsShown()'))
print("FAILS:", fails) if fails else print("OK menu")
assert not fails
