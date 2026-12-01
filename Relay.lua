-- Chillan? – (1.4.87) everyone's stats travel between friends, so you get the newest numbers even
-- when the owner is offline.
--
-- What travels: stats (SS, S2), the detail page (S3), the PvP page (PW), professions and recipes
-- (PF, PR), achievements (AL) and level history (LH) – each person's own messages, kept as they
-- came, with the time the owner sent them.
--
-- How (cheap on purpose – in Forever "to the gang" means one whisper per friend):
--   * at login and every 15 minutes you send ONE friend a short index: for each person, how old your
--     copy of each kind is ("SI", ~10 characters per person);
--   * that friend sends back only the kinds where theirs is newer: "RA" (whose, which kind, how old)
--     and then the owner's own messages, at the lowest priority, at most 40 per round;
--   * the owner always wins: nothing passed along is used while the owner is online, and an older
--     copy never replaces a newer one.
local ADDON, ns = ...
local Comm = ns.Comm
local R = {}
ns.Relay = R

-- message type → kind letter
local KIND = { SS = "s", S2 = "s", S3 = "x", PW = "v", PF = "f", PR = "f", AL = "a", LH = "h" }
local KINDS = { "s", "x", "v", "f", "a", "h" }
local BUDGET = 40          -- messages per answer
local ROUND = 15 * 60      -- seconds between index rounds
local KEEP = 30 * 86400    -- copies older than this are dropped

local B36 = "0123456789abcdefghijklmnopqrstuvwxyz"
local function b36(n)
  n = math.max(0, math.floor(n or 0))
  if n == 0 then return "0" end
  local s = ""
  while n > 0 do local d = n % 36 s = B36:sub(d + 1, d + 1) .. s n = math.floor(n / 36) end
  return s
end
local function n36(s) return tonumber(s or "", 36) end

local function store() ns.db.relay = ns.db.relay or {} return ns.db.relay end

-- the key one message is kept under (several parts of the same kind each get their own)
local function keyOf(msgType, f)
  if msgType == "PW" then
    return "PW:" .. tostring(f[2] or "") .. ":" .. tostring((tostring(f[4] or ""):match("^([^:;]*)")))
  elseif msgType == "PR" or msgType == "LH" then
    return msgType .. ":" .. tostring(f[2] or "") .. ":" .. tostring(f[3] or "")
  elseif msgType == "AL" then
    return "AL:" .. tostring(f[2] or "")
  end
  return msgType
end

-- a newer set of parts: parts past the new total are stale
local function dropStale(entries, msgType, f)
  local total = (msgType == "PR" or msgType == "LH") and tonumber(f[4]) or (msgType == "AL" and tonumber(f[3])) or nil
  if not total then return end
  local prefix = msgType == "AL" and "AL:" or (msgType .. ":" .. tostring(f[2] or "") .. ":")
  for k in pairs(entries) do
    if k:sub(1, #prefix) == prefix then
      local part = tonumber(k:sub(#prefix + 1))
      if part and part > total then entries[k] = nil end
    end
  end
end

-- how new our copy of one kind of a person's messages is (0 = none)
function R.Version(pid, kind)
  local e = store()[pid]
  local best = 0
  for _, x in pairs(e or {}) do if x.k == kind and (x.t or 0) > best then best = x.t end end
  return best
end

local function keep(pid, msgType, f, t)
  local s = store()
  s[pid] = s[pid] or {}
  local copy = {}
  for i = 1, #f do copy[i] = f[i] end
  dropStale(s[pid], msgType, f)
  s[pid][keyOf(msgType, f)] = { y = msgType, k = KIND[msgType], t = t, f = copy }
end

---------------------------------------------------------------------------
-- receiving: the owner's own messages are kept; passed-along ones only when newer
---------------------------------------------------------------------------
local pending = {}   -- [sender] = { pid, kind, t, at }
ns.relayAge = 0      -- while a passed-along message is handled: how old it is (handlers stamp with it)
function ns.RecvNow() return ns.Now() - (ns.relayAge or 0) end

local function senderPid(sender)
  local r = ns.db.roster[sender]
  return r and r.pid
end

local function wrap(msgType)
  local orig = Comm.handlers[msgType]
  if not orig or Comm.handlers[msgType .. "#relay"] then return end
  Comm.handlers[msgType .. "#relay"] = orig
  Comm.handlers[msgType] = function(f, sender, channel)
    local pid = f[1]
    if not pid or pid == ns.pid then return orig(f, sender, channel) end
    -- passed along: only right after an "RA" for this person and kind. Anything else is handled
    -- exactly as before (and kept as the owner's copy when it is from the owner)
    local pd = pending[sender]
    local from = senderPid(sender)
    if not (pd and pd.pid == pid and pd.kind == KIND[msgType] and GetTime() - pd.at < 120 and from ~= pid) then
      orig(f, sender, channel)
      if from == pid then pcall(keep, pid, msgType, f, ns.Now()) end
      return
    end
    local p = ns.db.people[pid]
    if p and ns:IsOnline(p) then return end                   -- the owner speaks for himself
    local mine = store()[pid] and store()[pid][keyOf(msgType, f)]
    if mine and (mine.t or 0) >= pd.t then return end        -- ours is as new
    ns.relayAge = math.max(0, ns.Now() - pd.t)
    local ok = pcall(orig, f, sender, channel)
    ns.relayAge = 0
    if ok then pcall(keep, pid, msgType, f, pd.t) end
  end
end

Comm:Handle("RA", function(f, sender)
  local pid, kind, age = f[1], f[2], tonumber(f[3])
  if not pid or not kind or not age or pid == ns.pid then return end
  pending[sender] = { pid = pid, kind = kind, t = ns.Now() - age, at = GetTime() }
end)

---------------------------------------------------------------------------
-- the index, and answering one
---------------------------------------------------------------------------
-- "pid=s1a2b;x1a2c|pid2=…" in parts of ~220 characters; times in minutes, base 36
function R.Index()
  local parts, cur = {}, {}
  local len = 0
  for pid in pairs(store()) do
    local bits = {}
    for _, k in ipairs(KINDS) do
      local v = R.Version(pid, k)
      if v > 0 then bits[#bits + 1] = k .. b36(math.floor(v / 60)) end
    end
    if #bits > 0 then
      local one = pid .. "=" .. table.concat(bits, ";")
      if len + #one > 200 and #cur > 0 then parts[#parts + 1] = table.concat(cur, "|") cur, len = {}, 0 end
      cur[#cur + 1] = one
      len = len + #one + 1
    end
  end
  if #cur > 0 or #parts == 0 then parts[#parts + 1] = table.concat(cur, "|") end
  return parts
end

function R:SendIndex(target)
  if not target then return end
  local parts = R.Index()
  for i, part in ipairs(parts) do Comm:SendTo(target, Comm:Build("SI", ns.pid, i, #parts, part), 3) end
end

-- what they have, gathered over the parts of one index
local theirs = {}
local function answer(sender, theirPid, have)
  local sent = 0
  local order = {}
  for pid in pairs(store()) do order[#order + 1] = pid end
  table.sort(order)
  for _, pid in ipairs(order) do
    if pid ~= theirPid and pid ~= ns.pid and sent < BUDGET then
      local entries = store()[pid]
      for _, kind in ipairs(KINDS) do
        local mine = R.Version(pid, kind)
        local their = (have[pid] and have[pid][kind]) or 0
        -- newer by more than the minute the index rounds to
        if mine > 0 and mine > their + 60 and sent < BUDGET then
          Comm:SendTo(sender, Comm:Build("RA", pid, kind, math.max(0, ns.Now() - mine)), 3)
          sent = sent + 1
          local keys = {}
          for key, e in pairs(entries) do if e.k == kind then keys[#keys + 1] = key end end
          table.sort(keys)
          for _, key in ipairs(keys) do
            local e = entries[key]
            Comm:SendTo(sender, Comm:Build(e.y, unpack(e.f)), 3)
            sent = sent + 1
          end
        end
      end
    end
  end
  return sent
end
R.Answer = answer

Comm:Handle("SI", function(f, sender)
  local pid, part, total = f[1], tonumber(f[2]), tonumber(f[3])
  if not pid or pid == ns.pid or not part then return end
  local box = theirs[sender]
  if not box or part == 1 then box = { have = {}, got = 0 } theirs[sender] = box end
  for one in tostring(f[4] or ""):gmatch("[^|]+") do
    local who, bits = one:match("^([^=]+)=(.*)$")
    if who then
      box.have[who] = box.have[who] or {}
      for kv in bits:gmatch("[^;]+") do
        local k, v = kv:sub(1, 1), n36(kv:sub(2))
        if v then box.have[who][k] = v * 60 end
      end
    end
  end
  box.got = box.got + 1
  if box.got >= (total or 1) then
    theirs[sender] = nil
    answer(sender, pid, box.have)
  end
end)

---------------------------------------------------------------------------
-- rounds: once after login, then every 15 minutes, to one friend (taking turns)
---------------------------------------------------------------------------
local turn = 0
function R:Round()
  local online = {}
  for pid, p in pairs(ns.db.people) do
    if pid ~= ns.pid and ns:IsOnline(p) then
      local target = ns.WhisperName and ns.WhisperName(p)
      if target then online[#online + 1] = { pid = pid, target = target } end
    end
  end
  if #online == 0 then return end
  table.sort(online, function(a, b) return a.pid < b.pid end)
  turn = turn + 1
  R:SendIndex(online[(turn - 1) % #online + 1].target)
end

-- old copies go
local function prune()
  local cut = ns.Now() - KEEP
  for pid, entries in pairs(store()) do
    if not ns.db.people[pid] then store()[pid] = nil
    else
      for k, e in pairs(entries) do if (e.t or 0) < cut then entries[k] = nil end end
      if not next(entries) then store()[pid] = nil end
    end
  end
end

ns:On("PLAYER_LOGIN", function()
  for t in pairs(KIND) do wrap(t) end
  pcall(prune)
  C_Timer.After(45, function() R:Round() end)
  C_Timer.NewTicker(ROUND, function() R:Round() end)
end)
