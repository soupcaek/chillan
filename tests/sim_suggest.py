# 1.4.82: Item Tracker / Buy: suggestions from the auction house while you type
exec(open("sim_marketwin.py").read().split("LA.execute('FIRE(" + chr(34) + "AUCTION_HOUSE_SHOW" + chr(34) + ")')")[0])
LA.execute('FIRE("AUCTION_HOUSE_SHOW")'); run(2)
fails = []
def check(label, ok):
    print(("ok  " if ok else "FAIL") + " " + label)
    if not ok: fails.append(label)
LA.execute('''
NAMES = { [4001] = "Deadwood Furbolg Totem", [4002] = "Furbolg Boots", [4003] = "Furbolg Medicine Pouch" }
C_AuctionHouse.GetItemKeyInfo = function(k) return { itemName = NAMES[k.itemID] or ("x" .. k.itemID), quality = 2, isCommodity = false } end
C_AuctionHouse.GetBrowseResults = function()
  return { { itemKey = { itemID = 4001 }, minPrice = 900, totalQuantity = 2 }, { itemKey = { itemID = 4002 }, minPrice = 12000, totalQuantity = 3 },
           { itemKey = { itemID = 4003 }, minPrice = 4500, totalQuantity = 9 } }
end
ADDON_NS.MarketWin:Show(4)
S = ADDON_NS.MarketWin.shopP
E = S.add.edit
E._focus = true
function TYPE(t) E:SetText(t) E:GetScript("OnTextChanged")(E, true) end
''')
LA.execute('BROWSED = nil; TYPE("Fu")'); run(2)
check("2 letters: no search", LA.eval('BROWSED') is None)
LA.execute('TYPE("Furb")'); run(2)
check("typed 'Furb': asked the AH (" + str(LA.eval('BROWSED')) + ")", LA.eval('BROWSED') == "Furb")
LA.execute('FIRE("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")'); run(2)
d = 'S.add.sug'
names = [LA.eval(d + '.rows[%d].name:GetText()' % i) for i in (1, 2, 3)]
print("  rows:", names, "| foot:", LA.eval(d + '.foot:GetText()'))
check("list shown", LA.eval(d + ':IsShown()'))
check("best match first (starts with 'Furb')", "Furbolg Boots" in str(names[0]) and "Deadwood" in str(names[2]))
check("Buy results untouched", LA.eval('#ADDON_NS.AH.results') == 0 or LA.eval('ADDON_NS.AH.searchText') != "Furb")
LA.execute('E:GetScript("OnArrowPressed")(E, "DOWN"); E:GetScript("OnArrowPressed")(E, "DOWN")')
check("↓↓ highlights row 2", LA.eval(d + '.sel') == 2 and LA.eval(d + '.rows[2].hl:IsShown()'))
LA.execute('E:GetScript("OnEnterPressed")(E)'); run(2)
tracked = LA.eval('(function() local o = {} for _, s in ipairs(ADDON_NS.AH.ShopList()) do o[#o+1] = s.id end return table.concat(o, ",") end)()')
check("Enter tracks the highlighted (Furbolg Medicine Pouch 4003): " + str(tracked), "4003" in str(tracked))
check("list closed", not LA.eval(d + ':IsShown()'))
# typing a name with no exact match and pressing Track: the best suggestion
LA.execute('TYPE("Furbolg Bo")'); run(2); LA.execute('FIRE("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")'); run(2)
LA.execute('ADDON_NS.MarketWin:DoShopAdd()'); run(2)
tracked = LA.eval('(function() local o = {} for _, s in ipairs(ADDON_NS.AH.ShopList()) do o[#o+1] = s.id end return table.concat(o, ",") end)()')
check("Track without picking: best match 4002 (" + str(tracked) + ")", "4002" in str(tracked))
# Buy box has suggestions too
check("Buy box has suggestions", LA.eval('ADDON_NS.MarketWin.buyP.box.sug ~= nil'))
print("FAILS:", fails) if fails else print("OK suggest")
assert not fails
