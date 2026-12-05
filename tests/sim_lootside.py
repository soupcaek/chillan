# 1.4.84: loot value (higher of vendor/AH, stacks, every item, soulbound = vendor); a new side = a new run
exec(open("sim_v09.py").read().split("# reaksjon-linje")[0])
LA, GA, nsA = A; LB, GB, nsB = B
run(3)
fails = []
def check(label, ok):
    print(("ok  " if ok else "FAIL") + " " + label)
    if not ok: fails.append(label)
LA.execute('''IN_INSTANCE = true; GetInstanceInfo = function() return "Blackrock Spire", "party", 1, "", 5, 0, false, 229 end
GetSubZoneText = function() return "Hall of Binding" end
FIRE("PLAYER_ENTERING_WORLD")'''); run(6)
# loot: vendor 100 each; AH 300 for 500, 10 for 600, 5000 for 999 (soulbound)
LA.execute('''C_Item.GetItemInfo = function(id)
  id = tonumber(tostring(id):match("item:(%d+)") or id)
  return "Item", "|cff1eff00|Hitem:" .. id .. "::|h[Item " .. id .. "]|h|r", 2, 50, 1, "Trade", "x", 20, "", 1, 100, 7, 0, (id == 999) and 1 or 0
end
local M = ADDON_NS.Market
local P = { [500] = { v = 300 }, [600] = { v = 10 }, [999] = { v = 5000 } }
M.Get = function(self, k) return P[k] end
local function loot(id, n) FIRE("CHAT_MSG_LOOT", "You receive loot: |cff1eff00|Hitem:" .. id .. "::|h[Item " .. id .. "]|h|r" .. (n and ("x" .. n) or "") .. ".") end
loot(500, 3) loot(600) loot(999)''')
v = LA.eval('ADDON_NS.Pulse:LootValue(select(2, ADDON_NS.Pulse:Run()), true)')
vs = LA.eval('ADDON_NS.Pulse:LootValue(select(2, ADDON_NS.Pulse:Run()))')
check("tile = vendor only: 5 x 100 = 500 (" + str(vs) + ")", vs == 500)
check("3x AH 300 + vendor beats AH 10 + soulbound at vendor = 1100 (" + str(v) + ")", v == 1100)
LA.execute('for i = 1, 40 do FIRE("CHAT_MSG_LOOT", "You receive loot: |cff1eff00|Hitem:" .. (700 + i) .. "::|h[I]|h|r.") end')
v = LA.eval('ADDON_NS.Pulse:LootValue(select(2, ADDON_NS.Pulse:Run()), true)')
check("43 items: nothing drops out of the value (" + str(v) + ")", v == 1100 + 4000)
check("soulbound: no market price in the tooltip check", LA.eval('ADDON_NS.Market.IsBound(999)') == True and LA.eval('ADDON_NS.Market.IsBound(500)') == False)
# the Mote: not bind-on-pickup by its item data, but its own tooltip says Soulbound
LA.execute('''C_TooltipInfo = C_TooltipInfo or {}
C_TooltipInfo.GetHyperlink = function(l) if tostring(l):find("274964") then return { lines = { { leftText = "Mote of Unstable Magic" }, { leftText = "Soulbound" } } } end return { lines = { { leftText = "x" }, { leftText = "Binds when equipped" } } } end''')
check("Mote is bound by its tooltip", LA.eval('ADDON_NS.Market.IsBound(274964)') == True and LA.eval('ADDON_NS.Market.IsBound(500)') == False)
LA.execute('GameTooltip = GameTooltip or CreateFrame("GameTooltip") ADDON_NS.Pulse:LootTooltip(select(2, ADDON_NS.Pulse:Run()), function(v) return tostring(v) end)')
# UBRS boss, then an LBRS boss: a new run
LA.execute('FIRE("ENCOUNTER_START", 3062, "Pyroguard Emberseer", 1, 5)'); run(10)
LA.execute('FIRE("ENCOUNTER_END", 3062, "Pyroguard Emberseer", 1, 5, 1)'); run(200)
LA.execute('local r = ADDON_NS.Extras:CurrentRun() r.start = ADDON_NS.Now() - 1200 r.firstPull = r.start')   # the mock's clock stands still
start1 = LA.eval('ADDON_NS.Extras:CurrentRun().start')
print("  before:", LA.eval('(function() local r = ADDON_NS.Extras:CurrentRun() local o = {} for k in pairs(r.killed) do o[#o+1] = k end return table.concat(o, ",") .. "|" .. r.bosses .. "|" .. r.start .. "|" .. ADDON_NS.Now() end)()'))
LA.execute('FIRE("PLAYER_REGEN_DISABLED")'); run(10)
LA.execute('FIRE("CHAT_MSG_COMBAT_HOSTILE_DEATH", "Overlord Wyrmthalak dies.") FIRE("PLAYER_REGEN_ENABLED")'); run(4)
r = LA.eval('(function() local r = ADDON_NS.Extras:CurrentRun() local o = {} for k in pairs(r.killed) do o[#o+1] = k end return table.concat(o, ",") .. "|" .. r.bosses end)()')
check("LBRS boss after UBRS starts a new run (" + r + ")", r == "Overlord Wyrmthalak|1")
check("new run start", LA.eval('ADDON_NS.Extras:CurrentRun().start') != start1)
check("the UBRS run was saved", LA.eval('(function() local r = ADDON_NS.db.runs return r and r[#r] and r[#r].killed["Pyroguard Emberseer"] ~= nil end)()') == True)
# the feed: one poster, UBRS bosses then LBRS bosses within 4 h = two lines; a repeat boss = a new line
seg = LA.eval('''(function()
  local it = {
    { kind = "BOSS", pid = "p1", a = "Blackrock Spire", b = "Pyroguard Emberseer", t = 1000 },
    { kind = "BOSS", pid = "p1", a = "Blackrock Spire", b = "Gyth", t = 2000 },
    { kind = "BOSS", pid = "p1", a = "Blackrock Spire", b = "Highlord Omokk", t = 9000 },
    { kind = "BOSS", pid = "p1", a = "Blackrock Spire", b = "Overlord Wyrmthalak", t = 9500 },
    { kind = "BOSS", pid = "p1", a = "Blackrock Spire", b = "Highlord Omokk", t = 12000 },
  }
  local base = tostring((ADDON_NS.Bosses.Split("Blackrock Spire")))
  local s = ADDON_NS.FeedRunSegments(it, nil, ADDON_NS.Bosses.Key and base or base)
  local o = {} for _, g in ipairs(s) do o[#o+1] = #g end
  table.sort(o) return table.concat(o, ",")
end)()''')
check("feed: UBRS 2 | LBRS 2 | repeat Omokk 1 (" + str(seg) + ")", seg == "1,2,2")
errs = list(GA.ERRORS.values()) if hasattr(GA, "ERRORS") else []
check("no errors " + str(errs[:2]), not errs)
print("FAILS:", fails) if fails else print("OK loot + side")
assert not fails
