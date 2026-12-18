# 1.6.15: the Raids tab – lockouts shared between Chillans, raid nights (two raids stay two), records, loot
exec(open("sim_v09.py").read().split("# reaksjon-linje")[0])
LA, GA, nsA = A; LB, GB, nsB = B
run(3)
fails = []
def check(label, ok):
    print(("ok  " if ok else "FAIL") + " " + label)
    if not ok: fails.append(label)
import re
strip = lambda t: re.sub(r"\|c[0-9a-fA-F]{8}|\|r|\|T[^|]*\|t", "", t or "")
# A is saved to Hyjal (5 of 13) and Onyxia (1 of 1)
LA.execute(r"""
SAVED = { { "Hyjal Summit", 777, 4 * 86400, 1, true, false, 0, true, 20, "Normal", 13, 5 }, { "Onyxia's Lair", 555, 2 * 86400, 1, true, false, 0, true, 40, "Normal", 1, 1 } }
GetNumSavedInstances = function() return #SAVED end
GetSavedInstanceInfo = function(i) return unpack(SAVED[i]) end
GetSavedInstanceEncounterInfo = function(i, j) return "Boss " .. j, 0, j <= SAVED[i][12] end
""")
mine = LA.eval('(function() local o = {} for _, l in ipairs(ADDON_NS.Raids.ReadMine()) do o[#o+1] = l.name .. ":" .. l.k .. "/" .. l.tot .. ":" .. l.mask end return table.concat(o, " ") end)()')
check("reads your lockouts (%s)" % mine, mine == "Hyjal Summit:5/13:1111100000000 Onyxia's Lair:1/1:1")
LA.execute('ADDON_NS.Raids.Share(true)'); run(6)
board = LB.eval('(function() local o = {} for _, r in ipairs(ADDON_NS.Raids.Board()) do local l = ADDON_NS.Raids.Of(r, "Hyjal Summit") o[#o+1] = r.char .. "=" .. (l and (l.k .. "/" .. l.tot) or "-") end return table.concat(o, " ") end)()')
print("  B board:", board, LB.eval("(function() local o = {} for c, e in pairs(ADDON_NS.db.raidLocks or {}) do o[#o+1] = c .. \"#\" .. #e.list .. \"@\" .. tostring(e.list[1] and e.list[1].at) end return table.concat(o, \",\") end)()"), LB.eval("ADDON_NS.Now()"))
check("B sees A's Hyjal lockout", "5/13" in (board or ""))
# a changed lockout goes out by itself, an unchanged one doesn't
sent0 = LA.eval('#OUTBOX')
LA.execute('ADDON_NS.Raids.Share()')
check("unchanged: nothing sent again", LA.eval('#OUTBOX') == sent0)
LA.execute('SAVED[1][12] = 6 FIRE("UPDATE_INSTANCE_INFO")'); run(6)
board = LB.eval('(function() for _, r in ipairs(ADDON_NS.Raids.Board()) do local l = ADDON_NS.Raids.Of(r, "Hyjal Summit") if l then return l.k end end end)()')
check("a new kill on the lockout reaches B (%s)" % board, board == 6)
# raid nights: last night's two Hyjal raids + Onyxia, straight into the Dungeons store
LA.execute(r"""
local P = ADDON_NS.db.people
P["adee0001"] = P["adee0001"] or { name = "Adee", chars = {} }
P["kenn0001"] = P["kenn0001"] or { name = "Kenny", chars = {} }
P["olav0001"] = P["olav0001"] or { name = "Olav", chars = {} }
local wk = ADDON_NS.Raids.WeekStart() + 3 * 86400
local n = 0
local function boss(pid, b, dt, d) n = n + 1 ADDON_NS.DJ:Add({ id = "t" .. n, kind = "BOSS", pid = pid, a = "Hyjal Summit", b = b, c = 120, d = d, t = wk + dt }) end
boss("olav0001", "Bandalar", 0, "0:1:1:")
boss("adee0001", "Bandalar, Summit Guardian", 34, "0:1:2:kenn0001,#777")
boss("olav0001", "Old Gloomlurker", 364, "0:1:1:")
boss("adee0001", "Ancient of Decay", 574, "0:1:2:kenn0001,#777")
boss("adee0001", "Sylvestris and Stormwraith", 1360, "0:1:2:kenn0001,#777")
boss("olav0001", "Ancient of Decay", 1957, "0:1:1:")
ADDON_NS.DJ:Add({ id = "l1", kind = "LOOT", pid = "kenn0001", a = "278209", b = "4", t = wk + 600 })
ADDON_NS.DJ:Add({ id = "o1", kind = "BOSS", pid = "olav0001", a = "Onyxia's Lair", b = "Onyxia", c = 283, d = "0:1:2:adee0001", t = wk + 7200 })
""")
nights = LA.eval('(function() local o = {} for _, n in ipairs(ADDON_NS.Raids.Nights(0)) do local w = {} for p in pairs(n.who) do w[#w+1] = p end table.sort(w) o[#o+1] = n.name .. ":" .. n.n .. "/" .. tostring(n.tot) .. ":" .. table.concat(w, ",") .. ":" .. #n.loot end return table.concat(o, " | ") end)()')
print("  nights:", nights)
check("Onyxia, and two Hyjal nights: Adee+Kenny 3/13 with the drop, Olav 3/13", nights == "Onyxia's Lair:1/1:adee0001,olav0001:0 | Hyjal Summit:3/13:olav0001:0 | Hyjal Summit:3/13:adee0001,kenn0001:1")
# the tab: every view draws
LA.execute('ADDON_NS.Window:Create(); ADDON_NS.Window.frame:Show(); ADDON_NS.Window:Select("raids")'); run(2)
tabok = LA.eval('ADDON_NS.Window.tabs.raids ~= nil')
check("the Raids tab exists", tabok)
LA.execute('local t = ADDON_NS.Window.tabs.raids t:GetScript("OnShow")(t)')
for v in (2, 3, 4, 1):
    LA.execute('local t = ADDON_NS.Window.tabs.raids t.seg.btns[%d]:Click()' % v)
    full = LA.eval('(function() local t = ADDON_NS.Window.tabs.raids local o = {} for _, l in ipairs(t.P.full.lines) do if l:IsShown() then o[#o+1] = l.a:GetText() end end return table.concat(o, " / ") end)()')
    if v != 1: print("  view %d:" % v, strip(full)[:260])
lines = LA.eval('(function() local t = ADDON_NS.Window.tabs.raids local o = {} for _, l in ipairs(t.P.locks.lines) do if l:IsShown() then o[#o+1] = l.a:GetText() end end return table.concat(o, " / ") end)()')
print("  lockout rows:", strip(lines))
check("the lockout board lists A", lines and len(lines) > 0)
nl = LA.eval('(function() local t = ADDON_NS.Window.tabs.raids local o = {} for _, l in ipairs(t.P.nights.lines) do if l:IsShown() then o[#o+1] = l.a:GetText() end end return table.concat(o, " / ") end)()')
print("  nights panel:", strip(nl)[:300])
check("raid nights this week drawn", "Hyjal Summit" in strip(nl))
errs = list(GA.ERRORS.values()) + list(GB.ERRORS.values())
check("no errors " + str(errs[:3]), not errs)
print("FAILS:", fails) if fails else print("OK raids tab")
assert not fails
