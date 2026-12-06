-- Chillan? – (1.4.91) shopping lists for the Market window's Shopping tab.
-- Named lists ("Lionheart Helm", "Flask farm"). A recipe adds all its mats × how many you craft (from
-- your own recipes or a gang member's shared ones); any item can be added on its own. Each row: what
-- you need, what you have (bags + bank), what's left to buy, today's cheapest price and the cost.
-- A listing far above its usual price is skipped (the price guard). Buying goes one click per step,
-- as the game wants: an item stack is "click for the price, click to pay", an item is one click each.
local ADDON, ns = ...
local AH = ns.AH
local SL = {}
ns.Shop = SL

SL.GUARD = 2.5          -- a price over 2.5 × its usual (gang market) price is skipped

local function db()
  local d = AH.DB()
  d.lists = d.lists or {}
  d.listCur = d.listCur or 1
  return d
end
SL.db = db

function SL.Lists() return db().lists end
function SL.Cur()
  local d = db()
  if d.listCur > #d.lists then d.listCur = math.max(1, #d.lists) end
  return d.lists[d.listCur], d.listCur
end
function SL.SetCur(i) db().listCur = i end

function SL.New(name)
  local d = db()
  name = tostring(name or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if name == "" then name = "List " .. (#d.lists + 1) end
  table.insert(d.lists, { name = name, crafts = 1, items = {} })
  d.listCur = #d.lists
  return d.lists[#d.lists]
end
function SL.Delete(i)
  local d = db()
  table.remove(d.lists, i)
  if d.listCur > #d.lists then d.listCur = math.max(1, #d.lists) end
end
function SL.Rename(i, name)
  local l = db().lists[i]
  if l and name and name ~= "" then l.name = name end
end

-- an item on a list: n per craft (lists without a recipe count crafts as 1)
function SL.AddItem(list, id, n)
  list = list or SL.Cur() or SL.New()
  id = tonumber(id) or id
  if not id then return nil end
  n = math.max(1, math.floor(tonumber(n) or 1))
  for _, it in ipairs(list.items) do
    if it.id == id then it.n = it.n + n return list end
  end
  table.insert(list.items, { id = id, n = n })
  return list
end
function SL.RemoveItem(list, id)
  for i = #list.items, 1, -1 do if list.items[i].id == id then table.remove(list.items, i) end end
end
function SL.Toggle(list, id)
  for _, it in ipairs(list.items) do if it.id == id then it.off = not it.off or nil end end
end
function SL.SetCrafts(list, n)
  list.crafts = math.max(1, math.min(99, math.floor(tonumber(n) or 1)))
  -- (1.5.2) amounts typed by hand on a recipe list follow the recipe again
  for _, it in ipairs(list.items) do it.need = nil end
end
-- (1.5.2) how many of an item the list needs, set by hand (on a list from a recipe it overrides the
-- recipe's amount until the number of crafts changes)
function SL.SetNeed(list, id, need)
  need = math.max(1, math.min(9999, math.floor(tonumber(need) or 1)))
  for _, it in ipairs(list.items) do
    if it.id == id then
      if list.recipe then it.need = need else it.n, it.need = need, nil end
    end
  end
end
-- "20 enchanted leather", "20x enchanted leather", "enchanted leather x20", "enchanted leather x 20":
-- the amount and the rest (amount 1 when none is given)
function SL.SplitQty(text)
  text = tostring(text or ""):gsub("\195\151", "x")
  local n, rest = text:match("^%s*(%d+)%s*[xX]?%s+(.-)%s*$")
  if not n then n, rest = text:match("^%s*(%d+)[xX](.-)%s*$") end
  if not n then rest, n = text:match("^%s*(.-)%s*[xX]%s*(%d+)%s*$") end
  if n and rest and rest ~= "" then return math.max(1, math.min(9999, tonumber(n))), rest end
  return 1, (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

---------------------------------------------------------------------------
-- recipes: yours and the gang's (shared as recipe numbers); their mats from the game's recipe data
---------------------------------------------------------------------------
local function infoCache()
  ns.db.recipeInfo = ns.db.recipeInfo or {}
  return ns.db.recipeInfo
end
-- { name, out, mats = { { id, n }, … } } or nil when the game doesn't know the recipe here
function SL.RecipeInfo(rid)
  rid = tonumber(rid)
  if not rid then return nil end
  local _, by = SL.Catalog()
  if by and by[rid] then return by[rid] end
  local c = infoCache()
  if c[rid] and c[rid].mats and #c[rid].mats > 0 then return c[rid] end
  if not (C_TradeSkillUI and C_TradeSkillUI.GetRecipeSchematic) then return c[rid] end
  local ok, s = pcall(C_TradeSkillUI.GetRecipeSchematic, rid, false)
  if not ok or type(s) ~= "table" then return c[rid] end
  local mats = {}
  for _, slot in ipairs(s.reagentSlotSchematics or {}) do
    local basic = slot.required
    if basic == nil then basic = (slot.reagentType == nil) or (Enum and Enum.CraftingReagentType and slot.reagentType == Enum.CraftingReagentType.Basic) or slot.reagentType == 1 end
    local r = slot.reagents and slot.reagents[1]
    if basic and r and r.itemID then mats[#mats + 1] = { id = r.itemID, n = slot.quantityRequired or 1 } end
  end
  local name = s.name
  if (not name or name == "") and s.outputItemID then
    local okN, n = pcall(C_Item.GetItemInfo, s.outputItemID)
    if okN then name = n end
  end
  if not name or name == "" then return c[rid] end
  c[rid] = { name = name, out = s.outputItemID, mats = mats }
  return c[rid]
end

-- (1.4.91) every recipe in the game, enchants too: read from Naowh's Professions Data when it's
-- installed (built from Wowhead Forever; read where it lies, nothing copied into Chillan). Names come
-- from the game's own spell names, so they match what you see in your profession window.
SL.PROF = { [129] = "First Aid", [164] = "Blacksmithing", [165] = "Leatherworking", [171] = "Alchemy", [185] = "Cooking",
  [186] = "Mining", [197] = "Tailoring", [202] = "Engineering", [333] = "Enchanting", [356] = "Fishing", [393] = "Skinning", [755] = "Jewelcrafting" }
local catalog, catalogBy
local function spellName(id)
  if C_Spell and C_Spell.GetSpellName then local ok, n = pcall(C_Spell.GetSpellName, id) if ok and n then return n end end
  if GetSpellInfo then local ok, n = pcall(GetSpellInfo, id) if ok and n then return n end end
end
SL.SpellName = spellName
function SL.Catalog()
  if catalog then return catalog, catalogBy end
  local N = _G.NaowhForever
  if not N then return nil end
  if C_AddOns and C_AddOns.LoadAddOn then pcall(C_AddOns.LoadAddOn, "NaowhForever_ProfessionsData") end
  local okD, RD = pcall(function() return N.RecipeData end)
  local okR, RR = pcall(function() return N.Professions and N.Professions.RecipeReagents end)
  if not (okD and okR and type(RD) == "table" and type(RR) == "table") then return nil end
  catalog, catalogBy = {}, {}
  for skill, prof in pairs(RD) do
    for _, rec in ipairs(type(prof) == "table" and prof.recipes or {}) do
      local rid = tonumber(rec.spell)
      local r = rid and RR[rid]
      if r and not catalogBy[rid] then
        local mats = {}
        for i = 1, #r, 2 do
          local id, n = tonumber(r[i]), tonumber(r[i + 1])
          if id and n then mats[#mats + 1] = { id = id, n = n } end
        end
        local name = spellName(rid)
        if name and #mats > 0 then
          local e = { rid = rid, name = name, prof = SL.PROF[skill] or "", out = tonumber(rec.item), made = tonumber(r.made), mats = mats }
          catalog[#catalog + 1] = e
          catalogBy[rid] = e
        end
      end
    end
  end
  table.sort(catalog, function(a, b) return a.name < b.name end)
  return catalog, catalogBy
end
function SL.HasCatalog() return SL.Catalog() ~= nil end

-- every recipe known to you or the gang: { [rid] = { pid, … } }
function SL.KnownRecipes()
  local out = {}
  for pid, p in pairs(ns.db.people or {}) do
    for _, list in pairs(type(p.recipes) == "table" and p.recipes or {}) do
      for _, rid in ipairs(list) do
        out[rid] = out[rid] or {}
        table.insert(out[rid], pid)
      end
    end
  end
  return out
end

-- recipes whose name has every word typed, in any order ("crusader" finds "Enchant Weapon - Crusader"):
-- { { rid, name, prof, out, by = { pid } }, … } best first (starts with the words, then shortest)
function SL.FindRecipes(q, max)
  q = tostring(q or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if #q < 2 then return {} end
  local words = {}
  for w in q:gmatch("%S+") do words[#words + 1] = w end
  local known = SL.KnownRecipes()
  local hits, seen = {}, {}
  local function try(rid, info)
    if seen[rid] or not info or not info.name then return end
    local nm = info.name:lower()
    for _, w in ipairs(words) do if not nm:find(w, 1, true) then return end end
    seen[rid] = true
    local at = nm:find(words[1], 1, true) or 99
    local short = nm:gsub("^enchant [^%-]+ %- ", "")
    local starts = (at == 1 or short:sub(1, #words[1]) == words[1]) and 0 or 1
    hits[#hits + 1] = { rid = rid, name = info.name, prof = info.prof, out = info.out, by = known[rid] or {}, rank = starts * 1000 + #nm }
  end
  for _, e in ipairs(SL.Catalog() or {}) do try(e.rid, e) end
  for rid in pairs(known) do try(rid, SL.RecipeInfo(rid)) end
  table.sort(hits, function(a, b) if a.rank ~= b.rank then return a.rank < b.rank end return a.name < b.name end)
  for i = (max or 12) + 1, #hits do hits[i] = nil end
  return hits
end

-- what a recipe's mats cost at the gang's market prices (for the suggestions)
function SL.RecipeCost(rid)
  local info = SL.RecipeInfo(rid)
  if not info or not info.mats then return nil end
  local sum, any = 0, false
  for _, m in ipairs(info.mats) do
    local e = ns.Market and ns.Market.Get and ns.Market:Get(m.id)
    if e and e.v then sum, any = sum + e.v * m.n, true end
  end
  return any and sum or nil
end

-- a recipe as a list of its own: its mats × crafts (a list of that name gets them again, not twice)
function SL.AddRecipe(rid, crafts, by)
  local info = SL.RecipeInfo(rid)
  if not info or not info.mats or #info.mats == 0 then return nil, "This recipe's mats aren't known here. Naowh's Professions addon has them all." end
  local list
  for _, l in ipairs(db().lists) do if l.recipe == rid then list = l end end
  if not list then
    list = SL.New(info.name)
    list.recipe, list.out, list.by = rid, info.out, by
  else
    list.items = {}
    for i, l in ipairs(db().lists) do if l == list then db().listCur = i end end
  end
  for _, m in ipairs(info.mats) do SL.AddItem(list, m.id, m.n) end
  SL.SetCrafts(list, crafts or list.crafts or 1)
  return list
end

---------------------------------------------------------------------------
-- the rows: need, have, buy, price, cost
---------------------------------------------------------------------------
local function have(id)
  if ns.ItemCount and ns.ItemCount.For then
    local _, _, total = ns.ItemCount.For(id)
    return total or 0
  end
  local f = (C_Item and C_Item.GetItemCount) or GetItemCount
  local ok, n = pcall(f, id, true)
  return ok and n or 0
end
SL.Have = have

-- the cheapest n others are selling (yours left out): total, how many there are
local function costOf(rows, n)
  local got, total = 0, 0
  for _, r in ipairs(rows or {}) do
    local q = (r.qty or 0) - (r.own or 0)
    if q > 0 and got < n then
      local take = math.min(q, n - got)
      got, total = got + take, total + take * r.price
    end
  end
  return total, got
end
SL.CostOf = costOf

-- state: "have" (got enough), "priced", "guard" (far over the usual price), "none" (nothing up),
-- "unknown" (not asked yet / auction house closed)
function SL.Row(list, it)
  local need = it.need or (it.n * (list.recipe and (list.crafts or 1) or 1))
  local got = have(it.id)
  local buy = math.max(0, need - got)
  local req = AH.ShopReq({ id = it.id })
  local L = AH.Listing(req.key)
  local usual = ns.Market and ns.Market.Get and ns.Market:Get(it.id)
  usual = usual and usual.v
  local row = { id = it.id, need = need, have = got, buy = buy, req = req, off = it.off, usual = usual }
  if buy == 0 then row.state = "have" return row end
  if not L or not L.rows then
    row.state = "unknown"
    row.each = usual
    row.cost = usual and usual * buy or nil
    return row
  end
  local total, avail = costOf(L.rows, buy)
  if avail == 0 then row.state = "none" return row end
  row.each = AH.Cheapest(req.key)
  row.cost, row.avail = total, avail
  if usual and usual > 0 and row.each and row.each > usual * SL.GUARD then row.state = "guard" return row end
  row.state = "priced"
  return row
end

function SL.Rows(list)
  local rows = {}
  for _, it in ipairs(list and list.items or {}) do rows[#rows + 1] = SL.Row(list, it) end
  return rows
end

-- the list's numbers: to buy (what you're missing, checked rows, guard left out), the whole recipe
-- at today's prices, what your own mats save, how many rows can be bought
function SL.Totals(list)
  local t = { buy = 0, whole = 0, saved = 0, n = 0, unknown = 0, sel = 0 }
  for _, r in ipairs(SL.Rows(list)) do
    local each = r.each or r.usual
    if each then
      t.whole = t.whole + each * r.need
      t.saved = t.saved + each * math.min(r.have, r.need)
    end
    if r.buy > 0 and r.state ~= "guard" and r.state ~= "none" then
      if r.cost then t.buy = t.buy + r.cost end
      if r.state == "unknown" then t.unknown = t.unknown + 1 end
      if r.state == "priced" then
        t.n = t.n + 1
        if not r.off then t.sel = t.sel + 1 end
      end
    end
  end
  local out = list and list.out
  local sells = out and ns.Market and ns.Market.Get and ns.Market:Get(out)
  t.sells = sells and sells.v and sells.v * (list.crafts or 1) or nil
  return t
end

-- the next row to buy (onlySelected: checked rows only)
function SL.Next(list, onlySelected)
  for _, r in ipairs(SL.Rows(list)) do
    if r.state == "priced" and r.buy > 0 and (not onlySelected or not r.off) then return r end
  end
end

-- one click of buying: a stack gets its price quoted (the next click pays); an item buys one auction
function SL.Step(list, onlySelected, after)
  local state = AH.Buying()
  if state == "quoted" then AH.Confirm() return "confirm" end
  if state then return "busy" end
  local r = SL.Next(list, onlySelected)
  if not r or not AH.open then return nil end
  local req = r.req
  local function done(ok) C_Timer.After(0.3, function() AH.Ask(req, after, true, true) end) end
  if req.commodity then
    local _, got = costOf(AH.Listing(req.key).rows, r.buy)
    if got <= 0 then return nil end
    AH.Quote(req.key, req.itemID, got, nil, done)
    return "quote", r
  end
  for _, row in ipairs(AH.Listing(req.key).rows or {}) do
    if row.auctionID and (row.qty or 0) > (row.own or 0) then
      AH.BuyItem(req.key, row.auctionID, row.price, done)
      return "item", r
    end
  end
end

-- ask the auction house for every row still to buy
function SL.Check(list, cb, force)
  for _, it in ipairs(list and list.items or {}) do
    if have(it.id) < it.n * (list.recipe and (list.crafts or 1) or 1) then AH.Ask(AH.ShopReq({ id = it.id }), cb, force or false) end
  end
end
