# 1.4.91: Market shopping lists – named lists, a recipe's mats × crafts, need/have/buy, the price
# guard, and buying one click per step (quote, then pay)
exec(open("sim_marketwin.py").read().split("LA.execute('FIRE(\"AUCTION_HOUSE_SHOW\")')")[0])
fails = []
def check(label, ok):
    print(("ok  " if ok else "FAIL") + " " + label)
    if not ok: fails.append(label)
LA.execute(r'''
BAG = { { itemID = 7001, stackCount = 3, hyperlink = "|cffffffff|Hitem:7001|h[Thorium Bar]|h|r", iconFileID = 1, quality = 1 } }
COMMOD, VENDOR, LIST = { [7001] = true, [7002] = true, [7003] = true }, { [7001] = 1, [7002] = 1, [7003] = 1 }, {}
LIST[7001] = { { unitPrice = 12000, quantity = 30, numOwnerItems = 0, auctionID = 1 } }                    -- 1g20 each
LIST[7002] = { { unitPrice = 40000, quantity = 2, numOwnerItems = 0, auctionID = 2 }, { unitPrice = 45000, quantity = 10, numOwnerItems = 0, auctionID = 3 } }
LIST[7003] = { { unitPrice = 900000, quantity = 5, numOwnerItems = 0, auctionID = 4 } }                    -- 90g: silly
ADDON_NS.Market:Set(7001, 12000, time(), "x") ADDON_NS.Market:Set(7002, 41000, time(), "x") ADDON_NS.Market:Set(7003, 200000, time(), "x")
C_Container.GetContainerNumSlots = function(bag) return bag == 0 and 1 or 0 end
NAMES = { [7001] = "Thorium Bar", [7002] = "Arcanite Bar", [7003] = "Blue Sapphire", [7100] = "Lionheart Helm" }
C_Item.GetItemInfo = function(id) return NAMES[id], nil, 1, 1, 1, "", "", 20, "", 1, 1 end
C_TradeSkillUI = C_TradeSkillUI or {}
C_TradeSkillUI.GetRecipeSchematic = function(rid) if rid == 555 then return { name = "Lionheart Helm", outputItemID = 7100,
  reagentSlotSchematics = { { required = true, quantityRequired = 10, reagents = { { itemID = 7001 } } },
    { required = true, quantityRequired = 3, reagents = { { itemID = 7002 } } },
    { required = true, quantityRequired = 1, reagents = { { itemID = 7003 } } },
    { required = false, quantityRequired = 1, reagents = { { itemID = 9999 } } } } } end end
''')
LA.execute('FIRE("AUCTION_HOUSE_SHOW")'); run(2)
for _ in range(6): LA.execute('ANSWER()'); run(1)
# a gang member knows the recipe
other = LA.eval('(function() for pid in pairs(ADDON_NS.db.people) do if pid ~= ADDON_NS.pid then return pid end end end)()')
LA.execute('local p = ADDON_NS.db.people[%r] p.recipes = { Blacksmithing = { 555 } }' % other)
hits = LA.eval('(function() local h = ADDON_NS.Shop.FindRecipes("lionh") return #h .. "|" .. (h[1] and h[1].name or "-") end)()')
check("find the gang's recipe by part of its name (%s)" % hits, hits == "1|Lionheart Helm")
LA.execute('ADDON_NS.SHOPL = ADDON_NS.Shop.AddRecipe(555, 1, %r)' % other)
n = LA.eval('#ADDON_NS.SHOPL.items')
check("its 3 required mats on a list of its own (optional one left out) (%s)" % n, n == 3)
# prices: ask and answer
LA.execute('ADDON_NS.Shop.Check(ADDON_NS.SHOPL)'); run(1)
for _ in range(12): LA.execute('ANSWER()'); run(3)
print('  busy/sent', LA.eval('select(2, ADDON_NS.AH.Busy())'), LA.eval('table.concat(SENT, ",")'))
rows = LA.eval('''(function() local o = {} for _, r in ipairs(ADDON_NS.Shop.Rows(ADDON_NS.SHOPL)) do o[#o+1] = r.id .. ":" .. r.need .. "/" .. r.have .. "/" .. r.buy .. "/" .. r.state .. "/" .. tostring(r.cost) end return table.concat(o, " ") end)()''')
print("  rows:", rows)
check("Thorium: need 10, have 3 (bags), buy 7 at 1g20 = 8g40", "7001:10/3/7/priced/84000" in rows)
check("Arcanite: 3 = 2 at 4g + 1 at 4g50 = 12g50", "7002:3/0/3/priced/125000" in rows)
check("Blue Sapphire at 4.5x its usual price: skipped by the guard", "7003:1/0/1/guard" in rows)
t = LA.eval('(function() local t = ADDON_NS.Shop.Totals(ADDON_NS.SHOPL) return t.buy .. "|" .. t.n .. "|" .. t.saved end)()')
check("to buy 20g90 (guard left out), 2 rows, your 3 bars save 3g60 (%s)" % t, t == "209000|2|36000")
# two crafts
LA.execute('ADDON_NS.Shop.SetCrafts(ADDON_NS.SHOPL, 2)')
r2 = LA.eval('(function() local r = ADDON_NS.Shop.Rows(ADDON_NS.SHOPL)[1] return r.need .. "/" .. r.buy end)()')
check("2 crafts: Thorium need 20, buy 17 (%s)" % r2, r2 == "20/17")
LA.execute('ADDON_NS.Shop.SetCrafts(ADDON_NS.SHOPL, 1)')
# leave Thorium out: Buy selected goes to Arcanite; Buy all to Thorium
LA.execute('ADDON_NS.Shop.Toggle(ADDON_NS.SHOPL, 7001)')
check("Buy selected skips the left-out row", LA.eval('ADDON_NS.Shop.Next(ADDON_NS.SHOPL, true).id') == 7002)
check("Buy all still takes it", LA.eval('ADDON_NS.Shop.Next(ADDON_NS.SHOPL, false).id') == 7001)
# one click: the price; the next click: pay
LA.execute('QUOTE, CONFIRMED = nil, nil')
s1 = LA.eval('(ADDON_NS.Shop.Step(ADDON_NS.SHOPL, true))')
check("first click asks the price for 3 Arcanite (%s)" % s1, s1 == "quote" and LA.eval('QUOTE and QUOTE[1] == 7002 and QUOTE[2] == 3'))
check("nothing paid yet", LA.eval('CONFIRMED == nil'))
LA.execute('FIRE("COMMODITY_PRICE_UPDATED", 41666, 125000)'); run(0.5)
s2 = LA.eval('(ADDON_NS.Shop.Step(ADDON_NS.SHOPL, true))')
check("second click pays (%s)" % s2, s2 == "confirm" and LA.eval('CONFIRMED and CONFIRMED[1] == 7002'))
LA.execute('FIRE("COMMODITY_PURCHASE_SUCCEEDED")'); run(1)
# (1.5.4) bought auctions come by mail: the 3 Arcanite count as yours, the next click goes on to Thorium
r = LA.eval('(function() for _, r in ipairs(ADDON_NS.Shop.Rows(ADDON_NS.SHOPL)) do if r.id == 7002 then return r.state .. "|" .. r.mail .. "|" .. r.buy end end end)()')
check("Arcanite bought, still in the mail: have, 3 in the mail, nothing to buy (%s)" % r, r == "have|3|0")
LA.execute('ADDON_NS.Shop.Toggle(ADDON_NS.SHOPL, 7001)')
nxt = LA.eval('(function() local r = ADDON_NS.Shop.Next(ADDON_NS.SHOPL, false) return r and r.id end)()')
check("the next click buys Thorium, not Arcanite again (%s)" % nxt, nxt == 7001)
# a plain list with an item added by hand
# (1.6.13) Buy again: the list starts over, what you have doesn't count; Count my bags undoes it
LA.execute('ADDON_NS.Shop.BuyAgain(ADDON_NS.SHOPL)')
ra = LA.eval('''(function() local o = {} for _, r in ipairs(ADDON_NS.Shop.Rows(ADDON_NS.SHOPL)) do o[#o+1] = r.id .. ":" .. r.have .. "/" .. r.buy end return table.concat(o, " ") end)()''')
print("  after Buy again:", ra)
check("Buy again: Thorium counts 0 of your 3, Arcanite's mail forgotten (%s)" % ra, ra.startswith("7001:0/10 7002:0/3"))
LA.execute('ADDON_NS.Shop.CountBags(ADDON_NS.SHOPL)')
rb = LA.eval('(function() local r = ADDON_NS.Shop.Rows(ADDON_NS.SHOPL)[1] return r.have .. "/" .. r.buy end)()')
check("Count my bags: back to counting your 3 (%s)" % rb, rb == "3/7")
LA.execute('local l = ADDON_NS.Shop.New("Flask farm") ADDON_NS.Shop.AddItem(l, 7002, 4) ADDON_NS.FLASK = l')
check("named lists: 2", LA.eval('#ADDON_NS.Shop.Lists()') == 2)
check("a plain list counts no crafts", LA.eval('ADDON_NS.Shop.Rows(ADDON_NS.FLASK)[1].need') == 4)
# (1.4.91) every recipe in the game from Naowh's Professions Data, enchants too
LA.execute(r'''
NaowhForever = { RecipeData = { [333] = { recipes = { { spell = 20034 } } }, [164] = { recipes = { { spell = 16728, item = 7100 } } } },
  Professions = { RecipeReagents = { [20034] = { 14344, 4, 12811, 2 }, [16728] = { 7001, 10, 7002, 3 } } } }
SPELLS = { [20034] = "Enchant Weapon - Crusader", [16728] = "Lionheart Helm" }
C_Spell = C_Spell or {}
C_Spell.GetSpellName = function(id) return SPELLS[id] end
NAMES[14344], NAMES[12811] = "Large Brilliant Shard", "Righteous Orb"
''')
h = LA.eval('(function() local h = ADDON_NS.Shop.FindRecipes("crusader") return #h .. "|" .. (h[1] and (h[1].name .. "|" .. h[1].prof) or "-") end)()')
check("type 'crusader': Enchant Weapon - Crusader, Enchanting, nobody needs to know it (%s)" % h, h == "1|Enchant Weapon - Crusader|Enchanting")
h2 = LA.eval('(function() local h = ADDON_NS.Shop.FindRecipes("helm lion") return h[1] and h[1].rid end)()')
check("words in any order: 'helm lion' finds Lionheart Helm", h2 == 16728)
LA.execute('ADDON_NS.CRUS = ADDON_NS.Shop.AddRecipe(20034, 1)')
c = LA.eval('(function() local l = ADDON_NS.CRUS local o = {} for _, it in ipairs(l.items) do o[#o+1] = it.id .. "x" .. it.n end return l.name .. "|" .. table.concat(o, ",") end)()')
check("Crusader list: 4 Large Brilliant Shard + 2 Righteous Orb (%s)" % c, c == "Enchant Weapon - Crusader|14344x4,12811x2")
# the tab draws
LA.execute('ADDON_NS.MarketWin:Show(3)'); run(1)
check("Shopping is tab 3 and draws", LA.eval('ADDON_NS.MarketWin.shopL ~= nil and ADDON_NS.MarketWin.pages[3]:IsShown()') == True)
LA.execute('ADDON_NS.Shop.SetCur(1) ADDON_NS.MarketWin:DrawShopping()')
lbl = LA.eval('ADDON_NS.MarketWin.shopL.buySel.label:GetText()')
check("Buy selected button counts the checked rows (%s)" % lbl, lbl.startswith("Buy selected"))
# (1.5.4) categories and order
LA.execute('ADDON_NS.CRUS2 = ADDON_NS.Shop.AddRecipe(20034, 1)')
g = LA.eval('(function() local o = {} for _, g in ipairs(ADDON_NS.Shop.Groups()) do local n = {} for _, e in ipairs(g.lists) do n[#n+1] = e.list.name end o[#o+1] = g.name .. "=" .. table.concat(n, "+") end return table.concat(o, " | ") end)()')
print("  groups:", g)
check("the enchant goes under Enchants, plain lists under Other, Other last (%s)" % g, "Enchants=Enchant Weapon - Crusader" in g and g.split(" | ")[-1].startswith("Other="))
names = lambda: LA.eval('(function() local o = {} for _, l in ipairs(ADDON_NS.Shop.Lists()) do o[#o+1] = l.name end return table.concat(o, ",") end)()')
before = names()
cur = LA.eval('ADDON_NS.Shop.Cur().name')
LA.execute('ADDON_NS.Shop.MoveList(#ADDON_NS.Shop.Lists(), 1, "Other")')
after = names()
check("drag the last list to the top (%s -> %s)" % (before, after), after.split(",")[0] == before.split(",")[-1])
check("the open list stays open after a move", LA.eval('ADDON_NS.Shop.Cur().name') == cur)
LA.execute('ADDON_NS.Shop.NewCat("Flasks") ADDON_NS.Shop.MoveList(1, nil, "Flasks")')
check("a category of your own, a list moved into it", LA.eval('ADDON_NS.Shop.CatOf(ADDON_NS.Shop.Lists()[#ADDON_NS.Shop.Lists()])') == "Flasks" or "Flasks" in LA.eval('(function() local o = {} for _, l in ipairs(ADDON_NS.Shop.Lists()) do o[#o+1] = ADDON_NS.Shop.CatOf(l) end return table.concat(o, ",") end)()'))
LA.execute('ADDON_NS.Shop.RenameCat("Flasks", "Flasks and pots")')
check("renaming a category moves its lists along", "Flasks and pots" in LA.eval('(function() local o = {} for _, g in ipairs(ADDON_NS.Shop.Groups()) do if #g.lists > 0 then o[#o+1] = g.name end end return table.concat(o, ",") end)()'))
LA.execute('ADDON_NS.Shop.DeleteCat("Flasks and pots")')
check("deleting a category sends its lists to Other", "Flasks and pots" not in LA.eval('(function() local o = {} for _, g in ipairs(ADDON_NS.Shop.Groups()) do o[#o+1] = g.name end return table.concat(o, ",") end)()'))
LA.execute('ADDON_NS.Shop.ToggleCat("Enchants")')
check("a category folds", LA.eval('(function() for _, g in ipairs(ADDON_NS.Shop.Groups()) do if g.name == "Enchants" then return g.closed end end end)()') == True)
LA.execute('ADDON_NS.Shop.ToggleCat("Enchants")')
# (1.5.2) amounts: typed with the name, or set on the row
for txt, want in [("20 enchanted leather", "20|enchanted leather"), ("20x enchanted leather", "20|enchanted leather"),
                  ("enchanted leather x20", "20|enchanted leather"), ("enchanted leather x 4", "4|enchanted leather"),
                  ("Mooncloth", "1|Mooncloth"), ("3 x Thorium Bar", "3|Thorium Bar")]:
    got = LA.eval('(function() local n, r = ADDON_NS.Shop.SplitQty(%r) return n .. "|" .. r end)()' % txt)
    check("'%s' -> %s (%s)" % (txt, want, got), got == want)
LA.execute('ADDON_NS.Shop.SetCur(ADDON_NS.Shop.Index and 1 or 1) local l = ADDON_NS.FLASK ADDON_NS.Shop.SetNeed(l, 7002, 20)')
check("Need set by hand on an item list", LA.eval('ADDON_NS.Shop.Row(ADDON_NS.FLASK, ADDON_NS.FLASK.items[1]).need') == 20)
LA.execute('local l = ADDON_NS.CRUS ADDON_NS.Shop.SetNeed(l, 14344, 7)')
check("on a recipe list it overrides the recipe", LA.eval('ADDON_NS.Shop.Row(ADDON_NS.CRUS, ADDON_NS.CRUS.items[1]).need') == 7)
LA.execute('ADDON_NS.Shop.SetCrafts(ADDON_NS.CRUS, 2)')
check("until the crafts change: back to 4 x 2", LA.eval('ADDON_NS.Shop.Row(ADDON_NS.CRUS, ADDON_NS.CRUS.items[1]).need') == 8)
# typing "5 thorium bar" in the box adds 5
LA.execute('ADDON_NS.MarketWin.ResolveItem = function(t) if t:lower() == "thorium bar" then return 7001 end end')
cnt = 'ADDON_NS.Shop.Cur() and (function() for _, it in ipairs(ADDON_NS.Shop.Cur().items) do if it.id == 7001 then return it.n end end return 0 end)() or 0'
before = LA.eval(cnt)
LA.execute('local S = ADDON_NS.MarketWin.shopL S.item:SetText("5 thorium bar") ADDON_NS.MarketWin:ShopAddItem()')
got = -before + LA.eval('(function() local l = ADDON_NS.Shop.Cur() for _, it in ipairs(l.items) do if it.id == 7001 then return it.n end end return 0 end)()')
check("'5 thorium bar' adds 5 (%s)" % got, got == 5)
LA.execute('ADDON_NS.MarketWin:DrawShopping()')
check("the Need cell is there to click", LA.eval('(function() for _, r in ipairs(ADDON_NS.MarketWin.shopL.rows.rows or {}) do if r.needCell and r.needCell:IsShown() then return true end end return false end)()') == True)
LA.execute('ADDON_NS.MarketWin:Show(5)'); run(1)
check("Item Tracker moved to tab 5", LA.eval('ADDON_NS.MarketWin.pages[5]:IsShown()') == True)
# (1.6.17) combining: two lists sharing a mat make one live list; bags count once; take out / undo
LA.execute(r"""
local SL = ADDON_NS.Shop
local a = SL.New("Gloves") SL.AddItem(a, 7001, 8) SL.AddItem(a, 7003, 2)
local b = SL.New("Chest") SL.AddItem(b, 7001, 5)
local ia, ib
for i, l in ipairs(SL.Lists()) do if l == a then ia = i end if l == b then ib = i end end
COMBO = SL.Combine(ia, ib)
""")
rows = LA.eval('(function() local o = {} for _, r in ipairs(ADDON_NS.Shop.Rows(COMBO)) do o[#o+1] = r.id .. ":" .. r.need .. "/" .. r.have .. "/" .. r.buy end return table.concat(o, " ") end)()')
print("  combined:", rows, "| name:", LA.eval('COMBO.name'))
check("combined: thorium 8+5=13 needed, your 3 counted once, 10 to buy (%s)" % rows, rows.startswith("7001:13/3/10") and "7003:2/0/2" in rows)
parts = LA.eval('(function() local o = {} for _, p in ipairs(COMBO.items[1].parts) do o[#o+1] = p.name .. "=" .. p.n end return table.concat(o, ",") end)()')
check("hover breakdown: what each list needs (%s)" % parts, parts == "Gloves=8,Chest=5")
LA.execute('for _, l in ipairs(ADDON_NS.Shop.Lists()) do if l.name == "Gloves" then l.items[1].n = 10 end end')
rows = LA.eval('ADDON_NS.Shop.Rows(COMBO)[1].need')
check("live: change a list, the combined one follows (%s)" % rows, rows == 15)
LA.execute('local SL = ADDON_NS.Shop local f for i, l in ipairs(SL.Lists()) do if l.name == "Flask farm" then f = i end end local c for i, l in ipairs(SL.Lists()) do if l == COMBO then c = i end end SL.Combine(f, c)')
check("a third list dropped on it joins (%s lists)" % LA.eval('#ADDON_NS.Shop.Members(COMBO)'), LA.eval('#ADDON_NS.Shop.Members(COMBO)') == 3)
LA.execute('ADDON_NS.MarketWin:DrawShopping()')
LA.execute('local SL = ADDON_NS.Shop for _, m in ipairs(SL.Members(COMBO)) do if m.name == "Flask farm" then SL.TakeOut(COMBO, m.uid) end end')
check("take one out", LA.eval('#ADDON_NS.Shop.Members(COMBO)') == 2)
n0 = LA.eval('#ADDON_NS.Shop.Lists()')
LA.execute('local SL = ADDON_NS.Shop for _, m in ipairs(SL.Members(COMBO)) do if m.name == "Chest" then SL.TakeOut(COMBO, m.uid) end end')
check("one list left: the combination is gone, the lists stay", LA.eval('#ADDON_NS.Shop.Lists()') == n0 - 1 and LA.eval('(function() for _, l in ipairs(ADDON_NS.Shop.Lists()) do if l.name == "Gloves" then return true end end end)()'))
errors(A, "shop")
print("FAILS:", fails) if fails else print("OK shopping lists")
assert not fails
