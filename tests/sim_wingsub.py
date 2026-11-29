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
check("BRS door, no subzone: no side yet (" + str(wing) + ")", wing is None)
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
print("FAILS:", fails) if fails else print("OK wing from subzone")
assert not fails
