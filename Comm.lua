-- Chillan? – communication between the clients
-- Bruker en privat, passordbeskyttet kanal som hovedvei, og whispers direkte
-- til venner som ikke kan nås via kanalen (f.eks. på en annen backend-realm).
local ADDON, ns = ...
local Comm = {}
ns.Comm = Comm

local SEP = "~"
local queue = { {}, {}, {} } -- prioritet 1 (høy), 2 (normal), 3 (lav)
Comm._queue = queue
-- (1.6.5) how the game limits addon messages: every prefix has an allowance of 10 that comes back at
-- 1 a second, on every chat type, except whispers outside instances (not limited at all). So:
--   * chat and events (priority 1) go on their own prefix, ChillanC, with their own allowance;
--     status, sync and the rest stay on Chillan. Background traffic can't hold chat up any more.
--   * outside instances whispers just go (10 a second at most, to be kind to the server)
--   * in a group, gang members in it get one PARTY / RAID message instead of a whisper each
ns.PREFIX_FAST = "ChillanC"
Comm.FAST_SINCE = "1.6.5"
local ALLOW, REGEN = 10, 1
local buckets = {}
Comm._buckets = buckets
local function bucket(key)
  local t = GetTime()
  local b = buckets[key]
  if not b then b = { tok = ALLOW, at = t } buckets[key] = b end
  b.tok = math.min(ALLOW, b.tok + (t - b.at) * REGEN)
  b.at = t
  return b
end
local function inInstance()
  local ok, i = pcall(IsInInstance)
  return ok and i and true or false
end
Comm.InInstance = inInstance
-- a friend's Chillan reads the fast prefix (1.6.5 and newer)
function Comm:Fast(pid)
  local p = pid and ns.db.people[pid]
  local v = p and p.version
  return v and v ~= "" and not ns.NewerVersion(self.FAST_SINCE, v) or false
end
-- (1.6.5) how long chat waited in the queue (the last 20), for /chill net
Comm.waits = {}
local recentWhispers = {}
local seenIds = {}
local myFull

local function now() return GetTime() end

-- Navn kan skrives "Navn-Realm", "Navn Realm" eller bare "Navn" i ulike meldinger.
-- Sammenlign uten store bokstaver, mellomrom og bindestrek.
local function norm(s) return (tostring(s or ""):lower():gsub("[%s%-']", "")) end
local function sameChar(a, b)
  local na, nb = norm(a), norm(b)
  if na == nb then return true end
  local sa, sb = norm(ns.ShortName(a)), norm(ns.ShortName(b))
  return sa == nb or sb == na or sa == sb
end
Comm.SameChar = sameChar

function Comm:MyFull()
  if myFull then return myFull end
  local name, realm = ns.S(UnitFullName, "player")
  if not realm or realm == "" then realm = ns.S(GetNormalizedRealmName) end
  if name and realm and realm ~= "" then
    myFull = name .. "-" .. realm
    return myFull
  end
  return name
end

function Comm:IsMe(sender)
  if not sender then return false end
  local me = self:MyFull()
  return sender == me or ns.ShortName(sender) == ns.ShortName(me) and not sender:find("-")
end

function Comm:NewId()
  return ns.RandomId(7)
end

-- Har vi sett denne meldings-IDen før? (hindrer dobbel visning når samme melding
-- kommer både via kanal og whisper)
function Comm:Seen(id)
  if not id or id == "" then return false end
  if seenIds[id] then return true end
  seenIds[id] = ns.Now()
  return false
end

---------------------------------------------------------------------------
-- Kanal
---------------------------------------------------------------------------
function Comm:ChannelName()
  if not ns.codeHash then return nil end
  return "chln" .. ns.codeHash
end

local function removeFromChatFrames(name)
  local remove = (ChatFrameUtil and ChatFrameUtil.RemoveChannel) or ChatFrame_RemoveChannel
  if not remove then return end
  for i = 1, (NUM_CHAT_WINDOWS or 10) do
    local f = _G["ChatFrame" .. i]
    if f then pcall(remove, f, name) end
  end
end

function Comm:JoinChannel()
  local name = self:ChannelName()
  if not name then return end
  local id = GetChannelName(name)
  if id and id > 0 then
    self.chanId = id
    removeFromChatFrames(name)
    return
  end
  -- (1.5.6) a join already on its way isn't asked again (loading screens hide the channel for a moment)
  if self.joinAttemptAt and GetTime() - self.joinAttemptAt < 20 then return end
  self.joinAttemptAt = GetTime()
  ns.ChannelOp("join gang channel", function()
    if (GetChannelName(name) or 0) > 0 then return end
    if JoinTemporaryChannel then
      pcall(JoinTemporaryChannel, name, ns.db.code)
    elseif JoinChannelByName then
      pcall(JoinChannelByName, name, ns.db.code)
    end
  end)
  -- serveren kan bruke noen sekunder på å slippe oss inn: sjekk hvert sekund i 20 sek
  local tries = 0
  local function check()
    tries = tries + 1
    local cid = GetChannelName(name)
    if cid and cid > 0 then
      self.chanId = cid
      removeFromChatFrames(name)
      ns:Fire("CHANNEL_READY")
    elseif tries < 20 and self:ChannelName() == name then
      C_Timer.After(1, check)
    end
  end
  C_Timer.After(1, check)
end

function Comm:LeaveChannel(oldName)
  if oldName and LeaveChannelByName then ns.ChannelOp("leave " .. oldName, function() pcall(LeaveChannelByName, oldName) end) end
  self.chanId = nil
end

function Comm:RefreshChannelId()
  local name = self:ChannelName()
  if not name then self.chanId = nil return end
  local id = GetChannelName(name)
  self.chanId = (id and id > 0) and id or nil
end
-- (1.4.83) channels moved (joined, left, swapped): the gang channel's number again
ns:On("CHANNEL_UI_UPDATE", function() Comm:RefreshChannelId() end)
ns:On("CHAT_MSG_CHANNEL_NOTICE", function() C_Timer.After(0.5, function() Comm:RefreshChannelId() end) end)

-- Forever (fra 1.60.1) slipper ikke addon-meldinger gjennom egne kanaler: sendingen ser ut
-- til å gå, men ingen får dem. Vi bruker derfor kanalen bare når noen faktisk har sagt fra
-- (HR) at de hører oss der. Hvert 5. minutt prøver vi én melding på kanalen i tilfelle
-- Blizzard åpner den igjen. Kanalen brukes fortsatt til å se hvem som logger på og av.
Comm.PROBE_EVERY = 300
function Comm:ChannelUsable()
  if not self.chanId then return false end
  if self.chanBlockedAt and (ns.Now() - self.chanBlockedAt) < 1800 then return false end
  return self.chanOkAt and (ns.Now() - self.chanOkAt) < 180 or false
end

-- Kanalen er (kanskje) død: send likevel innimellom én prøvemelding der
function Comm:ChannelProbeDue()
  if not self.chanId or self:ChannelUsable() then return false end
  if self.chanBlockedAt and (ns.Now() - self.chanBlockedAt) < 1800 then return false end
  if self.lastProbe and (ns.Now() - self.lastProbe) < self.PROBE_EVERY then return false end
  self.lastProbe = ns.Now()
  return true
end

---------------------------------------------------------------------------
-- Sending med kø (serveren struper addon-meldinger)
---------------------------------------------------------------------------
function Comm:Build(msgType, ...)
  local parts = { ns.PROTO, ns.codeHash or "", msgType }
  local n = select("#", ...)
  for i = 1, n do
    local v = select(i, ...)
    if v == nil then v = "" end
    if type(v) == "boolean" then v = v and "1" or "0" end
    if type(v) == "number" then
      if v == math.floor(v) then v = tostring(v) else v = string.format("%.1f", v) end
    end
    parts[#parts + 1] = (tostring(v):gsub(SEP, "-"))
  end
  local msg = table.concat(parts, SEP)
  if #msg > 250 then msg = msg:sub(1, 250) end
  return msg
end

-- Tilstandsmeldinger (status, statistikk, lister) erstatter en eldre kopi som fortsatt
-- står i køen til samme mottaker i stedet for å legge seg bakerst. Ellers hoper det seg
-- opp mange like meldinger ved oppstart, og chat og «jeg er online» må vente lenge.
local COALESCE = { ST = 2, SS = 2, S2 = 2, S3 = 2, HR = 2, QL = 2, HI = 2, PF = 2, SC = 3,
  LH = 5, AL = 4, PR = 4 } -- tall = hvor mange felt (fra starten) som utgjør nøkkelen
local function coalesceKey(item)
  local parts = {}
  local i = 0
  for field in (item.msg .. "~"):gmatch("([^~]*)~") do
    i = i + 1
    parts[i] = field
    if i >= 8 then break end
  end
  local n = COALESCE[parts[3] or ""]
  if not n then return nil end
  -- PROTO~kode~TYPE~felt…  →  TYPE + de første feltene + kanaltype + mottaker
  local key = { parts[3], item.chatType, tostring(item.target or "") }
  for j = 4, 2 + n do key[#key + 1] = parts[j] or "" end
  return table.concat(key, "|")
end

local KEEP = { HR = true, HI = true, BY = true }
local function enqueue(item, prio)
  prio = prio or 2
  item.prio = prio
  item.born = item.born or GetTime()
  item.mtype = item.mtype or item.msg:match("^[^~]*~[^~]*~([^~]*)")
  -- (1.6.5) heartbeats and hellos aren't held back in instances (else friends think you went offline)
  if KEEP[item.mtype or ""] then item.keep = true end
  local key = coalesceKey(item)
  if key then
    item.ckey = key
    for p = 1, 3 do
      local q = queue[p]
      for i = 1, #q do
        if q[i].ckey == key then
          if p <= prio then
            q[i].msg = item.msg -- nyeste innhold, samme plass i køen
          else
            table.remove(q, i)
            table.insert(queue[prio], item) -- flytt opp til høyere prioritet
          end
          return
        end
      end
    end
  end
  table.insert(queue[prio], item)
  -- (1.6.5) the low queue can't grow without end while it waits for you to leave an instance
  if #queue[3] > 250 then table.remove(queue[3], 1) end
end
Comm._enqueue = enqueue

-- (1.6.5) gang members in your party / raid: one group message reaches them all. Returns the scope,
-- the set of their pids, and whether all of them read the fast prefix.
function Comm:GroupGang()
  if not (IsInGroup and IsInGroup()) then return nil end
  local raid = IsInRaid and IsInRaid()
  local n = (GetNumGroupMembers and GetNumGroupMembers()) or 0
  local names = {}
  for i = 1, (raid and n or math.min(4, n)) do
    local unit = raid and ("raid" .. i) or ("party" .. i)
    local ok, nm = pcall(UnitName, unit)
    if ok and type(nm) == "string" and not ns.isSecret(nm) and nm ~= "" then names[#names + 1] = nm end
  end
  if #names == 0 then return nil end
  local t, pids, any, allFast = ns.Now(), {}, false, true
  for char, r in pairs(ns.db.roster) do
    if r.pid and r.pid ~= ns.pid and r.heard and (t - r.heard) <= self.ONLINE_WINDOW and char:sub(1, 3) ~= "bn:" then
      for _, nm in ipairs(names) do
        if sameChar(char, nm) then
          if not pids[r.pid] then
            pids[r.pid] = true
            any = true
            if not self:Fast(r.pid) then allFast = false end
          end
          break
        end
      end
    end
  end
  if not any then return nil end
  local scope = raid and "RAID" or "PARTY"
  if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) and not IsInGroup(LE_PARTY_CATEGORY_HOME) then
    scope = "INSTANCE_CHAT"
  end
  return scope, pids, allFast
end

-- Send til én mottaker (whisper)
function Comm:SendTo(target, msg, prio, logged)
  if not target or not ns.codeHash then return end
  enqueue({ msg = msg, chatType = "WHISPER", target = target, logged = logged }, prio)
end

-- Send til hele gjengen: kanalen + whisper til venner kanalen ikke når
-- Send til hele gjengen. Gjengkanalen virker bare innenfor én «backend-realm» i
-- Forever (det finnes flere per ruleset), så for hver venn velger vi én vei:
--   1) kanalen, hvis han hører oss der (HR-hjerteslaget i Sync.lua sier fra)
--   2) Battle.net, hvis han er Battle.net-venn (virker på tvers av realm og layer)
--   3) whisper til navnet slik spillet selv oppga det
function Comm:Broadcast(msg, prio, logged)
  if not ns.codeHash then return end
  self:RefreshChannelId()
  if self:ChannelUsable() then
    enqueue({ msg = msg, chatType = "CHANNEL", target = tostring(self.chanId), logged = logged }, prio)
  elseif self:ChannelProbeDue() then
    enqueue({ msg = msg, chatType = "CHANNEL", target = tostring(self.chanId), logged = logged }, 3)
  end
  local t = ns.Now()
  -- (1.6.5) the gang members in your group: one PARTY / RAID message
  local scope, inGroup, allFast = self:GroupGang()
  if scope then
    enqueue({ msg = msg, chatType = scope, fastOK = allFast, logged = logged }, prio)
  end
  inGroup = inGroup or {}
  local groups = {}
  for char, r in pairs(ns.db.roster) do
    if r.heard and (t - r.heard) <= self.ONLINE_WINDOW and not (r.offlineAt and (t - r.offlineAt) < 300)
      and not (r.pid and r.pid == ns.pid) and not (r.pid and inGroup[r.pid]) then
      local key = r.pid or char
      groups[key] = groups[key] or {}
      table.insert(groups[key], { char = char, r = r })
    end
  end
  local covered = {}
  for key, list in pairs(groups) do
    covered[key] = true
    local p = ns.db.people[key]
    local forced = p and p.forceWhisper and (t - p.forceWhisper) < 120
    local chanOK = false
    for _, e in ipairs(list) do
      if e.r.forceWhisper and (t - e.r.forceWhisper) < 120 then forced = true end
      if not e.r.bn and e.r.chan and (t - e.r.chan) < self.CHAN_FRESH then chanOK = true end
    end
    if forced or not chanOK then
      local target = self:BestRoute(list, t)
      if target then enqueue({ msg = msg, chatType = "WHISPER", target = target, logged = logged }, prio) end
    end
  end
  -- viktige meldinger (chat, ding, død …): send også direkte til venner vi bare vet er
  -- online gjennom andre i gjengen (annen layer/realm), så ingen går glipp av dem
  if prio == 1 then
    for pid, p in pairs(ns.db.people) do
      if pid ~= ns.pid and not covered[pid] and not inGroup[pid] and p.via and (t - p.via) < 80 then
        local target = self:TargetFor(p)
        local r = target and ns.db.roster[target]
        if target and not (r and r.offlineAt and (t - r.offlineAt) < 600) then
          enqueue({ msg = msg, chatType = "WHISPER", target = target, logged = logged }, prio)
        end
      end
    end
  end
end

-- Ved utlogging: send «BY» direkte på kanalen og til de vi når direkte (maks 10)
function Comm:SendBye()
  if not ns.codeHash then return end
  local msg = self:Build("BY", ns.pid)
  self:RefreshChannelId()
  if self:ChannelUsable() then pcall(C_ChatInfo.SendAddonMessage, ns.PREFIX, msg, "CHANNEL", tostring(self.chanId)) end
  local t, n, done = ns.Now(), 0, {}
  for char, r in pairs(ns.db.roster) do
    if n < 10 and r.heard and (t - r.heard) < 120 and not (r.chan and (t - r.chan) < self.CHAN_FRESH)
      and not done[r.pid or char] then
      done[r.pid or char] = true
      n = n + 1
      if char:sub(1, 3) == "bn:" then
        local fn = (C_BattleNet and C_BattleNet.SendGameData) or BNSendGameData
        if fn then pcall(fn, tonumber(char:sub(4)), ns.PREFIX, msg) end
      else
        pcall(C_ChatInfo.SendAddonMessage, ns.PREFIX, msg, "WHISPER", r.whisperAs or char)
      end
    end
  end
end

-- Beste direkte vei til en venn blant flere roster-oppføringer: Battle.net først
function Comm:BestRoute(list, t)
  t = t or ns.Now()
  local best, bestT
  for _, e in ipairs(list) do
    if e.r.bn and e.r.heard and (t - e.r.heard) < 150 then return e.char end
  end
  for _, e in ipairs(list) do
    if not e.r.bn and not (e.r.noWhisper and (t - e.r.noWhisper) < 600) then
      local h = e.r.heard or 0
      if not bestT or h > bestT then best, bestT = e.char, h end
    end
  end
  return best
end

-- Navnet andre kan hviske til (Forever: «Fornavn Etternavn», uten realm)
function ns.WhisperName(p)
  if not p then return nil end
  if p.whisperTo then return p.whisperTo end
  local n = (p.live and p.live.char) or p.main
  return n and ns.ShortName(n) or nil
end

-- Hvor sender vi direkte til en person? (Battle.net, ellers navnet spillet ga oss)
function Comm:TargetFor(p)
  if not p then return nil end
  local list, t = {}, ns.Now()
  for char, r in pairs(ns.db.roster) do
    if r.pid == p.pid then table.insert(list, { char = char, r = r }) end
  end
  -- I Forever er whisper-navnet «Fornavn Etternavn» uten realm
  local fallback = p.whisperTo or (p.live and p.live.char) or p.main
  if fallback and fallback:sub(1, 3) ~= "bn:" and not p.whisperTo then fallback = ns.ShortName(fallback) end
  return self:BestRoute(list, t) or fallback
end

-- (1.5.1) the way to reach one friend directly: the best route Chillan knows (Battle.net, the name the
-- game gave us), else the whisper name
function ns.RouteTo(p)
  if not p then return nil end
  -- a Battle.net route heard from lately reaches them on any character and any backend realm; a
  -- character name can be one they've logged off, or on a realm whispers don't reach
  local t, best, bestT = ns.Now(), nil, 0
  for char, r in pairs(ns.db.roster or {}) do
    if r.pid == p.pid and char:sub(1, 3) == "bn:" and r.heard and (t - r.heard) < 300 and r.heard > bestT then
      best, bestT = char, r.heard
    end
  end
  if best then return best end
  -- else a character name we've had a whisper from lately (so whispers work both ways)
  for char, r in pairs(ns.db.roster or {}) do
    if r.pid == p.pid and char:sub(1, 3) ~= "bn:" and r.whisper and (t - r.whisper) < 300 and r.whisper > bestT
      and not (r.offlineAt and (t - r.offlineAt) < 300) and not (r.noWhisper and (t - r.noWhisper) < 600) then
      best, bestT = char, r.whisper
    end
  end
  return best or (Comm.TargetFor and Comm:TargetFor(p)) or ns.WhisperName(p)
end

-- Vennen er online, men vi har ikke hørt ham på kanalen nylig (f.eks. annen layer)
Comm.CHAN_FRESH = 45
Comm.ONLINE_WINDOW = 120
function Comm:NeedsWhisper(r, t)
  t = t or ns.Now()
  if not r.heard or (t - r.heard) > self.ONLINE_WINDOW then return false end
  if r.offlineAt and (t - r.offlineAt) < 300 then return false end
  -- vennen har sagt fra (HR) at han ikke hører oss på kanalen
  if r.forceWhisper and (t - r.forceWhisper) < 120 then return true end
  return not (r.chan and (t - r.chan) < self.CHAN_FRESH)
end

-- Ny sone/layer: sjekk at vi fortsatt er i kanalen og si et kort hei.
-- (HR-hjerteslaget i Sync.lua oppdager selv om noen ikke hører oss lenger,
-- så vi trenger ikke hviske til alle ved hvert sonebytte – det ga mye trafikk
-- og forsinket chatten.)
local lastWorldChange = 0
function Comm:OnWorldChanged()
  if not ns.codeHash then return end
  -- byttet vi backend-realm (f.eks. ved å gå i gruppe med noen på den andre)? Da er
  -- gjengkanalen en annen: glem hvem vi hørte på kanalen og si fra med en gang (HR)
  local realm = ns.S(GetNormalizedRealmName)
  if realm and self.lastRealm and realm ~= self.lastRealm then
    for _, r in pairs(ns.db.roster) do r.chan = nil end
    myFull = nil
    lastWorldChange = 0
    C_Timer.After(4, function() if ns.Sync then ns.Sync:Send() end end)
  end
  if realm then self.lastRealm = realm end
  if (GetTime() - lastWorldChange) < 15 then return end
  lastWorldChange = GetTime()
  self:RefreshChannelId()
  if not self.chanId then self:JoinChannel() end
  C_Timer.After(2, function()
    -- 0 = bare ny sone/layer: de andre trenger ikke sende all statistikk på nytt
    local msg = Comm:Build("HI", ns.pid, Comm:MyFull(), 0, ns.VERSION)
    Comm:RefreshChannelId()
    if Comm:ChannelUsable() then
      enqueue({ msg = msg, chatType = "CHANNEL", target = tostring(Comm.chanId) }, 1)
    else
      -- uten kanal: hvisk til de vi har hørt nylig
      local t = ns.Now()
      for char, r in pairs(ns.db.roster) do
        if r.heard and (t - r.heard) < 600 and not (r.offlineAt and (t - r.offlineAt) < 300) then
          enqueue({ msg = msg, chatType = "WHISPER", target = char }, 1)
        end
      end
    end
    ns.Tracker:SendStatus(1)
  end)
end

-- Bare til kanalen (brukes for å tipse om venner som bare nås via whisper)
function Comm:SendChannel(msg, prio)
  self:RefreshChannelId()
  if self:ChannelUsable() and ns.codeHash then
    enqueue({ msg = msg, chatType = "CHANNEL", target = tostring(self.chanId) }, prio)
  end
end

-- Send til gruppe/guild i tillegg (brukes kun for "hei" for å finne hverandre)
function Comm:SendScope(msg, scope, prio)
  enqueue({ msg = msg, chatType = scope }, prio)
end

-- Battle.net-melding (virker mellom Battle.net-venner uansett realm og layer)
local function sendBN(id, msg)
  local fn = (C_BattleNet and C_BattleNet.SendGameData) or BNSendGameData
  if not fn or not id then return false, true end
  local ok, result = pcall(fn, id, ns.PREFIX, msg)
  if not ok then Comm.stats.failed = Comm.stats.failed + 1 Comm.stats.lastErr = "BN: " .. tostring(result) return false, true end
  if result == nil or result == 0 or result == true then
    Comm.stats.sent = Comm.stats.sent + 1
    Comm.stats.sentBN = (Comm.stats.sentBN or 0) + 1
    return true
  end
  if result == 3 or result == 8 then return false, false end -- struping: prøv igjen
  if result == 11 then return false, false, true end            -- encounter lockdown: wait
  Comm.stats.failed = Comm.stats.failed + 1
  Comm.stats.lastErr = "BN: " .. tostring(result)
  return false, true
end

-- Midnight engine (12.0): during an instance encounter the game refuses addon messages
-- (result 11 AddOnMessageLockdown, or C_ChatInfo.InChatMessagingLockdown() is true). Messages
-- then wait in the queue until the lockdown ends, instead of being thrown away.
local LOCKDOWN = (Enum and Enum.SendAddonMessageResult and Enum.SendAddonMessageResult.AddOnMessageLockdown) or 11
function Comm:InLockdown()
  local f = C_ChatInfo and C_ChatInfo.InChatMessagingLockdown
  if not f then return false end
  local ok, locked = pcall(f)
  return ok and locked == true
end

-- (1.6.5) which prefix a queued message goes on: chat and events (priority 1) on the fast one when the
-- receiver reads it, the rest on the normal one
local function prefixFor(item)
  if item.prio ~= 1 then return ns.PREFIX end
  if item.chatType == "WHISPER" then
    local r = ns.db.roster[item.target]
    return (r and Comm:Fast(r.pid)) and ns.PREFIX_FAST or ns.PREFIX
  end
  if item.fastOK then return ns.PREFIX_FAST end
  return ns.PREFIX
end
-- the allowance a message uses: nil = not limited (whispers outside instances)
local function costKey(item, prefix)
  if item.chatType == "WHISPER" and type(item.target) == "string" and item.target:sub(1, 3) == "bn:" then return "BN" end
  if item.chatType == "WHISPER" and not inInstance() then return nil end
  return prefix
end
Comm._prefixFor, Comm._costKey = prefixFor, costKey

-- returns sent, drop, locked, throttled
local function trySend(item, prefix)
  prefix = prefix or ns.PREFIX
  if item.chatType == "WHISPER" and type(item.target) == "string" and item.target:sub(1, 3) == "bn:" then
    local fn = (C_BattleNet and C_BattleNet.SendGameData) or BNSendGameData
    if not fn then return false, true end
    local ok, result = pcall(fn, tonumber(item.target:sub(4)), prefix, item.msg)
    if not ok then Comm.stats.failed = Comm.stats.failed + 1 Comm.stats.lastErr = "BN: " .. tostring(result) return false, true end
    if result == nil or result == 0 or result == true then
      Comm.stats.sent = Comm.stats.sent + 1
      Comm.stats.sentBN = (Comm.stats.sentBN or 0) + 1
      return true
    end
    if result == 3 or result == 8 then return false, false, false, true end
    if result == 11 then return false, false, true end
    Comm.stats.failed = Comm.stats.failed + 1
    Comm.stats.lastErr = "BN: " .. tostring(result)
    return false, true
  end
  -- ikke hvisk til noen som nettopp viste seg å være offline (de sier hei selv når de logger på)
  local target = item.target
  if item.chatType == "WHISPER" then
    local r = ns.db.roster[item.target]
    if r and r.offlineAt and (ns.Now() - r.offlineAt) < 300 and not item.hello then return false, true end
    -- whisper-navnet virker ikke for denne karakteren (vi hører ham bare på kanalen)
    if r and r.noWhisper and (ns.Now() - r.noWhisper) < 600 then return false, true end
    -- prøv navnet uten realm hvis det fullstendige navnet ikke ble funnet
    if r and r.whisperAs then target = r.whisperAs end
  end
  -- (1.4.83) the gang channel's number looked up now, by its name: a stored number can belong to
  -- another channel after channels swap places (it went to General: "not permitted in this channel")
  if item.chatType == "CHANNEL" then
    Comm:RefreshChannelId()
    if not Comm.chanId then return false, true end
    target = tostring(Comm.chanId)
  end
  -- (1.6.5) a group message to a group you've left: drop it
  if (item.chatType == "PARTY" or item.chatType == "RAID" or item.chatType == "INSTANCE_CHAT") and not (IsInGroup and IsInGroup()) then
    return false, true
  end
  local fn = item.logged and C_ChatInfo.SendAddonMessageLogged or C_ChatInfo.SendAddonMessage
  if not fn then fn = C_ChatInfo.SendAddonMessage end
  if item.chatType == "WHISPER" then
    recentWhispers[norm(target)] = now()
    recentWhispers[norm(ns.ShortName(target))] = now()
    Comm.lastTarget = Comm.lastTarget or {}
    Comm.lastTarget[norm(ns.ShortName(target))] = item.target
  end
  local tgt = (item.chatType == "WHISPER" or item.chatType == "CHANNEL") and target or nil
  local ok, result = pcall(fn, prefix, item.msg, item.chatType, tgt)
  if not ok then Comm.stats.failed = Comm.stats.failed + 1 Comm.stats.lastErr = tostring(result) return false, true end
  if result == nil or result == true or result == 0 then Comm.stats.sent = Comm.stats.sent + 1 return true end
  if result == LOCKDOWN then
    Comm.stats.lockdown = (Comm.stats.lockdown or 0) + 1
    return false, false, true
  end
  if item.chatType == "CHANNEL" and result == 7 then
    Comm.chanBlockedAt = ns.Now() -- InvalidChannel: kanalen tar ikke imot addon-meldinger
    return false, true
  end
  if result == 12 then return false, true end -- TargetOffline
  Comm.stats.failed = Comm.stats.failed + 1
  Comm.stats.lastErr = tostring(result)
  if result == 3 or result == 8 or result == 9 or result == false then return false, false, false, true end
  return false, true -- andre feil (f.eks. mottaker ikke gyldig): forkast
end
Comm._trySend = trySend

-- (1.6.5) the queue: up to 10 sends a second, each from its own allowance (a message that has to wait
-- for its prefix doesn't hold up one that can go). Chat is never thrown away for being throttled; it
-- keeps trying for two minutes. During a boss fight (the game's lockdown) group messages and whispers
-- wait; Battle.net ones still try, in case the game lets them through.
local ticker = CreateFrame("Frame")
local elapsedSend = 0
local wasLocked, lockStart = false, nil
local function pickAndSend()
  local t = now()
  local inst = inInstance()
  local locked = (Comm.lockedUntil and t < Comm.lockedUntil) or Comm:InLockdown()
  -- the boss fight just ended: ask what we missed
  if locked and not wasLocked then lockStart = ns.Now() end
  if wasLocked and not locked then
    local since = lockStart
    C_Timer.After(2, function() if Comm.CatchUp then Comm:CatchUp(since, "lockdown") end end)
  end
  wasLocked = locked and true or false
  for p = 1, 3 do
    local q = queue[p]
    for i = 1, #q do
      local item = q[i]
      local ready = not item.notBefore or item.notBefore <= t
      -- the low queue waits until you're out of the instance (heartbeats and hellos excepted)
      if ready and p == 3 and inst and not item.keep then ready = false end
      local isBN = item.chatType == "WHISPER" and type(item.target) == "string" and item.target:sub(1, 3) == "bn:"
      if ready and locked and not isBN then ready = false end
      if ready and isBN and Comm.bnLockedUntil and t < Comm.bnLockedUntil then ready = false end
      local prefix, key, b
      if ready then
        prefix = prefixFor(item)
        key = costKey(item, prefix)
        if key then
          b = bucket(key)
          -- the normal prefix keeps a few for status: the low queue only goes with 3 or more left
          if b.tok < ((p == 3) and 3 or 1) then ready = false end
        end
      end
      if ready then
        local sent, drop, lockedNow, throttled = trySend(item, prefix)
        if lockedNow then
          if isBN then Comm.bnLockedUntil = GetTime() + 2 Comm.stats.bnLocked = (Comm.stats.bnLocked or 0) + 1
          else Comm.lockedUntil = GetTime() + 2 end
          return
        end
        if sent then
          table.remove(q, i)
          if b then b.tok = b.tok - 1 end
          if isBN and locked then Comm.stats.bnThroughLock = (Comm.stats.bnThroughLock or 0) + 1 end
          if p == 1 then
            table.insert(Comm.waits, GetTime() - (item.born or GetTime()))
            if #Comm.waits > 20 then table.remove(Comm.waits, 1) end
          end
        elseif drop then
          table.remove(q, i)
        else
          item.tries = (item.tries or 0) + 1
          if throttled and b then b.tok = 0 end
          if throttled and not b then Comm.whisperCool = GetTime() + 1 end
          -- chat keeps trying (two minutes); the rest gives up after 4 tries
          local giveUp
          if p == 1 then giveUp = (GetTime() - (item.born or 0)) > 120 else giveUp = item.tries > 4 end
          if giveUp then
            table.remove(q, i)
            Comm.stats.gaveUp = (Comm.stats.gaveUp or 0) + 1
          else
            item.notBefore = t + math.min(5, item.tries)
          end
        end
        return
      end
    end
  end
end
Comm._pickAndSend = pickAndSend
ticker:SetScript("OnUpdate", function(_, dt)
  elapsedSend = elapsedSend + dt
  if elapsedSend < 0.1 then return end
  elapsedSend = 0
  if Comm.whisperCool and GetTime() < Comm.whisperCool then return end
  pickAndSend()
end)

-- Rydd gamle meldings-IDer (de trengs bare for å hindre dobbel visning)
C_Timer.NewTicker(600, function()
  local cutoff = ns.Now() - 3600
  for id, at in pairs(seenIds) do if at < cutoff then seenIds[id] = nil end end
  for k, at in pairs(recentWhispers) do if now() - at > 60 then recentWhispers[k] = nil end end
end)

function Comm:QueueSize()
  return #queue[1] + #queue[2] + #queue[3]
end

---------------------------------------------------------------------------
-- Mottak
---------------------------------------------------------------------------
Comm.handlers = {}
function Comm:Handle(msgType, fn) self.handlers[msgType] = fn end

-- Videresending: hendelser vi får via whisper fra en venn som ikke er i
-- kanalen (f.eks. annen layer), sendes videre på kanalen så alle får dem.
local RELAY = { EV = true, CH = true, RX = true, MT = true, PO = true, PV = true, AV = true, AR = true, EN = true }
local relaySeen, relayDone = {}, {}
local function relayKey(t, f)
  if t == "RX" or t == "PV" or t == "AR" then return t .. (f[4] or "") .. (f[5] or "") end
  return t .. (f[4] or "")
end

local function maybeRelay(msgType, f, text, channel)
  if not RELAY[msgType] then return end
  -- gamle meldinger (synk/historikk) skal ikke ut på kanalen igjen
  if (msgType == "CH" and (tonumber(f[7]) or 0) > 90) or (msgType == "EV" and (tonumber(f[8]) or 0) > 90) then return end
  local key = relayKey(msgType, f)
  if channel ~= "WHISPER" then
    relaySeen[key] = GetTime()
    return
  end
  if relaySeen[key] or relayDone[key] then return end
  Comm:RefreshChannelId()
  if not Comm:ChannelUsable() then return end
  relayDone[key] = true
  -- litt tilfeldig ventetid, så bare én i gjengen trenger å videresende
  C_Timer.After(0.4 + math.random() * 2.5, function()
    if relaySeen[key] then return end
    Comm:RefreshChannelId()
    if Comm:ChannelUsable() then
      enqueue({ msg = text, chatType = "CHANNEL", target = tostring(Comm.chanId) }, 2)
      relaySeen[key] = GetTime()
    end
  end)
end

-- Tellere til /chill debug: viser om vi får meldinger i det hele tatt, og om de er fra en annen kode
Comm.stats = { recv = 0, recvChan = 0, recvWhisper = 0, otherCode = 0, otherProto = 0, sent = 0, failed = 0 }

local function onAddonMessage(prefix, text, channel, sender, isBN)
  -- (1.6.5) a message the game won't let us read (boss fight, some instances): counted, and asked for
  -- again afterwards (Comm:CatchUp)
  if ns.isSecret(prefix) or ns.isSecret(text) or ns.isSecret(sender) then
    local st0 = Comm.stats
    st0.secret = (st0.secret or 0) + 1
    Comm.missedAt = Comm.missedAt or ns.Now()
    Comm.lastMissed = ns.Now()
    return
  end
  if prefix ~= ns.PREFIX and prefix ~= ns.PREFIX_FAST and not (ns.MARKET_PREFIX and ns.MARKET_PREFIX[prefix]) then return end
  if type(text) ~= "string" or type(sender) ~= "string" then return end
  if Comm:IsMe(sender) then return end
  local f = ns.Split(text, SEP)
  local st = Comm.stats
  if f[1] ~= ns.PROTO then st.otherProto = st.otherProto + 1 return end
  if not ns.codeHash or f[2] ~= ns.codeHash then
    st.otherCode = st.otherCode + 1
    st.otherCodeFrom = sender
    return
  end
  st.recv = st.recv + 1
  if channel == "WHISPER" then st.recvWhisper = st.recvWhisper + 1 else st.recvChan = st.recvChan + 1 end
  local msgType = f[3]
  -- husk hvordan vi når denne karakteren
  local r = ns.db.roster[sender]
  if not r then r = {} ns.db.roster[sender] = r end
  r.heard = ns.Now()
  r.offlineAt = nil
  if isBN then
    r.bn = true
    st.recvBN = (st.recvBN or 0) + 1
  end
  -- (1.6.5) a group message counts as direct (like a whisper), not as the gang channel
  if channel == "PARTY" or channel == "RAID" or channel == "INSTANCE_CHAT" then
    r.party = ns.Now()
    st.recvGroup = (st.recvGroup or 0) + 1
    channel = "WHISPER"
  end
  if prefix == ns.PREFIX_FAST then st.recvFast = (st.recvFast or 0) + 1 end
  if channel == "WHISPER" then
    r.whisper = ns.Now()
    -- (om vennen hører oss på kanalen avgjøres av HR-hjerteslaget i Sync.lua –
    -- å nullstille r.chan her fikk to venner til å hviske til hverandre for alltid)
  else
    r.chan = ns.Now()
  end
  -- (1.4.82) a player the admin removed: dropped (and told), until they type the code again
  if r.pid and ns.Gang and ns.Gang:Drop(r.pid, msgType, sender) then return end
  local fields = {}
  for i = 4, #f do fields[#fields + 1] = f[i] end
  local h = Comm.handlers[msgType]
  if h then
    local ok, err = pcall(h, fields, sender, channel)
    if not ok and ns.debug then ns.Print("error in", msgType, err) end
  end
  maybeRelay(msgType, f, text, channel)
end

-- Tips gjengen jevnlig om venner som bare nås via whisper, så alle får kontakt
function Comm:GossipWhisperPeers()
  self:RefreshChannelId()
  if not self:ChannelUsable() or not ns.codeHash then return end
  local t, n, told = ns.Now(), 0, {}
  for char, r in pairs(ns.db.roster) do
    if r.pid and not told[r.pid] and r.heard and (t - r.heard) < 120 and r.whisper and (t - r.whisper) < 120
      and not (r.chan and (t - r.chan) < self.CHAN_FRESH) and n < 10 then
      local p = ns.db.people[r.pid]
      local name = (not r.bn) and char or ns.WhisperName(p)
      if name and name:sub(1, 3) ~= "bn:" then
        self:SendChannel(self:Build("RO", r.pid, name), 3)
        told[r.pid] = true
        n = n + 1
      end
    end
  end
end

ns:On("CHAT_MSG_ADDON", onAddonMessage)
ns:On("BN_CHAT_MSG_ADDON", function(prefix, text, _, senderID)
  if ns.isSecret(senderID) or type(senderID) ~= "number" then return end
  onAddonMessage(prefix, text, "WHISPER", "bn:" .. senderID, true)
end)
ns:On("CHAT_MSG_ADDON_LOGGED", onAddonMessage)

---------------------------------------------------------------------------
-- Skjul systemmeldinger om at offline venner ikke finnes, og kanal-varsler
---------------------------------------------------------------------------
local notFoundPatterns = {}
local function buildPatterns()
  for _, key in ipairs({ "ERR_CHAT_PLAYER_NOT_FOUND_S", "ERR_FRIEND_NOT_FOUND" }) do
    local s = _G[key]
    if type(s) == "string" then
      local pat = s:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%s", "(.+)")
      notFoundPatterns[#notFoundPatterns + 1] = "^" .. pat .. "$"
    end
  end
  -- reserve hvis spillet har en annen tekst enn vi forventer
  notFoundPatterns[#notFoundPatterns + 1] = "^No player named '(.+)' is currently playing%.?$"
end

-- En venn vi hvisket til er ikke pålogget: slutt å hviske og vis ham som offline
function Comm:MarkOffline(name)
  -- bare oppføringen vi faktisk hvisket til (ikke en annen skrivemåte av samme navn som virker)
  local exact = self.lastTarget and self.lastTarget[norm(ns.ShortName(name))]
  for char, r in pairs(ns.db.roster) do
    if (exact and char == exact) or (not exact and sameChar(char, name)) then
      r.offlineAt = ns.Now()
      -- hører vi ham fortsatt på kanalen, er han ikke offline – det er whisper-navnet
      -- som ikke virker. Da slutter vi bare å hviske (ellers blir det spam).
      if r.chan and (ns.Now() - r.chan) < 60 then
        local short = ns.ShortName(char)
        if not r.whisperAs and short ~= char then
          r.whisperAs = short
          r.offlineAt = nil
        else
          r.noWhisper = ns.Now()
        end
      else
        r.heard = nil
        -- vis ham offline bare hvis vi ikke har hørt ham på en annen vei det siste minuttet
        if r.pid then
          local p = ns.db.people[r.pid]
          local alive = false
          for c2, r2 in pairs(ns.db.roster) do
            if c2 ~= char and r2.pid == r.pid and r2.heard and (ns.Now() - r2.heard) < 60 then alive = true end
          end
          if p and not alive and p.live and p.live.char and sameChar(p.live.char, name) then
            p.heard = nil
            p.via = nil
            ns:MarkDirty()
          end
        end
      end
    end
  end
end

-- Er dette en av gjengens karakterer (eller noen vi nettopp hvisket til)?
local function isOurs(who)
  local t = recentWhispers[norm(who)] or recentWhispers[norm(ns.ShortName(who))]
  if t and (now() - t) < 60 then return true end
  for char in pairs(ns.db.roster) do
    if sameChar(char, who) then return true end
  end
  return false
end

local function notFoundName(msg)
  if type(msg) ~= "string" or ns.isSecret(msg) then return nil end
  for _, pat in ipairs(notFoundPatterns) do
    local who = msg:match(pat)
    if who then return who end
  end
end

local function systemFilter(_, _, msg, ...)
  local who = notFoundName(msg)
  if who and isOurs(who) then return true end
  return false
end

-- Uavhengig av filteret: merk vennen som offline så vi slutter å hviske (stopper spammen)
ns:On("CHAT_MSG_SYSTEM", function(msg)
  local who = notFoundName(msg)
  if who and isOurs(who) then Comm:MarkOffline(who) end
end)

local function channelNoticeFilter(_, event, ...)
  local name = Comm:ChannelName()
  if not name then return false end
  for i = 1, select("#", ...) do
    local v = select(i, ...)
    if type(v) == "string" and not ns.isSecret(v) and v:lower():find(name, 1, true) then
      -- husk hva serveren svarte, så /chill debug kan si hvorfor kanalen ikke virker
      local notice = select(1, ...)
      if event == "CHAT_MSG_CHANNEL_NOTICE" and type(notice) == "string" and not ns.isSecret(notice) then
        Comm.lastNotice = notice
        Comm.lastNoticeAt = ns.Now()
      end
      return true
    end
  end
  return false
end

-- Antall chat-kanaler du er med i (WoW har en grense på 10)
function Comm:ChannelCount()
  if not GetChannelList then return nil end
  local list = { GetChannelList() }
  return math.floor(#list / 3)
end

local NOTICE_TEXT = {
  YOU_JOINED = "connected", YOU_CHANGED = "connected",
  WRONG_PASSWORD = "wrong password – check that the gang code is exactly the same",
  BANNED = "banned from the channel", NOT_MEMBER = "not a member",
  TRIAL_RESTRICTED = "trial accounts can't use chat channels",
  INVALID_NAME = "invalid channel name", THROTTLED = "too many attempts – wait a bit",
  YOU_LEFT = "left the channel", SUSPENDED = "the channel is temporarily unavailable",
}
function Comm:ChannelStatusText()
  self:RefreshChannelId()
  if self.chanId then
    if self:ChannelUsable() then return "connected (id " .. self.chanId .. ")" end
    return "connected (id " .. self.chanId .. ") · used for who logs on/off – the game blocks addon messages in channels, so everything goes by whisper"
  end
  local parts = { "not connected" }
  if self.lastNotice then parts[#parts + 1] = "server said: " .. (NOTICE_TEXT[self.lastNotice] or self.lastNotice) end
  local n = self:ChannelCount()
  if n and n >= 10 then parts[#parts + 1] = "you are in " .. n .. " channels (max 10) – leave one" end
  if not self.lastNotice and not (n and n >= 10) then parts[#parts + 1] = "no answer from the server – try /chill channel" end
  return table.concat(parts, " · ")
end

-- Koble til på nytt (brukes av /chill kanal og automatisk hvert minutt)
function Comm:Reconnect()
  local name = self:ChannelName()
  if not name then return end
  self:RefreshChannelId()
  if self.chanId then return end
  self:JoinChannel()
end

-- Noen i gjengen logget på (eller kom inn i kanalen): si hei direkte med en gang.
-- Noen forsvant fra kanalen: send et lite «hei» – er han logget av, svarer serveren
-- «No player named …», og da vises han som offline med en gang (meldingen skjules).
local presencePinged = {}
local function onChannelPresence(joined, playerName, chanBase, chanText)
  local name = Comm:ChannelName()
  if not name or not ns.codeHash or type(playerName) ~= "string" or playerName == "" then return end
  name = name:lower()
  if ns.isSecret(playerName) then return end
  local base = (type(chanBase) == "string" and not ns.isSecret(chanBase)) and chanBase or ""
  local txt = (type(chanText) == "string" and not ns.isSecret(chanText)) and chanText or ""
  if not (base:lower() == name or txt:lower():find(name, 1, true)) then return end
  if Comm:IsMe(playerName) then return end
  local key = norm(playerName) .. (joined and "j" or "l")
  if presencePinged[key] and (now() - presencePinged[key]) < 20 then return end
  presencePinged[key] = now()
  local delay = joined and 1.5 or 4
  C_Timer.After(delay, function()
    local r = ns.db.roster[playerName]
    if joined and r then r.offlineAt = nil end
    if not joined and r and r.heard and (ns.Now() - r.heard) < 5 then return end
    enqueue({ msg = Comm:Build("HI", ns.pid, Comm:MyFull(), joined and 1 or 0, ns.VERSION),
      chatType = "WHISPER", target = playerName, hello = true }, 1)
  end)
end
ns:On("CHAT_MSG_CHANNEL_JOIN", function(_, playerName, _, chanText, _, _, _, _, chanBase)
  onChannelPresence(true, playerName, chanBase, chanText)
end)
ns:On("CHAT_MSG_CHANNEL_LEAVE", function(_, playerName, _, chanText, _, _, _, _, chanBase)
  onChannelPresence(false, playerName, chanBase, chanText)
end)
-- «ikke tillatt i denne kanalen» = kanalen slipper ikke gjennom addon-meldinger
ns:On("CHAT_MSG_CHANNEL_NOTICE", function(notice, _, _, chanText, _, _, _, _, chanBase)
  local name = Comm:ChannelName()
  if not name or type(notice) ~= "string" or ns.isSecret(notice) then return end
  name = name:lower()
  local base = (type(chanBase) == "string" and not ns.isSecret(chanBase)) and chanBase:lower() or ""
  local txt = (type(chanText) == "string" and not ns.isSecret(chanText)) and chanText:lower() or ""
  if (base == name or txt:find(name, 1, true)) and notice:find("NOT_ALLOWED", 1, true) then
    Comm.chanBlockedAt = ns.Now()
  end
end)

function Comm:InstallFilters()
  buildPatterns()
  -- registrer i begge filter-API-ene som finnes (navnet har flyttet seg mellom versjoner)
  local adders = {}
  if ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter then adders[#adders + 1] = ChatFrameUtil.AddMessageEventFilter end
  if ChatFrame_AddMessageEventFilter and ChatFrame_AddMessageEventFilter ~= adders[1] then adders[#adders + 1] = ChatFrame_AddMessageEventFilter end
  for _, add in ipairs(adders) do
    pcall(add, "CHAT_MSG_SYSTEM", systemFilter)
    pcall(add, "CHAT_MSG_CHANNEL_NOTICE", channelNoticeFilter)
    pcall(add, "CHAT_MSG_CHANNEL_NOTICE_USER", channelNoticeFilter)
    pcall(add, "CHAT_MSG_CHANNEL_JOIN", channelNoticeFilter)
    pcall(add, "CHAT_MSG_CHANNEL_LEAVE", channelNoticeFilter)
  end
end

function Comm:Init()
  if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
    C_ChatInfo.RegisterAddonMessagePrefix(ns.PREFIX)
    C_ChatInfo.RegisterAddonMessagePrefix(ns.PREFIX_FAST)
    -- (1.4.26) prices travel on their own prefixes, so they get their own send allowance and never
    -- hold up chat or status messages
    for pre in pairs(ns.MARKET_PREFIX or {}) do C_ChatInfo.RegisterAddonMessagePrefix(pre) end
  end
  self:InstallFilters()
end
