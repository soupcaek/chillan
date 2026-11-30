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
print("FAILS:", fails) if fails else print("OK chart")
assert not fails
