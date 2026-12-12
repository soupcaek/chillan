# 1.6.6 market: sales from four sources, buys, flips, backfill, gang tab v2
# 1.4.57 Market window: sell queue + pricing, post, listings, buy (quote + confirm), my auctions +
# undercut + cancel, sales stats, shopping list, gang stats shared between two clients
exec(open("sim_v09.py").read().split("# reaksjon-linje")[0])
LA, GA, nsA = A; LB, GB, nsB = B
run(3)
def errors(c, label):
    errs = list(c[1].ERRORS.values())
    if errs: print("ERRORS", label, errs[:5])
    c[1].ERRORS = c[0].table_from([])
errors(A, "A-start"); errors(B, "B-start")
LA.execute(r'''
Enum.ItemCommodityStatus = { Unknown = 0, Item = 1, Commodity = 2 }
Enum.AuctionHouseSortOrder = { Price = 0, Name = 1, Level = 2, Bid = 3, Buyout = 4 }
Enum.AuctionStatus = { Active = 0, Sold = 1 }
ItemLocation = { CreateEmpty = function() return { SetBagAndSlot = function(self, b, s) self.b, self.s = b, s end } end,
  CreateFromBagAndSlot = function(_, b, s) return { b = b, s = s } end }
-- bags: 40 Heavy Leather (commodity), 20 Mithril Ore (commodity), a green (item), linen bandages (vendor wins)
BAG = { [1] = { itemID = 4234, stackCount = 40, hyperlink = "|cffffffff|Hitem:4234|h[Heavy Leather]|h|r", iconFileID = 1, quality = 1 },
        [2] = { itemID = 3858, stackCount = 20, hyperlink = "|cffffffff|Hitem:3858|h[Mithril Ore]|h|r", iconFileID = 2, quality = 1 },
        [3] = { itemID = 6000, stackCount = 1, hyperlink = "|cff1eff00|Hitem:6000|h[Glimmering Mail Gauntlets]|h|r", iconFileID = 3, quality = 2 },
        [4] = { itemID = 1251, stackCount = 10, hyperlink = "|cffffffff|Hitem:1251|h[Linen Bandage]|h|r", iconFileID = 4, quality = 1 } }
COMMOD = { [4234] = true, [3858] = true, [1251] = true }
VENDOR = { [4234] = 375, [3858] = 500, [6000] = 2000, [1251] = 100 }
C_Container = { GetContainerNumSlots = function(bag) return bag == 0 and 4 or 0 end,
  GetContainerItemInfo = function(bag, slot) if bag == 0 then return BAG[slot] end end }
C_Item = C_Item or {}
C_Item.GetItemInfo = function(id) local n = ({ [4234] = "Heavy Leather", [3858] = "Mithril Ore", [6000] = "Glimmering Mail Gauntlets", [1251] = "Linen Bandage" })[id]
  return n, nil, 1, 1, 1, "", "", COMMOD[id] and 20 or 1, "", 1, VENDOR[id] or 0 end
C_Item.IsEquippableItem = function(id) return id == 6000 end
C_Item.GetItemCount = function(id) local n = 0 for _, b in pairs(BAG) do if b.itemID == id then n = n + b.stackCount end end return n end
-- the auction house
LIST = { [4234] = { { unitPrice = 3600, quantity = 120, numOwnerItems = 0, auctionID = 11 }, { unitPrice = 3700, quantity = 20, numOwnerItems = 20, auctionID = 12 } },
         [3858] = {}, [1251] = { { unitPrice = 102, quantity = 50, numOwnerItems = 0, auctionID = 13 } } }
ITEMS = { [6000] = { { buyoutAmount = 30000, quantity = 1, auctionID = 21, containsOwnerItem = false } } }
SENT, POSTS, BIDS, CANCELS = {}, {}, {}, {}
C_AuctionHouse = {
  PostCommodity = function(loc, d, q, p) table.insert(POSTS, { "c", loc.b, loc.s, d, q, p }) return false end,
  PostItem = function(loc, d, q, bid, p) table.insert(POSTS, { "i", loc.b, loc.s, d, q, p }) return false end,
  SendSearchQuery = function(key) table.insert(SENT, key.itemID) end,
  SendSellSearchQuery = function(key) table.insert(SENT, key.itemID) end,
  MakeItemKey = function(id) return { itemID = id, itemLevel = 0, itemSuffix = 0 } end,
  GetItemKeyFromItem = function(loc) return { itemID = BAG[loc.s].itemID, itemLevel = 20, itemSuffix = 0 } end,
  IsSellItemValid = function() return true end,
  GetItemCommodityStatus = function(loc) return COMMOD[BAG[loc.s].itemID] and 2 or 1 end,
  IsThrottledMessageSystemReady = function() return true end,
  SupportsCopperValues = function() return true end,
  GetNumCommoditySearchResults = function(id) return #(LIST[id] or {}) end,
  GetCommoditySearchResultInfo = function(id, i) return LIST[id][i] end,
  GetNumItemSearchResults = function(k) return #(ITEMS[k.itemID] or {}) end,
  GetItemSearchResultInfo = function(k, i) return ITEMS[k.itemID][i] end,
  CalculateCommodityDeposit = function(id, d, q) return 15 * q * d end,
  CalculateItemDeposit = function() return 500 end,
  StartCommoditiesPurchase = function(id, q) QUOTE = { id, q } end,
  ConfirmCommoditiesPurchase = function(id, q) CONFIRMED = { id, q } end,
  CancelCommoditiesPurchase = function() end,
  PlaceBid = function(id, p) table.insert(BIDS, { id, p }) end,
  QueryOwnedAuctions = function() OWNED_ASKED = true end,
  GetNumOwnedAuctions = function() return #OWNED end,
  GetOwnedAuctionInfo = function(i) return OWNED[i] end,
  GetItemKeyInfo = function(k) return { itemName = "x" .. k.itemID, quality = 1, isCommodity = COMMOD[k.itemID] or false } end,
  CanCancelAuction = function() return true end,
  CancelAuction = function(id) table.insert(CANCELS, id) end,
  SendBrowseQuery = function(q) BROWSED = q.searchString end,
  GetBrowseResults = function() return { { itemKey = { itemID = 4234, itemLevel = 0, itemSuffix = 0 }, minPrice = 3600, totalQuantity = 140 } } end,
}
OWNED = {}
-- the gang's price for mithril (nothing listed)
ADDON_NS.Market:Set(3858, 6500, time(), "x")
ADDON_NS.Market:Set(4234, 3800, time(), "x")
function ANSWER() -- the auction house answers the last search
  local id = SENT[#SENT]
  if COMMOD[id] then FIRE("COMMODITY_SEARCH_RESULTS_UPDATED", id) else FIRE("ITEM_SEARCH_RESULTS_UPDATED", { itemID = id, itemLevel = 20, itemSuffix = 0 }) end
end
''')

import re
LA.execute(r"""
C_Item.GetItemID = function(loc) return BAG[loc.s] and BAG[loc.s].itemID end
C_Item.GetItemName = function(loc) local id = BAG[loc.s] and BAG[loc.s].itemID return id and (C_Item.GetItemInfo(id)) end
local gi = C_Item.GetItemInfo
C_Item.GetItemInfo = function(id) if id == 940 then return "Robes of Insight", nil, 4, 1, 1, "", "", 1, "", 1, 1000 end
  if id == 941 then return "Staff of Jordan", nil, 3, 1, 1, "", "", 1, "", 1, 1000 end
  if id == 942 then return "Lucky Charm", nil, 2, 1, 1, "", "", 1, "", 1, 1000 end
  return gi(id) end
BAG[5] = { itemID = 940, stackCount = 1, hyperlink = "|cnIQ4:|Hitem:940|h[Robes of Insight]|h|r", iconFileID = 5, quality = 4 }
BAG[6] = { itemID = 941, stackCount = 1, hyperlink = "|cnIQ3:|Hitem:941|h[Staff of Jordan]|h|r", iconFileID = 6, quality = 3 }
BAG[7] = { itemID = 942, stackCount = 1, hyperlink = "|cnIQ2:|Hitem:942|h[Lucky Charm]|h|r", iconFileID = 7, quality = 2 }
MAIL = {}
GetInboxNumItems = function() return #MAIL end
GetInboxHeaderInfo = function(i) local m = MAIL[i] return nil, nil, "Auction House", m.subject, m.money, 0, m.days, false end
""")
LA.execute('NOW = 1797000000; FIRE("AUCTION_HOUSE_SHOW")'); run(2)
def w(): return LA.eval('ADDON_NS.AH.Stats().w')
def ok(c, label):
    print(("ok  " if c else "FAIL") + " " + label)
    assert c, label
strip = lambda t: re.sub(r"\|c[0-9a-fA-F]{8}|\|r", "", t or "")

# 1. Robes posted in the game's own window, then the "buyer found" message with Forever's colour code
LA.execute('C_AuctionHouse.PostItem({ b = 0, s = 5 }, 3, 1, nil, 339999)')
ok(LA.eval('ADDON_NS.db.mkPosted[1].name') == "Robes of Insight" and LA.eval('ADDON_NS.db.mkPosted[1].dur') == 3 and LA.eval('ADDON_NS.db.mkPosted[1].who') is not None, "post remembered with duration and character")
g0 = w().g
LA.execute('FIRE("CHAT_MSG_SYSTEM", "A buyer has been found for your auction of |cnIQ4:|Hitem:940::::::::60:::::|h[Robes of Insight]|h|r.")')
ok(w().g - g0 == 322999 and w().s == 1, "sale from the message with |cnIQ4: counted (%d)" % (w().g - g0))

# 2. its mail: the same sale; a mail read twice: once
LA.execute('MAIL[1] = { subject = "Auction successful: Robes of Insight", money = 323999, days = 29.9 }; FIRE("MAIL_INBOX_UPDATE"); FIRE("MAIL_INBOX_UPDATE")')
ok(w().s == 1, "mail for a counted sale isn't counted again")
LA.execute('MAIL[2] = { subject = "Auction successful: Heavy Leather (20)", money = 70000, days = 29.5 }; FIRE("MAIL_INBOX_UPDATE"); NOW = NOW + 4000; MAIL[2].days = 29.5 - 4000/86400; FIRE("MAIL_INBOX_UPDATE")')
ok(w().s == 2 and LA.eval('ADDON_NS.AH.Stats().sales[1].g') == 70000 and LA.eval('ADDON_NS.AH.Stats().sales[1].q') == 20, "mail-only sale counted once, at its money, x20")

# 3. backfill: gone from the list before its time = sold; cancelled and expired = not
LA.execute('C_AuctionHouse.PostItem({ b = 0, s = 6 }, 2, 1, nil, 150000)')
LA.execute('NOW = NOW + 30; C_AuctionHouse.PostItem({ b = 0, s = 7 }, 2, 1, nil, 20000)')
LA.execute('NOW = NOW + 30; C_AuctionHouse.PostItem({ b = 0, s = 5 }, 1, 1, nil, 400000)')
LA.execute(r"""OWNED = { { auctionID = 501, itemKey = { itemID = 942, itemLevel = 0, itemSuffix = 0 }, quantity = 1, buyoutAmount = 20000, status = 0, timeLeftSeconds = 80000 },
  { auctionID = 502, itemKey = { itemID = 940, itemLevel = 0, itemSuffix = 0 }, quantity = 1, buyoutAmount = 400000, status = 0, timeLeftSeconds = 40000 },
  { auctionID = 503, itemKey = { itemID = 941, itemLevel = 0, itemSuffix = 0 }, quantity = 1, buyoutAmount = 150000, status = 0, timeLeftSeconds = 80000 } }
FIRE("OWNED_AUCTIONS_UPDATED")""")
ok(w().s == 2, "nothing counted while everything is still up")
LA.execute('C_AuctionHouse.CancelAuction(501)')
LA.execute('FIRE("CHAT_MSG_SYSTEM", "Your auction of |cnIQ4:|Hitem:940|h[Robes of Insight]|h|r has expired.")')
LA.execute('NOW = NOW + 600; OWNED = {}; FIRE("OWNED_AUCTIONS_UPDATED")')
print("   posted:", LA.eval('(function() local o = {} for _, x in ipairs(ADDON_NS.db.mkPosted) do o[#o+1] = x.name .. "=" .. tostring(x.sold) .. "/" .. tostring(x.gone) end return table.concat(o, ", ") end)()'))
ok(w().s == 3 and LA.eval('ADDON_NS.AH.Stats().sales[1].n') == "Staff of Jordan", "vanished Staff counted, cancelled charm and expired robes not")
LA.execute('FIRE("OWNED_AUCTIONS_UPDATED")')
ok(w().s == 3, "backfill doesn't count twice")
LA.execute('MAIL[3] = { subject = "Auction successful: Staff of Jordan", money = 147500, days = 29.99 }; FIRE("MAIL_INBOX_UPDATE")')
ok(w().s == 3, "mail after backfill is the same sale")

# 4. buys: a commodity with Chillan's buttons, an item with the game's PlaceBid
b0 = w().b
LA.execute('ADDON_NS.AH.Quote(4234, 4234, 10, 3600, nil); FIRE("COMMODITY_PRICE_UPDATED", 3600, 36000); ADDON_NS.AH.Confirm(); FIRE("COMMODITY_PURCHASE_SUCCEEDED")')
ok(w().b - b0 == 36000, "commodity buy counted (%d)" % (w().b - b0))
LA.execute('C_AuctionHouse.GetAuctionInfoByID = function(id) if id == 21 then return { itemKey = { itemID = 6000, itemLevel = 20, itemSuffix = 0 } } end end')
LA.execute('C_AuctionHouse.PlaceBid(21, 30000); FIRE("AUCTION_HOUSE_PURCHASE_COMPLETED", 21)')
ok(w().b - b0 == 66000 and LA.eval('ADDON_NS.AH.Stats().buys[1].g') == 30000, "item bought in the game's window counted")
ok(LA.eval('ADDON_NS.AH.Stats().buys[1].id') == 6000, "the item buy knows its item")
print("   item buy id:", LA.eval('ADDON_NS.AH.Stats().buys[1].id'), LA.eval('ADDON_NS.AH.Stats().buys[1].n'))
LA.execute('C_AuctionHouse.StartCommoditiesPurchase(3858, 5); FIRE("COMMODITY_PRICE_UPDATED", 6000, 30000); FIRE("COMMODITY_PURCHASE_FAILED")')
ok(w().b - b0 == 66000, "a failed buy isn't counted")

# 5. a flip: the 10 Heavy Leather sold for 50s each
LA.execute(r"""OWNED = { { auctionID = 601, itemKey = { itemID = 4234, itemLevel = 0, itemSuffix = 0 }, quantity = 10, buyoutAmount = 5000, status = 1, timeLeftSeconds = 3000 } }
ADDON_NS.AH.Stats().unit = { [4234] = { p = 5000 } }
FIRE("OWNED_AUCTIONS_UPDATED")""")
x = LA.eval('ADDON_NS.AH.Stats().sales[1]')
ok(x.id == 4234 and x.c == 36000 and x.g == 47500, "flip knows its cost (g %s, c %s)" % (x.g, x.c))
card = LA.eval('ADDON_NS.MarketWin:MyCard(1)')
ok(card.bought == 66000 and card.profit == w().g - 66000 and card.flip.p == 11500, "your week card: profit, bought, best flip")

# 6. B sees profit, buying and the flip
LB.execute('NOW = %d' % LA.eval('NOW')); LA.execute('ADDON_NS.AH.Share()'); run(10)
mk = LB.eval('(function() for pid, p in pairs(ADDON_NS.db.people) do if p.mk and p.mk.hasB then return p.mk end end end)()')
ok(mk is not None and mk.w.b == 66000 and mk.w.g == w().g, "B got A's spending")
cs = [mk.tops[k].c for k in range(1, len(mk.tops) + 1)]
print("   B tops:", [mk.tops[k].g for k in range(1, len(mk.tops) + 1)], "costs:", cs)
ok(36000 in cs, "B knows which top sale was a flip")
LB.execute('ADDON_NS.MarketWin:Create(); ADDON_NS.MarketWin.frame:Show(); ADDON_NS.MarketWin:Show(6)')
b1 = strip(LB.eval('ADDON_NS.MarketWin.gangP.boards[1].rows[1].v:GetText()')); x1 = strip(LB.eval('ADDON_NS.MarketWin.gangP.boards[1].rows[1].x:GetText()'))
b2 = LB.eval('ADDON_NS.MarketWin.gangP.boards[2].rows[1].v:IsShown()')
print("   B profit board:", b1, x1, "| buyers board shown:", b2, "| sales rows:", LB.eval('#ADDON_NS.MarketWin.gangP.sales.data'))
ok(b1.startswith("+") and "of" in x1 and b2, "profit board shows +profit and turnover, buyers board filled")
for r in (1, 2, 3):
    LA.execute('ADDON_NS.MarketWin:Create(); ADDON_NS.MarketWin:Show(6); ADDON_NS.MarketWin.gangP.range = %d; ADDON_NS.MarketWin:DrawGang()' % r)
    print("   A range %d card:" % r, strip(LA.eval('ADDON_NS.MarketWin.gangP.card.big:GetText()')), "|", strip(LA.eval('ADDON_NS.MarketWin.gangP.card.kv[5].v:GetText()')), "| sales", LA.eval('#ADDON_NS.MarketWin.gangP.sales.data'))
LA.execute('ADDON_NS.MarketWin.gangP.range = 1; ADDON_NS.MarketWin:DrawGang()')
row = LA.eval('ADDON_NS.MarketWin.gangP.sales.data[1]')
ok(row is not None, "sales list filled")

# 7. an old friend's message (16 fields) still reads, no spending known
LB.execute('ADDON_NS.db.people["oldpal01"] = { name = "Old" }')
LB.execute('ADDON_NS.Comm.handlers = ADDON_NS.Comm.handlers')
msg = LA.eval('ADDON_NS.AH.BuildShare()')
print("   share length:", len(msg))
errs = list(A[1].ERRORS.values()) + list(B[1].ERRORS.values())
ok(not errs, "no Lua errors %s" % errs[:3])
