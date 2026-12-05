# 1.4.80: the side you stand in (LBRS / UBRS, SM and DM wings) from the subzone, before the first kill
exec(open(__file__.replace("sim_wingsub", "sim_cards")).read().split("L, G, ns = client")[0])
L, G, ns = client("Thunka")
fails = []
def check(label, ok):
    print(("ok  " if ok else "FAIL") + " " + label)
    if not ok: fails.append(label)
L.execute("""
SUB, MAP = "", nil
GetSubZoneText = function() return SUB end
C_Map = C_Map or {}
C_Map.GetBestMapForUnit = function() return MAP end
function HERE(inst, killed, here)
  ADDON_NS.Bosses.curInstName, ADDON_NS.Bosses.curInstID = inst, ({ ["Blackrock Spire"] = 229, ["Scarlet Monastery"] = 189, ["Dire Maul"] = 429 })[inst]
  local list, wing = ADDON_NS.Bosses:For(inst, killed or {}, here ~= false)
  return wing, list and #list or 0
end
""")
G = L.globals()
wing, n = G.HERE("Blackrock Spire")
check("BRS door, no subzone: Lower, where the door leads (" + str(wing) + ")", wing == "Lower")
L.execute('SUB = "Tazz\'Alaor"')
wing, n = G.HERE("Blackrock Spire")
check("Tazz'Alaor: Lower, 9 bosses (" + str(wing) + " " + str(n) + ")", wing == "Lower" and n >= 9)
L.execute('SUB = ""')
wing, n = G.HERE("Blackrock Spire")
check("corridor: still Lower (" + str(wing) + ")", wing == "Lower")
L.execute('SUB = "Hall of Binding"')
wing, n = G.HERE("Blackrock Spire", L.table_from({"Highlord Omokk": 60}))
check("UBRS subzone wins over an LBRS kill (" + str(wing) + ")", wing == "Upper")
# the feed's name still comes from the kills only
name = L.eval('ADDON_NS.Bosses:RunName("Blackrock Spire", {})')
check("feed name unchanged with no kills: " + str(name), name == "Blackrock Spire")
# Scarlet Monastery by the wing's map, Dire Maul by subzone
L.execute('SUB, MAP = "", 303; ADDON_NS.Bosses.lastWing = {}')
wing, n = G.HERE("Scarlet Monastery")
check("SM map 303: Library (" + str(wing) + ")", wing == "Library")
L.execute('SUB, MAP = "Gordok Commons", nil')
wing, n = G.HERE("Dire Maul")
check("DM Gordok Commons: North (" + str(wing) + ")", wing == "North")
# another member's line (not your instance) doesn't use your subzone
L.execute('SUB = "Tazz\'Alaor"; ADDON_NS.Bosses.curInstName = "Alcaz Prison"')
w2 = L.eval('(function() local _, w = ADDON_NS.Bosses:For("Blackrock Spire", {}, true) return w end)()')
check("not your instance: no side (" + str(w2) + ")", w2 is None)
# (1.4.91) Hordemar City (the first room inside), and the side from the trash you see
L.execute('SUB = "Hordemar City"; ADDON_NS.Bosses.lastWing = {}')
wing, n = G.HERE("Blackrock Spire")
check("Hordemar City: Lower (" + str(wing) + ")", wing == "Lower")
L.execute('SUB = ""; ADDON_NS.Bosses.lastWing = {}; ADDON_NS.Bosses.curInstName, ADDON_NS.Bosses.curInstID = "Blackrock Spire", 229')
L.execute('ADDON_NS.Bosses.NoteMob("Rage Talon Dragonspawn")')
wing, n = G.HERE("Blackrock Spire")
check("a Rage Talon seen, no room known: Upper (" + str(wing) + ")", wing == "Upper")
L.execute('SUB = "Mok\'Doom"')
wing, n = G.HERE("Blackrock Spire")
check("a room you stand in still wins: Lower (" + str(wing) + ")", wing == "Lower")
check("Scarshield (both sides) says nothing", L.eval('ADDON_NS.Bosses.WingFromMob("Blackrock Spire", "Scarshield Legionnaire")') is None)
check("Strat: a Thuzadin = Service Entrance", L.eval('ADDON_NS.Bosses.WingFromMob("Stratholme", "Thuzadin Shadowcaster")') == "Service Entrance")
check("Strat room Elders' Square = Service Entrance", L.eval('(function() SUB = "Elders\' Square" ADDON_NS.Bosses.curInstName, ADDON_NS.Bosses.curInstID = "Stratholme", 329 local _, w = ADDON_NS.Bosses:For("Stratholme", {}, true) return w end)()') == "Service Entrance")
print("FAILS:", fails) if fails else print("OK wing from subzone")
assert not fails
