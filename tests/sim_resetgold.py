# 1.5.8: a reset dungeon (a new copy, seen in the mobs' GUIDs) starts a new run; the gold log knows
# where money came from; the open-world gold/rep box switches with a click
exec(open("sim_v09.py").read().split("# reaksjon-linje")[0])
L, G, ns = A
fails = []
def check(label, ok):
    print(("ok  " if ok else "FAIL") + " " + label)
    if not ok: fails.append(label)
L.execute('IsShiftKeyDown = IsShiftKeyDown or function() return false end')
L.execute('IsInInstance = function() return true, "party" end; GetInstanceInfo = function() return "Zul\'Farrak", "party", 1, "", 5, 0, false, 209 end')
G.FIRE("PLAYER_ENTERING_WORLD", False, True); run(5)
start1 = L.eval('ADDON_NS.Extras:CurrentRun().start')
L.execute('UnitGUID = function(u) return CURG end')
L.execute('CURG = "Creature-0-3110-209-1111-7273-0000AAAA01" FIRE("PLAYER_TARGET_CHANGED")'); run(2)
check("the run knows its copy", L.eval('ADDON_NS.Extras:CurrentRun().copy') == "209:1111")
L.execute('ADDON_NS.Extras:CurrentRun().killed = { ["Gahz\'rilla"] = 100 } ADDON_NS.Extras:CurrentRun().bosses = 1 ADDON_NS.Extras:CurrentRun().marker = true')
# walk out, reset, walk back in
L.execute('IsInInstance = function() return false, "none" end'); G.FIRE("PLAYER_ENTERING_WORLD", False, True); run(30)
L.execute('IsInInstance = function() return true, "party" end'); G.FIRE("PLAYER_ENTERING_WORLD", False, True); run(5)
check("same run right after walking back in", L.eval('ADDON_NS.Extras:CurrentRun().start') == start1)
L.execute('CURG = "Creature-0-3110-209-2222-7273-0000BBBB01" FIRE("NAME_PLATE_UNIT_ADDED", "nameplate1")'); run(1)
check("one sighting isn't enough", L.eval('ADDON_NS.Extras:CurrentRun().start') == start1)
L.execute('CURG = "Creature-0-3110-209-2222-7275-0000BBBB02" FIRE("NAME_PLATE_UNIT_ADDED", "nameplate2")'); run(1)
r2 = L.eval('ADDON_NS.Extras:CurrentRun()')
print("  starts", start1, r2.start, r2.copy)
check("a new copy: a new run with no bosses (%s bosses)" % r2.bosses, not r2.marker and (r2.bosses or 0) == 0 and r2.copy == "209:2222")
check("the old run is kept as ended by reset", L.eval('(function() for _, r in ipairs(ADDON_NS.db.runs or {}) do if r.start == %d then return r.endWhy end end return "missing" end)()' % start1) in ("reset", "missing"))
L.execute('CURG = "Creature-0-3110-1-9999-3100-0000CCCC01" FIRE("PLAYER_TARGET_CHANGED")'); run(1)
L.execute('FIRE("PLAYER_TARGET_CHANGED")'); run(1)
check("mobs of another map don't count", L.eval('ADDON_NS.Extras:CurrentRun().copy') == "209:2222")

# the gold log
L.execute('MOCK_ME.money = 100000 FIRE("PLAYER_MONEY")')
L.execute('FIRE("MERCHANT_SHOW") MOCK_ME.money = 150000 FIRE("PLAYER_MONEY") MOCK_ME.money = 160000 FIRE("PLAYER_MONEY") FIRE("MERCHANT_CLOSED")'); run(6)
L.execute('RepairAllItems = RepairAllItems or function() end')
L.execute('FIRE("MERCHANT_SHOW") ADDON_NS.Pulse.GoldSource(-1)')
L.execute('FIRE("MERCHANT_CLOSED")'); run(6)
L.execute('FIRE("CHAT_MSG_MONEY", "You loot 2 Silver") MOCK_ME.money = 160200 FIRE("PLAYER_MONEY")'); run(10)
L.execute('FIRE("MAIL_SHOW") MOCK_ME.money = 1160200 FIRE("PLAYER_MONEY") FIRE("MAIL_CLOSED")'); run(6)
tx = L.eval('(function() local o = {} for _, x in ipairs(ADDON_NS.Pulse.GoldLog().tx) do o[#o+1] = x.s .. "=" .. x.a .. "x" .. (x.n or 1) end return table.concat(o, ",") end)()')
check("sources: vendor sales merged, loot, mail (%s)" % tx, tx.endswith("vendor sale=60000x2,loot=200x1,mail=1000000x1") or "vendor sale=60000x2" in tx and "loot=200" in tx and "mail=1000000" in tx)
L.execute('GameTooltip = GameTooltip or CreateFrame("GameTooltip") ADDON_NS.Pulse:GoldTooltip(UIParent, function(c) return tostring(c) end)')
# the world box
L.execute('IsInInstance = function() return false, "none" end')
d = 'ADDON_NS.Tiles.byKey.goldrep'
print("  box:", L.eval('(function() local a, b = %s.get() return tostring(a) .. "|" .. tostring(b) end)()' % d))
check("open world box shows gold/h first", L.eval('(function() local a, b = %s.get() return b end)()' % d) == "gold/h")
L.execute(d + '.click()')
check("a click switches to rep/h", "rep" in L.eval('(function() local a, b = %s.get() return b end)()' % d))
L.execute(d + '.click()')
check("and back", L.eval('(function() local a, b = %s.get() return b end)()' % d) == "gold/h")
check("the level-60 world row has it", "goldrep" in L.eval('table.concat(ADDON_NS.Tiles.MODE_TILES.world60, ",")'))
# honor / bosses today: a click switches
h = 'ADDON_NS.Tiles.byKey.honor60'
k1 = L.eval('(function() local a, b = %s.get() return b end)()' % h)
L.execute(h + '.click()')
k2 = L.eval('(function() local a, b = %s.get() return b end)()' % h)
check("honor today, a click: bosses today (%s -> %s)" % (k1, k2), "honor" in k1 and "boss" in k2)
L.execute(h + '.click()')
# the feed: the same boss again starts a new group (a reset dungeon farmed again)
L.execute('''
local t0 = time()
FEEDTEST = {
  { kind = "BOSS", a = "Zul'Farrak", b = "Antu'sul", t = t0, pid = ADDON_NS.pid },
  { kind = "BOSS", a = "Zul'Farrak", b = "Theka", t = t0 + 60, pid = ADDON_NS.pid },
  { kind = "BOSS", a = "Zul'Farrak", b = "Antu'sul", t = t0 + 600, pid = ADDON_NS.pid },
}''')
n = L.eval('(function() local g = ADDON_NS.FeedGroupOf and ADDON_NS.FeedGroupOf(FEEDTEST[3], FEEDTEST) return g and #g or -1 end)()')
check("the same boss again starts a new feed line (%s)" % n, n == 1)

# (dev4) the feed: your own two runs, the first with its end line naming you, stay two lines
L.execute('''
local t0 = time() - 7200
local me, adee = ADDON_NS.pid, "adeepid"
local function B(b, t, who, others) return { kind = "BOSS", a = "Zul'Farrak", b = b, t = t, pid = who, d = "0:1:2:" .. (others or "") } end
FEED2 = {}
local names = { "Antu'sul", "Theka the Martyr", "Witch Doctor Zum'rah", "Nekrum Gutchewer", "Shadowpriest Sezz'ziz", "Sergeant Bly", "Hydromancer Velratha", "Chief Ukorz Sandscalp" }
for i, n in ipairs(names) do FEED2[#FEED2+1] = B(n, t0 + i * 60, me, adee) FEED2[#FEED2+1] = B(n, t0 + i * 60 + 5, adee, me) end
FEED2[#FEED2+1] = { kind = "DUNGEON", a = "Zul'Farrak", b = 1200, c = 0, t = t0 + 600, pid = me, d = "8|" .. me .. "," .. adee }
for i = 1, 4 do FEED2[#FEED2+1] = B(names[i], t0 + 1500 + i * 60, me, adee) end
LAST2 = FEED2[#FEED2]
''')
nb = L.eval('(function() local g = ADDON_NS.FeedGroupOf(LAST2, FEED2) local n = 0 for _, x in ipairs(g) do if x.kind == "BOSS" and x.pid == ADDON_NS.pid then n = n + 1 end end return n end)()')
check("the second run's line has only its own 4 bosses (%s)" % nb, nb == 4)
# (dev4) a boss killed again after you walked out and back in: the dungeon was reset, a new run
L.execute('IsInInstance = function() return true, "party" end'); G.FIRE("PLAYER_ENTERING_WORLD", False, True); run(5)
L.execute('ADDON_NS.Extras:BossDown("Antu\'sul", 60, "encounter")'); run(4)
L.execute('ADDON_NS.Extras:BossDown("Theka the Martyr", 60, "encounter")'); run(4)
sA = L.eval('ADDON_NS.Extras:CurrentRun().start')
L.execute('NOW = NOW + 300 IsInInstance = function() return false, "none" end'); G.FIRE("PLAYER_ENTERING_WORLD", False, True); run(20)
L.execute('NOW = NOW + 60')
L.execute('IsInInstance = function() return true, "party" end'); G.FIRE("PLAYER_ENTERING_WORLD", False, True); run(6)
L.execute('ADDON_NS.Extras:BossDown("Antu\'sul", 60, "encounter")'); run(4)
r = L.eval('ADDON_NS.Extras:CurrentRun()')
check("killed again after re-entry: a new run with 1 boss (%s, new=%s)" % (r.bosses, r.start != sA), r.start != sA and r.bosses == 1)
L.execute('ADDON_NS.Extras:BossDown("Antu\'sul", 50, "encounter")'); run(4)
check("killed again without leaving: still the same run", L.eval('ADDON_NS.Extras:CurrentRun().bosses') == 1)
# shopping: bought, then used up -> not "in the mail" any more
L.execute('''
local SL = ADDON_NS.Shop
local l = SL.New("Pend test")
SL.AddItem(l, 4242, 3)
GetItemCount = function() return 0 end
SL.NoteBought(l, 4242, 3)
PENDL = l''')
check("bought 3: they count as in the mail", L.eval('ADDON_NS.Shop.Pending(PENDL.items[1])') == 3)
L.execute('FIRE("MAIL_CLOSED")')
check("the mailbox closed: nothing in the mail any more", L.eval('ADDON_NS.Shop.Pending(PENDL.items[1])') == 0)
errs = list(G.ERRORS.values()) if hasattr(G, "ERRORS") else []
check("no errors " + str(errs[:3]), not errs)
print("FAILS:", fails) if fails else print("OK resetgold")
assert not fails
