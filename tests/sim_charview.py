# 1.4.91: the Inventory tab's character view – gear with enchants on the wire, item level per slot and the
# average, compared with yours, missing enchants, set bonuses, and a gang member who doesn't share bags
exec(open("sim_v09.py").read().split("# reaksjon-linje")[0])
LA, GA, nsA = A; LB, GB, nsB = B
run(3)
fails = []
def check(label, ok):
    print(("ok  " if ok else "FAIL") + " " + label)
    if not ok: fails.append(label)
MOCK = r'''
LV = { [16866] = 66, [16867] = 66, [16865] = 66, [18832] = 77, [12640] = 63, [19019] = 80, [11000] = 50 }
EQUIP = {}
GetInventoryItemLink = function(unit, slot) return EQUIP[slot] end
C_Item.GetDetailedItemLevelInfo = function(str) local id = tonumber(tostring(str):match("item:(%d+)")) return id and LV[id] end
C_Item.GetItemInfo = function(str) local id = tonumber(tostring(str):match("(%d+)")) if id and LV[id] then return "Item " .. id, "|Hitem:" .. id .. "|h[x]|h", 4, LV[id] end end
C_Item.GetItemInfoInstant = function(id) return id, nil, nil, (id == 18832 and "INVTYPE_2HWEAPON" or "INVTYPE_HEAD"), nil, (id == 18832 and 2 or 4), 1 end
SETS = { [16866] = true, [16867] = true, [16865] = true }
C_TooltipInfo = { GetHyperlink = function(str)
  local id = tonumber(tostring(str):match("item:(%d+)"))
  if SETS[id] then return { lines = { { leftText = "Item" }, { leftText = "Battlegear of Might (3/8)" }, { leftText = "(3) Set: +20 Block value" }, { leftText = "(5) Set: Rage" }, { leftText = "(8) Set: Threat" } } } end
  return { lines = { { leftText = "Item" } } }
end }
'''
LA.execute(MOCK); LB.execute(MOCK)
LA.execute('UnitLevel = function() return 60 end'); LB.execute('UnitLevel = function() return 60 end')
# A wears: helm (no enchant), chest with enchant, legs, a two-hander with enchant; B wears less
LA.execute('EQUIP = { [1] = "|Hitem:16866:0:0:0:0:0:0:0|h", [5] = "|Hitem:16865:1891:0:0:0:0:0:0|h", [7] = "|Hitem:16867:0|h", [16] = "|Hitem:18832:1900:0:0:0:0:0:0|h", [10] = "|Hitem:12640:0|h" }')
LB.execute('EQUIP = { [1] = "|Hitem:11000:0|h", [5] = "|Hitem:11000:0|h", [16] = "|Hitem:19019:1900|h" }')
mine = LA.eval('(function() local g = ADDON_NS.Gear:Mine() return (g[1] or "-") .. "|" .. (g[5] or "-") .. "|" .. (g[16] or "-") end)()')
check("enchants ride along: 16866 | 16865e1891 | 18832e1900 (%s)" % mine, mine == "16866|16865e1891|18832e1900")
check("the item string keeps the enchant", LA.eval('ADDON_NS.Gear.ItemString("16865e1891")') == "item:16865:1891:::::")
check("a suffix item with an enchant", LA.eval('ADDON_NS.Gear.ItemString("12345.-15e20")') == "item:12345:20:::::-15")
check("an old-style item still reads", LA.eval('ADDON_NS.Gear.ItemString("12345.7")') == "item:12345::::::7")
# A broadcasts; B gets the gear with enchants
aPid = LA.eval('ADDON_NS.pid')
LA.execute('ADDON_NS.Gear:Broadcast()'); run(15)
got = LB.eval('(function() local p = ADDON_NS:GetPerson(%r) return p and p.gear and ((p.gear[5] or "-") .. "|" .. tostring(p.gearEnch)) or "none" end)()' % aPid)
check("B has A's chest with its enchant, and knows A sends enchants (%s)" % got, got == "16865e1891|true")
# A's own snapshot keeps the gear for the alt view
LA.execute('ADDON_NS.Inventory:ScanBags()')
check("the snapshot stores the gear", LA.eval('ADDON_NS.Inventory.store()[ADDON_NS.Comm:MyFull()].gear[16]') == "18832e1900")
# enchantable slots
check("helm wants an enchant at 60, not at 40", LA.eval('ADDON_NS.Gear.Enchantable(1, "16866", 60)') == True and LA.eval('ADDON_NS.Gear.Enchantable(1, "16866", 40)') == False)
check("rings and trinkets never", LA.eval('ADDON_NS.Gear.Enchantable(11, "1", 60)') == False and LA.eval('ADDON_NS.Gear.Enchantable(13, "1", 60)') == False)
# sets
sets = LA.eval('(function() local s = ADDON_NS.Gear.Sets(ADDON_NS.Gear:Mine())[1] return s and (s.name .. "|" .. s.worn .. "/" .. s.total .. "|" .. s.active .. "|" .. tostring(s.nextAt)) or "-" end)()')
check("set: Battlegear of Might 3/8, (3) active, (5) next (%s)" % sets, sets == "Battlegear of Might|3/8|3|5")
# B's picker lists A (gear only, not sharing bags)
chars = LB.eval('(function() local o = {} for _, c in ipairs(ADDON_NS.Inventory.Characters()) do o[#o+1] = (c.own and "own" or (c.shares and "shared" or "gearonly")) end return table.concat(o, ",") end)()')
check("B's picker: own, then A as gear only (%s)" % chars, chars.endswith("gearonly"))
# the views
LA.execute('ADDON_NS.Window:Create() ADDON_NS.Window.frame:Show() ADDON_NS.Window:Select("inventory")'); run(1)
t = 'ADDON_NS.Window.tabs.inventory'
LA.execute(t + ':Refresh()')
s = LA.eval('(function() local g = %s.gearState return tostring(g.you) .. "|" .. g.missing .. "|" .. string.format("%%.1f", g.avg) .. "|" .. g.sets end)()' % t)
# avg: 66+66+66+63 + 77*2 (two-hander) = 415 / 6 = 69.2 ; missing: helm (60), hands, legs at 60 -> head 1, hands 10, legs 7 = 3
check("your view: model, 3 missing enchants (head, hands, legs), avg 69.2 with the two-hander twice, one set (%s)" % s, s == "true|3|69.2|1")
check("your model shows, the crest doesn't", LA.eval(t + '.model:IsShown()') == True and LA.eval(t + '.crest:IsShown()') == False)
check("the panel scrolls: content taller than the sets list", LA.eval(t + '.gearInner:GetHeight()') > 450)
check("shirt and tabard slots exist, not sent on the wire", LA.eval(t + '.gslots[19] ~= nil and ' + t + '.gslots[4] ~= nil') == True)
check("the helm slot shows 66", LA.eval(t + '.gslots[1].lvl:GetText()') == "66")
# B looks at A: compare against B's gear; bags greyed
# (A is 60: B knows it from A's status; the status timing in the mock depends on load order)
LB.execute('(function() local p = ADDON_NS.db.people[%r] for _, c in pairs(p and p.chars or {}) do c.level = 60 end end)()' % aPid)
LB.execute('ADDON_NS.Window:Create() ADDON_NS.Window.frame:Show() ADDON_NS.Window:Select("inventory")'); run(1)
tb = 'ADDON_NS.Window.tabs.inventory'
LB.execute(tb + ':PickPerson(%r)' % aPid)
s = LB.eval('(function() local g = %s.gearState return tostring(g.you) .. "|" .. g.better .. "|" .. g.worse .. "|" .. g.missing end)()' % tb)
# A vs B per slot: head 66>50 up, chest 66>50 up, legs (B none) up, hands (B none) up, main 77<80 down
check("B on A: crest, 4 better, 1 worse, 3 missing enchants (%s)" % s, s == "false|4|1|3")
check("crest shown for a gang member", LB.eval(tb + '.crest:IsShown()') == True and LB.eval(tb + '.model:IsShown()') == False)
check("A's bags are greyed with a note", LB.eval(tb + '.veil:IsShown()') == True and "doesn't share bags" in LB.eval(tb + '.veil.t:GetText()'))
check("the arrow compares against yours: chest better", LB.eval(tb + '.gslots[5].arrow:IsShown()') == True)
vs = LB.eval(tb + '.gVs:GetText()') or ""
check("average vs yours shown (%s)" % vs, "vs your" in vs)
# an old version that doesn't send enchants: no "!" marks
LB.execute('ADDON_NS:GetPerson(%r).gearEnch = nil ' % aPid + tb + ':Refresh()')
check("no enchant marks when their version doesn't send enchants", LB.eval(tb + '.gearState.missing') == 0)
# A starts sharing: the veil goes
LA.execute('ADDON_NS.db.settings.invShare = true')
LB.execute('ADDON_NS.Inventory:Ask(%r, "bags")' % aPid); run(15)
LB.execute(tb + ':Refresh()')
check("once A shares, the bags show (no veil)", LB.eval(tb + '.veil:IsShown()') == False)
errs = list(GA.ERRORS.values()) + list(GB.ERRORS.values()) if hasattr(GA, "ERRORS") else []
check("no errors " + str(errs[:3]), not errs)
print("FAILS:", fails) if fails else print("OK charview")
assert not fails
