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
  if ns.db.invHide then ns.db.invHide["c:" .. name] = nil end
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
-- (1.5.1) people and their characters. Keys: "c:Name-Realm" (yours), "g:pid:Name-Realm" (the gang's;
-- "g:pid" alone means whichever character they're on). Gang data: ns.db.invGang[pid].chars[full]
---------------------------------------------------------------------------
local function gangRec(pid, create)
  ns.db.invGang = ns.db.invGang or {}
  local g = ns.db.invGang[pid]
  if not g and not create then return nil end
  g = g or {}
  ns.db.invGang[pid] = g
  -- 1.5.0 kept one flat record: it belongs to the character they were on
  if g.bags or g.bank then
    local p = ns:GetPerson(pid)
    local main = (p and p.main) or "?"
    g.chars = g.chars or {}
    local c = g.chars[main] or {}
    c.bags, c.at, c.bank, c.bankAt = g.bags or c.bags, g.at or c.at, g.bank or c.bank, g.bankAt or c.bankAt
    c.class, c.level = g.class or c.class, g.level or c.level
    g.chars[main] = c
    g.bags, g.bank, g.at, g.bankAt, g.class, g.level = nil, nil, nil, nil, nil, nil
  end
  g.chars = g.chars or {}
  return g
end
INV.GangRec = gangRec
-- Forever names are "First-Last" (no realm): shown as "First Last"
local function short(full) return ((full or "?"):gsub("%-", " ")) end
INV.Pretty = short
-- (1.5.1) characters you removed (deleted alts): "c:Full" or "g:pid:Full"
local function hidden(key) return ns.db.invHide and ns.db.invHide[key] or false end
function INV.Remove(key)
  ns.db.invHide = ns.db.invHide or {}
  ns.db.invHide[key] = true
  local kind, id, full = INV.Resolve(key)
  if kind == "c" then store()[id] = nil
  elseif kind == "g" then local g = ns.db.invGang and ns.db.invGang[id] if g and g.chars then g.chars[full] = nil end end
  ns:Fire("INVENTORY")
end
function INV.HiddenCount(who)
  local n = 0
  local pre = (who == "me" or not who) and "c:" or ("g:" .. who .. ":")
  for k in pairs(ns.db.invHide or {}) do if k:sub(1, #pre) == pre then n = n + 1 end end
  return n
end
function INV.Unhide(who)
  local pre = (who == "me" or not who) and "c:" or ("g:" .. who .. ":")
  for k in pairs(ns.db.invHide or {}) do if k:sub(1, #pre) == pre then ns.db.invHide[k] = nil end end
  ns:Fire("INVENTORY")
end
local function current(p) return p and ((p.live and p.live.char) or p.main) end

-- the people in the picker: you first, then the gang (anyone with gear, shared bags, or online)
function INV.People()
  local out = { { pid = "me", label = "You", you = true } }
  local gang = {}
  for pid, p in pairs(ns.db.people or {}) do
    if pid ~= ns.pid and (p.gear or (ns.db.invGang and ns.db.invGang[pid]) or ns:IsOnline(p)) then
      local g = gangRec(pid)
      local shares = g and next(g.chars) ~= nil
      gang[#gang + 1] = { pid = pid, label = ns:PersonAlias(p) or short(p.main), shares = shares, online = ns:IsOnline(p), version = p.version }
    end
  end
  table.sort(gang, function(a, b) return a.label < b.label end)
  for _, x in ipairs(gang) do out[#out + 1] = x end
  return out
end

-- one person's characters: { key, char, label, class, level, own, you, current, has }
function INV.CharsOf(who)
  local out, seen = {}, {}
  if who == "me" or who == ns.pid or who == nil then
    local mine = me()
    if not store()[mine] then pcall(INV.ScanBags, INV) end
    local function add(full, class, level)
      if seen[full] or (full ~= mine and hidden("c:" .. full)) then return end
      seen[full] = true
      local r = store()[full]
      out[#out + 1] = { key = "c:" .. full, char = full, label = short(full), class = (r and r.class) or class, level = (r and r.level) or level,
        own = true, you = full == mine, current = full == mine, has = r ~= nil and (r.bags ~= nil or r.gear ~= nil) }
    end
    add(mine)
    for full, r in pairs(store()) do add(full, r.class, r.level) end
    local mp = ns.db.people and ns.db.people[ns.pid]
    for full, c in pairs(mp and mp.chars or {}) do add(full, c.class, c.level) end
  else
    local pid = who
    local p = ns:GetPerson(pid)
    local g = gangRec(pid)
    local cur = current(p)
    local function add(full, class, level)
      if not full or seen[full] or hidden("g:" .. pid .. ":" .. full) then return end
      seen[full] = true
      local c = g and g.chars[full]
      local live = full == (p and (p.gearChar or cur)) and p.gear
      out[#out + 1] = { key = "g:" .. pid .. ":" .. full, pid = pid, char = full, label = short(full),
        class = (c and c.class) or class, level = (c and c.level) or level, current = full == cur and ns:IsOnline(p),
        shares = g ~= nil and next(g.chars) ~= nil, has = (c and (c.bags or c.gear)) and true or (live and true or false) }
    end
    if cur then local pc = p.chars and p.chars[cur] add(cur, pc and pc.class, pc and pc.level) end
    for full, c in pairs(g and g.chars or {}) do add(full, c.class, c.level) end
    for full, c in pairs(p and p.chars or {}) do add(full, c.class, c.level) end
  end
  -- the one you're on first, then by level, then by name
  table.sort(out, function(a, b)
    if (a.current or false) ~= (b.current or false) then return a.current end
    if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) > (b.level or 0) end
    return a.label < b.label
  end)
  return out
end

-- every character, flat (yours, then the gang's): what the search and favourites look through
function INV.Characters()
  local out = {}
  for _, pe in ipairs(INV.People()) do
    for _, ch in ipairs(INV.CharsOf(pe.pid)) do
      if pe.you or ch.has then out[#out + 1] = ch end
    end
  end
  return out
end

-- "g:pid" alone: their current character
local function resolve(key)
  local kind, id = (key or ""):match("^(%a):(.+)$")
  if kind == "g" then
    local pid, full = id:match("^([^:]+):(.+)$")
    if not pid then pid = id full = current(ns:GetPerson(pid)) end
    return "g", pid, full
  end
  return kind, id
end
INV.Resolve = resolve
function INV.Get(key)
  local kind, id, full = resolve(key)
  if kind == "c" then return store()[id] end
  if kind == "g" then
    local g = gangRec(id)
    return g and full and g.chars[full] or nil
  end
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
    if #cur + #piece > 140 and cur ~= "" then out[#out + 1] = cur cur = "" end
    cur = cur .. piece
  end
  if cur ~= "" or #out == 0 then out[#out + 1] = cur end
  return out
end

-- kind: "index" (the list of their characters), "bags", "bank" or "gear"; char: which character
function INV:Ask(pid, kind, char)
  local p = ns:GetPerson(pid)
  local t = p and ns.RouteTo(p)
  if not t or not ns:IsOnline(p) then return false end
  Comm:SendTo(t, Comm:Build("IQ", ns.pid, kind or "bags", char or ""), 3)
  return true
end

local function gearString(g)
  local bits = {}
  for slot, c in pairs(g or {}) do bits[#bits + 1] = slot .. "=" .. c end
  table.sort(bits)
  return table.concat(bits, ",")
end
local function gearParse(s)
  local g = {}
  for slot, c in tostring(s or ""):gmatch("(%d+)=([%d%.%-e]+)") do g[tonumber(slot)] = c end
  return g
end

Comm:Handle("IQ", function(f, sender)
  local pid, kind = f[1], f[2]
  if not pid or not (ns.db.people and ns.db.people[pid]) then return end
  if not (ns.db.settings and ns.db.settings.invShare) then
    -- (1.5.1) say so (once a minute per asker), so they see "sharing is off" instead of waiting
    INV.offTold = INV.offTold or {}
    if not INV.offTold[sender] or ns.Now() - INV.offTold[sender] > 60 then
      INV.offTold[sender] = ns.Now()
      Comm:SendTo(sender, Comm:Build("IO", ns.pid), 3)
    end
    return
  end
  pcall(INV.ScanBags, INV)
  if kind == "index" then
    -- every character on this PC: "Name-Realm=class.level.at.bankAt"
    local items = {}
    for full, r in pairs(store()) do
      items[#items + 1] = (full:gsub("[~=,;%.]", "")) .. "=" .. (r.class or "") .. "." .. (r.level or 0) .. "." .. b36(r.at or 0) .. "." .. b36(r.bankAt or 0)
    end
    table.sort(items)
    local cur, parts = "", {}
    for _, it in ipairs(items) do
      if #cur + #it > 160 and cur ~= "" then parts[#parts + 1] = cur cur = "" end
      cur = cur .. (cur ~= "" and "," or "") .. it
    end
    if cur ~= "" then parts[#parts + 1] = cur end
    for _, part in ipairs(parts) do Comm:SendTo(sender, Comm:Build("IA", ns.pid, part), 3) end
    return
  end
  kind = (kind == "bank" or kind == "gear") and kind or "bags"
  local char = (f[3] and f[3] ~= "") and f[3] or me()
  local r = store()[char]
  if not r then return end
  local payload, at
  if kind == "gear" then
    local g = (char == me() and ns.Gear) and ns.Gear:Mine() or r.gear
    payload, at = gearString(g), (char == me() and ns.Now()) or r.gearAt
  else
    payload, at = INV.Encode(r[kind] or {}), kind == "bank" and r.bankAt or r.at
  end
  local parts = chunks(payload)
  for i, part in ipairs(parts) do
    Comm:SendTo(sender, Comm:Build("IR", ns.pid, i, #parts, kind, b36(at or 0), r.class or "", r.level or "", part, char), 3)
  end
end)

Comm:Handle("IO", function(f)
  local pid = f[1]
  if not pid or not (ns.db.people and ns.db.people[pid]) then return end
  local g = gangRec(pid, true)
  g.offAt = ns.Now()
  ns:Fire("INVENTORY")
end)

Comm:Handle("IA", function(f)
  local pid, list = f[1], f[2]
  if not pid or not (ns.db.people and ns.db.people[pid]) or not list then return end
  local g = gangRec(pid, true)
  for full, cls, lvl, at, bat in list:gmatch("([^=,]+)=(%u*)%.(%d*)%.(%w*)%.(%w*)") do
    local c = g.chars[full] or {}
    c.class = cls ~= "" and cls or c.class
    c.level = tonumber(lvl) or c.level
    c.theirAt, c.theirBankAt = n36(at), n36(bat)
    g.chars[full] = c
  end
  g.indexAt, g.offAt = ns.Now(), nil
  INV.stamp = (INV.stamp or 0) + 1
  ns:Fire("INVENTORY")
end)

local incoming = {}
Comm:Handle("IR", function(f, sender)
  local pid, i, total, kind = f[1], tonumber(f[2]), tonumber(f[3]), f[4]
  if not pid or not (ns.db.people and ns.db.people[pid]) or not i or not total then return end
  local p = ns:GetPerson(pid)
  -- 1.5.0 doesn't say which character: the one they're on
  local char = (f[9] and f[9] ~= "") and f[9] or current(p) or "?"
  local key = pid .. ":" .. char .. ":" .. tostring(kind)
  local box = incoming[key]
  if not box or i == 1 then box = { parts = {}, got = 0 } incoming[key] = box end
  if not box.parts[i] then box.parts[i] = f[8] or "" box.got = box.got + 1 end
  if box.got < total then return end
  incoming[key] = nil
  local s = ""
  for k = 1, total do s = s .. (box.parts[k] or "") end
  local g = gangRec(pid, true)
  local r = g.chars[char] or {}
  if kind == "gear" then
    r.gear, r.gearAt = gearParse(s), n36(f[5])
  elseif kind == "bank" then
    r.bank, r.bankAt = INV.Decode(s), n36(f[5])
  else
    r.bags, r.at = INV.Decode(s), n36(f[5])
  end
  r.class = (f[6] ~= "" and f[6]) or r.class
  r.level = tonumber(f[7]) or r.level
  g.chars[char] = r
  g.offAt = nil
  INV.stamp = (INV.stamp or 0) + 1
  ns:Fire("INVENTORY")
end)

-- (1.4.91) the gear of a picked character: yours live, an alt's as last seen, a gang member's as shared.
-- Returns gear, when, whether enchants are known
function INV.GearOf(key)
  local kind, id, full = resolve(key)
  if kind == "c" then
    if id == me() and ns.Gear then return ns.Gear:Mine(), ns.Now(), true end
    local r = store()[id]
    return r and r.gear, r and r.gearAt, true
  elseif kind == "g" then
    local p = ns:GetPerson(id)
    local g = gangRec(id)
    local c = g and full and g.chars[full]
    -- what they wear right now comes live; another character's as their PC last saw it
    if p and p.gear and full == (p.gearChar or current(p)) then
      if c and c.gear and (c.gearAt or 0) > (p.gearAt or 0) then return c.gear, c.gearAt, true end
      return p.gear, p.gearAt, p.gearEnch
    end
    if c and c.gear then return c.gear, c.gearAt, true end
    return nil
  end
end
