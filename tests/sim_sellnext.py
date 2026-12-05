# Sell list: Post (and Skip) move on to the item below, not back to the top
exec(open("sim_marketwin.py").read().split("LA.execute('FIRE(\"AUCTION_HOUSE_SHOW\")')")[0])
LA.execute(r'''
BAG = {}
COMMOD, VENDOR, LIST = {}, {}, {}
NAMES = { "Alpha", "Bravo", "Charlie", "Delta", "Echo" }
for i, n in ipairs(NAMES) do
  local id = 9000 + i
  BAG[i] = { itemID = id, stackCount = 10, hyperlink = "|cffffffff|Hitem:" .. id .. "|h[" .. n .. "]|h|r", iconFileID = i, quality = 1 }
  COMMOD[id], VENDOR[id] = true, 1
  LIST[id] = { { unitPrice = 10000 - i * 1000, quantity = 5, numOwnerItems = 0, auctionID = id } }
  ADDON_NS.Market:Set(id, 10000 - i * 1000, time(), "x")
end
C_Container.GetContainerNumSlots = function(bag) return bag == 0 and 5 or 0 end
C_Item.GetItemInfo = function(id) return NAMES[id - 9000], nil, 1, 1, 1, "", "", 20, "", 1, 1 end
function CUR() local c = ADDON_NS.MarketWin.sell.cur return c and c.name end
function POST() ADDON_NS.MarketWin.sell.postBtn:Click() end
function DONE(slot) FIRE("AUCTION_HOUSE_AUCTION_CREATED") end
function BAGGONE(slot) BAG[slot] = nil FIRE("BAG_UPDATE_DELAYED") end
''')
LA.execute('FIRE("AUCTION_HOUSE_SHOW")'); run(2)
for _ in range(6): LA.execute('ANSWER()'); run(1)
order = LA.eval('(function() local o = {} for _, e in ipairs(ADDON_NS.MarketWin.sellQueue) do o[#o+1] = e.name end return table.concat(o, ",") end)()')
print("order:", order)
assert order == "Alpha,Bravo,Charlie,Delta,Echo"
W = 'ADDON_NS.MarketWin'
# pick Bravo (2nd) and post it: next is Charlie, even before the bags show Bravo gone
LA.execute(W + ':SelectSell(' + W + '.sellQueue[2])'); run(1)
LA.execute('POST(); DONE()'); run(1)
print("after posting Bravo:", LA.eval('CUR()'))
assert LA.eval('CUR()') == "Charlie"
LA.execute('BAGGONE(2)'); run(1)
assert LA.eval('CUR()') == "Charlie"
# post Charlie with the bags updating first this time
LA.execute('POST(); BAGGONE(3); DONE()'); run(1)
print("after posting Charlie:", LA.eval('CUR()'))
assert LA.eval('CUR()') == "Delta"
# skip Delta: Echo next (not Alpha)
LA.execute(W + '.sell.skipBtn:Click()'); run(1)
print("after skipping Delta:", LA.eval('CUR()'))
assert LA.eval('CUR()') == "Echo"
# post Echo (the last before the skipped one): Delta, which was skipped to the end
LA.execute('POST(); DONE(); BAGGONE(5)'); run(1)
print("after posting Echo:", LA.eval('CUR()'))
assert LA.eval('CUR()') == "Delta"
# post the last one in the list: back to the top
LA.execute('POST(); DONE(); BAGGONE(4)'); run(1)
print("after posting the last:", LA.eval('CUR()'))
assert LA.eval('CUR()') == "Alpha"
errors(A, "end")
print("OK sell next")
# --- dev2: the next price is asked when you click Post
LA.execute('for i, n in ipairs(NAMES) do local id = 9000 + i BAG[i] = { itemID = id, stackCount = 10, hyperlink = "|cffffffff|Hitem:" .. id .. "|h[" .. n .. "]|h|r", iconFileID = i, quality = 1 } ADDON_NS.AH.cache[id] = nil end FIRE("BAG_UPDATE_DELAYED")'); run(1)
for _ in range(40): run(3)   # (1.4.91) the background price asks time out too
print("busy:", LA.eval('select(1, ADDON_NS.AH.Busy())'), LA.eval('select(2, ADDON_NS.AH.Busy())'))
LA.execute('for i = 1, 5 do ADDON_NS.AH.cache[9000 + i] = nil end')
LA.execute('SENT = {}')
LA.execute(W + ':SelectSell(' + W + '.sellQueue[1])'); run(1)
LA.execute('ANSWER()'); run(1)
print("on:", LA.eval('CUR()'), "| searches so far:", LA.eval('table.concat(SENT, ",")'))
LA.execute('POST()'); run(0.2)
sent = LA.eval('table.concat(SENT, ",")')
print("searches after clicking Post:", sent)
LA.execute('DONE()'); run(0.5)
for _ in range(8): LA.execute('ANSWER()'); run(1)   # (1.4.91) the background prices are asked too
nxt = LA.eval('CUR()')
print("next:", nxt, "| its listing cached:", LA.eval('ADDON_NS.AH.Listing(' + W + '.sell.cur.key) ~= nil'))
assert LA.eval('ADDON_NS.AH.Listing(' + W + '.sell.cur.key) ~= nil')
# --- dev2: typo guard, under a third of the cheapest
before = LA.eval('#POSTS')
cheap = LA.eval('ADDON_NS.MarketWin.TypoRef(' + W + '.sell.cur)')
LA.execute(W + '.sell.userPrice = math.floor(' + str(cheap) + ' / 4); ' + W + ':PaintSellTotals()')
print("why:", LA.eval(W + '.sell.why:GetText()'), "| button:", LA.eval(W + '.sell.postBtn.label:GetText()'))
LA.execute('POST()'); run(0.2)
print("after 1st click:", LA.eval(W + '.sell.postBtn.label:GetText()'), "| posts:", LA.eval('#POSTS') - before)
assert LA.eval('#POSTS') == before and LA.eval(W + '.sell.postBtn.label:GetText()') == "Sure?"
LA.execute('POST()'); run(0.2)
print("after 2nd click: posts", LA.eval('#POSTS') - before)
assert LA.eval('#POSTS') == before + 1
LA.execute('DONE()'); run(1)
# a normal price never asks
LA.execute('ANSWER()'); run(1)
b2 = LA.eval('#POSTS')
LA.execute('POST()'); run(0.2)
assert LA.eval('#POSTS') == b2 + 1, "normal price should post at once"
errors(A, "end2")
print("OK typo guard + next price")
