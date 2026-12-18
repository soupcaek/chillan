-- Chillan? – (1.6.15) raids: the gang's lockouts (shared), raid nights, records and loot, for the
-- Raids tab. Raid nights, records and loot come from the Dungeons tab's store (ns.DJ); lockouts from
-- each Chillan's own /raidinfo, sent to the gang when they change.
local ADDON, ns = ...
local R = {}
ns.Raids = R
local Comm = ns.Comm

-- the raids the journal knows (Onyxia, Hyjal Summit, The Barrow Deeps …)
function R.List()
  local out = {}
  for _, d in ipairs(ns.DJ and ns.DJ.LIST or {}) do if d.raid then out[#out + 1] = d end end
  return out
end

---------------------------------------------------------------------------
-- lockouts
---------------------------------------------------------------------------
-- yours, from the game: { name, id, at (reset, epoch), k (bosses down), tot, mask ("1101…") }
function R.ReadMine()
  if not (GetNumSavedInstances and GetSavedInstanceInfo) then return {} end
  local out, now = {}, ns.Now()
  for i = 1, (GetNumSavedInstances() or 0) do
    local ok, name, id, reset, _, locked, _, _, isRaid, _, _, numEnc, prog = pcall(GetSavedInstanceInfo, i)
    if ok and isRaid and locked and type(name) == "string" and not ns.isSecret(name) and (reset or 0) > 0 then
      local mask = {}
      for j = 1, (numEnc or 0) do
        local okE, _, _, killed = pcall(GetSavedInstanceEncounterInfo, i, j)
        mask[j] = (okE and killed) and "1" or "0"
      end
      out[#out + 1] = { name = name, id = tostring(id or ""), at = now + reset, k = prog or 0, tot = numEnc or 0, mask = table.concat(mask) }
    end
  end
  table.sort(out, function(a, b) return a.name < b.name end)
  return out
end

local function encode(list)
  local parts = {}
  for _, l in ipairs(list) do
    parts[#parts + 1] = table.concat({ (l.name:gsub("[;,]", " ")), l.id or "", math.floor(l.at or 0), l.k or 0, l.tot or 0, l.mask or "" }, ",")
  end
  return table.concat(parts, ";")
end
local function decode(s)
  local out = {}
  for part in tostring(s or ""):gmatch("[^;]+") do
    local name, id, at, k, tot, mask = part:match("^([^,]*),([^,]*),(%d*),(%d*),(%d*),?(%d*)$")
    if name and name ~= "" then
      out[#out + 1] = { name = name, id = id, at = tonumber(at) or 0, k = tonumber(k) or 0, tot = tonumber(tot) or 0, mask = mask }
    end
  end
  return out
end
R.encode, R.decode = encode, decode

-- everyone's (yours too), per character: { pid, char, list, at }
local function store() ns.db.raidLocks = ns.db.raidLocks or {} return ns.db.raidLocks end
function R.Put(pid, char, list, heardAt)
  if not pid or not char then return end
  store()[char] = { pid = pid, list = list, at = heardAt or ns.Now() }
end
-- the rows for the board: one per character with a lockout that hasn't reset, the newest first per person
function R.Board()
  local rows, now = {}, ns.Now()
  for char, e in pairs(store()) do
    local live = {}
    for _, l in ipairs(e.list or {}) do if (l.at or 0) > now then live[#live + 1] = l end end
    if ns.db.people and ns.db.people[e.pid] then
      rows[#rows + 1] = { pid = e.pid, char = char, list = live, at = e.at }
    end
  end
  table.sort(rows, function(a, b)
    if a.pid == ns.pid and b.pid ~= ns.pid then return true end
    if b.pid == ns.pid and a.pid ~= ns.pid then return false end
    if a.pid ~= b.pid then return tostring(a.pid) < tostring(b.pid) end
    return a.char < b.char
  end)
  return rows
end
-- a raid's lockout for a row, or nil
function R.Of(row, raidName)
  for _, l in ipairs(row.list or {}) do if l.name == raidName then return l end end
end

-- share: when it changes, at login, and when someone asks (the Raids tab opening)
R.sent = nil
function R.Share(force)
  if not ns.pid or not (Comm and Comm.Broadcast) then return end
  local mine = R.ReadMine()
  local me = Comm:MyFull()
  R.Put(ns.pid, me, mine)
  local enc = encode(mine)
  if not force and enc == R.sent then return end
  if ns.CommBlind and ns.CommBlind() then return end
  R.sent = enc
  Comm:Broadcast(Comm:Build("RLK", ns.pid, me, enc), 3)
end
function R.Ask()
  if R.askedAt and ns.Now() - R.askedAt < 300 then return end
  R.askedAt = ns.Now()
  if not (Comm and Comm.Broadcast) or (ns.CommBlind and ns.CommBlind()) then return end
  Comm:Broadcast(Comm:Build("RLKQ"), 3)
end
if Comm and Comm.Handle then
  Comm:Handle("RLK", function(f)
    local pid, char = f[1], f[2]
    if not pid or pid == "" or pid == ns.pid or not char or char == "" then return end
    ns:GetPerson(pid, true)
    R.Put(pid, char, decode(f[3]))
    ns:Fire("RAIDLOCKS")
  end)
  Comm:Handle("RLKQ", function(_, sender)
    if Comm:IsMe(sender) then return end
    if R.repliedAt and ns.Now() - R.repliedAt < 60 then return end
    R.repliedAt = ns.Now()
    C_Timer.After(2 + math.random() * 6, function() R.Share(true) end)
  end)
end
ns:On("UPDATE_INSTANCE_INFO", function() if ns.pid then R.Share() ns:Fire("RAIDLOCKS") end end)
ns:On("PLAYER_LOGIN", function()
  C_Timer.After(30, function() if RequestRaidInfo then pcall(RequestRaidInfo) end end)
  C_Timer.After(40, function() R.Share(true) end)
end)
ns:On("BOSS_KILL", function() C_Timer.After(5, function() if RequestRaidInfo then pcall(RequestRaidInfo) end end) end)

---------------------------------------------------------------------------
-- raid nights: the gang's boss kills in a raid, by group (who was in it) and time
---------------------------------------------------------------------------
local function overlap(a, b)
  for k in pairs(a) do if b[k] then return true end end
  return false
end
-- every raid night since `from`, newest first: { key, name, t0, t1, who (set), bosses (set), n, tot, best (fastest kill), wipes, loot }
function R.Nights(from)
  local DJ = ns.DJ
  local s = DJ and ns.db.dj
  if not s then return {} end
  local out = {}
  for _, d in ipairs(R.List()) do
    local kills = {}
    for _, k in ipairs(s.kills[d.key] or {}) do if (k.t or 0) >= (from or 0) then kills[#kills + 1] = k end end
    table.sort(kills, function(a, b) return a.t < b.t end)
    local open = {}
    for _, k in ipairs(kills) do
      local who = {}
      for _, pid in ipairs(k.who or {}) do who[pid] = true end
      local night
      for _, n in ipairs(open) do
        -- the same night: within 3 hours of its last kill, someone in common, and not a boss it already has
        if k.t - n.t1 <= 3 * 3600 and overlap(n.who, who) and not n.bosses[k.boss] then night = n break end
      end
      if not night then
        night = { key = d.key, name = d.name, t0 = k.t, t1 = k.t, who = {}, bosses = {}, n = 0, wipes = 0, loot = {} }
        open[#open + 1] = night
        out[#out + 1] = night
      end
      for pid in pairs(who) do night.who[pid] = true end
      if not night.bosses[k.boss] then night.bosses[k.boss] = k.s or true night.n = night.n + 1 end
      night.t1 = math.max(night.t1, k.t)
      if k.s and k.s > 0 and (not night.fast or k.s < night.fast.s) then night.fast = { s = k.s, boss = k.boss } end
    end
    -- wipes from the raid's end lines
    for _, r in ipairs(s.runs[d.key] or {}) do
      if r.raid then
        for _, n in ipairs(out) do
          if n.key == d.key and r.t >= n.t0 - 60 and r.t <= n.t1 + 3 * 3600 and n.who[r.by] then n.wipes = math.max(n.wipes, r.wipes or 0) end
        end
      end
    end
    local _, tot = ns.Bosses:Count(d.boss or d.name, {})
    for _, n in ipairs(out) do if n.key == d.key then n.tot = tot end end
  end
  -- loot: blue or better, by someone in the night, from its first kill to an hour after its last
  for _, l in ipairs(s.loot or {}) do
    for _, n in ipairs(out) do
      if n.who[l.pid] and l.t >= n.t0 - 1800 and l.t <= n.t1 + 1800 then n.loot[#n.loot + 1] = l break end
    end
  end
  for _, n in ipairs(out) do
    table.sort(n.loot, function(a, b) if a.q ~= b.q then return a.q > b.q end return a.t > b.t end)
  end
  table.sort(out, function(a, b) return a.t1 > b.t1 end)
  return out
end

-- this week: since the last weekly reset (Tuesday 04:00 here, near enough for Europe)
function R.WeekStart(now)
  now = now or ns.Now()
  local t = date("*t", now)
  local wd = (t.wday + 5) % 7     -- Monday 0 … Sunday 6
  local back = (wd - 1) % 7       -- days since Tuesday
  local start = time({ year = t.year, month = t.month, day = t.day - back, hour = 4, min = 0, sec = 0 })
  if start > now then start = start - 7 * 86400 end
  return start
end

---------------------------------------------------------------------------
-- records: per raid, every boss with the gang's fastest kill, and the fastest clear
---------------------------------------------------------------------------
function R.Records(key)
  local DJ = ns.DJ
  if not DJ then return {} end
  local out = {}
  for _, b in ipairs(DJ:Bosses(key)) do
    if not b.rare then out[#out + 1] = { name = b.name, n = b.n, best = b.best, mine = b.mine } end
  end
  return out
end
