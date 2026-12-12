# 1.4.82 level chart: by time played, alts too, hide people by clicking their name
exec(open("sim_v09.py").read().split("# reaksjon-linje")[0])
L = A[0]
fails = []
def check(label, ok):
    print(("ok  " if ok else "FAIL") + " " + label)
    if not ok: fails.append(label)
L.execute('''
local function hist(startT, levels, hoursPerLevel)
  local h = {}
  for i, l in ipairs(levels) do h[#h+1] = { t = startT + i * 86400, l = l, p = math.floor(i * hoursPerLevel * 3600) } end
  return h
end
local db = ADDON_NS.db
db.people = db.people or {}
db.people["pFast"] = { main = "Fast-R", chars = {
  ["Fast-R"] = { name = "Fast", class = "MAGE", level = 30, played = 40 * 3600, hist = hist(1795000000, { 10, 20, 30 }, 12) },
  ["Alty-R"] = { name = "Alty", class = "ROGUE", level = 20, played = 15 * 3600, hist = hist(1795500000, { 5, 12, 20 }, 5) } } }
db.people["pSlow"] = { main = "Slow-R", chars = {
  ["Slow-R"] = { name = "Slow", class = "WARRIOR", level = 25, played = 80 * 3600, hist = hist(1794000000, { 10, 18, 25 }, 25) } } }
W = ADDON_NS.Window
W:Select("stats")
ST = W.tabs["stats"]
ST:SetPage("graph")
CH = ST.chart
function LEG() local o = {} for i, b in ipairs(CH.legend) do if b:IsShown() then o[#o+1] = (b.t:GetText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end end return table.concat(o, " / ") end
''')
print("  by date:", L.eval('LEG()'))
check("date view: Fast and Slow, no alt", "Fast" in L.eval('LEG()') and "Slow" in L.eval('LEG()') and "Alty" not in L.eval('LEG()'))
L.execute('ADDON_NS.db.chart.mode = 2; CH.draw()')
ticks = L.eval('(function() local o = {} for _, t in ipairs(CH.ticks) do if t:IsShown() then o[#o+1] = t:GetText() end end return table.concat(o, ",") end)()')
print("  hours:", ticks)
check("played view: hours along the bottom", "h" in str(ticks) and "d" not in str(ticks))
check("played view starts at 0", L.eval('CH.G.xMin') == 0)
L.execute('ADDON_NS.db.chart.alts = true; CH.draw()')
print("  with alts:", L.eval('LEG()'))
check("alts too: Alty (Fast's alt) shown", "Alty (" in L.eval('LEG()'))
# hide Slow by clicking its name
L.execute('for _, b in ipairs(CH.legend) do if b:IsShown() and b.key == "pSlow" then b:GetScript("OnClick")(b) end end')
check("Slow hidden (kept in the legend, not drawn)", "Slow" in L.eval('LEG()') and L.eval('(function() for _, s in ipairs(CH.G.series) do if s.key == "pSlow" then return false end end return true end)()'))
check("remembered", L.eval('ADDON_NS.db.chart.hidden["pSlow"]') == True)
L.execute('for _, b in ipairs(CH.legend) do if b:IsShown() and b.key == "pSlow" then b:GetScript("OnClick")(b) end end')
check("click again shows Slow", L.eval('ADDON_NS.db.chart.hidden["pSlow"]') is None)
# zoom in on the left half of the played view: levels fit what's visible, reset brings it back
L.execute('ADDON_NS.db.chart.mode = 2; CH.draw(); CH.G.Zoom(0, 1); CH.G.Zoom(0, 1); CH.G.Zoom(0, 1)')
print("  zoomed view:", L.eval('CH.G.xMin'), L.eval('CH.G.xMax'), "levels", L.eval('CH.G.lMin'), L.eval('CH.G.lMax'))
check("zoomed: shows less time", L.eval('CH.G.xMax') < L.eval('CH.G.fullMax') * 0.6)
check("zoomed: levels fit (not 1-60)", L.eval('CH.G.lMax') - L.eval('CH.G.lMin') < 30)
L.execute('CH.G.Pan(CH.G.view[1], CH.G.view[2], -0.5)')
check("drag moves the view right", L.eval('CH.G.view[1]') > 0)
L.execute('CH.G.view = { 0, 1 }; CH.draw()')
check("reset: whole range", L.eval('CH.G.xMin') == 0 and abs(L.eval('CH.G.xMax') - L.eval('CH.G.fullMax')) < 1)
errs = list(A[1].ERRORS.values())
check("no errors " + str(errs[:2]), not errs)
# (1.6.8) Speed: hours per level, smoothed; the hover snaps to a level
L.execute('ADDON_NS.db.chart.alts = false; ADDON_NS.db.chart.hidden = {}; ADDON_NS.db.chart.mode = 3; CH.G.view = { 0, 1 }; CH.draw()')
check("speed view drawn (%s series)" % L.eval('#CH.G.series'), L.eval('#CH.G.series') == 2 and L.eval('CH.G.speed') == True)
fast = L.eval('(function() for _, s in ipairs(CH.G.series) do if s.c.name == "Fast" then return s.sm[25] end end end)()')
slow = L.eval('(function() for _, s in ipairs(CH.G.series) do if s.c.name == "Slow" then return s.raw[20] end end end)()')
print("  fast lvl 25: %.2f h, slow lvl 20: %.2f h" % (fast, slow))
check("hours per level: Fast 1.2 h, Slow 3.57 h", abs(fast - 1.2) < 0.01 and abs(slow - 25/7) < 0.01)
check("levels along the bottom", (L.eval('CH.ticks[1]:GetText()') or "").startswith("lvl"))
L.execute('''
local P = CH.G.plot
P.IsMouseOver = function() return true end
P.GetLeft = function() return 0 end
P.GetBottom = function() return 0 end
P.GetEffectiveScale = function() return 1 end
TIP = {}
GameTooltip.AddLine = function(self, a) TIP[#TIP+1] = tostring(a) end
GameTooltip.AddDoubleLine = function(self, a, b) TIP[#TIP+1] = tostring(a) .. "=" .. tostring(b) end
function HOVER(x, y) GetCursorPosition = function() return x, y end TIP = {} P:GetScript("OnUpdate")(P) return table.concat(TIP, " | ") end
''')
G_ = 'CH.G'
x15 = L.eval('(25.3 - CH.G.xMin) / (CH.G.xMax - CH.G.xMin) * CH.G.W')
tip = L.eval('HOVER(%f, 5)' % x15)
print("  speed hover:", tip)
check("speed hover snaps to level 25 and ranks", "Level 25" in tip and "1.2 h" in tip and L.eval('CH.G.guide:IsShown()'))
L.execute('ADDON_NS.db.chart.mode = 2; CH.G.view = { 0, 1 }; CH.draw()')
# near Fast's level-30 dot, a bit off: snaps and ranks everyone to 30
fx = L.eval('(function() for _, s in ipairs(CH.G.series) do if s.c.name == "Fast" then local h = s.pts[#s.pts] return (h.x - CH.G.xMin) / (CH.G.xMax - CH.G.xMin) * CH.G.W, (h.l - CH.G.lMin) / (CH.G.lMax - CH.G.lMin) * CH.G.H end end end)()')
tip = L.eval('HOVER(%f, %f)' % (fx[0] + 2, fx[1] - 1))
print("  played hover:", tip)
check("played hover snaps to the level-30 dot", "Level 30 after 36 h" in tip)
# odd levels: a 40 h level and a run of near-zero ones among normal ones are left out
L.execute('''
local function mk(t) return { raw = t } end
local norm = {} for l = 30, 40 do norm[l] = 3 end
local a, b, c = {}, {}, {}
for l = 30, 40 do a[l], b[l], c[l] = 3.2, 2.8, 3 end
a[35] = 40; b[33], b[34] = 0.01, 0.3
ODD = { mk(a), mk(b), mk(c) }
DROPPED = CH.G.DropOdd(ODD)
''')
check("odd levels dropped (%s)" % L.eval('DROPPED'), L.eval('DROPPED') == 3 and L.eval('ODD[1].raw[35]') is None and L.eval('ODD[1].raw[34]') == 3.2 and L.eval('ODD[2].raw[33]') is None)
errs = list(A[1].ERRORS.values())
check("no errors after speed " + str(errs[:2]), not errs)

print("FAILS:", fails) if fails else print("OK chart")
assert not fails
