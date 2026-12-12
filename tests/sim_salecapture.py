# 1.4.91: a sale is counted however Chillan learns of it – the "buyer found" message for an auction
# posted and left (Adee's Taran Icebreaker), the auction list, the "Auction successful" mail – and once
exec(open("sim_marketwin.py").read().split("LA.execute('FIRE(\"AUCTION_HOUSE_SHOW\")')")[0])
fails = []
def check(label, ok):
    print(("ok  " if ok else "FAIL") + " " + label)
    if not ok: fails.append(label)
LA.execute(r'''
C_Item.GetItemID = function(loc) return loc.id end
C_Item.GetItemName = function(loc) return loc.name end
local PI = C_AuctionHouse.PostItem
C_AuctionHouse.PostItem = C_AuctionHouse.PostItem or function() return false end
MAIL = {}
local GK = C_AuctionHouse.GetItemKeyInfo
C_AuctionHouse.GetItemKeyInfo = function(k) local r = GK(k) if k.itemID == 19143 then r.itemName = "Taran Icebreaker" end return r end
GetInboxNumItems = function() return #MAIL end
GetInboxInvoiceInfo = function(i) local m = MAIL[i] return "seller", m.name, "Buyer", m.bid, m.bid, 0, 0, 0, 0, 0, m.count end
-- (1.6.6) Forever's mails carry no invoice: the subject and the money (after the cut) tell
GetInboxHeaderInfo = function(i) local m = MAIL[i] return nil, nil, "Auction House", "Auction successful: " .. m.name, math.floor(m.bid * 0.95), 0, m.days end
''')
LA.execute('FIRE("AUCTION_HOUSE_SHOW")'); run(1)
LA.execute('C_AuctionHouse.PostItem({ id = 19143, name = "Taran Icebreaker" }, 2, 1, nil, 5000000)')
LA.execute('C_AuctionHouse.PostItem({ id = 19143, name = "Taran Icebreaker" }, 2, 1, nil, 5000000)')
posted = LA.eval('#(ADDON_NS.db.mkPosted or {})')
check("the post is kept once, not twice for post + confirm (%s)" % posted, posted == 1)
before = LA.eval('ADDON_NS.AH.Stats().w.s')
LA.execute('FIRE("CHAT_MSG_SYSTEM", "A buyer has been found for your auction of Taran Icebreaker.")'); run(0.5)
st = LA.eval('(function() local s = ADDON_NS.AH.Stats() return (s.w.s - %d) .. "|" .. s.sales[1].g .. "|" .. tostring(s.sales[1].n) end)()' % before)
check("the sale counts from its posted price: 500g less the 5%% cut = 475g (%s)" % st, st == "1|4750000|Taran Icebreaker")
# the auction list later shows it sold (its own number): not counted again
LA.execute(r'''
OWNED = { { auctionID = 777, itemKey = { itemID = 19143, itemLevel = 0, itemSuffix = 0 }, quantity = 1, buyoutAmount = 5000000, status = 1, timeLeftSeconds = 0 } }
FIRE("AUCTION_HOUSE_SHOW")
FIRE("OWNED_AUCTIONS_UPDATED")''')
run(1)
n2 = LA.eval('ADDON_NS.AH.Stats().w.s - %d' % before)
check("the auction list's sold auction is the same sale (%s)" % n2, n2 == 1)
# the mail for it: not counted again either
LA.execute('MAIL = { { name = "Taran Icebreaker", bid = 5000000, count = 1, days = 29.9 } } FIRE("MAIL_INBOX_UPDATE")'); run(0.5)
n3 = LA.eval('ADDON_NS.AH.Stats().w.s - %d' % before)
check("its mail is the same sale (%s)" % n3, n3 == 1)
# a mail for a sale Chillan never heard of (sold while offline, posted on another PC): counted
LA.execute('MAIL[2] = { name = "Taran Icebreaker", bid = 4800000, count = 1, days = 29.5 } FIRE("MAIL_INBOX_UPDATE")'); run(0.5)
n4 = LA.eval('ADDON_NS.AH.Stats().w.s - %d' % before)
check("a mail for an unheard sale counts it (%s)" % n4, n4 == 2)
LA.execute('FIRE("MAIL_INBOX_UPDATE")'); run(0.5)
check("the same mailbox read again counts nothing new", LA.eval('ADDON_NS.AH.Stats().w.s - %d' % before) == 2)
errors(A, "salecapture")
print("FAILS:", fails) if fails else print("OK sale capture")
assert not fails
