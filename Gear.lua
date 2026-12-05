-- Chillan? – shared gear: what everyone wears, for the profile card and the Compare page.
-- Only equipped items are shared (no bags, no bank, no gold).
local ADDON, ns = ...
local Comm = ns.Comm

local G = {}
ns.Gear = G

-- the slots shown, in paper-doll order (shirt and tabard left out)
G.SLOTS = {
  { 1, "Head" }, { 2, "Neck" }, { 3, "Shoulder" }, { 15, "Back" }, { 5, "Chest" }, { 9, "Wrist" },
  { 10, "Hands" }, { 6, "Waist" }, { 7, "Legs" }, { 8, "Feet" }, { 11, "Ring" }, { 12, "Ring" },
  { 13, "Trinket" }, { 14, "Trinket" }, { 16, "Main hand" }, { 17, "Off hand" }, { 18, "Ranged" },
}

-- "item:ID:ench:g1:g2:g3:g4:suffix:..." -> "ID.suffix" (suffix = "of the Bear" etc.)
local function compact(link)
  if type(link) ~= "string" then return nil end
  local s = link:match("item:([%-%d:]+)")
  if not s then return nil end
  local f = {}
  for v in (s .. ":"):gmatch("([^:]*):") do f[#f + 1] = v end
  local id, suffix, ench = tonumber(f[1]), tonumber(f[7]), tonumber(f[2])
  if not id then return nil end
  local c = (suffix and suffix ~= 0) and (id .. "." .. suffix) or tostring(id)
  -- (1.4.91) the enchant, after an "e": older versions read up to the letter and skip it
  if ench and ench ~= 0 then c = c .. "e" .. ench end
  return c
end
G.Compact = compact

-- "ID.suffix" -> an item string the game can show and price
function G.ItemString(c)
  if not c or c == "" then return nil end
  local id, suffix, ench = c:match("^(%d+)%.?(%-?%d*)e?(%d*)$")
  if not id then return nil end
  return "item:" .. id .. ":" .. ench .. ":::::" .. ((suffix ~= "" and suffix) or "")
end
-- (1.4.91) the enchant on a shared item (nil: none; false: an older version that doesn't send them)
function G.Enchant(c)
  if not c then return nil end
  local e = c:match("e(%d+)$")
  return e and tonumber(e) or nil
end

-- (1.4.91) shirt and tabard: shown in the character view, never sent, never in the average
G.EXTRA = { 4, 19 }
function G:Mine()
  local out = {}
  for _, s in ipairs(self.SLOTS) do
    out[s[1]] = compact(ns.S(GetInventoryItemLink, "player", s[1]))
  end
  for _, slot in ipairs(self.EXTRA) do out[slot] = compact(ns.S(GetInventoryItemLink, "player", slot)) end
  return out
end

function G:For(p)
  if not p then return nil end
  if p == ns.db.people[ns.pid] then return self:Mine() end
  return p.gear
end

-- item level of a compact item (nil until the game has the item cached)
local waiting = {}
function G.Level(c)
  local str = G.ItemString(c)
  if not str then return nil end
  local lvl
  if C_Item and C_Item.GetDetailedItemLevelInfo then lvl = C_Item.GetDetailedItemLevelInfo(str) end
  if not lvl then
    local _, _, _, il = (C_Item and C_Item.GetItemInfo or GetItemInfo)(str)
    lvl = il
  end
  if not lvl then
    local id = tonumber(c:match("^(%d+)"))
    if id and not waiting[id] then
      waiting[id] = true
      if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    end
  end
  return lvl
end

function G.Link(c)
  local str = G.ItemString(c)
  if not str then return nil end
  local _, link = (C_Item and C_Item.GetItemInfo or GetItemInfo)(str)
  return link, str
end

-- compare their gear to mine: slots where they're better / worse, and their average
function G:Compare(p)
  local mine, theirs = self:Mine(), self:For(p)
  if not theirs then return nil end
  local better, worse, sum, n = 0, 0, 0, 0
  for _, s in ipairs(self.SLOTS) do
    local a, b = G.Level(mine[s[1]]), G.Level(theirs[s[1]])
    if b then sum, n = sum + b, n + 1 end
    if a and b then
      if b > a then better = better + 1 elseif b < a then worse = worse + 1 end
    elseif b and not mine[s[1]] then
      better = better + 1
    end
  end
  return { better = better, worse = worse, avg = n > 0 and (sum / n) or nil, at = p.gearAt }
end

---------------------------------------------------------------------------
-- sync: two messages (slot halves), sent when gear changes and to new friends
---------------------------------------------------------------------------
local function build(part)
  local mine = G:Mine()
  local fields = {}
  local from, to = part == 1 and 1 or 10, part == 1 and 9 or #G.SLOTS
  for i = from, to do
    local slot = G.SLOTS[i][1]
    fields[#fields + 1] = slot .. "=" .. (mine[slot] or "")
  end
  return Comm:Build("GR", ns.pid, part, table.concat(fields, ","), 1)
end

function G:SendTo(target)
  Comm:SendTo(target, build(1), 3)
  Comm:SendTo(target, build(2), 3)
end

local pending
function G:Broadcast()
  if pending then return end
  pending = true
  C_Timer.After(6, function()
    pending = false
    Comm:Broadcast(build(1), 3)
    Comm:Broadcast(build(2), 3)
  end)
end

Comm:Handle("GR", function(f)
  local pid, list = f[1], f[3]
  if not pid or pid == ns.pid or not list then return end
  local p = ns:GetPerson(pid, true)
  p.gear = p.gear or {}
  for slot, c in list:gmatch("(%d+)=([%d%.%-e]*)") do
    p.gear[tonumber(slot)] = (c ~= "" and c) or nil
  end
  p.gearAt = ns.Now()
  -- (1.5.1) the character wearing it (the one they're on)
  p.gearChar = (p.live and p.live.char) or p.main
  -- (1.4.91) their version sends enchants (so "no enchant" means none)
  if list:find("e%d") then p.gearEnch = true end
  if f[4] == "1" then p.gearEnch = true end
  ns:MarkDirty()
end)

ns:On("PLAYER_EQUIPMENT_CHANGED", function() G:Broadcast() end)
ns:On("PLAYER_LOGIN", function() C_Timer.After(20, function() G:Broadcast() end) end)
ns:On("GET_ITEM_INFO_RECEIVED", function(id)
  if waiting[id] then waiting[id] = nil ns:MarkDirty() end
end)

---------------------------------------------------------------------------
-- (1.4.91) for the Inventory tab's character view
---------------------------------------------------------------------------
-- slots an enchant can go on: cloak, chest, wrists, hands, feet, weapons and shields; head, shoulders and
-- legs too at level 60 (their enchants come from reputations and raids)
local ENCH = { [15] = true, [5] = true, [9] = true, [10] = true, [8] = true, [16] = true, [17] = true }
local ENCH60 = { [1] = true, [3] = true, [7] = true }
function G.Enchantable(slot, c, level)
  if not c then return false end
  if ENCH60[slot] then return (level or 60) >= 60 end
  if slot == 17 then
    -- an off-hand frill or a held item takes none; a weapon or a shield does
    local id = tonumber(c:match("^(%d+)"))
    local ok, _, _, _, equip, _, classID, sub = pcall(C_Item.GetItemInfoInstant, id)
    if not ok then return false end
    return classID == 2 or (classID == 4 and sub == 6)
  end
  return ENCH[slot] or false
end

-- the sets worn: { { name, worn, total, bonuses = { { n, active } } }, … } from the items' own tooltips
local setCache = {}
local function setOf(str)
  if setCache[str] ~= nil then return setCache[str] end
  if not (C_TooltipInfo and C_TooltipInfo.GetHyperlink) then return nil end
  local ok, data = pcall(C_TooltipInfo.GetHyperlink, str)
  if not ok or type(data) ~= "table" or not data.lines then return nil end
  local info
  for _, line in ipairs(data.lines) do
    local t = line.leftText
    if type(t) == "string" then
      local name, total = t:match("^(.-) %(%d+/(%d+)%)$")
      if name and not info then info = { name = name, total = tonumber(total), bonuses = {} }
      elseif info then
        local n = t:match("^%((%d+)%) ")
        if n then table.insert(info.bonuses, tonumber(n)) end
      end
    end
  end
  setCache[str] = info or false
  return info
end
function G.Sets(gear)
  local by, order = {}, {}
  for _, s in ipairs(G.SLOTS) do
    local c = gear and gear[s[1]]
    local str = c and G.ItemString(c)
    local info = str and setOf(str)
    if info then
      local x = by[info.name]
      if not x then x = { name = info.name, total = info.total, bonuses = info.bonuses, worn = 0 } by[info.name] = x order[#order + 1] = x end
      x.worn = x.worn + 1
    end
  end
  for _, x in ipairs(order) do
    local active, nextAt = 0, nil
    for _, n in ipairs(x.bonuses) do if x.worn >= n then active = n elseif not nextAt then nextAt = n end end
    x.active, x.nextAt = active, nextAt
  end
  return order
end
