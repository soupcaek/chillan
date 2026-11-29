# 1.4.81: one run line per group (merged in the feed, and only one poster inside instances); recap loot value
exec(open(__file__.replace("sim_runmerge", "sim_cards")).read().split("L, G, ns = client")[0])
L, G, ns = client("Thunka")
fails = []
def check(label, ok):
    print(("ok  " if ok else "FAIL") + " " + label)
    if not ok: fails.append(label)
L.execute("""
local function person(pid, name)
  local p = ADDON_NS:GetPerson(pid, true)
  p.chars[name .. "-Realm"] = { name = name, class = "PRIEST", level = 60 }
  p.main = name .. "-Realm"
end
person("pA", "Woyer") person("pB", "Helse") person("pC", "Kenny") person("pD", "Stranger")
T0 = 1795950000
function ITEM(kind, pid, t, a, b, c, d) return { kind = kind, pid = pid, t = T0 + t, a = a, b = b, c = c, d = d } end
function LINES(items)
  local out = {}
  for _, x in ipairs(ADDON_NS.FeedEntries(items, 1)) do out[#out + 1] = (x.line:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|H.-|h(.-)|h", "%1")) end
  return out
end
""")
# same group: two posters, the same boss 5 s apart
L.execute("""FEED1 = {
  ITEM("BOSS", "pA", 0, "Blackrock Spire", "Highlord Omokk", 40, "0:1:2:"),
  ITEM("BOSS", "pB", 4, "Blackrock Spire", "Highlord Omokk", 40, "0:1:2:"),
  ITEM("BOSS", "pA", 300, "Blackrock Spire", "War Master Voone", 28, "0:1:2:"),
  ITEM("BOSS", "pB", 303, "Blackrock Spire", "War Master Voone", 28, "0:1:2:"),
}""")
lines = list(L.eval('LINES(FEED1)').values())
for x in lines: print("  ", x)
check("one progress line for one group", len(lines) == 1)
check("both named", len(lines) == 1 and "Woyer" in lines[0] and "Helse" in lines[0])
check("2 bosses counted once", len(lines) == 1 and "2 / " in lines[0])
# another group in the same dungeon, other bosses at other times: its own line
L.execute('table.insert(FEED1, ITEM("BOSS", "pD", 900, "Blackrock Spire", "Shadow Hunter Vosh\'gajin", 50, "0:1:1:"))')
lines = list(L.eval('LINES(FEED1)').values())
for x in lines: print("  ", x)
check("a separate group keeps its own line", len(lines) == 2)
# end lines: Henrik-like and Kenny, same run, 39m and 48m, 7 bosses
L.execute("""FEED2 = {
  ITEM("DUNGEON", "pA", 0, "Lower Blackrock Spire", 39 * 60, 0, "7|pA"),
  ITEM("DUNGEON", "pC", 20, "Lower Blackrock Spire", 48 * 60, 1, "7|pC"),
}""")
lines = list(L.eval('LINES(FEED2)').values())
for x in lines: print("  ", x)
check("one end line", len(lines) == 1)
check("longest time, both named", len(lines) == 1 and "48m" in lines[0] and "Woyer" in lines[0] and "Kenny" in lines[0])
# poster check inside an instance: names hidden, the group remembered from outside
L.execute("""
ADDON_NS.pid = "pA"
NUMG = 2
GetNumGroupMembers = function() return NUMG end
NAMES = { party1 = "Helse" }
UnitName = function(u) if u == "player" then return "Woyer" end return NAMES[u] end
UnitExists = function(u) return u == "player" or u == "party1" end
IsInRaid = function() return false end
""")
out = L.eval('table.concat(ADDON_NS.Extras.GangInGroup(), ",")')
check("outside: Helse seen (" + out + ")", out == "pA,pB")
L.execute('NAMES = {}')
out = L.eval('table.concat(ADDON_NS.Extras.GangInGroup(), ",")')
check("inside, names hidden: Helse still counted (" + out + ")", out == "pA,pB")
L.execute('FIRE("GROUP_LEFT")')
out = L.eval('table.concat(ADDON_NS.Extras.GangInGroup(), ",")')
check("after leaving the group: forgotten (" + out + ")", out == "pA")
# loot value on a card made after the run closed
L.execute("""
ADDON_NS.Pulse.run = { key = 4242, xp = 1200, money = 50000, items = {}, grey = 0 }
ADDON_NS.db.pulseRun = ADDON_NS.Pulse.run
""")
v = L.eval('(function() local s = ADDON_NS.Extras:RunSummary({ name = "Blackrock Spire", start = 4242, killed = {}, bosses = 7, deaths = 0, endAt = 5000 }) return s.value, s.xp end)()')
print("value, xp:", v)
check("loot value and XP kept after the run closed", v[0] == 50000 and v[1] == 1200)
print("FAILS:", fails) if fails else print("OK run merge")
assert not fails
