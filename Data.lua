-- Chillan? – receiving and storing everything the gang shares
local ADDON, ns = ...
local Data = {}
ns.Data = Data
local Comm = ns.Comm

local loginAt = 0
local syncedFrom = nil

local function num(v) return tonumber(v) end
-- (1.4.87) a passed-along message (Relay.lua) is as old as the owner's copy: stamp with its time
local function rnow() return ns.Now() - (ns.relayAge or 0) end
local function ago2t(v) return rnow() - (tonumber(v) or 0) end
local function fresh(t) return (ns.Now() - t) < 180 end

local function quiet()
  -- det første minuttet etter innlogging kommer mye på en gang: ingen popup-spam
  return (GetTime() - loginAt) < 60
end

---------------------------------------------------------------------------
-- Status og statistikk fra andre
---------------------------------------------------------------------------
Comm:Handle("ST", function(f, sender, channel)
  local pid = f[1]
  if not pid or pid == ns.pid then return end
  local p = ns:GetPerson(pid, true)
  local wasOnline = ns:IsOnline(p)
  local wasDirect = p.heard and (ns.Now() - p.heard) < 100
  local char = f[2] ~= "" and f[2] or sender
  local c = p.chars[char] or {}
  p.chars[char] = c
  c.name = ns.ShortName(char)
  c.class, c.race, c.level = f[3], f[4], num(f[5]) or c.level
  p.main = char
  local L = p.live or {}
  p.live = L
  L.char = char
  L.zone, L.sub, L.status = f[6], f[7], f[8]
  L.session = ns.Now() - (num(f[9]) or 0)
  L.inInst = f[10] == "1"
  L.mapID = num(f[11])
  L.x = num(f[12]) and num(f[12]) / 1000 or nil
  L.y = num(f[13]) and num(f[13]) / 1000 or nil
  L.cont, L.wx, L.wy = num(f[14]), num(f[15]), num(f[16])
  -- fullt karakternavn (Forever: fornavn + etternavn) fra eldre klienter kan mangle
  if f[17] and f[17] ~= "" and (f[18] and f[18] ~= "") then c.name = f[17] end
  if f[18] and f[18] ~= "" then p.version = f[18] Data:CheckVersion(f[18], pid) end
  if f[19] and f[19] ~= "" then p.alias = f[19] end
  -- layer (0.28+): what this friend last read from the creatures around them
  if f[20] ~= nil then L.layer = (f[20] ~= "" and not L.inInst) and f[20] or nil end
  p.heard = ns.Now()
  p.lastSeen = ns.Now()
  local r = ns.db.roster[sender]
  if r then r.pid = pid end
  -- navnet slik spillet selv oppga det er det som virker for whisper
  if sender:sub(1, 3) ~= "bn:" then p.whisperTo = sender end
  -- «logget på» bare når han faktisk nettopp logget på (økten hans er fersk), ikke når
  -- vi selv logger inn eller når han dukker opp igjen etter et layer-/serverbytte.
  -- Hver økt varsles maks én gang.
  local sessAge = num(f[9]) or 0
  local sessKey = math.floor((ns.Now() - sessAge) / 60)
  local freshLogin = sessAge < 150 and p.announcedSession ~= sessKey and not quiet()
    and (not p.announcedSession or math.abs(sessKey - p.announcedSession) > 2)
  p.announcedSession = sessKey
  if not wasOnline and freshLogin then
    -- back within a minute of "logging out" = a /reload: no sound
    local reload = p.byeAt and ns.Now() - p.byeAt < 60
    if ns.db.settings.presenceSound and not reload and not InCombatLockdown() then ns.Sound("online", pid) end
    do
      ns:Fire("ACTIVITY", ns.UI.InlineIcon("Login", ns.C.green, 13) .. "  " .. ns:PersonLabel(p) .. ns.Colorize(" logged in" .. ((L.zone and L.zone ~= "") and (" · " .. L.zone) or ""), ns.C.text2))
      ns:Fire("FEEDEVENT", ns.UI.InlineIcon("Login", ns.C.green, 12) .. "  " .. ns:ShortWho(p) .. ns.Colorize(" logged in", ns.C.text2))
    end
    if ns.db.settings.onlineToasts then
      ns:Fire("TOAST", { kind = "online", pid = pid,
        title = ns:PersonLabel(p) .. " logged in",
        text = (c.level and ("Lvl " .. c.level .. " · ") or "") .. (L.zone or "") })
    end
  end
  if not wasDirect then
    -- ny venn på nett: svar med vår status med en gang, så han ser oss også
    Comm:SendTo(sender, ns.Tracker:BuildST(), 1)
    -- send våre egne data og hent historikk ved behov
    Data:OnPeerOnline(pid, sender)
    if not Data.sentTo then Data.sentTo = {} end
    if not Data.sentTo[pid] then
      Data.sentTo[pid] = true
      Comm:SendTo(sender, ns.Tracker:BuildSS(), 3)
      Comm:SendTo(sender, ns.Tracker:BuildS2(), 3)
      Comm:SendTo(sender, ns.Tracker:BuildS3(), 3)
      ns.Ach:SendList(sender)
      ns.Tracker:SendHistory(sender)
      ns.Quests:SendTo(sender)
      ns.Extras:SendNotes(sender)
      ns.Ideas:SendAll(sender)
      if ns.Gang then ns.Gang:SendAll(sender) end
      if ns.Gear then ns.Gear:SendTo(sender) end
    end
    -- når vi bare når vennen via whisper, tips resten av gjengen på kanalen
    if channel == "WHISPER" and p.whisperTo then
      Comm:SendChannel(Comm:Build("RO", pid, p.whisperTo), 3)
    end
  end
  ns:MarkDirty()
end)

-- Vennen logger ut (eller laster UI på nytt): vis ham som offline med en gang
Comm:Handle("BY", function(f, sender)
  local pid = f[1]
  if not pid or pid == ns.pid then return end
  local p = ns.db.people[pid]
  -- no sound here: a /reload looks exactly like a logout, so it only made noise for nothing
  if p then
    p.heard, p.via, p.byeAt = nil, nil, ns.Now()
    p.lastSeen = ns.Now()
  end
  local r = ns.db.roster[sender]
  if r then r.heard = nil end
  ns:MarkDirty()
end)

-- Weekly numbers arrive in three messages (SS, S2, SC). Two rules keep them honest:
-- 1) when a person's week key changes, every weekly number from the old week is cleared
--    (otherwise last week's levels/kills were read as this week's), and
-- 2) replacing last week's snapshot keeps the fields another message filled in for the same week
--    (SS and SC used to wipe the Levels/Kills that S2 had set, so "Most levels" lost data).
-- returns false when the message is from an older week than we already hold (stale relay): skip its weekly numbers
local function setWeek(s, wk)
  if not wk or wk == "" then return true end
  if s.wk and wk < s.wk then return false end
  if wk ~= s.wk then
    s.wk = wk
    s.wOnline, s.wQuests, s.wGold, s.wDeaths = 0, 0, 0, 0
    s.wLevels, s.wKills, s.wNight = 0, 0, 0
  end
  return true
end
local function setPrev(s, wk, fields)
  if not wk or wk == "" then return end
  if s.prev and s.prev.wk ~= wk and s.prev.wk > wk then return end -- never go back to an older week
  if not s.prev or s.prev.wk ~= wk then s.prev = { wk = wk } end
  for k, v in pairs(fields) do if v ~= nil then s.prev[k] = v end end
end

Comm:Handle("SS", function(f, sender)
  local pid = f[1]
  if not pid or pid == ns.pid then return end
  local p = ns:GetPerson(pid, true)
  local char = f[2] ~= "" and f[2] or sender
  local c = p.chars[char] or {}
  p.chars[char] = c
  c.name = c.name or ns.ShortName(char)
  if num(f[3]) then c.played = num(f[3]) c.playedAt = rnow() end
  local s = p.stats or {}
  p.stats = s
  if setWeek(s, f[4]) then
    s.wOnline, s.wQuests, s.wGold, s.wDeaths = num(f[5]) or 0, num(f[6]) or 0, num(f[7]) or 0, num(f[8]) or 0
  end
  s.tOnline, s.tQuests, s.tGold, s.tDeaths = num(f[9]) or 0, num(f[10]) or 0, num(f[11]) or 0, num(f[12]) or 0
  setPrev(s, f[13], { Online = num(f[14]) or 0, Quests = num(f[15]) or 0, Gold = num(f[16]) or 0, Deaths = num(f[17]) or 0 })
  p.statsAt = rnow()
  if f[18] and f[18] ~= "" then p.deathZone = f[18] end
  if num(f[19]) then p.deathAt = ago2t(f[19]) end
  p.main = p.main or char
  ns:MarkDirty()
end)

Comm:Handle("S2", function(f)
  local pid = f[1]
  if not pid or pid == ns.pid then return end
  local p = ns:GetPerson(pid, true)
  local s = p.stats or {}
  p.stats = s
  if setWeek(s, f[2]) then s.wLevels, s.wKills = num(f[3]) or 0, num(f[4]) or 0 end
  s.tLevels, s.tKills = num(f[5]) or 0, num(f[6]) or 0
  s.tLongest = num(f[7]) or s.tLongest
  if f[11] and f[11] ~= "" then s.wNight = num(f[11]) or 0 end
  setPrev(s, f[8], { Levels = num(f[9]) or 0, Kills = num(f[10]) or 0 })
  ns:MarkDirty()
end)

Comm:Handle("S3", function(f)
  local pid = f[1]
  if not pid or pid == ns.pid then return end
  local p = ns:GetPerson(pid, true)
  p.s3 = {
    xp = num(f[2]), xpMax = num(f[3]), rested = num(f[4]) or 0, wXP = num(f[5]) or 0, tXP = num(f[6]) or 0,
    sessXP = num(f[7]) or 0, sessSec = num(f[8]) or 0, money = num(f[9]), ilvl = num(f[10]),
    today = num(f[11]) or 0, streak = num(f[12]) or 0, zone = (f[13] ~= "" and f[13]) or nil, at = rnow(),
    dura = num(f[14]), wk = ns.WeekKey(),
    rank = num(f[15]), rankProg = num(f[16]) and num(f[16]) / 100 or nil, hkT = num(f[17]), honorT = num(f[18]),
    runsT = num(f[19]), bossT = num(f[20]), best = num(f[21]), goldh = num(f[22]),
    bgRepS = (f[23] and f[23] ~= "") and f[23] or nil, bgWins = num(f[24]), bgGame = num(f[25]),
  }
  ns:MarkDirty()
end)

-- Detaljstatistikk for en person (meg selv regnes ut lokalt)
function ns:PersonS3(p)
  if not p then return nil end
  if p == ns.db.people[ns.pid] then return ns.Tracker:S3Data() end
  return p.s3
end

-- Levelhistorikk (til grafen i Statistikk)
function Data:AddHistoryPoint(pid, char, t, level, played)
  local p = ns:GetPerson(pid, true)
  local c = p.chars[char]
  if not c then c = { name = ns.ShortName(char) } p.chars[char] = c end
  c.hist = c.hist or {}
  for _, h in ipairs(c.hist) do
    if h.l == level then
      if t < h.t then h.t = t end
      if played and not h.p then h.p = played end
      return
    end
  end
  table.insert(c.hist, { t = t, l = level, p = played })
  table.sort(c.hist, function(a, b) return a.l < b.l end)
  while #c.hist > 80 do table.remove(c.hist, 1) end
end

Comm:Handle("LH", function(f)
  local pid, char = f[1], f[2]
  if not pid or pid == ns.pid or not char or char == "" then return end
  for _, part in ipairs(ns.Split(f[5] or "", ";")) do
    local ago, lvl, played = part:match("^(%d+):(%d+):?(%d*)$")
    if ago then Data:AddHistoryPoint(pid, char, rnow() - tonumber(ago), tonumber(lvl), tonumber(played)) end
  end
  ns:MarkDirty()
end)

-- Bufret data om en annen person (for de som er offline nå)
local function buildSC(pid, p)
  local c = ns:PersonChar(p) or {}
  local s = p.stats or {}
  local pv = s.prev or {}
  return Comm:Build("SC", pid, ns.Clean(p.alias or "", 20), p.main or "", c.class or "", c.race or "",
    -- (1.1.7) -1 = "I don't know when"; it used to say "just now", which made people look recently online
    c.level or 0, ns:PersonPlayed(p), p.lastSeen and (ns.Now() - p.lastSeen) or -1,
    s.wk or "", s.wOnline or 0, s.wQuests or 0, s.wGold or 0, s.wDeaths or 0,
    s.tOnline or 0, s.tQuests or 0, s.tGold or 0, s.tDeaths or 0,
    pv.wk or "", pv.Online or 0, pv.Quests or 0, pv.Gold or 0, pv.Deaths or 0,
    s.wLevels or 0, s.wKills or 0, pv.Levels or "", pv.Kills or "")
end

Comm:Handle("SC", function(f)
  local pid = f[1]
  if not pid or pid == ns.pid then return end
  local agoN = tonumber(f[8])
  local lastSeen = (agoN and agoN >= 0) and ago2t(f[8]) or 0
  local p = ns:GetPerson(pid, true)
  if p.lastSeen and p.lastSeen >= lastSeen - 5 then return end
  if ns:IsOnline(p) then return end
  if f[2] and f[2] ~= "" then p.alias = f[2] end
  local char = f[3]
  if char and char ~= "" then
    local c = p.chars[char] or {}
    p.chars[char] = c
    c.name = ns.ShortName(char)
    c.class, c.race, c.level = f[4], f[5], num(f[6]) or c.level
    -- totalt /played for personen (alts summert) legges på main når vi ikke vet mer
    local played = num(f[7])
    if played and played > ns:PersonPlayed(p) then
      c.played = (c.played or 0) + (played - ns:PersonPlayed(p))
    end
    p.main = char
    if not ns.db.roster[char] then ns.db.roster[char] = { pid = pid } end
  end
  if lastSeen > 0 then p.lastSeen = lastSeen end
  local s = p.stats or {}
  p.stats = s
  if setWeek(s, f[9]) then
    s.wOnline, s.wQuests, s.wGold, s.wDeaths = num(f[10]) or 0, num(f[11]) or 0, num(f[12]) or 0, num(f[13]) or 0
    -- levels/kills only come from newer clients; older ones leave what we already had
    if num(f[23]) then s.wLevels, s.wKills = num(f[23]), num(f[24]) or 0 end
  end
  s.tOnline, s.tQuests, s.tGold, s.tDeaths = num(f[14]) or 0, num(f[15]) or 0, num(f[16]) or 0, num(f[17]) or 0
  setPrev(s, f[18], { Online = num(f[19]) or 0, Quests = num(f[20]) or 0, Gold = num(f[21]) or 0, Deaths = num(f[22]) or 0,
    Levels = num(f[25]), Kills = num(f[26]) })
  p.statsAt = ns.Now()
  ns:MarkDirty()
end)

Comm:Handle("PF", function(f)
  local pid = f[1]
  if not pid or pid == ns.pid then return end
  local p = ns:GetPerson(pid, true)
  local list = {}
  for _, part in ipairs(ns.Split(f[2] or "", ";")) do
    local name, skill, max, base = part:match("^(.-):(%d+):(%d+):?(%d*)$")
    if name then list[#list + 1] = { name = name, skill = tonumber(skill), max = tonumber(max), base = tonumber(base) } end
  end
  p.profs = list
  ns:MarkDirty()
end)

local recipeParts = {}
Comm:Handle("PR", function(f)
  local pid, prof, part, total = f[1], f[2], num(f[3]), num(f[4])
  if not pid or pid == ns.pid or not prof or not part then return end
  local key = pid .. prof
  recipeParts[key] = recipeParts[key] or {}
  local ids = {}
  for _, s in ipairs(ns.Split(f[5] or "", ",")) do
    local n = tonumber(s)
    if n then ids[#ids + 1] = n end
  end
  recipeParts[key][part] = ids
  local have = 0
  for _ in pairs(recipeParts[key]) do have = have + 1 end
  if have >= (total or 1) then
    local all = {}
    for i = 1, total do
      for _, id in ipairs(recipeParts[key][i] or {}) do all[#all + 1] = id end
    end
    local p = ns:GetPerson(pid, true)
    p.recipes = p.recipes or {}
    p.recipes[prof] = all
    recipeParts[key] = nil
    ns:MarkDirty()
  end
end)

---------------------------------------------------------------------------
-- Hei / oppdagelse / synkronisering
---------------------------------------------------------------------------
-- Send hei via whisper til venner (Battle.net og vennelista) som er pålogget WoW.
-- Har de Chillan og samme gjengkode, finner vi hverandre uten felles kanal.
function Data:DiscoverFriends()
  if not ns.codeHash then return end
  local msg = Comm:Build("HI", ns.pid, Comm:MyFull(), 1, ns.VERSION)
  local targets, n = {}, 0
  local myRealm = (Comm:MyFull() or ""):match("%-(.+)$")
  local function add(name, realm)
    if not name or name == "" or ns.isSecret(name) then return end
    local full = name
    if not full:find("-") then
      realm = (realm and realm ~= "" and not ns.isSecret(realm)) and realm:gsub("%s", "") or myRealm
      if realm then full = full .. "-" .. realm end
    end
    if Comm:IsMe(full) or targets[full] then return end
    local r = ns.db.roster[full]
    if r and r.heard and (ns.Now() - r.heard) < 120 then return end
    targets[full] = true
    n = n + 1
  end
  -- Battle.net-venner som spiller WoW nå: hils via Battle.net (virker på tvers av realm/layer)
  local bnSent = 0
  pcall(function()
    local num = BNGetNumFriends and select(1, BNGetNumFriends()) or 0
    for i = 1, math.min(num or 0, 100) do
      local accounts = C_BattleNet.GetFriendNumGameAccounts(i) or 0
      for j = 1, accounts do
        local info = C_BattleNet.GetFriendGameAccountInfo(i, j)
        if info and info.clientProgram == "WoW" and info.isOnline and info.gameAccountID
          and not ns.isSecret(info.gameAccountID)
          and (not info.wowProjectID or not WOW_PROJECT_ID or info.wowProjectID == WOW_PROJECT_ID) then
          local key = "bn:" .. info.gameAccountID
          local r = ns.db.roster[key]
          if not (r and r.heard and (ns.Now() - r.heard) < 120) and bnSent < 30 then
            Comm:SendTo(key, msg, 3)
            bnSent = bnSent + 1
          end
        end
      end
    end
  end)
  -- vanlig venneliste
  pcall(function()
    local num = C_FriendList.GetNumFriends() or 0
    for i = 1, num do
      local info = C_FriendList.GetFriendInfoByIndex(i)
      if info and info.connected and info.name then add(info.name) end
    end
  end)
  local sent = 0
  for full in pairs(targets) do
    if sent >= 25 then break end
    Comm:SendTo(full, msg, 3)
    sent = sent + 1
  end
end

function Data:Hello()
  if not ns.codeHash then return end
  local msg = Comm:Build("HI", ns.pid, Comm:MyFull(), 1, ns.VERSION)
  Comm:Broadcast(msg, 1)
  if ns.S(IsInGuild) then Comm:SendScope(msg, "GUILD", 2) end
  if ns.S(IsInRaid) then Comm:SendScope(msg, "RAID", 2)
  elseif ns.S(IsInGroup) then Comm:SendScope(msg, "PARTY", 2) end
  C_Timer.After(5, function() Data:DiscoverFriends() end)
  -- venner vi tidligere bare har nådd via whisper (annen backend-realm)
  local t, n = ns.Now(), 0
  for char, r in pairs(ns.db.roster) do
    if char:sub(1, 3) ~= "bn:" and r.whisper and (t - r.whisper) < 14 * 86400 and not (r.chan and r.chan > r.whisper) and n < 20 then
      Comm:SendTo(char, msg, 3)
      n = n + 1
    end
  end
end

function Data:AddManual(name)
  name = ns.Clean(name or "", 48)
  if name == "" then return end
  if not name:find("-") then
    local realm = (Comm:MyFull() or ""):match("%-(.+)$")
    if realm then name = name .. "-" .. realm end
  end
  ns.db.roster[name] = ns.db.roster[name] or {}
  ns.db.roster[name].whisper = ns.Now()
  Comm:SendTo(name, Comm:Build("HI", ns.pid, Comm:MyFull(), 1, ns.VERSION), 1)
  ns.Print("Said hi to " .. name .. ". If they have the addon and the same gang code, they'll show up shortly.")
end

local function iAmGossiper()
  local mine = ns.pid
  for pid, p in pairs(ns.db.people) do
    if pid ~= ns.pid and ns:IsOnline(p) and pid < mine then return false end
  end
  return true
end

-- Svar samme vei som spørsmålet kom (kanal-svar går bare på kanalen, ikke ut til alle via whisper)
local function replyTo(sender, channel, msg, prio)
  if channel == "WHISPER" then Comm:SendTo(sender, msg, prio) else Comm:SendChannel(msg, prio) end
end

-- Si fra én gang per økt hvis en venn har nyere versjon av Chillan?
local updateNoticeShown = false
-- (1.4.72) at every login and /reload, like other addons do: a line in chat when the gang has a newer
-- release than you (known from what friends' Chillan said before, so nobody needs to be online)
function Data:LoginUpdateLine()
  if ns.VERSION:find("dev", 1, true) then return end
  local newest = ns.NewestRelease and ns.NewestRelease()
  if newest and ns.NewerVersion(newest, ns.VERSION) then
    updateNoticeShown = true
    ns.Print("|cffffd100Version " .. newest .. " is available (you have " .. ns.VERSION .. "). Update in WowUp.|r")
  end
end
ns:On("PLAYER_ENTERING_WORLD", function(login, reload)
  if login or reload then C_Timer.After(6, function() Data:LoginUpdateLine() end) end
end)
function Data:CheckVersion(theirVersion, pid)
  if not theirVersion or theirVersion == "" then return end
  -- (1.4.72) a test build (x.y.z-dev…) never counts as a new version for the others
  if theirVersion:find("dev", 1, true) then return end
  if ns.VERSION:find("dev", 1, true) then return end
  -- remember the newest version anyone in the gang has (shown in the main window header)
  if ns.NewerVersion(theirVersion, ns.VERSION) and (not ns.newestVersion or ns.NewerVersion(theirVersion, ns.newestVersion)) then
    ns.newestVersion, ns.newestVersionPid = theirVersion, pid
    ns:Fire("BADGES")
  end
  if updateNoticeShown then return end
  if ns.NewerVersion(theirVersion, ns.VERSION) then
    updateNoticeShown = true
    local p = ns:GetPerson(pid)
    ns.Print("New version available: " .. theirVersion .. " (you have " .. ns.VERSION .. "). Update in WowUp.")
    ns:Fire("TOAST", { kind = "info", sticky = true, title = "New version of Chillan? (" .. theirVersion .. ")",
      text = (p and (ns:PersonFirst(p) .. " already has it ·") or "") .. "update in WowUp" })
  end
end

-- (1.5.1) updated while the game was running: new files only load after a full restart
ns:On("PLAYER_LOGIN", function()
  C_Timer.After(8, function()
    if not ns.NeedsRestart() then return end
    ns.Print("Chillan? was updated to " .. ns.BUILT .. " while the game was running. Quit WoW completely and start it again: /reload doesn't load the new files.")
    ns:Fire("TOAST", { kind = "info", sticky = true, title = "Restart WoW to finish the update",
      text = "Chillan? " .. ns.BUILT .. " needs a full restart (/reload isn't enough)" })
  end)
end)

Comm:Handle("HI", function(f, sender, channel)
  local pid = f[1]
  if not pid or pid == ns.pid then return end
  local known = ns.db.people[pid]
  local wasOnline = known and ns:IsOnline(known)
  -- ny eller nettopp pålogget: svar også direkte, i tilfelle han ikke hører kanalen ennå
  if not wasOnline and channel ~= "WHISPER" then
    Comm:SendTo(sender, ns.Tracker:BuildST(), 1)
  end
  -- og fortell ham hvem andre som er online, så han kan hilse på dem direkte
  if not wasOnline and iAmGossiper() then
    local n = 0
    for opid, op in pairs(ns.db.people) do
      if opid ~= ns.pid and opid ~= pid and op.main and ns:IsOnline(op) and n < 15 then
        local name = ns.WhisperName(op)
        if name then Comm:SendTo(sender, Comm:Build("RO", opid, name), 2) end
        n = n + 1
      end
    end
  end
  Data:CheckVersion(f[4], pid)
  local r = ns.db.roster[sender]
  if r then r.pid = pid end
  if channel == "GUILD" or channel == "PARTY" or channel == "RAID" then channel = "WHISPER" end
  replyTo(sender, channel, ns.Tracker:BuildST(), 1)
  -- ny sone/layer hos en vi allerede har utvekslet alt med: status holder
  Data.sentTo = Data.sentTo or {}
  if f[3] == "0" and Data.sentTo[pid] then return end
  Data.sentTo[pid] = true
  replyTo(sender, channel, ns.Tracker:BuildSS(), 2)
  replyTo(sender, channel, ns.Tracker:BuildS2(), 3)
  replyTo(sender, channel, ns.Tracker:BuildS3(), 3)
  ns.Ach:SendList(sender)
  ns.Tracker:SendHistory(sender)
  if iAmGossiper() then
    local n = 0
    for opid, p in pairs(ns.db.people) do
      if opid ~= ns.pid and opid ~= pid and not ns:IsOnline(p) and p.main and n < 15 then
        Comm:SendTo(sender, buildSC(opid, p), 3)
        n = n + 1
      end
    end
  end
end)

Comm:Handle("RO", function(f)
  local pid, char = f[1], f[2]
  if not char or char == "" or pid == ns.pid or Comm:IsMe(char) then return end
  local r = ns.db.roster[char]
  if r and r.heard and (ns.Now() - r.heard) < 120 then return end
  r = r or {}
  ns.db.roster[char] = r
  r.pid = pid
  r.whisper = ns.Now()
  Comm:SendTo(char, Comm:Build("HI", ns.pid, Comm:MyFull(), 1, ns.VERSION), 2)
end)

function Data:OnPeerOnline(pid, sender)
  if syncedFrom then return end
  syncedFrom = pid
  local since = 0
  for _, it in ipairs(ns.db.feed) do if it.t > since then since = it.t end end
  for _, it in ipairs(ns.db.chat) do if it.t > since then since = it.t end end
  Comm:SendTo(sender, Comm:Build("SQ", ns.pid, ns.Now() - since), 2)
end

-- (1.6.5) catching up after a boss fight (or an instance) where the game wouldn't let us read the
-- gang's messages: one friend sends the chat and feed lines since then. Only asked when something
-- unreadable actually came in, at most once a minute.
function Comm:CatchUp(since, why)
  if not ns.codeHash or not since then return end
  -- nothing unreadable came in since then
  if not self.lastMissed or self.lastMissed < since - 5 then return end
  if self.lastCatchUp and GetTime() - self.lastCatchUp < 60 then return end
  -- someone online with 1.6.5+, outside your group if possible (your group was in the same fight)
  local _, inGroup = self:GroupGang()
  inGroup = inGroup or {}
  local best, bestOut
  for pid, p in pairs(ns.db.people) do
    if pid ~= ns.pid and ns:IsOnline(p) and self:Fast(pid) then
      if not inGroup[pid] then bestOut = bestOut or p else best = best or p end
    end
  end
  local p = bestOut or best
  local to = p and ns.RouteTo(p)
  if not to then return end
  self.lastCatchUp = GetTime()
  self.missedAt, self.lastMissed = nil, nil
  self.stats.catchUps = (self.stats.catchUps or 0) + 1
  self:SendTo(to, self:Build("CQ", ns.pid, math.max(30, math.floor(ns.Now() - since + 10))), 1)
end
Comm:Handle("CQ", function(f, sender)
  local agoSince = math.min(1800, num(f[2]) or 300)
  local since = ns.Now() - agoSince
  local n = 0
  for i = math.max(1, #ns.db.chat - 40), #ns.db.chat do
    local it = ns.db.chat[i]
    if it and it.t > since and n < 25 then
      n = n + 1
      Comm:SendTo(sender, Comm:Build("CH", it.id, it.pid, it.char, ns.Now() - it.t, it.text), 2, true)
    end
  end
  n = 0
  for i = math.max(1, #ns.db.feed - 40), #ns.db.feed do
    local it = ns.db.feed[i]
    if it and it.t > since and n < 25 then
      n = n + 1
      Comm:SendTo(sender, Comm:Build("EV", it.id, it.pid, it.char, it.kind, ns.Now() - it.t, it.a or "", it.b or "", it.c or "", it.d or ""), 2)
    end
  end
end)
-- left an instance where messages came in unreadable: catch up too
ns:On("PLAYER_ENTERING_WORLD", function()
  C_Timer.After(5, function()
    if Comm.missedAt and not Comm.InInstance() then Comm:CatchUp(Comm.missedAt, "instance") end
  end)
end)

Comm:Handle("SQ", function(f, sender)
  local agoSince = num(f[2]) or 999999999
  local since = ns.Now() - agoSince
  local function after(list, cap)
    local out = {}
    for i = #list, 1, -1 do
      if list[i].t > since then table.insert(out, 1, list[i]) end
      if #out >= cap then break end
    end
    return out
  end
  for _, it in ipairs(after(ns.db.chat, 25)) do
    Comm:SendTo(sender, Comm:Build("CH", it.id, it.pid, it.char, ns.Now() - it.t, it.text), 3, true)
  end
  for _, it in ipairs(after(ns.db.feed, 25)) do
    Comm:SendTo(sender, Comm:Build("EV", it.id, it.pid, it.char, it.kind, ns.Now() - it.t, it.a or "", it.b or "", it.c or "", it.d or ""), 3)
  end
  for _, post in pairs(ns.db.mats) do
    Comm:SendTo(sender, Data:BuildMT(post), 3, true)
  end
  for _, poll in ipairs(ns.db.polls) do
    if ns.Now() - poll.t < 86400 then
      Comm:SendTo(sender, Data:BuildPO(poll), 3, true)
      for vpid, idx in pairs(poll.votes) do Comm:SendTo(sender, Comm:Build("PV", poll.id, vpid, idx), 3) end
    end
  end
  for _, ev in ipairs(ns.db.events) do
    Comm:SendTo(sender, Data:BuildAV(ev), 3, true)
    for rpid, st in pairs(ev.rsvp) do Comm:SendTo(sender, Comm:Build("AR", ev.id, rpid, st), 3) end
  end
  local n = 0
  for _, e in pairs(ns.db.enemies or {}) do
    if n < 20 then
      Comm:SendTo(sender, Comm:Build("EN", e.id or "", ns.Now() - (e.t or ns.Now()), e.name, e.note or "", e.by or "", e.byChar or ""), 3, true)
      n = n + 1
    end
  end
  if ns.Cunts then ns.Cunts:SyncTo(sender) end
end)

---------------------------------------------------------------------------
-- Feed-hendelser
---------------------------------------------------------------------------
local FIRST_LEVELS = { [10] = true, [20] = true, [30] = true, [40] = true, [50] = true, [60] = true }

local function setFirst(key, pid, char, t)
  local cur = ns.db.firsts[key]
  if not cur or t < cur.t then
    ns.db.firsts[key] = { pid = pid, char = char, t = t }
    return true
  end
  return false
end

-- one person, several popups at once (a ding and two achievements): one popup with the rest added
local popupWait = {}
function Data:PopupFor(pid, item, sound)
  local w = popupWait[pid]
  if w then w.items[#w.items + 1] = item return end
  w = { items = { item } }
  popupWait[pid] = w
  C_Timer.After(2, function()
    popupWait[pid] = nil
    -- a ding leads (the biggest news), achievements come along
    table.sort(w.items, function(x, y)
      local px, py = x.kind == "DING" and 0 or 1, y.kind == "DING" and 0 or 1
      if px ~= py then return px < py end
      return (x.t or 0) < (y.t or 0)
    end)
    local main = w.items[1]
    main.also = nil
    if #w.items > 1 then
      main.also = {}
      for i = 2, #w.items do main.also[#main.also + 1] = w.items[i] end
    end
    ns:Fire("DING", main)
    ns.Sound(sound, pid)
  end)
end

function Data:ApplyEvent(id, pid, char, kind, t, a, b, c, d)
  for _, it in ipairs(ns.db.feed) do if it.id == id then return end end
  if ns.db.foldedIds and ns.db.foldedIds[id] then return end
  local item = { id = id, pid = pid, char = char, kind = kind, t = t, a = a, b = b, c = c, d = d }
  local p = ns:GetPerson(pid, true)
  -- (1.4.72) dungeons, raids and bosses per person, for the Player page
  if ns.PvETally and (kind == "DUNGEON" or kind == "RAID" or kind == "BOSS") then pcall(ns.PvETally.Add, ns.PvETally, item) end
  -- (1.4.90) and per dungeon, for the Dungeons tab (runs, boss kills and the loot)
  if ns.DJ and (kind == "DUNGEON" or kind == "RAID" or kind == "BOSS" or kind == "LOOT" or kind == "DEAD") then pcall(ns.DJ.Add, ns.DJ, item) end
  if not p.main then
    p.main = char
    p.chars[char] = p.chars[char] or { name = ns.ShortName(char) }
  end
  if kind == "DING" then
    local lvl = num(a)
    local ch = p.chars[char]
    if ch and lvl and lvl > (ch.level or 0) then ch.level = lvl end
    if lvl then Data:AddHistoryPoint(pid, char, t, lvl, num(b)) end
    if lvl and FIRST_LEVELS[lvl] then item.first = setFirst("L" .. lvl, pid, char, t) end
    -- (1.4.3) the ding takes the place of "is 2 % from level X"
    for i = #(ns.db.feed or {}), 1, -1 do
      local x = ns.db.feed[i]
      if x.kind == "NEARDING" and x.pid == pid then table.remove(ns.db.feed, i) end
    end
    -- place in the gang for this level. Only for a fresh ding: for an old one (history sync, replay)
    -- everyone who has since passed that level would be counted too, and the number would be wrong.
    if fresh(t) then
      local place = 0
      for _, op in pairs(ns.db.people) do
        if ns:PersonMaxLevel(op) >= (lvl or 0) then place = place + 1 end
      end
      item.place = math.max(1, place)
    end
  elseif kind == "MOUNT" then
    item.first = setFirst("MOUNT", pid, char, t)
  elseif kind == "LOOT" then
    if (num(b) or 0) >= 4 then item.first = setFirst("EPIC", pid, char, t) end
  elseif kind == "DUNGEON" then
    if a and a ~= "" then item.first = setFirst("DG:" .. a, pid, char, t) end
    -- (1.4.15) a gang record for the run?
    if ns.Bosses then
      local ok, was = pcall(ns.Bosses.NoteRun, ns.Bosses, a, b, pid, t, tostring(d or ""):match("^(%d+)"))
      if ok and was then item.rec = was end
    end
  elseif kind == "BOSS" then
    if ns.Bosses then
      pcall(ns.Bosses.Learn, ns.Bosses, a, b)
      local ok, was = pcall(ns.Bosses.NoteKill, ns.Bosses, a, b, c, pid, t)
      if ok and was then item.rec = was end
    end
  elseif kind == "ACH" then
    if pid ~= ns.pid then
      p.ach = p.ach or {}
      p.ach[a] = t
    end
    -- gull og legendariske achievements havner i krøniken
    if b == "G" or b == "L" then
      local def = ns.Ach and ns.Ach.byId[a]
      ns.Extras:AddChronicle("ACH:" .. tostring(a) .. ":" .. tostring(pid), t, pid, char,
        "unlocked «" .. (def and def.name or tostring(a)) .. "» (" .. (b == "L" and "legendary" or "gold") .. ")",
        "Trophy", b == "L" and "F0A8D0" or "E0C068")
    end
  elseif kind == "DEAD" then
    if not p.deathAt or t > p.deathAt then p.deathAt, p.deathZone = t, a end
    -- killed by an Alliance player: on the gang's "Died to" list
    if type(b) == "string" and b:find("^PLAYER:") and c and c ~= "" and ns.DiedTo then
      pcall(ns.DiedTo.Record, ns.DiedTo, id, pid, c, a or "", t, d)
    end
  elseif kind == "KILL" then
    -- a group kill: everyone in on it gets the honour message. Fold them into one feed item.
    for i = #ns.db.feed, 1, -1 do
      local it = ns.db.feed[i]
      -- named victim: same kill if someone else reports it within 2 min; unnamed (the game hid the
      -- line): only within 15 s. My own second kill is never folded into my first.
      local window = (c and c ~= "") and 120 or 15
      if it.kind == "KILL" and it.c == c and it.pid ~= pid and math.abs((it.t or 0) - (t or 0)) < window then
        if it.pid ~= pid then
          it.w = it.w or {}
          local have = false
          for _, w in ipairs(it.w) do if w[1] == pid then have = true end end
          if not have then
            it.w[#it.w + 1] = { pid, char }
            ns:MarkDirty()
          end
        end
        return
      end
    end
    -- (1.4.16) the gang's memory of who they killed (tooltip line)
    if ns.PlayerHistory and c and c ~= "" then pcall(ns.PlayerHistory.NoteKill, ns.PlayerHistory, c, pid, t) end
    -- (1.4.11) a friend getting 5 kills within 3 minutes is in a battleground (the game may say open
    -- world): their kills are left out for 15 minutes, whatever version they run
    Data.killTimes = Data.killTimes or {}
    Data.bgUntil = Data.bgUntil or {}
    local now = ns.Now()
    if (Data.bgUntil[pid] or 0) > now then
      ns.db.foldedIds = ns.db.foldedIds or {}
      ns.db.foldedIds[id] = t
      return
    end
    local kt = Data.killTimes[pid] or {}
    Data.killTimes[pid] = kt
    kt[#kt + 1] = now
    for i = #kt, 1, -1 do if now - kt[i] > 180 then table.remove(kt, i) end end
    if #kt >= 5 and fresh(t) then
      Data.bgUntil[pid] = now + 900
      Data.killTimes[pid] = {}
    end
    -- (1.4.10) the same person's kills within 15 minutes fold into one feed item that counts up.
    -- (1.4.11) It stays where it is in the feed (it no longer jumps below newer chat).
    for i = #ns.db.feed, 1, -1 do
      local it = ns.db.feed[i]
      local last = it.lastT or it.t or 0
      if it.kind == "KILL" and it.pid == pid and (t or 0) >= (it.t or 0) and (t or 0) - last < 900 then
        it.n = (it.n or 1) + 1
        it.lastT = t
        ns.db.foldedIds = ns.db.foldedIds or {}
        ns.db.foldedIds[id] = t
        if math.random(1, 50) == 1 then
          for fid, ft in pairs(ns.db.foldedIds) do if ns.Now() - (ft or 0) > 3 * 86400 then ns.db.foldedIds[fid] = nil end end
        end
        ns:MarkDirty()
        if fresh(t) then ns:Fire("FEEDEVENT", ns.FeedShort(it), it) end
        return
      end
    end
  end
  ns.InsertByTime(ns.db.feed, item, 150)
  if fresh(t) then
    if pid ~= ns.pid then ns:Fire("ACTIVITY", ns.FeedLine(item, false)) end
    ns:Fire("FEEDEVENT", ns.FeedShort(item), item)
    -- egne dings og dødsfall får ingen popup hos deg selv (bare achievements)
    if kind == "DING" and pid ~= ns.pid then
      if ns.DingPopup(a) then Data:PopupFor(pid, item, "ding") end
    elseif kind == "DEAD" and pid ~= ns.pid then
      if not ns:Silenced(pid, kind) and ns.PopupGate("DEAD") then
        ns:Fire("DING", item)
        ns.Sound("dead", pid)
      end
    -- (1.4.5) Alliance kills: no popup – they're in the feed, where anyone can react
    elseif kind == "ACH" then
      -- only the big ones pop up (the rest are in the feed)
      if ns.Ach and ns.Ach:IsBig(a) then Data:PopupFor(pid, item, "ding") end
    elseif kind == "ENSEEN" then
      ns:Fire("TOAST", { kind = "enemy", pid = pid,
        title = "Enemy spotted: " .. tostring(a),
        text = ns:PersonLabel(p) .. " sees them in " .. tostring(b) })
    elseif kind == "CUNT" and pid ~= ns.pid then
      ns:Fire("TOAST", { kind = "enemy", pid = pid,
        title = ns:PersonLabel(p) .. " added " .. tostring(a) .. " to the Cunt List",
        text = tostring(b or "") })
    elseif kind == "MOUNT" and item.first then
      ns:Fire("TOAST", { kind = "star", pid = pid, title = ns:PersonLabel(p) .. " got a mount!", text = "First in the gang" })
    end
  end
  ns:MarkDirty()
end

Comm:Handle("EV", function(f)
  local id = f[1]
  if Comm:Seen(id) then return end
  Data:ApplyEvent(id, f[2], f[3], f[4], ago2t(f[5]), f[6], f[7], f[8], f[9])
end)

---------------------------------------------------------------------------
-- Gjengchat
---------------------------------------------------------------------------
local function addChat(id, pid, char, t, text)
  for i = #ns.db.chat, math.max(1, #ns.db.chat - 60), -1 do
    if ns.db.chat[i].id == id then return end
  end
  local item = { id = id, pid = pid, char = char, t = t, text = text }
  if pid ~= ns.pid and ns.MentionsMe(text) then item.mention = true end
  ns.PushCapped(ns.db.chat, item, 300)
  table.sort(ns.db.chat, function(x, y) return x.t < y.t end)
  ns.chatRev = (ns.chatRev or 0) + 1
  ns:Fire("CHAT", item)
  -- lite «pop» for nye meldinger fra andre (ikke i kamp, ikke historikk, ikke når du blir nevnt)
  if pid ~= ns.pid and not item.mention and (ns.Now() - t) < 60 and not quiet()
    and ns.db.settings.chatSound and not InCombatLockdown() then
    ns.Sound("chat", pid)
  end
  if item.mention and fresh(t) and not quiet() then
    local p = ns:GetPerson(pid) or {}
    if ns.db.settings.mentionSound then ns.Sound("mention", pid) end
    ns:Fire("TOAST", { kind = "mention", pid = pid, char = char,
      title = ns:PersonLabel(p, char) .. " mentioned you", text = ns.Clean(text, 90) })
  end
  ns:MarkDirty()
end

function Data:SendChat(text)
  text = ns.Clean(ns.EncodeItems(text), 200)
  if text == "" or not ns.codeHash then return end
  local id = Comm:NewId()
  Comm:Seen(id)
  addChat(id, ns.pid, Comm:MyFull(), ns.Now(), text)
  ns.Cnt("chatMsgs")
  ns.CntDay("chatDay")
  ns.CntMax("bestDayChat", (ns.db.cnt.chatDay or {})[date("%Y-%m-%d")] or 0)
  Comm:Broadcast(Comm:Build("CH", id, ns.pid, Comm:MyFull(), 0, text), 1, true)
  -- (1.4.24) "?price <item>": answer from the gang's scanned prices, for everyone
  local q = text:match("^%?price%s+(.+)$") or text:match("^%?pris%s+(.+)$")
  if q and ns.Market then
    -- a shift-clicked item link arrives as {i:<id>}: search by that item's name
    local iid = tonumber(q:match("{i:(%d+)}"))
    if iid then q = (ns.Market.NameOf(iid) or q):gsub("{i:%d+}", "") end
    C_Timer.After(0.4, function() ns.Market:PostPrice(q) end)
  end
end

Comm:Handle("CH", function(f)
  if Comm:Seen(f[1]) then return end
  local p = ns:GetPerson(f[2], true)
  if not p.main and f[3] ~= "" then p.main = f[3] p.chars[f[3]] = p.chars[f[3]] or { name = ns.ShortName(f[3]) } end
  addChat(f[1], f[2], f[3], ago2t(f[4]), f[5] or "")
end)

---------------------------------------------------------------------------
-- Gratulasjoner og reaksjoner på dings
---------------------------------------------------------------------------
-- big pools: the popup shows 4 random ones each time. The first entries are the old
-- fixed buttons, so reactions from older versions still show the right text.
ns.REACTIONS = {
  "Grats!", "GZ!", "Finally!", "Gay", "Ding dong!", "Big ding!", "Absolute unit", "Levelled up!", "About time", "Speedrun?", "Show-off", "Sheesh!", "W", "Massive W", "Huge!", "Leveling god", "Go go go!", "Nice one!", "Keep it up!", "Unstoppable", "XP vacuum", "No-lifer", "Touch grass", "Hell yeah!", "Lets gooo!", "Banger", "Proud of you", "Clean", "Too fast!", "Wait for me!", "Slow down!", "Respect", "Built diff", "Getting old", "Happy ding!", "Yippie!", "Skål!", "Nais!", "Gratulerer!", "Rått!", "Konge!", "Damn!", "Ding ding", "Insane", "Tryhard", "Who asked?", "Cake time", "Grats, nerd", "Big brain", "Glow up",
  -- emotes (images with Twitch Emotes v2, plain words without)
  "PogChamp", "peepoClap", "EZ", "catJAM", "HYPERS",
}
-- tag: "laugh" counts as laughing at a death, "f" as paying respect
ns.REACTIONS_DEAD = {
  "Hahaha!", "RIP", "Noob!", "F", "Gay", "LOL", "KEKW", "Skill issue", "Git gud", "Bruh", "Oof", "o7", "Unlucky", "Classic", "Corpse run!", "Walk it off", "Was it lag?", "Blame tank", "Blame healer", "Floor tank", "Not again", "Again?!", "Res pls", "Pathetic", "Sad", "Tragic", "Big oof", "Nice try", "Deserved", "Get rekt", "Who did it?", "Cry about it", "Smooth", "Pain", "Rest easy", "Gone too soon", "Ripperoni", "Ded", "Dirt nap", "Ouch!", "Omegalul", "Fall damage?", "Huh?", "Carry harder", "Avenge me!", "Floor is cozy", "Spirit buddy", "Durability!", "Chalk outline", "Pepega",
  "OMEGALUL", "LULW", "Sadge", "PepeHands", "monkaS",
  -- (1.6.4) new ones (always added at the end: a reaction is sent as its number)
  "L", "Massive L", "Uninstall", "Imagine dying", "Clip it", "Embarrassing", "Bozo", "Skill diff", "Not like this",
  "Hold this L", "Sit", "Kinda gay", "Very gay", "Respawn diff", "Free loot?", "Down bad", "Ratio", "Cringe",
  "Should've ran", "Paid respects", "Certified noob", "Mid", "Natural selection", "Thoughts and prayers",
}
-- (1.6.4) reactions no longer offered (kept above so old reactions still show their text)
ns.REACTIONS_DEAD_RETIRED = {
  ["Rest easy"] = true, ["Gone too soon"] = true, ["Spirit buddy"] = true, ["Floor is cozy"] = true,
  ["Chalk outline"] = true, ["Dirt nap"] = true, ["Ripperoni"] = true,
  ["Huh?"] = true, ["Smooth"] = true, ["Durability!"] = true, ["Carry harder"] = true, ["Avenge me!"] = true, ["Fall damage?"] = true,
}
-- (1.6.4) how often a reaction comes up (1 = normal): the gang's favourites show up in most popups
ns.REACTION_WEIGHT = {
  ["Gay"] = 9, ["F"] = 9, ["Deserved"] = 9,
  ["Kinda gay"] = 3, ["Very gay"] = 3, ["Skill issue"] = 3, ["Hahaha!"] = 2, ["L"] = 3, ["Get rekt"] = 2,
  ["Imagine dying"] = 2, ["Uninstall"] = 2, ["Bozo"] = 2, ["Noob!"] = 2, ["KEKW"] = 2,
}
ns.REACTIONS_DEAD_TAG = {
  "laugh", "", "laugh", "f", "laugh", "laugh", "laugh", "laugh", "laugh", "", "", "f", "", "laugh", "laugh", "", "", "", "", "laugh", "laugh", "laugh", "", "laugh", "f", "f", "", "", "laugh", "laugh", "", "laugh", "laugh", "f", "f", "f", "", "", "laugh", "", "laugh", "laugh", "", "", "f", "laugh", "", "laugh", "laugh", "laugh",
  "laugh", "laugh", "f", "f", "",
  -- (1.6.4)
  "laugh", "laugh", "laugh", "laugh", "laugh", "laugh", "laugh", "laugh", "f",
  "laugh", "laugh", "laugh", "laugh", "laugh", "laugh", "laugh", "laugh", "laugh",
  "laugh", "f", "laugh", "laugh", "laugh", "f",
}
ns.REACTIONS_ACH = {
  "Grats!", "GZ!", "Impressive!", "Gay", "Nice!", "Tryhard", "Achiever", "Collector", "Big brain", "Completionist", "Sweaty", "Nerd!", "Clean!", "Legend", "Respect", "W", "Noted", "Pog", "Poggers", "Insane", "Show-off", "Ok, flex", "Hall of fame", "Wow", "Shiny!", "Stonks", "Goals", "Unreal", "Iconic", "Earned", "Big W", "GG", "Well played", "Chad move", "Neat", "Wholesome", "Trophy hunter", "Slay", "Proud", "Bravo!", "Mesterlig", "Konge!", "Rått!", "Nais!", "Sheesh!", "Gratz!", "Sick!", "Gamer", "Flawless", "Main char",
  "PogU", "peepoClap", "EZ", "widepeepoHappy", "HYPERS",
}

-- Alliance kills
ns.REACTIONS_KILL = {
  "For the Horde!", "Lok'tar!", "Get rekt", "EZ", "GG no re", "Zug zug", "Nice gank!", "Delicious", "Alliance tears",
  "Sit down", "Stay down", "Next!", "Too easy", "Who's next?", "Honor!", "Bloodthirsty", "Brutal", "Savage!",
  "Clean kill", "Feed me more", "Another one", "Big W", "Bye bitch", "Corpse camp?", "Respect", "Monster",
  "Lmao", "He had a family", "Report incoming", "Skill issue", "Throka'nok!", "Blood and thunder!",
  "KEKW", "EZ Clap", "Pog", "HYPERS",
}

-- SOS: the cheeky answers (the popup also has "Reply: on my way")
ns.REACTIONS_SOS = {
  "Get rekt", "Skill issue", "Run!", "Hide!", "lol gl", "Not my problem", "Bring friends", "Call the guards",
  "Pray", "Rest in pieces", "o7", "Die with honor", "Kill them all", "Avenge you later", "Popcorn time",
  "KEKW", "monkaS", "Sadge",
}

-- (1.4.0) dungeon and raid bosses, runs and raid nights
ns.REACTIONS_BOSS = {
  "Clean!", "GG", "Lok'tar!", "EZ", "Big pull", "Loot pls", "Next!", "Too easy", "Gold farm", "Wipe incoming",
  "Tank carried", "Heals carried", "Nice!", "Finally", "One more", "Speedrun", "Boss down!", "Zug zug", "Respect", "W",
  "Swim lessons", "Was that it?", "Again!", "Bring snacks", "peepoClap",
}
-- which feed lines can get a reaction
ns.REACTABLE = { DING = true, DEAD = true, KILL = true, ACH = true, BOSS = true, DUNGEON = true, RAID = true,
  BGEND = true, BGREV = true, FLAG = true }

function ns.ReactionList(item)
  if item and (item.kind == "BOSS" or item.kind == "DUNGEON" or item.kind == "RAID") then return ns.REACTIONS_BOSS end
  if item and (item.kind == "BGEND" or item.kind == "BGREV" or item.kind == "FLAG") then return ns.REACTIONS_KILL end
  if item and item.kind == "SOS" then return ns.REACTIONS_SOS end
  if item and item.kind == "DEAD" then return ns.REACTIONS_DEAD end
  if item and item.kind == "KILL" then return ns.REACTIONS_KILL end
  if item and item.kind == "ACH" then return ns.REACTIONS_ACH end
  return ns.REACTIONS
end

-- n random, distinct indexes into the pool for this event. (1.6.4) weighted: the favourites
-- (REACTION_WEIGHT) come up more often, retired ones not at all
function ns.PickReactions(item, n)
  local list = ns.ReactionList(item)
  local retired = (list == ns.REACTIONS_DEAD) and ns.REACTIONS_DEAD_RETIRED or {}
  local pool = {}
  for i, t in ipairs(list) do
    if not retired[t] then pool[#pool + 1] = { i = i, w = ns.REACTION_WEIGHT[t] or 1 } end
  end
  local out = {}
  for _ = 1, math.min(n or 4, #pool) do
    local total = 0
    for _, p in ipairs(pool) do total = total + p.w end
    local r = math.random() * total
    for k, p in ipairs(pool) do
      r = r - p.w
      if r <= 0 or k == #pool then
        out[#out + 1] = p.i
        table.remove(pool, k)
        break
      end
    end
  end
  return out
end

function ns.ReactionTag(item, idx)
  if item and item.kind == "DEAD" then return ns.REACTIONS_DEAD_TAG[idx] or "" end
  return "grats"
end

function ns.ReactionText(item, idx, plain)
  local list = ns.ReactionList(item)
  local t = list[tonumber(idx) or 1] or list[1]
  if plain or not ns.Emotes then return t end
  return ns.Emotes:Render(t, 16)
end

local function findFeed(id)
  for i = #ns.db.feed, 1, -1 do
    if ns.db.feed[i].id == id then return ns.db.feed[i] end
  end
end
function Data:FindFeed(id) return findFeed(id) end

local reactBuffer = {}
local function addReaction(item, pid, char, idx)
  item.reacts = item.reacts or {}
  for _, r in ipairs(item.reacts) do if r.pid == pid then return false end end
  table.insert(item.reacts, { pid = pid, char = char, idx = idx })
  return true
end

function Data:React(item, idx)
  if not item or item.pid == ns.pid then return end
  if not addReaction(item, ns.pid, Comm:MyFull(), idx) then return end
  if item.kind == "DEAD" then
    local tag = ns.ReactionTag(item, idx)
    if tag == "f" then ns.Cnt("fGiven") elseif tag == "laugh" then ns.Cnt("laughsGiven") end
  elseif item.kind ~= "SOS" then
    ns.Cnt("gratsGiven")
  end
  ns:Fire("REACTION", item, ns:GetPerson(ns.pid), Comm:MyFull(), idx)
  Comm:Broadcast(Comm:Build("RX", item.id, ns.pid, Comm:MyFull(), idx), 1)
  ns:MarkDirty()
end

Comm:Handle("RX", function(f)
  local item = findFeed(f[1] or "")
  if not item then return end
  local idx = num(f[4]) or 1
  if not addReaction(item, f[2], f[3], idx) then return end
  local rp = ns:GetPerson(f[2], true)
  local target = item.pid == ns.pid and "you" or ns:PersonLabel(ns:GetPerson(item.pid) or {}, item.char)
  ns:Fire("REACTION", item, rp, f[3], idx)
  if item.pid == ns.pid then
    if item.kind == "DEAD" then
      if ns.ReactionTag(item, idx) == "laugh" then ns.Cnt("laughedAt") end
    elseif item.kind ~= "SOS" then
      ns.Cnt("gratsGot")
      if item.kind == "DING" then ns.CntMax("maxGratsOneDing", #item.reacts) end
    end
    -- samle gratulasjonene til ett varsel
    -- alias (Adee, Henrik) instead of the character's first name (Ret, Lil)
    local rname = (rp and ns:PersonAlias(rp)) or ns.FirstName(f[3])
    -- muted friends' reactions are still saved on the item (feed), just no popup or sound
    if not ns:Silenced(f[2]) then reactBuffer[#reactBuffer + 1] = rname .. " (" .. ns.ReactionText(item, idx) .. ")" end
    if #reactBuffer == 1 and not ns:Silenced(f[2]) then
      C_Timer.After(4, function()
        local names = reactBuffer
        reactBuffer = {}
        local who = #names == 1 and names[1] or (names[1] .. " and " .. (#names - 1) .. " others")
        if item.kind == "DEAD" then
          ns:Fire("TOAST", { kind = "dead", title = who .. " reacted to your death", text = "You died in " .. tostring(item.a or "?") })
        elseif item.kind == "SOS" then
          ns:Fire("TOAST", { kind = "sos", title = who .. " answered your SOS", text = "In " .. tostring(item.a or "?") })
        else
          -- each kind says what was reacted to (kills used to read "On level <zone>")
          local what = "On level " .. tostring(item.a)
          local title = who .. " congratulated you!"
          if item.kind == "ACH" then
            local d = ns.Ach and ns.Ach.byId[item.a]
            what = "On «" .. (d and d.name or "achievement") .. "»"
          elseif item.kind == "KILL" then
            title = who .. " reacted to your kill"
            what = "You killed " .. ((item.c and item.c ~= "") and item.c or "an Alliance player") .. " in " .. tostring(item.a or "?")
          elseif item.kind == "LOOT" then
            what = "On your loot"
          elseif item.kind == "MOUNT" then
            what = "On your new mount"
          elseif item.kind == "DUNGEON" then
            what = "On your " .. tostring(item.a or "dungeon") .. " run"
          elseif item.kind ~= "DING" then
            what = ""
          end
          ns:Fire("TOAST", { kind = "star", title = title, text = what })
        end
        ns.Sound("notify")
      end)
    end
  end
  ns:MarkDirty()
end)

---------------------------------------------------------------------------
-- Mats-tavle ("trenger 20 Copper Bar")
---------------------------------------------------------------------------
function Data:BuildMT(post)
  return Comm:Build("MT", post.id, post.pid, post.char, ns.Now() - post.t, ns.Clean(post.text, 60), ns.Clean(post.note or "", 60))
end

function Data:PostMats(text, note)
  text = ns.Clean(text, 60)
  if text == "" then return false end
  local post = { id = Comm:NewId(), pid = ns.pid, char = Comm:MyFull(), t = ns.Now(), text = text, note = ns.Clean(note or "", 60) }
  ns.db.mats[post.id] = post
  ns.Cnt("matsPosted")
  Comm:Broadcast(self:BuildMT(post), 1, true)
  ns:MarkDirty()
  return true
end

function Data:RemoveMats(id)
  ns.db.mats[id] = nil
  Comm:Broadcast(Comm:Build("MX", id), 1)
  ns:MarkDirty()
end

function Data:OfferMats(post)
  ns.Cnt("matsOffered")
  local p = ns:GetPerson(post.pid)
  local target = (p and p.live and p.live.char) or post.char
  Comm:SendTo(target, Comm:Build("MH", ns.pid, Comm:MyFull(), post.id), 1)
  ns.Print("Told " .. ns.FirstName(post.char) .. " that you have " .. post.text .. ".")
end

Comm:Handle("MT", function(f)
  local id = f[1]
  if not id or id == "" then return end
  local isNew = ns.db.mats[id] == nil
  ns.db.mats[id] = { id = id, pid = f[2], char = f[3], t = ago2t(f[4]), text = f[5] or "", note = f[6] or "" }
  ns:MarkDirty()
end)

Comm:Handle("MX", function(f)
  ns.db.mats[f[1] or ""] = nil
  ns:MarkDirty()
end)

Comm:Handle("MH", function(f, sender)
  local post = ns.db.mats[f[3] or ""]
  ns:Fire("TOAST", { kind = "craft", pid = f[1], char = f[2] ~= "" and f[2] or sender, sticky = true,
    title = ns:PersonLabel(ns:GetPerson(f[1], true), f[2]) .. " has what you need",
    text = post and post.text or "Mats" })
  ns.Sound("notify", f[1])
end)

function Data:ExpireMats()
  for id, post in pairs(ns.db.mats) do
    if ns.Now() - post.t > 7 * 86400 then ns.db.mats[id] = nil end
  end
end

---------------------------------------------------------------------------
-- Avstemninger
---------------------------------------------------------------------------
function Data:BuildPO(poll)
  return Comm:Build("PO", poll.id, poll.pid, ns.Now() - poll.t, ns.Clean(poll.q, 60), table.concat(poll.opts, ";"))
end

local function findPoll(id)
  for _, poll in ipairs(ns.db.polls) do if poll.id == id then return poll end end
end

function Data:CreatePoll(q, optsText)
  q = ns.Clean(q, 60)
  local opts = {}
  for _, o in ipairs(ns.Split(optsText or "", ";")) do
    o = ns.Clean(o, 30)
    if o ~= "" and #opts < 4 then opts[#opts + 1] = o end
  end
  if q == "" or #opts < 2 then return false end
  local poll = { id = Comm:NewId(), pid = ns.pid, t = ns.Now(), q = q, opts = opts, votes = {} }
  ns.Cnt("pollsCreated")
  ns.PushCapped(ns.db.polls, poll, 5)
  Comm:Broadcast(self:BuildPO(poll), 1, true)
  ns:MarkDirty()
  return true
end

function Data:Vote(poll, idx)
  if not poll.votes[ns.pid] then ns.Cnt("votes") end
  poll.votes[ns.pid] = idx
  Comm:Broadcast(Comm:Build("PV", poll.id, ns.pid, idx), 1)
  ns:MarkDirty()
end

function Data:ActivePoll()
  local best
  for _, poll in ipairs(ns.db.polls) do
    if ns.Now() - poll.t < 86400 and (not best or poll.t > best.t) then best = poll end
  end
  return best
end

Comm:Handle("PO", function(f)
  if findPoll(f[1]) then return end
  local opts = {}
  for _, o in ipairs(ns.Split(f[5] or "", ";")) do if o ~= "" then opts[#opts + 1] = o end end
  ns.PushCapped(ns.db.polls, { id = f[1], pid = f[2], t = ago2t(f[3]), q = f[4], opts = opts, votes = {} }, 5)
  ns:MarkDirty()
end)

-- (1.6.15) "PV" is also the PvP numbers' message (Pulse.lua), whose handler came last and took every
-- poll vote: that one hands votes on to this
function Data.PollVote(f)
  local poll = findPoll(f[1])
  if poll and f[2] then poll.votes[f[2]] = num(f[3]) ns:MarkDirty() return true end
end
Comm:Handle("PV", function(f) Data.PollVote(f) end)

---------------------------------------------------------------------------
-- Avtaler (f.eks. "Scarlet Monastery torsdag 20:00")
---------------------------------------------------------------------------
function Data:BuildAV(ev)
  return Comm:Build("AV", ev.id, ev.pid, ns.Now() - ev.t, ns.Clean(ev.title, 50), ns.Clean(ev.when, 30))
end

local function findEvent(id)
  for _, ev in ipairs(ns.db.events) do if ev.id == id then return ev end end
end

function Data:CreateEvent(title, when)
  title, when = ns.Clean(title, 50), ns.Clean(when, 30)
  if title == "" then return false end
  local ev = { id = Comm:NewId(), pid = ns.pid, t = ns.Now(), title = title, when = when, rsvp = { [ns.pid] = 1 } }
  ns.Cnt("eventsCreated")
  ns.PushCapped(ns.db.events, ev, 10)
  Comm:Broadcast(self:BuildAV(ev), 1, true)
  Comm:Broadcast(Comm:Build("AR", ev.id, ns.pid, 1), 2)
  ns:MarkDirty()
  return true
end

function Data:RSVP(ev, status)
  if status == 1 and ev.rsvp[ns.pid] ~= 1 then ns.Cnt("rsvpYes") end
  ev.rsvp[ns.pid] = status
  Comm:Broadcast(Comm:Build("AR", ev.id, ns.pid, status), 1)
  ns:MarkDirty()
end

function Data:RemoveEvent(ev)
  for i, e in ipairs(ns.db.events) do
    if e.id == ev.id then table.remove(ns.db.events, i) break end
  end
  Comm:Broadcast(Comm:Build("AX", ev.id), 1)
  ns:MarkDirty()
end

Comm:Handle("AV", function(f)
  if findEvent(f[1]) then return end
  ns.PushCapped(ns.db.events, { id = f[1], pid = f[2], t = ago2t(f[3]), title = f[4], when = f[5], rsvp = {} }, 10)
  ns:MarkDirty()
end)

Comm:Handle("AR", function(f)
  local ev = findEvent(f[1])
  if ev and f[2] then ev.rsvp[f[2]] = num(f[3]) ns:MarkDirty() end
end)

Comm:Handle("AX", function(f)
  for i, e in ipairs(ns.db.events) do
    if e.id == f[1] then table.remove(ns.db.events, i) break end
  end
  ns:MarkDirty()
end)

function Data:ExpireEvents()
  for i = #ns.db.events, 1, -1 do
    if ns.Now() - ns.db.events[i].t > 10 * 86400 then table.remove(ns.db.events, i) end
  end
end

-- (SOS was retired in 1.0.0: nobody used it. Old SOS lines in the feed still show as plain lines.)

---------------------------------------------------------------------------
-- The old enemy log (EN from clients before 1.0) is ignored: the Cunt List is manual only, and
-- who killed us is on the "Died to" list, built from the death posts themselves.
---------------------------------------------------------------------------
Comm:Handle("EN", function() end)

---------------------------------------------------------------------------
-- Be om craft
---------------------------------------------------------------------------
function Data:RequestCraft(pid, text)
  local p = ns:GetPerson(pid)
  if not p then return end
  local target = (p.live and p.live.char) or p.main
  if not target then return end
  Comm:SendTo(target, Comm:Build("CR", ns.pid, Comm:MyFull(), ns.Clean(text or "", 80)), 1, true)
  ns.Print("Request sent to " .. ns:PersonFirst(p) .. ".")
end

Comm:Handle("CR", function(f, sender)
  local p = ns:GetPerson(f[1], true)
  ns:Fire("TOAST", { kind = "craft", pid = f[1], char = f[2] ~= "" and f[2] or sender, sticky = true,
    title = ns:PersonLabel(p) .. " asks for a craft", text = (f[3] and f[3] ~= "") and f[3] or "Get in touch in game" })
  ns.Sound("notify", f[1])
end)

---------------------------------------------------------------------------
-- Ukens utfordring og vinner
---------------------------------------------------------------------------
ns.CHALLENGES = {
  { key = "Levels", label = "Most levels", fmt = function(v) return tostring(math.floor(v)) .. " levels" end },
  { key = "Quests", label = "Most quests", fmt = function(v) return tostring(math.floor(v)) .. " quests" end },
  { key = "Gold", label = "Most gold earned", fmt = function(v) return ns.Money(v) end },
  { key = "Kills", label = "Most PvP kills", fmt = function(v) return tostring(math.floor(v)) .. " kills" end },
}

-- Har noen i gjengen PvP-kills registrert? (ellers byttes den uka ut med levels)
local function anyKills()
  for _, p in pairs(ns.db.people) do
    if ((p.stats or {}).tKills or 0) > 0 then return true end
  end
  return false
end

function Data:ChallengeFor(weekKey)
  local wn = tonumber((weekKey or ns.WeekKey()):match("%-(%d+)$")) or 0
  local ch = ns.CHALLENGES[(wn % #ns.CHALLENGES) + 1]
  if ch.key == "Kills" and not anyKills() then ch = ns.CHALLENGES[1] end
  return ch
end

function Data:CurrentLeader()
  local ch = self:ChallengeFor()
  local best, bestV = nil, 0
  for _, p in ipairs(ns:SortedPeople()) do
    local v = ns:WeekStat(p, ch.key)
    -- ties go to the lowest id, so everyone sees the same leader
    if v > bestV or (v == bestV and v > 0 and best and p.pid < best.pid) then best, bestV = p, v end
  end
  return ch, best, bestV
end

-- Last week's challenge result, decided once and then frozen so it never flips between logins.
-- It is only decided when we hold final numbers for everyone who played that week: a person counts
-- as final when we got their stats after their last activity (or after the week ended). People who
-- play at different times no longer "win" just because the others' numbers hadn't synced yet.
-- After Thursday we decide with what we have, so a friend who quit can't block it forever.
function Data:WeekResult()
  local pwk = ns.PrevWeekKey()
  ns.db.weekResults = ns.db.weekResults or {}
  local saved = ns.db.weekResults[pwk]
  if saved then return saved end
  local ch = self:ChallengeFor(pwk)
  local weekEnd = ns.MondayOf(ns.Now())
  local weekStart = ns.MondayOf(weekEnd - 3 * 86400)
  local best, bestV, waiting = nil, 0, 0
  for pid, p in pairs(ns.db.people) do
    local s = p.stats or {}
    local v = 0
    if s.prev and s.prev.wk == pwk then v = s.prev[ch.key] or 0
    elseif s.wk == pwk then v = s["w" .. ch.key] or 0 end
    if pid ~= ns.pid and (p.lastSeen or 0) >= weekStart then
      local need = math.min(p.lastSeen or 0, weekEnd) - 300
      if (p.statsAt or 0) < need then waiting = waiting + 1 end
    end
    if v > bestV or (v == bestV and v > 0 and best and pid < best.pid) then best, bestV = p, v end
  end
  if waiting > 0 and ns.Now() < weekEnd + 3 * 86400 then return nil, waiting end
  local res = { wk = pwk, key = ch.key, label = ch.label, pid = best and best.pid, v = bestV }
  ns.db.weekResults[pwk] = res
  -- keep the table small
  local keys = {}
  for k in pairs(ns.db.weekResults) do keys[#keys + 1] = k end
  table.sort(keys)
  for i = 1, #keys - 12 do ns.db.weekResults[keys[i]] = nil end
  return res
end

function Data:LastWeekWinner()
  local pwk = ns.PrevWeekKey()
  local frozen = ns.db.weekResults and ns.db.weekResults[pwk]
  if frozen then
    local ch = self:ChallengeFor(pwk)
    for _, c in ipairs(ns.CHALLENGES) do if c.key == frozen.key then ch = c end end
    return ch, frozen.pid and ns:GetPerson(frozen.pid), frozen.v, pwk
  end
  local ch = self:ChallengeFor(pwk)
  local best, bestV = nil, 0
  for _, p in ipairs(ns:SortedPeople()) do
    local s = p.stats or {}
    local v = 0
    if s.prev and s.prev.wk == pwk then v = s.prev[ch.key] or 0
    elseif s.wk == pwk then v = s["w" .. ch.key] or 0 end
    if v > bestV or (v == bestV and v > 0 and best and p.pid < best.pid) then best, bestV = p, v end
  end
  return ch, best, bestV, pwk
end

function Data:AnnounceWinner()
  if not self:WeekResult() then return end
  local ch, best, v, pwk = self:LastWeekWinner()
  if not best or ns.db.announced[pwk] then return end
  ns.db.announced[pwk] = true
  ns:Fire("TOAST", { kind = "trophy", pid = best.pid, sticky = true,
    title = "Last week's winner: " .. ns:PersonLabel(best),
    text = ch.label .. " – " .. ch.fmt(v) })
end

---------------------------------------------------------------------------
-- Oppstart
---------------------------------------------------------------------------
function Data:Start()
  loginAt = GetTime()
  -- Battle.net-IDer gjelder bare én økt: glem gamle
  for key in pairs(ns.db.roster) do
    if key:sub(1, 3) == "bn:" then ns.db.roster[key] = nil end
  end
  self:ExpireMats()
  self:ExpireEvents()
  C_Timer.NewTicker(60, function()
    Data:ExpireMats()
    ns:MarkDirty()
  end)
  C_Timer.NewTicker(120, function() Data:DiscoverFriends() end)
  -- prøv å koble til gjengkanalen igjen hvis den ikke virker
  C_Timer.NewTicker(15, function() if ns.codeHash then Comm:Reconnect() end end)
  -- straks kanalen er klar: si hei der, så gjengen ser oss med en gang
  ns:Listen("CHANNEL_READY", function()
    Comm:SendChannel(Comm:Build("HI", ns.pid, Comm:MyFull(), 1, ns.VERSION), 1)
    ns.Tracker:SendStatus(1)
  end)
  C_Timer.NewTicker(60, function() Comm:GossipWhisperPeers() end)
  ns.Sync:Start()
  ns.Quests:Start()
  ns.Titles:Start()
  ns.Extras:Start()
end
