# 1.4.90: the Dungeons tab – sorted like the game's journal, the faction-only dungeons, the gang's runs,
# boss kills and loot on a dungeon's page, and the page opening when you're inside
exec(open("sim_v09.py").read().split("# reaksjon-linje")[0])
LA, GA, nsA = A; LB, GB, nsB = B
run(3)
fails = []
def check(label, ok):
    print(("ok  " if ok else "FAIL") + " " + label)
    if not ok: fails.append(label)

# the groups at level 60 (Horde)
LA.execute('UnitLevel = function() return 60 end UnitFactionGroup = function() return "Horde", "Horde" end')
g = LA.eval('''(function() local o = {} for _, g in ipairs(ADDON_NS.DJ.Grouped(60, "Horde")) do
  local n = {} for _, d in ipairs(g.list) do n[#n+1] = d.key end o[#o+1] = g.title .. ":" .. table.concat(n, ",") end
  return table.concat(o, "|") end)()''')
print(" ", g)
groups = g.split("|")
check("For your level first, then Raids, Low level last", groups[0].startswith("For your level:") and groups[1].startswith("Raids:") and groups[2].startswith("Low level:"))
check("50-60 dungeons together at 60 (BRD, ST, UBRS, Shaper's)", all(k in groups[0] for k in ["SunkenTemple", "BlackrockDepths", "UpperBlackrockSpire", "ShapersTerrace", "DireMaulNorth"]))
check("Alcaz in Low level", "AlcazPrison" in groups[2])
check("Horde: no Hall of Thanes, Ruins shown", "HallOfThanes" not in g and "RuinsOfLordaeron" in g)
ga = LA.eval('(function() local o = {} for _, g in ipairs(ADDON_NS.DJ.Grouped(60, "Alliance")) do for _, d in ipairs(g.list) do o[#o+1] = d.key end end return table.concat(o, ",") end)()')
check("Alliance: Hall of Thanes, no Ruins", "HallOfThanes" in ga and "RuinsOfLordaeron" not in ga)
g50 = LA.eval('(function() local o = {} for _, g in ipairs(ADDON_NS.DJ.Grouped(50, "Horde")) do o[#o+1] = g.title end return table.concat(o, ",") end)()')
check("level 50: Coming up group too (" + g50 + ")", "Coming up" in g50)

# names
for name, boss, want in [("Blackrock Spire · Upper", None, "UpperBlackrockSpire"), ("Blackrock Spire", "Gyth", "UpperBlackrockSpire"),
                         ("Blackrock Spire", "Highlord Omokk", "LowerBlackrockSpire"), ("Dire Maul · North", None, "DireMaulNorth"),
                         ("Stratholme · Main Gate", None, "Stratholme"), ("Blackrock Depths · Arena", None, "BlackrockDepths"),
                         ("Wailing Caverns", None, "WailingCaverns"), ("Scarlet Monastery", "Arcanist Doan", "SMLibrary"), ("Hellfire Ramparts", None, None)]:
    got = LA.eval('ADDON_NS.DJ.KeyFor(%r, %s)' % (name, ('%r' % boss) if boss else 'nil'))
    check("KeyFor %s/%s = %s" % (name, boss, got), got == want)

# the gang's posts: two UBRS runs, boss kills, an epic
other = LA.eval('(function() for pid in pairs(ADDON_NS.db.people) do if pid ~= ADDON_NS.pid then return pid end end end)()')
me = LA.eval('ADDON_NS.pid')
print("  me", me, "other", other)
now = LA.eval('ADDON_NS.Now()')
LA.execute('''
local D, me, other, now = ADDON_NS.Data, ADDON_NS.pid, %r, %d
D:ApplyEvent("djr1", other, "Olav-X", "DUNGEON", now - 86400, "Blackrock Spire · Upper", 2480, 1, "7|" .. me .. "," .. other)
D:ApplyEvent("djr2", me, "Me-X", "DUNGEON", now - 600, "Blackrock Spire · Upper", 2900, 3, "7|" .. me)
D:ApplyEvent("djr3", me, "Me-X", "DUNGEON", now - 300, "Blackrock Spire · Upper", 1500, 0, "3|" .. me)
D:ApplyEvent("djb1", me, "Me-X", "BOSS", now - 900, "Blackrock Spire", "General Drakkisath", 160, "0:1:2:" .. other)
D:ApplyEvent("djb2", other, "Olav-X", "BOSS", now - 88000, "Blackrock Spire", "General Drakkisath", 140, "0:1:2:" .. me)
D:ApplyEvent("djb3", me, "Me-X", "BOSS", now - 800, "Blackrock Spire", "Jed Runewatcher", 40, "0:1:1:")
D:ApplyEvent("djl1", me, "Me-X", "LOOT", now - 1000, "13098", "4")
D:ApplyEvent("djl2", me, "Me-X", "LOOT", now - 5 * 86400, "12345", "4")
''' % (other, now))
n, fast = LA.eval('(function() local n, f = ADDON_NS.DJ:Summary("UpperBlackrockSpire") return n, f end)()')
check("3 UBRS runs, fastest whole run 41:20 not the 3-boss part run (%s, %s)" % (n, fast), n == 3 and fast == 2480)
mine = LA.eval('(function() local n, b = ADDON_NS.DJ:Mine("UpperBlackrockSpire") return n .. "/" .. tostring(b) end)()')
check("your runs 3, your best 2480 (" + mine + ")", mine == "3/2480")
bos = LA.eval('''(function() for _, b in ipairs(ADDON_NS.DJ:Bosses("UpperBlackrockSpire")) do
  if b.name == "General Drakkisath" then return b.n .. "/" .. (b.best and b.best.s or "-") .. "/" .. tostring(b.mine) end end end)()''')
check("Drakkisath: 2 kills, gang best 140, yours 140 (" + str(bos) + ")", bos == "2/140/140")
rare = LA.eval('(function() for _, b in ipairs(ADDON_NS.DJ:Bosses("UpperBlackrockSpire")) do if b.name == "Jed Runewatcher" then return tostring(b.rare) .. "/" .. b.n end end end)()')
check("Jed is a rare, 1 kill (" + str(rare) + ")", rare == "true/1")
lo = LA.eval('(function() local o = {} for _, l in ipairs(ADDON_NS.DJ:Loot("UpperBlackrockSpire")) do o[#o+1] = l.id end return table.concat(o, ",") end)()')
check("loot from the run matched, the old drop not (" + str(lo) + ")", lo == "13098")
most = LA.eval('(function() local m = ADDON_NS.DJ:Board("UpperBlackrockSpire") return m[1].pid .. ":" .. m[1].runs end)()')
check("most runs: you with 3 (" + str(most) + ")", most == me + ":3")
lbrs = LA.eval('#ADDON_NS.DJ:Runs("LowerBlackrockSpire")')
check("nothing landed in LBRS", lbrs == 0)

# (dev2) what was kept before the tab: your own runs (with every boss) and everyone's run counts
LA.execute('''
local N, now = ADDON_NS, ADDON_NS.Now()
N.db.runs = N.db.runs or {}
table.insert(N.db.runs, { start = now - 7200, dur = 2100, endAt = now - 5100, name = "Stratholme", members = { N.pid }, deaths = 1,
  killed = { ["Nerub'enkan"] = 40, ["Baroness Anastari"] = 60, ["Maleki the Pallid"] = 50, ["Magistrate Barthilas"] = 35, ["Ramstein the Gorger"] = 70, ["Baron Rivendare"] = 90 } })
table.insert(N.db.runs, { start = now - 20000, dur = 2600, endAt = now - 17400, name = "Blackrock Spire", members = { N.pid }, deaths = 0,
  killed = { ["Highlord Omokk"] = 40, ["Overlord Wyrmthalak"] = 55 } })
for _, r in ipairs(N.db.runs) do N.Ledger:FromOwn(r) end
N.db.pveTally = { v = 2, seen = {}, p = { [%r] = { runs = 9, raids = 0, bosses = 0, where = { ["Stratholme · Service Entrance"] = 9 } } } }
''' % other)
st = LA.eval('(function() local n, f = ADDON_NS.DJ:Summary("Stratholme") local m, b = ADDON_NS.DJ:Mine("Stratholme") return n .. "/" .. tostring(f) .. "/" .. m .. "/" .. tostring(b) end)()')
check("Strat: 10 runs (yours + a friend's 9 counted), your whole run 35:00 is the best (" + st + ")", st == "10/2100/1/2100")
lb = LA.eval('#ADDON_NS.DJ:Runs("LowerBlackrockSpire")')
check("a kept BRS run with Omokk lands in LBRS (" + str(lb) + ")", lb == 1)
bar = LA.eval('(function() for _, b in ipairs(ADDON_NS.DJ:Bosses("Stratholme")) do if b.name == "Baron Rivendare" then return b.n .. "/" .. tostring(b.mine) end end end)()')
check("Baron from your own run: 1 kill, your 90 s (" + str(bar) + ")", bar == "1/90")

# (dev3) the loot value in the run's post ("~silver" after the members), and deaths by name in your runs
LA.execute('''
local D, me, now = ADDON_NS.Data, ADDON_NS.pid, ADDON_NS.Now()
D:ApplyEvent("djv1", %r, "Olav-X", "DUNGEON", now - 40000, "Scholomance", 3000, 2, "8|" .. %r .. ",~1250")
local myChar = ADDON_NS.ShortName(ADDON_NS.db.people[me].main or "Me")
table.insert(ADDON_NS.db.runs, { start = now - 60000, dur = 2800, endAt = now - 57200, name = "Scholomance", members = { me }, deaths = 3, value = 87500,
  deathsBy = { [myChar] = 2, Pugguy = 1 }, killed = { ["Ras Frostwhisper"] = 50 } })
ADDON_NS.Ledger:FromOwn(ADDON_NS.db.runs[#ADDON_NS.db.runs])
''' % (other, other))
st = LA.eval('(function() local s = ADDON_NS.DJ:Stats("Scholomance") return tostring(s.loot) .. "/" .. s.lootN .. "/" .. s.deaths end)()')
check("Scholo: average loot of 12g50 and 8g75 = 10g62, your 2 deaths (pug not counted) (" + st + ")", st == "106250/2/2")
mc = LA.eval('(function() local m = ADDON_NS.Extras and ADDON_NS.Extras.RunMembers and ADDON_NS.Extras:RunMembers({ d = "3|" .. ADDON_NS.pid .. ",~500" }) return #m end)()')
check("the value token is no member (" + str(mc) + ")", mc == 1)

# the tab: the picker, then a page
LA.execute('ADDON_NS.Window:Create() ADDON_NS.Window.frame:Show() ADDON_NS.Window:Select("dungeons")'); run(1)
t = 'ADDON_NS.Window.tabs.dungeons'
check("tab built and shown", LA.eval(t + ' and ' + t + ':IsShown()') == True)
LA.execute(t + ':Refresh()')
check("Dungeons section in the bar", LA.eval('(function() for _, s in ipairs(ADDON_NS.Window.SECTIONS) do if s.key == "dungeons" then return true end end return false end)()') == True)
LA.execute(t + ':Open("UpperBlackrockSpire")'); run(1)
check("page open after a click", LA.eval(t + '.RefreshPage ~= nil') == True)
# walking into a dungeon opens its page; "All dungeons" keeps the list
LA.execute(t + ':Open(nil)')
LA.execute('IN_INSTANCE = true; GetInstanceInfo = function() return "Scholomance", "party", 1, "", 5, 0, false, 289 end FIRE("PLAYER_ENTERING_WORLD")'); run(3)
LA.execute(t + ':Refresh()')
here = LA.eval('ADDON_NS.DJ.Here()')
check("Here() = Scholomance (" + str(here) + ")", here == "Scholomance")
errs = list(GA.ERRORS.values()) if hasattr(GA, "ERRORS") else []
check("no errors " + str(errs[:3]), not errs)
print("FAILS:", fails) if fails else print("OK dungeons tab")
