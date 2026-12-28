# 1.6.18: while an item is picked on Sell, background price searches wait (Post kept saying Busy)
# 1.6.9 item tracker: Check prices goes first and shows progress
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


LA.execute('NOW = 1797000000; FIRE("AUCTION_HOUSE_SHOW")'); run(2)
def ok(c, label):
    print(("ok  " if c else "FAIL") + " " + label)
    assert c, label
LA.execute('ADDON_NS.MarketWin:Create(); ADDON_NS.MarketWin.frame:Show(); ADDON_NS.MarketWin:Show(1)'); run(3)
LA.execute('ADDON_NS.MarketWin.sell.cur = { key = 4234, itemID = 4234, count = 5 } ADDON_NS.MarketWin.TouchSell()')
n0 = LA.eval('#SENT')
LA.execute(r"""for i = 1, 10 do ADDON_NS.AH.Ask({ key = 9000 + i, itemID = 9000 + i, commodity = true }, nil, false, false) end""")
run(6)
ok(LA.eval('#SENT') == n0, "an item picked on Sell: background searches wait (%d sent)" % (LA.eval('#SENT') - n0))
LA.execute('ADDON_NS.AH.Ask({ key = 4234, itemID = 4234, commodity = true }, nil, true, true)'); run(1)
ok(LA.eval('#SENT') == n0 + 1, "what you ask for yourself still goes")
LA.execute('ANSWER()'); run(12)
ok(LA.eval('#SENT') > n0 + 1, "ten seconds after you last touched it, the rest of your bags' prices fill in again (%d)" % (LA.eval('#SENT') - n0))
errs = list(A[1].ERRORS.values())
ok(not errs, "no Lua errors %s" % errs[:3])
print("OK sell busy")
