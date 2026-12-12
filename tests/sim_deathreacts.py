# 1.6.4: death reacts weighted (Gay / F / Deserved often), soft and filler ones retired; death lines
# say "3rd death today" and the killer's score
exec(open("sim_v09.py").read().split("# reaksjon-linje")[0])
L, G, ns = A
fails = []
def check(label, ok):
    print(("ok  " if ok else "FAIL") + " " + label)
    if not ok: fails.append(label)
L.execute('IsShiftKeyDown = IsShiftKeyDown or function() return false end')
run(2)
L.execute('''
CNT = {} RET = 0 POPS = 0 WITHFAV = 0
local item = { kind = "DEAD" }
for k = 1, 2000 do
  local fav = false
  for _, i in ipairs(ADDON_NS.PickReactions(item, 4)) do
    local t = ADDON_NS.REACTIONS_DEAD[i]
    CNT[t] = (CNT[t] or 0) + 1
    if ADDON_NS.REACTIONS_DEAD_RETIRED[t] then RET = RET + 1 end
    if t == "Gay" or t == "F" or t == "Deserved" then fav = true end
  end
  POPS = POPS + 1
  if fav then WITHFAV = WITHFAV + 1 end
end
''')
share = L.eval('WITHFAV') / L.eval('POPS')
print("  popups with Gay/F/Deserved: %.0f%%, Gay %s, RIP %s" % (share * 100, L.eval('CNT["Gay"]'), L.eval('CNT["RIP"]')))
check("retired reacts never offered", L.eval('RET') == 0)
check("favourites in most popups (%.0f%%)" % (share * 100), share > 0.6)
check("Gay several times as often as a normal one", L.eval('CNT["Gay"]') > 3 * L.eval('CNT["RIP"] or 1'))
check("four distinct per popup", L.eval('(function() local s, n = {}, 0 for _, i in ipairs(ADDON_NS.PickReactions({ kind = "DEAD" }, 4)) do if not s[i] then n = n + 1 end s[i] = true end return n end)()') == 4)
check("old reacts keep their text", L.eval('ADDON_NS.ReactionText({ kind = "DEAD" }, 35, true)') == "Rest easy")
# the death line: count today and the killer's score
L.execute('''
local now = time()
ADDON_NS.db.feed = ADDON_NS.db.feed or {}
for i = 1, 3 do
  table.insert(ADDON_NS.db.feed, { id = "d" .. i, kind = "DEAD", pid = "p1", t = now - 300 + i * 60, a = "Tanaris", b = "MOB:1", c = "Sul'lithuz Sandcrawler", d = "" })
end
LAST = ADDON_NS.db.feed[#ADDON_NS.db.feed]
FIRST = ADDON_NS.db.feed[#ADDON_NS.db.feed - 2]
''')
line = L.eval('ADDON_NS.Deaths:Line(LAST, "Henrik", "C8C8C8")')
plain = __import__("re").sub(r"\|c[0-9a-fA-F]{8}|\|r", "", line)
print("  line:", plain)
check("3rd death today", "3rd death today" in plain)
check("the killer's score", "Sul'lithuz Sandcrawler 3 – 0 Henrik" in plain)
first = __import__("re").sub(r"\|c[0-9a-fA-F]{8}|\|r", "", L.eval('ADDON_NS.Deaths:Line(FIRST, "Henrik", "C8C8C8")'))
check("the first one has neither (%s)" % first, "death today" not in first and "– 0" not in first)
print("FAILS:", fails) if fails else print("OK deathreacts")
assert not fails
