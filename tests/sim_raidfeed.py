# 1.6.15: two raids of the gang in Hyjal Summit at the same time stay two lines; Hyjal's encounter names
exec(open("sim_v09.py").read().split("# reaksjon-linje")[0])
LA, GA, nsA = A
run(3)
fails = []
def check(label, ok):
    print(("ok  " if ok else "FAIL") + " " + label)
    if not ok: fails.append(label)
# last night, as it came in: Olav's raid and Zvimbii/Adee/Kenny's raid (names as pids)
rows = [
 (0, "olav", "Bandalar, Summit Guardian", "0:1:1:"), (4, "olav", "Bandalar", "0:1:1:"),
 (34, "adee", "Bandalar, Summit Guardian", "0:1:3:kenny,zvim,#777"), (35, "kenny", "Bandalar, Summit Guardian", "0:1:3:adee,zvim,#777"),
 (364, "olav", "Old Gloomlurker", "2:1:1:#555"),
 (574, "adee", "Ancient of Decay", "0:1:3:kenny,zvim,#777"),
 (795, "olav", "Gharalis the Abyssal", "0:1:1:#555"),
 (813, "adee", "Time-Lost Battalion", "1:1:3:kenny,zvim,#777"),
 (1175, "olav", "Kathris the Haunted", "0:1:1:#555"),
 (1360, "adee", "Sylvestris and Stormwraith", "0:1:3:kenny,zvim,#777"),
 (1880, "adee", "Old Gloomlurker", "0:1:3:kenny,zvim,#777"),
 (1957, "olav", "Ancient of Decay", "0:1:1:#555"),
 (2289, "adee", "Gharalis the Abyssal", "0:1:3:kenny,zvim,#777"),
 (3939, "adee", "Priestess of the Eclipse", "0:1:3:kenny,zvim,#777"),
 (5409, "adee", "The Restoration of Ala'ro", "2:3:3:kenny,zvim,#777"),
]
LA.execute('ITEMS = {}')
for dt, pid, boss, d in rows:
    LA.execute('ITEMS[#ITEMS+1] = { kind = "BOSS", pid = "%s", a = "Hyjal Summit", b = "%s", c = 100, d = "%s", t = 1797000000 + %d }' % (pid, boss.replace("'", "\\'"), d, dt))
def line_of(idx):
    return LA.eval('''(function() local it = ITEMS[%d] local g = ADDON_NS.FeedGroupOf(it, ITEMS)
      local pids = {} for _, x in ipairs(g) do pids[x.pid] = true end local o = {} for p in pairs(pids) do o[#o+1] = p end table.sort(o)
      local killed = {} for _, x in ipairs(g) do killed[x.b] = true end
      local n, total = ADDON_NS.Bosses:Count("Hyjal Summit", killed)
      return table.concat(o, ",") .. " " .. n .. "/" .. tostring(total) end)()''' % idx)
last_adee = len(rows)
last_olav = max(i + 1 for i, r in enumerate(rows) if r[1] == "olav")
a, o = line_of(last_adee), line_of(last_olav)
print("  Zvimbii's raid:", a, "| Olav's raid:", o)
check("Zvimbii/Adee/Kenny's raid is its own line, 8 of 13 (%s)" % a, a == "adee,kenny 8/13")
check("Olav's raid is its own line, 5 of 13 (%s)" % o, o == "olav 5/13")
# the same raid on an older Chillan (no lockout, no names): still joined by the same boss in 90 s
LA.execute('ITEMS = { { kind = "BOSS", pid = "p1", a = "Hyjal Summit", b = "Bandalar", c = 1, d = "0:1:1:", t = 100 }, { kind = "BOSS", pid = "p2", a = "Hyjal Summit", b = "Bandalar", c = 1, d = "0:1:1:", t = 130 } }')
j = LA.eval('#ADDON_NS.FeedGroupOf(ITEMS[2], ITEMS)')
check("no names and no lockout on either side: the 90 s rule still joins (%s)" % j, j == 2)
LA.execute('ITEMS[2].d = "0:1:2:p9"')
j = LA.eval('#ADDON_NS.FeedGroupOf(ITEMS[2], ITEMS)')
check("one side names its group and the other isn't in it: two lines (%s)" % j, j == 1)
errs = list(GA.ERRORS.values()) if hasattr(GA, "ERRORS") else []
check("no errors " + str(errs[:2]), not errs)
print("FAILS:", fails) if fails else print("OK raid feed")
assert not fails
