# 1.4.80: the Cunt List adds nothing to the game's right-click menus inside instances
exec(open(__file__.replace("sim_cuntmenu", "sim_cards")).read().split("L, G, ns = client")[0])
L, G, ns = client("Thunka")
src = open("../CuntList.lua").read()
G.CL_SRC = src
L.execute("""
MENU_CB = {}
Menu = { ModifyMenu = function(tag, fn) MENU_CB[tag] = fn end }
local f = assert(loadstring(CL_SRC, "CuntList"))
f("Chillan", ADDON_NS)
function OPEN(unit, name)
  local made = 0
  local root = { CreateDivider = function() end, CreateButton = function() made = made + 1 end }
  MENU_CB["MENU_UNIT_PARTY"](nil, root, { unit = unit, name = name })
  return made
end
UnitIsPlayer = function() return true end
UnitIsUnit = function() return false end
""")
fails = []
def check(label, ok):
    print(("ok  " if ok else "FAIL") + " " + label)
    if not ok: fails.append(label)
L.execute("IN_INSTANCE = false")
check("outside: entry added", L.eval('OPEN("party1", "Kenny")') == 1)
L.execute("IN_INSTANCE = true")
check("in a dungeon: nothing added", L.eval('OPEN("party1", "Kenny")') == 0)
L.execute("IN_INSTANCE = false")
check("outside, name hidden: nothing added", L.eval('OPEN(nil, nil)') == 0)
print("FAILS:", fails) if fails else print("OK cunt menu")
assert not fails
