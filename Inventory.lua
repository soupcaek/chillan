-- Chillan? – (1.4.91) the Inventory tab's data: each of your characters' bags (always) and bank (each
-- time it's open), slot by slot, kept on your PC; favourite items; and gang members' bags and bank,
-- only from those who turn on sharing (Settings › Market), sent only when someone opens theirs.
local ADDON, ns = ...
local Comm = ns.Comm
local INV = {}
ns.Inventory = INV

local function me() return ns.Comm and ns.Comm.MyFull and ns.Comm:MyFull() or "me" end
local function store()
  ns.db.inv = ns.db.inv or {}
  return ns.db.inv
end
INV.store = store

---------------------------------------------------------------------------
-- reading your own bags and bank
---------------------------------------------------------------------------
local function bagList()
  local out = {}
  for b = 0, (NUM_BAG_SLOTS or 4) do out[#out + 1] = b end
  -- the reagent bag, where the client has one
  local reagent = Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag
  if reagent then out[#out + 1] = reagent end
  return out
end
local function bankList()
  local list = { (Enum and Enum.BagIndex and Enum.BagIndex.Bank) or BANK_CONTAINER or -1 }
  local first = (NUM_BAG_SLOTS or 4) + 1
  for b = first, first + (NUM_BANKBAGSLOTS or 7) - 1 do list[#list + 1] = b end
  return list
end
local function bagName(bag, kind)
  if kind == "bank" and bag == ((Enum and Enum.BagIndex and Enum.BagIndex.Bank) or BANK_CONTAINER or -1) then return "Bank" end
  if bag == 0 then return "Backpack" end
  if C_Container and C_Container.GetBagName then
    local ok, n = pcall(C_Container.GetBagName, bag)
    if ok and type(n) == "string" and n ~= "" then return n end
  end
  return "Bag " .. bag
end
-- { { name, n, s = { [slot] = { i = itemID, c = count, q = quality, l = link (gear only) } } }, … }
local function read(list, kind)
  if not (C_Container and C_Container.GetContainerNumSlots) then return nil end
  local out = {}
  for _, bag in ipairs(list) do
    local ok, n = pcall(C_Container.GetContainerNumSlots, bag)
    n = ok and tonumber(n) or 0
    if n > 0 then
      local b = { name = bagName(bag, kind), n = n, s = {} }
      for slot = 1, n do
        local okI, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
        if okI and type(info) == "table" and info.itemID and not ns.isSecret(info.itemID) then
          local e = { i = info.itemID, c = (info.stackCount or 1) > 1 and info.stackCount or nil, q = info.quality }
          -- gear keeps its link (random suffixes, the tooltip shows the right one)
          local link = info.hyperlink
          if link and C_Item.GetItemInfoInstant then
            local okC, _, _, _, _, _, classID = pcall(C_Item.GetItemInfoInstant, info.itemID)
            if okC and (classID == 2 or classID == 4) then e.l = link end
          end
          b.s[slot] = e
        end
      end
      out[#out + 1] = b
    end
  end
  return out
end

function INV:ScanBags()
  local c = store()
  local name = me()
  c[name] = c[name] or {}
  local r = c[name]
  local bags = read(bagList(), "bags")
  if bags then r.bags, r.at = bags, ns.Now() end
  local _, cls = ns.S(UnitClass, "player")
  r.class, r.level = cls or r.class, ns.S(UnitLevel, "player") or r.level
  -- (1.4.91) what this character wears, for the character view on its alts
  if ns.Gear then r.gear, r.gearAt = ns.Gear:Mine(), ns.Now() end
  local money = GetMoney and ns.S(GetMoney)
  if type(money) == "number" then r.money = money end
  INV.stamp = (INV.stamp or 0) + 1
end
function INV:ScanBank()
  local c = store()
  local name = me()
  c[name] = c[name] or {}
  local bank = read(bankList(), "bank")
  if bank and #bank > 0 then c[name].bank, c[name].bankAt = bank, ns.Now() end
  INV.stamp = (INV.stamp or 0) + 1
end

local pending
local function soon()
  if pending then return end
  pending = true
  C_Timer.After(2, function()
    pending = false
    pcall(INV.ScanBags, INV)
    if INV.bankOpen then pcall(INV.ScanBank, INV) end
    ns:Fire("INVENTORY")
  end)
end
ns:On("PLAYER_LOGIN", function() C_Timer.After(5, soon) end)
ns:On("BAG_UPDATE_DELAYED", soon)
ns:On("PLAYER_MONEY", soon)
ns:On("PLAYER_EQUIPMENT_CHANGED", soon)
ns:On("BANKFRAME_OPENED", function() INV.bankOpen = true soon() end)
ns:On("BANKFRAME_CLOSED", function() if INV.bankOpen then pcall(INV.ScanBank, INV) end INV.bankOpen = nil ns:Fire("INVENTORY") end)
ns:On("PLAYER_LOGOUT", function() pcall(INV.ScanBags, INV) end)

---------------------------------------------------------------------------
-- favourites
---------------------------------------------------------------------------
function INV.IsFav(id) return ns.db.invFav and ns.db.invFav[id] or false end
function INV.ToggleFav(id)
  ns.db.invFav = ns.db.invFav or {}
  ns.db.invFav[id] = not ns.db.invFav[id] or nil
  ns:Fire("INVENTORY")
end

---------------------------------------------------------------------------
-- the characters you can pick: yours (from this PC), then the gang's that are shared
---------------------------------------------------------------------------
-- { { key, label, own = true|nil, pid, char, at, class, level } }
function INV.Characters()
  local out = {}
  local mine = me()
  for name, r in pairs(store()) do
    out[#out + 1] = { key = "c:" .. name, char = name, label = (name:match("^([^%-]+)") or name), own = true, at = r.at, class = r.class, level = r.level, you = name == mine }
  end
  table.sort(out, function(a, b) if a.you ~= b.you then return a.you end return a.label < b.label end)
  -- the gang: everyone whose gear Chillan knows (bags only from those who share)
  local gang = {}
  for pid, p in pairs(ns.db.people or {}) do
    if pid ~= ns.pid and (p.gear or (ns.db.invGang and ns.db.invGang[pid])) then
      local r = ns.db.invGang and ns.db.invGang[pid]
      local c = p.main and p.chars and p.chars[p.main]
      gang[#gang + 1] = { key = "g:" .. pid, pid = pid, label = ns:PersonAlias(p) or ns.ShortName(p.main or "") or "?",
        at = r and r.at, class = (r and r.class) or (c and c.class), level = (r and r.level) or (c and c.level), shares = r ~= nil }
    end
  end
  table.sort(gang, function(a, b) return a.label < b.label end)
  for _, g in ipairs(gang) do out[#out + 1] = g end
  return out
end
function INV.Get(key)
  if not key then return nil end
  local kind, id = key:match("^(%a):(.+)$")
  if kind == "c" then return store()[id] end
  if kind == "g" then return ns.db.invGang and ns.db.invGang[id] end
end

-- every item on every character: { [itemID] = { { label, bags, bank }, … } }
function INV.Everywhere()
  local out = {}
  for _, ch in ipairs(INV.Characters()) do
    local r = INV.Get(ch.key)
    local per = {}
    for _, kind in ipairs({ "bags", "bank" }) do
      for _, b in ipairs(r and r[kind] or {}) do
        for _, e in pairs(b.s or {}) do
          per[e.i] = per[e.i] or { bags = 0, bank = 0 }
          per[e.i][kind] = per[e.i][kind] + (e.c or 1)
        end
      end
    end
    for id, x in pairs(per) do
      out[id] = out[id] or {}
      table.insert(out[id], { label = ch.label, own = ch.own, bags = x.bags, bank = x.bank, class = ch.class })
    end
  end
  return out
end

-- a slot's filter group: Gear, Trade goods, Consumables, Quest, Junk (else Other)
function INV.Group(e)
  if e.q == 0 then return "Junk" end
  local ok, _, _, _, _, _, classID = pcall(C_Item.GetItemInfoInstant, e.i)
  if not ok then return "Other" end
  if classID == 2 or classID == 4 then return "Gear" end
  if classID == 7 then return "Trade goods" end
  if classID == 0 then return "Consumables" end
  if classID == 12 then return "Quest" end
  return "Other"
end

---------------------------------------------------------------------------
-- sharing (opt-in): "IQ" asks a friend for their bags/bank, "IR" carries them back
--   IR fields: pid, part, total, kind (bags|bank), at, class, level, payload
--   payload: bags as "name=n" then slots as "slot.id.count.q" (base 36), ";" between bags
---------------------------------------------------------------------------
local B36 = "0123456789abcdefghijklmnopqrstuvwxyz"
local function b36(n)
  n = math.max(0, math.floor(tonumber(n) or 0))
  if n == 0 then return "0" end
  local s = ""
  while n > 0 do local d = n % 36 s = B36:sub(d + 1, d + 1) .. s n = math.floor(n / 36) end
  return s
end
local function n36(s) return tonumber(s or "", 36) end

function INV.Encode(bags)
  local parts = {}
  for _, b in ipairs(bags or {}) do
    local bits = { (tostring(b.name):gsub("[~=;,%.|]", " ")) .. "=" .. b.n }
    for slot = 1, b.n do
      local e = b.s[slot]
      if e then bits[#bits + 1] = b36(slot) .. "." .. b36(e.i) .. "." .. b36(e.c or 1) .. "." .. b36(e.q or 1) end
    end
    parts[#parts + 1] = table.concat(bits, ",")
  end
  return table.concat(parts, ";")
end
function INV.Decode(s)
  local bags = {}
  for part in tostring(s or ""):gmatch("[^;]+") do
    local head, rest = part:match("^([^,]*)(.*)$")
    local name, n = head:match("^(.*)=(%d+)$")
    if name then
      local b = { name = name, n = tonumber(n), s = {} }
      for one in rest:gmatch("[^,]+") do
        local sl, id, c, q = one:match("^(%w+)%.(%w+)%.(%w+)%.(%w+)$")
        if sl then
          local cnt = n36(c)
          b.s[n36(sl)] = { i = n36(id), c = (cnt and cnt > 1) and cnt or nil, q = n36(q) }
        end
      end
      bags[#bags + 1] = b
    end
  end
  return bags
end

-- split into messages of ~200 characters (whole slots only)
local function chunks(s)
  local out, cur = {}, ""
  for piece in s:gmatch("[^,;]+[,;]?") do
    if #cur + #piece > 200 and cur ~= "" then out[#out + 1] = cur cur = "" end
    cur = cur .. piece
  end
  if cur ~= "" or #out == 0 then out[#out + 1] = cur end
  return out
end

function INV:Ask(pid, kind)
  local p = ns:GetPerson(pid)
  local t = p and ns.WhisperName and ns.WhisperName(p)
  if not t or not ns:IsOnline(p) then return false end
  Comm:SendTo(t, Comm:Build("IQ", ns.pid, kind or "bags"), 3)
  return true
end

Comm:Handle("IQ", function(f, sender)
  local pid, kind = f[1], f[2] == "bank" and "bank" or "bags"
  if not pid or not (ns.db.people and ns.db.people[pid]) then return end
  if not (ns.db.settings and ns.db.settings.invShare) then return end
  local r = store()[me()]
  if not r then return end
  local bags = r[kind] or {}
  local at = kind == "bank" and r.bankAt or r.at
  local parts = chunks(INV.Encode(bags))
  for i, part in ipairs(parts) do
    Comm:SendTo(sender, Comm:Build("IR", ns.pid, i, #parts, kind, b36(at or 0), r.class or "", r.level or "", part), 3)
  end
end)

local incoming = {}
Comm:Handle("IR", function(f, sender)
  local pid, i, total, kind = f[1], tonumber(f[2]), tonumber(f[3]), f[4]
  if not pid or not (ns.db.people and ns.db.people[pid]) or not i or not total then return end
  local key = pid .. ":" .. tostring(kind)
  local box = incoming[key]
  if not box or i == 1 then box = { parts = {}, got = 0 } incoming[key] = box end
  if not box.parts[i] then box.parts[i] = f[8] or "" box.got = box.got + 1 end
  if box.got < total then return end
  incoming[key] = nil
  local s = ""
  for k = 1, total do s = s .. (box.parts[k] or "") end
  ns.db.invGang = ns.db.invGang or {}
  local r = ns.db.invGang[pid] or {}
  r[kind == "bank" and "bank" or "bags"] = INV.Decode(s)
  if kind == "bank" then r.bankAt = n36(f[5]) else r.at = n36(f[5]) end
  r.class = (f[6] ~= "" and f[6]) or r.class
  r.level = tonumber(f[7]) or r.level
  ns.db.invGang[pid] = r
  INV.stamp = (INV.stamp or 0) + 1
  ns:Fire("INVENTORY")
end)

-- (1.4.91) the gear of a picked character: yours live, an alt's as last seen, a gang member's as shared
function INV.GearOf(key)
  local kind, id = (key or ""):match("^(%a):(.+)$")
  if kind == "c" then
    if id == me() and ns.Gear then return ns.Gear:Mine(), ns.Now(), true end
    local r = store()[id]
    return r and r.gear, r and r.gearAt, true
  elseif kind == "g" then
    local p = ns:GetPerson(id)
    return p and p.gear, p and p.gearAt, p and p.gearEnch
  end
end
