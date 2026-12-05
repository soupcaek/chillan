-- Chillan? – (1.4.91) the gang run ledger: one list of every gang run, the same on every PC.
--
-- A record is one run: the dungeon, when, how long (and the clear time, first pull to the last boss),
-- the bosses and their fight times, who was in it, and each member's own part (deaths, loot value, XP).
-- Records come from your own runs, the gang's run posts, and friends' ledgers. Records about the same
-- run (same dungeon, overlapping time, a member in common) are merged into one, under the smaller id,
-- so every PC ends up with the same records.
--
-- Sharing, cheap on purpose (like the stats relay):
--   * when a run ends, your record and your part go to the friends online ("GK" + "GKP");
--   * at login and every 15 minutes ONE friend gets a short digest of your ledger per day ("GKD");
--     they send back the records of the days where theirs differ, at most 60 messages, at the lowest
--     priority – so a run you missed (offline, or a game that closed without saving) comes back.
local ADDON, ns = ...
local Comm = ns.Comm
local L = {}
ns.Ledger = L

local DAYS = 60            -- days the digest covers
local BUDGET = 60          -- messages per answer
local ROUND = 15 * 60      -- seconds between digest rounds
local KEEP = 400 * 86400   -- records older than this are dropped
local MAX = 3000           -- and never more than this many

local B36 = "0123456789abcdefghijklmnopqrstuvwxyz"
local function b36(n)
  n = math.max(0, math.floor(tonumber(n) or 0))
  if n == 0 then return "0" end
  local s = ""
  while n > 0 do local d = n % 36 s = B36:sub(d + 1, d + 1) .. s n = math.floor(n / 36) end
  return s
end
local function n36(s) return tonumber(s or "", 36) end
L.b36, L.n36 = b36, n36

local function store()
  local s = ns.db.ledger
  if not s or s.v ~= 1 then
    s = { v = 1, runs = {}, alias = {}, orphan = {} }
    ns.db.ledger = s
  end
  return s
end
L.store = store

local function has(list, v) for _, x in ipairs(list or {}) do if x == v then return true end end return false end
local function isGang(pid) return pid and ns.db.people and ns.db.people[pid] ~= nil end

-- the id an alias was merged into
local function resolve(id)
  local a = store().alias
  local n = 0
  while a[id] and n < 10 do id = a[id] n = n + 1 end
  return id
end
L.Resolve = resolve

---------------------------------------------------------------------------
-- the dungeon's boss list (to send bosses by number, and to name them the list's way)
---------------------------------------------------------------------------
local function bossNames(key)
  local out = {}
  if not ns.DJ then return out end
  for _, b in ipairs(ns.DJ:BossList(key)) do out[#out + 1] = b end
  return out
end
L.BossNames = bossNames

---------------------------------------------------------------------------
-- merging
---------------------------------------------------------------------------
-- the same run? same dungeon, the times overlap (or start within 15 minutes), a member in common
local function same(a, b)
  if a.key ~= b.key then return false end
  local overlap = math.min(a.e, b.e) - math.max(a.s, b.s)
  if overlap < 0 and math.abs(a.s - b.s) > 900 then return false end
  for _, p in ipairs(a.who) do if has(b.who, p) then return true end end
  return false
end
L.Same = same

-- b into a (a keeps the smaller id); the record with more bosses decides time and bosses
local function absorb(a, b)
  local base = ((b.n or 0) > (a.n or 0)) and b or a
  a.s, a.e = math.min(a.s, b.s), math.max(a.e, b.e)
  a.dur, a.n, a.name = base.dur, base.n, base.name or a.name or b.name
  if base.b and next(base.b) then a.b = base.b end
  for name, secs in pairs(b.b or {}) do a.b = a.b or {} if not a.b[name] then a.b[name] = secs end end
  if b.clear and (not a.clear or base == b) then a.clear = b.clear end
  a.d = math.max(a.d or 0, b.d or 0)
  a.w = math.max(a.w or 0, b.w or 0)
  for _, p in ipairs(b.who) do if not has(a.who, p) then a.who[#a.who + 1] = p end end
  table.sort(a.who)
  a.p = a.p or {}
  for pid, part in pairs(b.p or {}) do
    local mine = a.p[pid]
    if not mine then a.p[pid] = part
    else
      -- a member's own part beats one worked out by someone else
      if part.own and not mine.own then a.p[pid] = part
      elseif part.own == mine.own then
        for k, v in pairs(part) do if mine[k] == nil then mine[k] = v end end
      end
    end
  end
  a.raid = a.raid or b.raid
end

-- add (or merge) a record; returns the record it ended up in
function L:Put(rec)
  if not rec or not rec.id or not rec.key or not rec.s then return nil end
  rec.e = rec.e or (rec.s + (rec.dur or 0))
  rec.who = rec.who or {}
  table.sort(rec.who)
  local s = store()
  local id = resolve(rec.id)
  local cur = s.runs[id]
  if cur and cur ~= rec then
    absorb(cur, rec)
    rec = cur
  else
    rec.id = id
    s.runs[id] = rec
  end
  -- any other record about the same run: merged under the smallest id
  local changed = true
  while changed do
    changed = false
    for oid, o in pairs(s.runs) do
      if o ~= rec and same(o, rec) then
        local keep, drop = rec, o
        if oid < rec.id then keep, drop = o, rec end
        absorb(keep, drop)
        s.runs[drop.id] = nil
        s.alias[drop.id] = keep.id
        rec = keep
        changed = true
        break
      end
    end
  end
  -- parts that came before their record
  local orphan = s.orphan[rec.id]
  if orphan then
    s.orphan[rec.id] = nil
    rec.p = rec.p or {}
    for pid, part in pairs(orphan) do if not rec.p[pid] or part.own then rec.p[pid] = part end end
  end
  L.stamp = (L.stamp or 0) + 1
  return rec
end

function L:Part(id, pid, part)
  if not id or not pid or not part then return end
  local s = store()
  id = resolve(id)
  local rec = s.runs[id]
  if rec then
    rec.p = rec.p or {}
    if not rec.p[pid] or part.own or not rec.p[pid].own then rec.p[pid] = part end
    L.stamp = (L.stamp or 0) + 1
  else
    s.orphan[id] = s.orphan[id] or {}
    s.orphan[id][pid] = part
  end
end

---------------------------------------------------------------------------
-- records from what Chillan already has
---------------------------------------------------------------------------
-- a member's deaths from a run's "deaths by character name"
local function partsFrom(r, who)
  local parts = {}
  if type(r.deathsBy) ~= "table" then return parts end
  for _, pid in ipairs(who) do parts[pid] = { d = 0 } end
  for char, c in pairs(r.deathsBy) do
    local pid = ns.DJ and ns.DJ.PidOfChar(char)
    if pid and parts[pid] then parts[pid].d = parts[pid].d + (tonumber(c) or 0) end
  end
  return parts
end

-- one of your own runs (ns.db.runs, or the one just ended)
function L:FromOwn(r)
  if type(r) ~= "table" or not r.start or (tonumber(r.dur) or 0) <= 0 or not ns.DJ then return nil end
  local key, name = ns.DJ.OwnKey(r)
  if not key then return nil end
  local killed = type(r.killed) == "table" and r.killed or {}
  local b, n = {}, 0
  for boss, secs in pairs(killed) do
    local nm = ns.DJ.ListName(ns.DJ.byKey[key], boss)
    b[nm] = type(secs) == "number" and secs or 0
    if not (ns.Bosses.IsRare and ns.Bosses.IsRare(ns.DJ.byKey[key].boss, boss)) then n = n + 1 end
  end
  if n == 0 then n = tonumber(r.bosses) or 0 end
  local who = {}
  if type(r.members) == "table" then for _, pid in ipairs(r.members) do if isGang(pid) then who[#who + 1] = pid end end end
  if not has(who, ns.pid) then who[#who + 1] = ns.pid end
  local parts = partsFrom(r, who)
  parts[ns.pid] = parts[ns.pid] or { d = 0 }
  parts[ns.pid].own = true
  parts[ns.pid].v = tonumber(r.value)
  parts[ns.pid].x = tonumber(r.xp)
  -- the clear time: first pull to the last boss
  local clear
  if r.firstPull and type(r.killAt) == "table" then
    local last = 0
    for _, at in pairs(r.killAt) do if type(at) == "number" and at > last then last = at end end
    if last > 0 then clear = math.max(0, math.floor(r.start + last - r.firstPull)) end
  end
  return self:Put({
    id = ns.pid .. ":" .. b36(math.floor(r.start / 60)), key = key, name = name,
    s = math.floor(r.start), e = math.floor(r.endAt or r.leftAt or (r.start + r.dur)), dur = math.floor(r.dur),
    clear = clear, n = n, b = b, d = tonumber(r.deaths) or 0, w = tonumber(r.wipes) or 0,
    who = who, p = parts, raid = r.raid or nil,
  })
end

-- a gang run post ("DUNGEON" / "RAID" in the feed), also from versions without the ledger
function L:FromPost(item)
  if not item or (item.kind ~= "DUNGEON" and item.kind ~= "RAID") or not ns.DJ then return nil end
  local key = ns.DJ.KeyFor(item.a)
  if not key then return nil end
  local dur = tonumber(item.b) or 0
  local t = tonumber(item.t) or ns.Now()
  local d = tostring(item.d or "")
  local who = {}
  if item.kind == "RAID" then who = { item.pid }
  else for _, pid in ipairs(ns.DJ.Members(item)) do who[#who + 1] = pid end end
  local parts = {}
  local v = tonumber(d:match("~(%d+)"))
  if v and item.pid then parts[item.pid] = { v = v * 100, own = true } end
  local s0 = t - dur
  return self:Put({
    id = (item.pid or "?") .. ":" .. b36(math.floor(s0 / 60)), key = key, name = tostring(item.a),
    s = math.floor(s0), e = math.floor(t), dur = dur, n = tonumber(d:match("^(%d+)")) or 0,
    d = item.kind == "DUNGEON" and (tonumber(item.c) or 0) or nil, w = item.kind == "RAID" and (tonumber(item.c) or 0) or nil,
    who = who, p = parts, raid = item.kind == "RAID" or nil,
  })
end

-- once: your saved runs and the gang's run posts still in the feed
function L:Import()
  local s = store()
  if s.imported then return end
  for _, r in ipairs(ns.db.runs or {}) do pcall(self.FromOwn, self, r) end
  local items = {}
  for _, it in ipairs(ns.db.feed or {}) do if it.kind == "DUNGEON" or it.kind == "RAID" then items[#items + 1] = it end end
  table.sort(items, function(a, b) return (a.t or 0) < (b.t or 0) end)
  for _, it in ipairs(items) do pcall(self.FromPost, self, it) end
  for _, list in pairs(ns.db.dj and ns.db.dj.runs or {}) do
    for _, r in ipairs(list) do
      if r.by and r.t then
        pcall(self.FromPost, self, { kind = r.raid and "RAID" or "DUNGEON", a = r.name, b = r.dur, c = r.raid and r.wipes or r.deaths,
          d = (r.bosses or 0) .. "|" .. table.concat(r.who or {}, ",") .. (r.value and (",~" .. math.floor(r.value / 100)) or ""), pid = r.by, t = r.t })
      end
    end
  end
  s.imported = ns.Now()
end

function L:Prune()
  local s = store()
  local cut = ns.Now() - KEEP
  local list = {}
  for id, r in pairs(s.runs) do
    if (r.e or 0) < cut then s.runs[id] = nil else list[#list + 1] = r end
  end
  if #list > MAX then
    table.sort(list, function(a, b) return a.e > b.e end)
    for i = MAX + 1, #list do s.runs[list[i].id] = nil end
  end
  for id, o in pairs(s.orphan) do if not next(o) then s.orphan[id] = nil end end
end

-- the records of one dungeon, newest first (cached until the ledger changes)
local byKeyCache, byKeyStamp
function L:For(key)
  if byKeyStamp ~= L.stamp or not byKeyCache then
    byKeyCache, byKeyStamp = {}, L.stamp
    for _, r in pairs(store().runs) do
      byKeyCache[r.key] = byKeyCache[r.key] or {}
      table.insert(byKeyCache[r.key], r)
    end
    for _, list in pairs(byKeyCache) do table.sort(list, function(a, b) return a.e > b.e end) end
  end
  return byKeyCache[key] or {}
end

function L:Count()
  local n = 0
  for _ in pairs(store().runs) do n = n + 1 end
  return n
end

---------------------------------------------------------------------------
-- on the wire: "GK" a record, "GKP" a member's part, "GKD" a digest
---------------------------------------------------------------------------
-- GK: id, key, start(b36 s), dur, clear, n, deaths, wipes, raid, who "a,b", bosses "3.37,5.60" (list number . secs)
function L.Encode(r)
  local names = bossNames(r.key)
  local bits = {}
  for i, nm in ipairs(names) do
    local secs = r.b and r.b[nm]
    if secs then bits[#bits + 1] = b36(i) .. "." .. b36(secs) end
  end
  return Comm:Build("GK", r.id, r.key, b36(r.s), b36(r.dur or 0), r.clear and b36(r.clear) or "", r.n or 0,
    r.d or "", r.w or "", r.raid and 1 or "", table.concat(r.who or {}, ","), table.concat(bits, ","))
end
function L.Decode(f)
  local id, key = f[1], f[2]
  if not id or id == "" or not key or not (ns.DJ and ns.DJ.byKey[key]) then return nil end
  local s, dur = n36(f[3]), n36(f[4])
  if not s or not dur then return nil end
  local who = {}
  for pid in tostring(f[10] or ""):gmatch("[^,]+") do if isGang(pid) then who[#who + 1] = pid end end
  local names, b = bossNames(key), {}
  for i, secs in tostring(f[11] or ""):gmatch("(%w+)%.(%w+)") do
    local nm = names[n36(i) or 0]
    if nm then b[nm] = n36(secs) end
  end
  return { id = id, key = key, s = s, e = s + dur, dur = dur, clear = n36(f[5]), n = tonumber(f[6]) or 0,
    d = tonumber(f[7]), w = tonumber(f[8]), raid = f[9] == "1" or nil, who = who, b = b, name = (ns.DJ.byKey[key].side and (ns.DJ.byKey[key].boss .. " · " .. ns.DJ.byKey[key].side)) or ns.DJ.byKey[key].boss }
end
-- GKP: id, pid, own(1), deaths, value (silver, b36), xp (b36)
function L.EncodePart(id, pid, part)
  return Comm:Build("GKP", id, pid, part.own and 1 or "", part.d or "", part.v and b36(math.floor(part.v / 100)) or "", part.x and b36(part.x) or "")
end

local function sendRecord(target, r, prio)
  Comm:SendTo(target, L.Encode(r), prio or 3)
  local n = 1
  for pid, part in pairs(r.p or {}) do
    Comm:SendTo(target, L.EncodePart(r.id, pid, part), prio or 3)
    n = n + 1
  end
  return n
end

Comm:Handle("GK", function(f, sender)
  local rec = L.Decode(f)
  if rec then L:Put(rec) end
end)
Comm:Handle("GKP", function(f, sender)
  local id, pid = f[1], f[2]
  if not id or not isGang(pid) then return end
  local part = { own = f[3] == "1" or nil, d = tonumber(f[4]), v = n36(f[5]) and n36(f[5]) * 100 or nil, x = n36(f[6]) }
  L:Part(id, pid, part)
end)

-- the friends online (one whisper each)
local function online()
  local out = {}
  for pid, p in pairs(ns.db.people or {}) do
    if pid ~= ns.pid and ns:IsOnline(p) then
      local t = ns.WhisperName and ns.WhisperName(p)
      if t then out[#out + 1] = t end
    end
  end
  return out
end

-- when one of your runs ends: your record (with your part) to the friends online
function L:Share(rec)
  if not rec or ns.CommBlind and ns.CommBlind() then return end
  for _, t in ipairs(online()) do
    Comm:SendTo(t, L.Encode(rec), 3)
    local mine = rec.p and rec.p[ns.pid]
    if mine then Comm:SendTo(t, L.EncodePart(rec.id, ns.pid, mine), 3) end
  end
end

-- the digest: for each day with records, "day.count.check" (base 36), in parts of ~200 characters
local function dayOf(t) return math.floor(t / 86400) end
local function checkOf(list)
  local ids = {}
  -- the id plus how complete it is (members, bosses, parts, clear time): a copy with less detail differs
  for _, r in ipairs(list) do
    local np, nb = 0, 0
    for _ in pairs(r.p or {}) do np = np + 1 end
    for _ in pairs(r.b or {}) do nb = nb + 1 end
    ids[#ids + 1] = r.id .. "/" .. #r.who .. "/" .. (r.n or 0) .. "/" .. np .. "/" .. nb .. "/" .. (r.clear and 1 or 0)
  end
  table.sort(ids)
  local h = 0
  for _, id in ipairs(ids) do
    for i = 1, #id do h = (h * 31 + id:byte(i)) % 46655 end
  end
  return h
end
function L.Days()
  local from = dayOf(ns.Now()) - DAYS
  local days = {}
  for _, r in pairs(store().runs) do
    local d = dayOf(r.e)
    if d >= from then days[d] = days[d] or {} table.insert(days[d], r) end
  end
  return days
end
function L.Digest()
  local days = L.Days()
  local keys = {}
  for d in pairs(days) do keys[#keys + 1] = d end
  table.sort(keys)
  local parts, cur, len = {}, {}, 0
  for _, d in ipairs(keys) do
    local one = b36(d) .. "." .. b36(#days[d]) .. "." .. b36(checkOf(days[d]))
    if len + #one > 200 and #cur > 0 then parts[#parts + 1] = table.concat(cur, ",") cur, len = {}, 0 end
    cur[#cur + 1] = one
    len = len + #one + 1
  end
  if #cur > 0 or #parts == 0 then parts[#parts + 1] = table.concat(cur, ",") end
  return parts
end

function L:SendDigest(target, reply)
  if not target then return end
  local parts = L.Digest()
  for i, part in ipairs(parts) do Comm:SendTo(target, Comm:Build("GKD", ns.pid, i, #parts, reply and 1 or "", part), 3) end
end

-- answering a digest: the records of the days where ours differ
local theirs = {}
function L.Answer(sender, have)
  local days = L.Days()
  local sent, iLack = 0, false
  local keys = {}
  for d in pairs(days) do keys[#keys + 1] = d end
  table.sort(keys, function(a, b) return a > b end)   -- the newest days first
  for _, d in ipairs(keys) do
    local h = have[d]
    local list = days[d]
    if not h or h.c ~= checkOf(list) then
      if h and h.n > #list then iLack = true end
      table.sort(list, function(a, b) return a.e > b.e end)
      for _, r in ipairs(list) do
        if sent >= BUDGET then break end
        sent = sent + sendRecord(sender, r, 3)
      end
    end
  end
  for d in pairs(have) do if not days[d] then iLack = true end end
  return sent, iLack
end

Comm:Handle("GKD", function(f, sender)
  local pid, part, total = f[1], tonumber(f[2]), tonumber(f[3])
  if not pid or pid == ns.pid or not part or not total then return end
  local box = theirs[sender]
  if not box or part == 1 then box = { have = {}, got = 0 } theirs[sender] = box end
  for one in tostring(f[5] or ""):gmatch("[^,]+") do
    local d, n, c = one:match("^(%w+)%.(%w+)%.(%w+)$")
    if d then box.have[n36(d)] = { n = n36(n), c = n36(c) } end
  end
  box.got = box.got + 1
  if box.got < total then return end
  theirs[sender] = nil
  local _, iLack = L.Answer(sender, box.have)
  -- they have days we don't: our digest back, once (a reply is never answered with another)
  if iLack and f[4] ~= "1" then L:SendDigest(sender, true) end
end)

-- one friend a round, in turn
local turn = 0
function L:Round()
  if ns.CommBlind and ns.CommBlind() then return end
  local list = online()
  if #list == 0 then return end
  table.sort(list)
  turn = turn % #list + 1
  self:SendDigest(list[turn])
end

ns:On("PLAYER_LOGIN", function()
  if not ns.db then return end
  C_Timer.After(6, function()
    pcall(L.Import, L)
    pcall(L.Prune, L)
  end)
  -- (Henrik) ask a friend for missed runs soon after login, then every 15 minutes
  C_Timer.After(50, function() pcall(L.Round, L) end)
  C_Timer.NewTicker(ROUND, function() pcall(L.Round, L) end)
end)
