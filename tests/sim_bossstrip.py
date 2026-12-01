# 1.4.84: boss strip – a long dungeon folds into "✓N … +N", rares after a line, the boss card pops after a kill
exec(open("sim_v09.py").read().split("# reaksjon-linje")[0])
LA, GA, nsA = A; LB, GB, nsB = B
run(3)
fails = []
def check(label, ok):
    print(("ok  " if ok else "FAIL") + " " + label)
    if not ok: fails.append(label)
f = 'ADDON_NS.NowCard.frame'
LA.execute('IN_INSTANCE = true; GetInstanceInfo = function() return "Blackrock Depths", "party", 1, "", 5, 0, false, 230 end; FIRE("PLAYER_ENTERING_WORLD")'); run(6)
for b in ["Grizzle", "Lord Incendius", "Bael'Gar", "General Angerforge"]:
    LA.execute('FIRE("PLAYER_REGEN_DISABLED")'); run(10)
    LA.execute('FIRE("CHAT_MSG_COMBAT_HOSTILE_DEATH", "%s dies.") FIRE("PLAYER_REGEN_ENABLED")' % b.replace("'", "\\'")); run(4)
LA.execute('ADDON_NS.NowCard.moment = nil ADDON_NS.NowCard:Update()')
total = LA.eval('#%s.portData' % f)
shown = LA.eval('(function() local n = 0 for _, p in ipairs(%s.ports) do if p:IsShown() then n = n + 1 end end return n end)()' % f)
more = LA.eval('%s.portMore:IsShown() and %s.portMore:GetText() or ""' % (f, f))
done = LA.eval('%s.portDone:IsShown() and %s.portDone:GetText() or ""' % (f, f))
print("  total", total, "shown", shown, "more", more, "done", done)
check("BRD doesn't fit: a +N at the end", more.startswith("+") and shown < total)
check("the run's head has no run name live: " + str(LA.eval(f + '.head:GetText()')), LA.eval(f + '.head:GetText()') == "BLACKROCK DEPTHS")
# a rare: shown after the line, not in the count until killed
LA.execute('IN_INSTANCE = true; GetInstanceInfo = function() return "Blackrock Spire", "party", 1, "", 5, 0, false, 229 end; GetSubZoneText = function() return "Hall of Binding" end')
LA.execute('ADDON_NS.Extras.StartRun("Blackrock Spire", false) ADDON_NS.Extras:BossDown("Pyroguard Emberseer", 40, "encounter")'); run(2)
LA.execute('ADDON_NS.NowCard.moment = nil ADDON_NS.NowCard:Update()')
pd = LA.eval('(function() local o = {} for _, b in ipairs(%s.portData or {}) do o[#o+1] = b.name .. (b.rare and "?" or "") end return table.concat(o, ",") end)()' % f)
print("  ubrs", pd)
check("rares at the end (Jed, Valthalak)", "Jed Runewatcher?" in pd and pd.endswith("?") and pd.index("Jed") > pd.index("Drakkisath"))
cnt = LA.eval('(function() local n, t = ADDON_NS.Bosses:Count("Blackrock Spire", ADDON_NS.Extras:CurrentRun().killed) return n .. "/" .. t end)()')
check("1/7 (Jed not counted) " + str(cnt), cnt == "1/7")
LA.execute('ADDON_NS.Extras:BossDown("Jed Runewatcher", 20, "death")'); run(2)
cnt = LA.eval('(function() local n, t = ADDON_NS.Bosses:Count("Blackrock Spire", ADDON_NS.Extras:CurrentRun().killed) return n .. "/" .. t end)()')
check("Jed killed counts: 2/8 " + str(cnt), cnt == "2/8")
check("boss card popped up", LA.eval('ChillanBossCard and ChillanBossCard:IsShown()') == True)
check("card title", "Jed Runewatcher" in str(LA.eval('ChillanBossCard.title:GetText()')))
# tiles
LA.execute('ADDON_NS.Extras:CurrentRun().start = ADDON_NS.Now() - 700')
v, sub = LA.eval('(function() for _, d in ipairs(ADDON_NS.Tiles.DEFS) do if d.key == "runtime" then return d.get() end end end)()')[:2] if False else (None, None)
rt = LA.eval('(function() for _, d in ipairs(ADDON_NS.Tiles.DEFS) do if d.key == "runtime" then local a, b = d.get() return a .. "|" .. tostring(b) end end end)()')
check("run time tile mm:ss " + str(rt), rt.startswith("11:40|"))
# the door: click a side and the strip is there before the first boss
LA.execute('IN_INSTANCE = true; GetInstanceInfo = function() return "Stratholme", "party", 1, "", 5, 0, false, 329 end; GetSubZoneText = function() return "" end')
LA.execute('ADDON_NS.Bosses.lastWing = {} FIRE("PLAYER_ENTERING_WORLD")'); run(4)
LA.execute('ADDON_NS.NowCard.moment = nil ADDON_NS.NowCard:Update()')
print("  dbg", LA.eval(f + '.head:GetText()'), LA.eval('ADDON_NS.Extras:CurrentRun() and ADDON_NS.Extras:CurrentRun().name'), LA.eval('ADDON_NS.Pulse:Mode()'), LA.eval('tostring(ADDON_NS.Bosses.curInstName)'))
check("Strat door shows the sides", LA.eval(f + '.doors[2]:IsShown()') == True)
LA.execute(f + '.doors[2]:Click()')
LA.execute('ADDON_NS.NowCard.moment = nil ADDON_NS.NowCard:Update()')
check("clicked Service Entrance: no doors, 6 portraits, head " + str(LA.eval(f + '.head:GetText()')),
      not LA.eval(f + '.doors[1]:IsShown()') and LA.eval('#%s.portData' % f) == 6 and LA.eval(f + '.head:GetText()') == "STRATHOLME · SERVICE ENTRANCE")
LA.execute('IN_INSTANCE = true; GetInstanceInfo = function() return "Blackrock Depths", "party", 1, "", 5, 0, false, 230 end')
LA.execute('FIRE("PLAYER_ENTERING_WORLD")'); run(4)
LA.execute('ADDON_NS.NowCard.moment = nil ADDON_NS.NowCard:Update()')
check("BRD door shows runs", LA.eval(f + '.doors[1]:IsShown()') == True)
LA.execute(f + '.doors[4]:Click()')
LA.execute('ADDON_NS.NowCard.moment = nil ADDON_NS.NowCard:Update()')
check("clicked a BRD run: the whole list (" + str(LA.eval('#%s.portData' % f)) + ")", not LA.eval(f + '.doors[1]:IsShown()') and LA.eval('#%s.portData' % f) >= 18)
faces = LA.eval('(function() local n = 0 for _, p in ipairs(%s.ports) do if p:IsShown() and p.face:IsShown() and p.face._portrait then n = n + 1 end end return n end)()' % f)
check("real portraits drawn (" + str(faces) + ")", faces >= 6)
errs = list(GA.ERRORS.values()) if hasattr(GA, "ERRORS") else []
check("no errors " + str(errs[:2]), not errs)
print("FAILS:", fails) if fails else print("OK boss strip")
assert not fails
