# 1.4.91: the Inventory tab – your bags and bank slot by slot, favourites, search across characters,
# filters, and a gang member's bags only when they share (asked when you open theirs)
exec(open("sim_v09.py").read().split("# reaksjon-linje")[0])
LA, GA, nsA = A; LB, GB, nsB = B
run(3)
fails = []
def check(label, ok):
    print(("ok  " if ok else "FAIL") + " " + label)
    if not ok: fails.append(label)
MOCK = r'''
BAGS = { [0] = { n = 16, [1] = { itemID = 13468, stackCount = 6, quality = 2 }, [2] = { itemID = 19019, stackCount = 1, quality = 5, hyperlink = "|cffff8000|Hitem:19019|h[Thunderfury]|h|r" } },
  [1] = { n = 18, [4] = { itemID = 13446, stackCount = 20, quality = 1 } }, [-1] = { n = 24, [1] = { itemID = 13468, stackCount = 2, quality = 2 } } }
C_Container = C_Container or {}
C_Container.GetContainerNumSlots = function(bag) return BAGS[bag] and BAGS[bag].n or 0 end
C_Container.GetContainerItemInfo = function(bag, slot) return BAGS[bag] and BAGS[bag][slot] end
C_Container.GetBagName = function(bag) return bag == 1 and "Mooncloth Bag" or nil end
INFO = { [13468] = { "Black Lotus", 7 }, [19019] = { "Thunderfury", 2 }, [13446] = { "Major Healing Potion", 0 } }
C_Item.GetItemInfoInstant = function(id) local x = INFO[id] return id, nil, nil, nil, nil, x and x[2] or 15 end
C_Item.GetItemInfo = function(id) local x = INFO[id] if x then return x[1], "|Hitem:" .. id .. "|h[" .. x[1] .. "]|h", id == 19019 and 5 or 2 end end
'''
LA.execute(MOCK); LB.execute(MOCK)
LA.execute('ADDON_NS.Inventory:ScanBags()')
me = LA.eval('ADDON_NS.Comm:MyFull()')
r = LA.eval('(function() local r = ADDON_NS.Inventory.store()[ADDON_NS.Comm:MyFull()] return #r.bags .. "|" .. r.bags[1].name .. "|" .. r.bags[1].n .. "|" .. r.bags[1].s[1].c .. "|" .. tostring(r.bags[1].s[2].l ~= nil) .. "|" .. r.bags[2].name end)()')
check("bags slot by slot: Backpack 16, 6 Black Lotus, Thunderfury keeps its link, Mooncloth Bag (%s)" % r, r == "2|Backpack|16|6|true|Mooncloth Bag")
check("no bank until it's opened", LA.eval('ADDON_NS.Inventory.store()[ADDON_NS.Comm:MyFull()].bank == nil'))
LA.execute('FIRE("BANKFRAME_OPENED")'); run(3); LA.execute('FIRE("BANKFRAME_CLOSED")')
check("the bank after opening it: 24 slots", LA.eval('ADDON_NS.Inventory.store()[ADDON_NS.Comm:MyFull()].bank[1].n') == 24)
# an alt seen earlier
LA.execute('ADDON_NS.Inventory.store()["Soup-Realm"] = { class = "HUNTER", level = 60, at = 1, bags = { { name = "Backpack", n = 16, s = { [3] = { i = 13468, c = 2, q = 2 } } } } }')
ev = LA.eval('(function() local e = ADDON_NS.Inventory.Everywhere()[13468] local o = {} for _, p in ipairs(e) do o[#o+1] = p.label .. ":" .. p.bags .. "/" .. p.bank end table.sort(o) return table.concat(o, " ") end)()')
myShort = me.replace("-", " ")
check("Black Lotus on all characters: you 6 in bags + 2 in bank, Soup 2 (%s)" % ev, ev == "%s:6/2 Soup Realm:2/0" % myShort if myShort < "Soup" else ev == "Soup Realm:2/0 %s:6/2" % myShort)
check("filters: Thunderfury is Gear, the potion Consumables, Lotus Trade goods",
      LA.eval('ADDON_NS.Inventory.Group({ i = 19019, q = 5 })') == "Gear" and LA.eval('ADDON_NS.Inventory.Group({ i = 13446, q = 1 })') == "Consumables" and LA.eval('ADDON_NS.Inventory.Group({ i = 13468, q = 2 })') == "Trade goods")
LA.execute('ADDON_NS.Inventory.ToggleFav(13468)')
check("a favourite", LA.eval('ADDON_NS.Inventory.IsFav(13468)') == True)
# the wire format round trip
rt = LA.eval('(function() local I = ADDON_NS.Inventory local b = I.Decode(I.Encode(I.store()[ADDON_NS.Comm:MyFull()].bags)) return #b .. "|" .. b[1].n .. "|" .. b[1].s[1].i .. "x" .. b[1].s[1].c .. "|" .. b[2].s[4].c end)()')
check("encode / decode keeps every slot (%s)" % rt, rt == "2|16|13468x6|20")
# B asks A: nothing while A doesn't share
aPid = LA.eval('ADDON_NS.pid')
LB.execute('ADDON_NS.Inventory:Ask(%r, "bags")' % aPid); run(10)
check("A doesn't share yet: B gets nothing", LB.eval('ADDON_NS.Inventory.Get("g:%s") == nil' % aPid))
check("A's PC says sharing is off", LB.eval('ADDON_NS.db.invGang and ADDON_NS.db.invGang[%r] and ADDON_NS.db.invGang[%r].offAt ~= nil' % (aPid, aPid)) == True)
LA.execute('ADDON_NS.db.settings.invShare = true')
LB.execute('ADDON_NS.Inventory:Ask(%r, "bags") ADDON_NS.Inventory:Ask(%r, "bank")' % (aPid, aPid)); run(15)
got = LB.eval('(function() local r = ADDON_NS.Inventory.Get("g:%s") if not r or not r.bags then return "-" end return #r.bags .. "|" .. r.bags[1].s[1].c .. "|" .. (r.bank and r.bank[1].n or 0) end)()' % aPid)
check("A shares: B gets A's bags and bank (%s)" % got, got == "2|6|24")
chars = LB.eval('(function() local o = {} for _, c in ipairs(ADDON_NS.Inventory.Characters()) do o[#o+1] = (c.own and "own" or "gang") end return table.concat(o, ",") end)()')
check("B's picker: its own character, then A shared (%s)" % chars, chars.endswith("gang"))
# (1.5.1) alts: B asks for A's list of characters, then Soup's bags by name
LB.execute('ADDON_NS.Inventory:Ask(%r, "index")' % aPid); run(10)
idx = LB.eval('(function() local o = {} for _, c in ipairs(ADDON_NS.Inventory.CharsOf(%r)) do o[#o+1] = c.label .. ":" .. tostring(c.level) end table.sort(o) return table.concat(o, ",") end)()' % aPid)
check("B knows A's characters by name, Soup 60 among them (%s)" % idx, "Soup Realm:60" in idx)
LB.execute('ADDON_NS.Inventory:Ask(%r, "bags", "Soup-Realm") ADDON_NS.Inventory:Ask(%r, "gear", "%s")' % (aPid, aPid, me)); run(15)
soup = LB.eval('(function() local r = ADDON_NS.Inventory.Get("g:%s:Soup-Realm") return r and r.bags and (r.bags[1].s[3].i .. "x" .. r.bags[1].s[3].c) or "-" end)()' % aPid)
check("Soup's bags come over on their own, kept apart from A's main (%s)" % soup, soup == "13468x2")
mainBags = LB.eval('(function() local r = ADDON_NS.Inventory.Get("g:%s:%s") return r and r.bags and #r.bags or 0 end)()' % (aPid, me))
check("A's main still has its own bags (%s)" % mainBags, mainBags == 2)
# a 1.5.0 record (flat) moves to the character they were on
LB.execute('ADDON_NS.db.invGang["zzz"] = { bags = { { name = "Backpack", n = 16, s = {} } }, at = 5 } ADDON_NS.db.people["zzz"] = { main = "Old-Realm", chars = {} }')
check("an old flat record moves under its character", LB.eval('ADDON_NS.Inventory.Get("g:zzz:Old-Realm") ~= nil and ADDON_NS.db.invGang["zzz"].bags == nil') == True)
LB.execute('ADDON_NS.db.invGang["zzz"] = nil ADDON_NS.db.people["zzz"] = nil')
# the tab draws in both views, with a search
LA.execute('ADDON_NS.Window:Create() ADDON_NS.Window.frame:Show() ADDON_NS.Window:Select("inventory")'); run(1)
t = 'ADDON_NS.Window.tabs.inventory'
check("tab built", LA.eval(t + ' ~= nil and ' + t + ':IsShown()') == True)
LA.execute(t + ':Refresh()')
LA.execute(t + '.st.view = 2 ' + t + ':Refresh()')
LA.execute(t + '.st.kind = 2 ' + t + ':Refresh()')
LA.execute(t + '.st.filter = 2 ' + t + '.st.view = 1 ' + t + ':Refresh()')
LA.execute(t + '.search:SetText("lotus") ' + t + ':Refresh()')
LB.execute('ADDON_NS.Window:Create() ADDON_NS.Window.frame:Show() ADDON_NS.Window:Select("inventory") ADDON_NS.Window.tabs.inventory:PickPerson(%r)' % aPid)
check("all views draw (grid, list, bank, filter, search, a shared character)", True)
tb = 'ADDON_NS.Window.tabs.inventory'
chips = LB.eval('(function() local o = {} for _, b in ipairs(%s.charChips) do if b:IsShown() then o[#o+1] = b.key end end return table.concat(o, ",") end)()' % tb)
check("a chip per character of A, Soup among them (%s)" % chips, "Soup-Realm" in chips)
LB.execute('(function() for _, b in ipairs(%s.charChips) do if b.key and b.key:find("Soup") then b:Click() end end end)()' % tb)
check("clicking Soup's chip shows Soup", "Soup-Realm" in LB.eval(tb + '.st.key'))
# (1.5.1) removing a deleted alt, and bringing it back
LB.execute('ADDON_NS.Inventory.Remove("g:%s:Soup-Realm")' % aPid)
gone = LB.eval('(function() for _, c in ipairs(ADDON_NS.Inventory.CharsOf(%r)) do if c.char == "Soup-Realm" then return false end end return true end)()' % aPid)
check("a removed character is gone from the chips", gone == True)
check("the menu can bring it back", LB.eval('ADDON_NS.Inventory.HiddenCount(%r)' % aPid) == 1)
LB.execute('ADDON_NS.Inventory.Unhide(%r)' % aPid)
check("names shown in full: Soup Realm", LB.eval('ADDON_NS.Inventory.Pretty("Soup-Realm")') == "Soup Realm")
LA.execute('ADDON_NS.Inventory.Remove("c:Soup-Realm")')
check("your own removed alt goes from your store", LA.eval('ADDON_NS.Inventory.store()["Soup-Realm"] == nil'))
check("asking goes by the best route", LB.eval('ADDON_NS.RouteTo(ADDON_NS:GetPerson(%r)) ~= nil' % aPid))
check("no restart warning in a dev build", LA.eval('ADDON_NS.NeedsRestart()') == False)
LA.execute('ADDON_NS.BUILT, OLDV = "1.5.1", ADDON_NS.VERSION ADDON_NS.VERSION = "1.4.90"')
check("files newer than the .toc: restart needed", LA.eval('ADDON_NS.NeedsRestart()') == True)
LA.execute('ADDON_NS.BUILT, ADDON_NS.VERSION = "@project-version@", OLDV')
errs = list(GA.ERRORS.values()) + list(GB.ERRORS.values()) if hasattr(GA, "ERRORS") else []
check("no errors " + str(errs[:3]), not errs)
print("FAILS:", fails) if fails else print("OK inventory")
assert not fails
