-- Chillan? – tracks your own character: time, level, quests, gold, deaths, position
local ADDON, ns = ...
local Tracker = {}
ns.Tracker = Tracker

local lastTick
local lastMoney
local session = { start = 0, levels = 0, quests = 0, gold = 0, deaths = 0, kills = 0, startLevel = 0, xp = 0 }
ns.session = session

function Tracker:Me()
  return ns:GetPerson(ns.pid, true)
end

function Tracker:MyChar()
  local me = self:Me()
  local full = ns.Comm:MyFull()
  local c = me.chars[full]
  if not c then
    c = {}
    me.chars[full] = c
  end
  return c, full
end

function Tracker:RefreshCharInfo()
  local me = self:Me()
  local c, full = self:MyChar()
  c.name = ns.MyDisplayName() or c.name
  local _, classFile = ns.S(UnitClass, "player")
  c.class = classFile or c.class
  c.race = ns.S(UnitRace, "player") or c.race
  c.level = ns.S(UnitLevel, "player") or c.level or 1
  me.main = full
  me.heard = ns.Now()
  -- levelhistorikk til statistikkgrafen
  c.hist = c.hist or {}
  if #c.hist == 0 or c.hist[#c.hist].l < c.level then
    table.insert(c.hist, { t = ns.Now(), l = c.level, p = c.played })
  end
end

local function rollWeek(stats)
  local wk = ns.WeekKey()
  if stats.wk ~= wk then
    if stats.wk then
      stats.prev = { wk = stats.wk, Online = stats.wOnline or 0, Quests = stats.wQuests or 0,
        Gold = stats.wGold or 0, Deaths = stats.wDeaths or 0, Levels = stats.wLevels or 0, Kills = stats.wKills or 0 }
    end
    stats.wk = wk
    stats.wOnline, stats.wQuests, stats.wGold, stats.wDeaths = 0, 0, 0, 0
    stats.wLevels, stats.wKills, stats.wNight = 0, 0, 0
  end
end

function Tracker:AddStat(key, amount)
  local s = self:Me().stats
  rollWeek(s)
  s["w" .. key] = (s["w" .. key] or 0) + amount
  s["t" .. key] = (s["t" .. key] or 0) + amount
end

-- /played akkurat nå (oppdateres løpende mens du er logget på)
function Tracker:PlayedNow()
  local c = self:MyChar()
  return c.played
end

function Tracker:Status()
  local o = ns.db.statusOverride
  if o and o ~= "AUTO" then
    if o == "HELP" and ns.db.statusOverrideAt and ns.Now() - ns.db.statusOverrideAt > 900 then
      ns.db.statusOverride = nil
    else
      return o
    end
  end
  if ns.S(UnitIsAFK, "player") then return "AFK" end
  local inInst, kind = ns.S(IsInInstance)
  if inInst then
    if kind == "pvp" or kind == "arena" then return "BG" end
    return "DUNGEON"
  end
  return "QUEST"
end

function Tracker:SetStatus(code)
  ns.db.statusOverride = (code ~= "AUTO") and code or nil
  ns.db.statusOverrideAt = ns.Now()
  self:SendStatus()
  ns:MarkDirty()
end

function Tracker:Location()
  local loc = {}
  local inInst = ns.S(IsInInstance)
  loc.inInst = inInst and true or false
  if inInst then
    loc.zone = (ns.S(GetInstanceInfo)) or ns.S(GetRealZoneText) or ""
    loc.sub = ""
  else
    loc.zone = ns.S(GetRealZoneText) or ns.S(GetZoneText) or ""
    loc.sub = ns.S(GetSubZoneText) or ""
  end
  local ok = pcall(function()
    local mapID = C_Map.GetBestMapForUnit("player")
    if not mapID or ns.isSecret(mapID) then return end
    local pos = C_Map.GetPlayerMapPosition(mapID, "player")
    if not pos then return end
    local x, y = pos:GetXY()
    if not x or ns.isSecret(x) or ns.isSecret(y) or (x == 0 and y == 0) then return end
    loc.mapID, loc.x, loc.y = mapID, x, y
    local cont, wp = C_Map.GetWorldPosFromMapPos(mapID, pos)
    if cont and wp and not ns.isSecret(cont) then
      local wx, wy = wp:GetXY()
      if not ns.isSecret(wx) and not ns.isSecret(wy) then
        loc.cont, loc.wx, loc.wy = cont, wx, wy
      end
    end
  end)
  return loc
end

function Tracker:UpdateLive()
  local me = self:Me()
  local loc = self:Location()
  me.live = me.live or {}
  local L = me.live
  L.char = ns.Comm:MyFull()
  L.zone, L.sub, L.inInst = loc.zone, loc.sub, loc.inInst
  L.mapID, L.x, L.y, L.cont, L.wx, L.wy = loc.mapID, loc.x, loc.y, loc.cont, loc.wx, loc.wy
  L.status = self:Status()
  L.layer = (not L.inInst and ns.Layer and ns.Layer:Current()) or nil
  L.session = session.start
  me.heard = ns.Now()
  me.lastSeen = ns.Now()
  return L
end

---------------------------------------------------------------------------
-- Meldinger om meg selv
---------------------------------------------------------------------------
function Tracker:BuildST()
  self:RefreshCharInfo()
  local L = self:UpdateLive()
  local c = self:MyChar()
  return ns.Comm:Build("ST", ns.pid, L.char, c.class, c.race, c.level,
    ns.Clean(L.zone, 32), ns.Clean(L.sub, 32), L.status, ns.Now() - session.start,
    L.inInst, L.mapID or "", L.x and math.floor(L.x * 1000) or "", L.y and math.floor(L.y * 1000) or "",
    L.cont or "", L.wx and math.floor(L.wx) or "", L.wy and math.floor(L.wy) or "",
    ns.Clean(c.name or "", 40), ns.VERSION, ns.Clean(ns.db.alias or "", 20),
    (not L.inInst and ns.Layer and ns.Layer:Current()) or "")
end

---------------------------------------------------------------------------
-- Detaljert statistikk til spillersiden (XP-tempo, streak, gull, item level)
---------------------------------------------------------------------------
local xpState = {}

function Tracker:ReadXP()
  return ns.S(UnitXP, "player"), ns.S(UnitXPMax, "player"), ns.S(GetXPExhaustion)
end

function Tracker:Streak(days)
  days = days or {}
  local n, t = 0, ns.Now()
  if not days[date("%Y-%m-%d", t)] then t = t - 86400 end
  while days[date("%Y-%m-%d", t)] do
    n = n + 1
    t = t - 86400
  end
  return n
end

local function topZone(zones)
  local bz, bv = nil, 0
  for z, v in pairs(zones or {}) do if v > bv then bz, bv = z, v end end
  return bz
end

-- Laveste holdbarhet på utstyret i prosent (nil hvis ingenting har holdbarhet)
function ns.Durability()
  if not GetInventoryItemDurability then return nil end
  local low
  for slot = 1, 18 do
    local cur, max = ns.S(GetInventoryItemDurability, slot)
    if cur and max and max > 0 then
      local pct = cur / max * 100
      if not low or pct < low then low = pct end
    end
  end
  return low and math.floor(low) or nil
end

-- Varsel når utstyret begynner å bli slitt (30 %) og nesten ødelagt (10 %)
local duraWarned = 100
local function checkDurability()
  local d = ns.Durability()
  if not d then return end
  if math.abs(d - (Tracker.lastDura or d)) >= 5 then Tracker:SendS3Soon() end
  Tracker.lastDura = d
  if d >= 50 then duraWarned = 100 return end
  local level = (d <= 10 and 10) or (d <= 30 and 30) or nil
  if level and level < duraWarned then
    duraWarned = level
    if ns.db.settings.duraWarn == false then return end
    ns:Fire("TOAST", { kind = "repair",
      title = level == 10 and ("Your gear is almost broken (" .. d .. " %)") or ("Your gear is worn (" .. d .. " %)"),
      text = "Repair at a vendor before the next pull" })
    ns.Sound("sos")
  end
end
ns:On("UPDATE_INVENTORY_DURABILITY", function() C_Timer.After(0.5, checkDurability) end)
ns:On("PLAYER_ENTERING_WORLD", function() C_Timer.After(8, checkDurability) end)

function Tracker:ItemLevel()
  if not GetAverageItemLevel then return nil end
  local _, equipped = ns.S(GetAverageItemLevel)
  if equipped and equipped > 0 then return math.floor(equipped + 0.5) end
end

-- Alt spillersiden trenger om meg selv, i samme form som andre sender det
function Tracker:S3Data()
  local s = self:Me().stats
  local xp, xpMax, rested = self:ReadXP()
  local d = {
    xp = xp, xpMax = xpMax, rested = rested or 0,
    wXP = s.wk == ns.WeekKey() and (s.wXP or 0) or 0, tXP = s.tXP or 0,
    sessXP = session.xp, sessSec = ns.Now() - session.start,
    money = ns.S(GetMoney), ilvl = self:ItemLevel(),
    today = (s.days or {})[date("%Y-%m-%d")] or 0, streak = self:Streak(s.days),
    zone = topZone(s.zones), at = ns.Now(), dura = ns.Durability(),
  }
  -- (1.4.17) level-60 numbers for friends watching you
  local P = ns.Pulse
  if P and P.Rank then
    local ok, rank, _, prog = pcall(P.Rank, P)
    if ok then d.rank, d.rankProg = rank, prog end
    local ok2, hk, honor = pcall(P.HonorToday, P)
    if ok2 then d.hkT, d.honorT = hk, honor end
    local pve = P.PvEDay()
    d.runsT, d.bossT = pve.runs, pve.bosses
    local b = P.BestDrop()
    d.best = b and b.id or nil
    d.goldh = P:GoldPerHour()
    -- (1.4.34) battleground reputation, only while in a battleground or just after one
    if P.BGRep then
      local okR, r = pcall(P.BGRep, P)
      if okR and r and not r.exalted then d.bgRepS, d.bgWins, d.bgGame = r.short, r.winsLeft, r.game end
    end
  end
  return d
end

function Tracker:BuildS3()
  local d = self:S3Data()
  return ns.Comm:Build("S3", ns.pid, d.xp or "", d.xpMax or "", d.rested or 0, math.floor(d.wXP), math.floor(d.tXP),
    math.floor(d.sessXP), math.floor(d.sessSec), d.money or "", d.ilvl or "", math.floor(d.today), d.streak,
    ns.Clean(d.zone or "", 30), d.dura or "",
    -- (1.4.17) appended; older clients ignore them
    d.rank or "", d.rankProg and math.floor(d.rankProg * 100) or "", d.hkT or "", d.honorT or "",
    d.runsT or "", d.bossT or "", d.best or "", d.goldh or "",
    ns.Clean(d.bgRepS or "", 20), d.bgWins or "", d.bgGame or "")
end

local s3Pending = false
function Tracker:SendS3Soon()
  if s3Pending or not ns.codeHash then return end
  s3Pending = true
  C_Timer.After(30, function()
    s3Pending = false
    ns.Comm:Broadcast(Tracker:BuildS3(), 3)
  end)
end

ns:On("PLAYER_XP_UPDATE", function()
  local xp, xpMax = Tracker:ReadXP()
  local lvl = ns.S(UnitLevel, "player")
  if not xp or not xpMax or not lvl then return end
  -- (1.4.72) at max level the game keeps moving an XP number that gives no levels: it is not XP
  -- earned (a level-60 character showed 3.8 million this week and took "The Machine")
  local maxL = ns.S(GetMaxPlayerLevel) or 60
  if lvl >= maxL and (xpState.level or lvl) >= maxL then
    xpState.xp, xpState.max, xpState.level = xp, xpMax, lvl
    return
  end
  if xpState.xp then
    local d
    if xpState.level and lvl > xpState.level then
      d = (xpState.max - xpState.xp) + xp
    else
      d = xp - xpState.xp
    end
    if d > 0 and d < 1000000 then
      session.xp = session.xp + d
      Tracker:AddStat("XP", d)
    end
  end
  xpState.xp, xpState.max, xpState.level = xp, xpMax, lvl
  Tracker:SendS3Soon()
end)

function Tracker:InitXP()
  local xp, xpMax = self:ReadXP()
  xpState.xp, xpState.max, xpState.level = xp, xpMax, ns.S(UnitLevel, "player")
  -- rydd gamle dager (behold 45)
  local s = self:Me().stats
  if s.days then
    local keys = {}
    for k in pairs(s.days) do keys[#keys + 1] = k end
    table.sort(keys)
    for i = 1, #keys - 45 do s.days[keys[i]] = nil end
  end
end

-- Tilleggsstatistikk (levels, PvP-kills, lengste økt) i egen melding
function Tracker:BuildS2()
  local s = self:Me().stats
  rollWeek(s)
  local p = s.prev or {}
  return ns.Comm:Build("S2", ns.pid, s.wk, s.wLevels or 0, s.wKills or 0, s.tLevels or 0, s.tKills or 0,
    math.floor(s.tLongest or 0), p.wk or "", p.Levels or 0, p.Kills or 0, math.floor(s.wNight or 0))
end

-- Levelhistorikk for gjeldende karakter, i biter
function Tracker:SendHistory(target)
  local c, full = self:MyChar()
  local hist = c.hist or {}
  local parts, chunk = {}, {}
  for i, h in ipairs(hist) do
    chunk[#chunk + 1] = math.floor(math.max(0, ns.Now() - h.t)) .. ":" .. h.l .. ":" .. (h.p and math.floor(h.p) or "")
    if #chunk == 14 or i == #hist then
      parts[#parts + 1] = table.concat(chunk, ";")
      chunk = {}
    end
  end
  for i, part in ipairs(parts) do
    local msg = ns.Comm:Build("LH", ns.pid, full, i, #parts, part)
    if target then ns.Comm:SendTo(target, msg, 3) else ns.Comm:Broadcast(msg, 3) end
  end
end

function Tracker:BuildSS()
  local me = self:Me()
  local s = me.stats
  rollWeek(s)
  local c = self:MyChar()
  local p = s.prev or {}
  return ns.Comm:Build("SS", ns.pid, ns.Comm:MyFull(), self:PlayedNow() or c.played or "",
    s.wk, s.wOnline or 0, s.wQuests or 0, s.wGold or 0, s.wDeaths or 0,
    s.tOnline or 0, s.tQuests or 0, s.tGold or 0, s.tDeaths or 0,
    p.wk or "", p.Online or 0, p.Quests or 0, p.Gold or 0, p.Deaths or 0,
    ns.Clean(me.deathZone or "", 30), me.deathAt and (ns.Now() - me.deathAt) or "")
end

function Tracker:SendStatus(prio)
  if not ns.codeHash then return end
  local msg = self:BuildST()
  ns.Comm:Broadcast(msg, prio or 2)
  if Tracker.MarkStatusSent then Tracker:MarkStatusSent(msg) end
  ns:MarkDirty()
end

function Tracker:SendStats(prio)
  if not ns.codeHash then return end
  ns.Comm:Broadcast(self:BuildSS(), prio or 3)
  ns.Comm:Broadcast(self:BuildS2(), 3)
  ns.Comm:Broadcast(self:BuildS3(), 3)
end

-- Status sendes bare når noe har endret seg (sone, status, level …) – ellers hvert
-- minutt som «jeg er her». Posisjon på kartet oppdateres maks hvert 40. sekund.
-- Mindre bakgrunnstrafikk = chat og dings kommer raskere fram.
local lastST = { at = 0, key = nil, pos = nil }
-- PROTO~kode~ST~pid~char~class~race~level~zone~sub~status~session~inInst~mapID~x~y~cont~wx~wy~name~version~alias~layer
local function stKey(msg)
  local f = ns.Split(msg, "~")
  local key = table.concat({ f[5] or "", f[8] or "", f[9] or "", f[10] or "", f[11] or "", f[13] or "", f[14] or "",
    f[20] or "", f[21] or "", f[22] or "", f[23] or "" }, "|")
  return key, (f[15] or "") .. "," .. (f[16] or "")
end

function Tracker:MarkStatusSent(msg)
  lastST.at = GetTime()
  lastST.key, lastST.pos = stKey(msg)
end

function Tracker:MaybeSendStatus()
  if not ns.codeHash then return end
  local msg = self:BuildST()
  local key, pos = stKey(msg)
  local age = GetTime() - lastST.at
  local send = key ~= lastST.key or age >= 60 or (pos ~= lastST.pos and age >= 40)
  -- (1.6.5) in an instance status goes at most every 45 s, so chat gets the allowance
  if ns.Comm.InInstance and ns.Comm.InInstance() then send = age >= 45 and (key ~= lastST.key or age >= 90) end
  if not send then return end
  lastST.at, lastST.key, lastST.pos = GetTime(), key, pos
  ns.Comm:Broadcast(msg, 2)
  ns:MarkDirty()
end

local stPending = false
function Tracker:SendStatusSoon()
  if stPending then return end
  stPending = true
  C_Timer.After(3, function()
    stPending = false
    Tracker:SendStatus()
  end)
end

-- Felles hendelse (feed) fra meg
function Tracker:Event(kind, a, b, c, d)
  -- (1.6.3) farm mode: no line per boss, rare or drop, and the run's end becomes one farm line
  -- (bosses, gold looted this run, time)
  if ns.Farm and ns.Farm.On() then
    if kind == "BOSS" or kind == "KILL" or kind == "LOOT" then return end
    if kind == "DUNGEON" then
      local gold, n = ns.Farm.RunGold()
      local bosses = tonumber(tostring(d or ""):match("^(%d+)")) or 0
      kind, a, b, c, d = "FARMRUN", a, b, tostring(gold), bosses .. "|" .. n
    end
  end
  local id = ns.Comm:NewId()
  local msg = ns.Comm:Build("EV", id, ns.pid, ns.Comm:MyFull(), kind, 0, a or "", b or "", c or "", d or "")
  ns.Comm:Seen(id)
  ns.Data:ApplyEvent(id, ns.pid, ns.Comm:MyFull(), kind, ns.Now(), a, b, c, d)
  ns.Comm:Broadcast(msg, 1)
end

---------------------------------------------------------------------------
-- Profesjoner og oppskrifter
---------------------------------------------------------------------------
function Tracker:ScanProfessions()
  local me = self:Me()
  local list = {}
  pcall(function()
    local a, b, c, d, e = GetProfessions()
    for _, idx in ipairs({ a, b, c, d, e }) do
      if idx then
        local name, _, skill, max = GetProfessionInfo(idx)
        if name then list[#list + 1] = { name = name, skill = skill or 0, max = max or 0 } end
      end
    end
  end)
  -- husk skill ved ukestart, så vi kan vise fremgang denne uka
  me.profWeek = me.profWeek or {}
  if me.profWeek.wk ~= ns.WeekKey() then me.profWeek = { wk = ns.WeekKey(), base = {} } end
  for _, p in ipairs(list) do
    if not me.profWeek.base[p.name] then me.profWeek.base[p.name] = p.skill end
    p.base = me.profWeek.base[p.name]
  end
  me.profs = list
  return list
end

function Tracker:SendProfessions()
  if not ns.codeHash then return end
  local parts = {}
  for _, p in ipairs(self:ScanProfessions()) do
    parts[#parts + 1] = ns.Clean(p.name, 20):gsub("[:;]", "") .. ":" .. p.skill .. ":" .. p.max .. ":" .. (p.base or p.skill)
  end
  ns.Comm:Broadcast(ns.Comm:Build("PF", ns.pid, table.concat(parts, ";")), 3)
end

function Tracker:ScanRecipes()
  if not C_TradeSkillUI or not C_TradeSkillUI.GetAllRecipeIDs then return end
  local ok, ids = pcall(C_TradeSkillUI.GetAllRecipeIDs)
  if not ok or type(ids) ~= "table" then return end
  local profName
  pcall(function()
    local info = C_TradeSkillUI.GetBaseProfessionInfo and C_TradeSkillUI.GetBaseProfessionInfo()
    profName = info and info.professionName
  end)
  if not profName or profName == "" then return end
  local learned = {}
  for _, id in ipairs(ids) do
    local ok2, info = pcall(C_TradeSkillUI.GetRecipeInfo, id)
    if ok2 and info and info.learned then learned[#learned + 1] = id end
  end
  table.sort(learned)
  local me = self:Me()
  me.recipes = me.recipes or {}
  local old = me.recipes[profName]
  local changed = not old or #old ~= #learned
  if not changed then
    for i = 1, #learned do if old[i] ~= learned[i] then changed = true break end end
  end
  me.recipes[profName] = learned
  if changed then self:SendRecipes(profName) end
end

function Tracker:SendRecipes(profName)
  local me = self:Me()
  local list = me.recipes and me.recipes[profName]
  if not list or not ns.codeHash then return end
  local chunk, part = {}, 1
  local total = math.max(1, math.ceil(#list / 30))
  for i, id in ipairs(list) do
    chunk[#chunk + 1] = id
    if #chunk == 30 or i == #list then
      ns.Comm:Broadcast(ns.Comm:Build("PR", ns.pid, ns.Clean(profName, 20), part, total, table.concat(chunk, ",")), 3)
      chunk, part = {}, part + 1
    end
  end
end

---------------------------------------------------------------------------
-- Spillhendelser
---------------------------------------------------------------------------
local function tick()
  local t = GetTime()
  if lastTick then
    local dt = t - lastTick
    if dt > 0 and dt < 120 then
      Tracker:AddStat("Online", dt)
      -- nattugle: tid mellom midnatt og 05
      if tonumber(date("%H")) < 5 then Tracker:AddStat("Night", dt) end
      local st = Tracker:Me().stats
      local len = ns.Now() - session.start
      if len > (st.tLongest or 0) then st.tLongest = len end
      -- tid per dag (til streak og «i dag») og per sone
      st.days = st.days or {}
      local day = date("%Y-%m-%d")
      st.days[day] = (st.days[day] or 0) + dt
      local zone = Tracker:Me().live and Tracker:Me().live.zone
      if zone and zone ~= "" then
        st.zones = st.zones or {}
        st.zones[zone] = (st.zones[zone] or 0) + dt
      end
      local c = Tracker:MyChar()
      if c.played then c.played = c.played + dt end
    end
  end
  lastTick = t
end

function Tracker:Start()
  -- /reload eller rask re-innlogging fortsetter samme økt (ellers «logger vi på» på nytt)
  local t = ns.Now()
  if ns.db.sessionStart and ns.db.lastAliveAt and (t - ns.db.lastAliveAt) < 180 then
    session.start = ns.db.sessionStart
  else
    session.start = t
  end
  ns.db.sessionStart = session.start
  session.startLevel = ns.S(UnitLevel, "player") or 1
  lastMoney = ns.S(GetMoney)
  lastTick = GetTime()
  self:RefreshCharInfo()
  self:UpdateLive()
  rollWeek(self:Me().stats)
  self:InitKills()
  self:InitXP()

  C_Timer.NewTicker(15, tick)
  C_Timer.NewTicker(20, function() Tracker:MaybeSendStatus() end)
  C_Timer.NewTicker(180, function() Tracker:SendStats() end)
  -- husk økten løpende, slik at oppsummeringen kan vises ved neste innlogging
  C_Timer.NewTicker(20, function() Tracker:SaveSession() end)
end

function Tracker:SessionSummary()
  local played = ns.Now() - session.start
  return {
    char = ns.Comm:MyFull(), at = ns.Now(), online = played,
    levels = math.max(0, (ns.S(UnitLevel, "player") or session.startLevel or 1) - (session.startLevel or 1)),
    quests = session.quests, gold = session.gold, deaths = session.deaths, kills = session.kills,
    best = ns.Pulse and ns.Pulse.sess and ns.Pulse.sess.best or nil,
  }
end

function Tracker:SaveSession()
  ns.db.lastAliveAt = ns.Now()
  if (ns.Now() - session.start) < 120 then return end
  ns.db.lastSession = self:SessionSummary()
end

ns:On("TIME_PLAYED_MSG", function(total, thisLevel)
  if ns.isSecret(total) then return end
  local c = Tracker:MyChar()
  c.played = total
  c.playedAt = ns.Now()
  if type(thisLevel) == "number" and not ns.isSecret(thisLevel) then
    c.playedLevel, c.playedLevelAt = thisLevel, ns.Now()
  end
end)

-- /played on this level, ticking live (nil until the game has told us once this session)
function Tracker:TimeThisLevel()
  local c = self:MyChar()
  if not c.playedLevel or not c.playedLevelAt then return nil end
  if c.playedLevelAt < (ns.db.sessionStart or 0) - 5 then return nil end
  return c.playedLevel + math.max(0, ns.Now() - c.playedLevelAt)
end

-- one ding, handled once: PLAYER_LEVEL_UP, or (when the game hides the number mid-fight) the level
-- as soon as it can be read again
local function onLevelUp(level)
  if type(level) ~= "number" then return end
  local c = Tracker:MyChar()
  if c.dingDone and c.dingDone >= level then return end
  c.dingDone = level
  c.level = level
  c.hist = c.hist or {}
  table.insert(c.hist, { t = ns.Now(), l = level, p = c.played })
  c.prevLevelTime = Tracker:TimeThisLevel()
  c.playedLevel, c.playedLevelAt = 0, ns.Now()
  while #c.hist > 80 do table.remove(c.hist, 1) end
  session.levels = session.levels + 1
  Tracker:AddStat("Levels", 1)
  -- achievement-tellere
  local h = tonumber(date("%H"))
  if h and h < 5 then ns.CntFlag("dingNight") end
  if ns.S(IsInInstance) then ns.CntFlag("dingDungeon") end
  if (ns.S(GetXPExhaustion) or 0) > 0 then ns.CntFlag("dingRested") end
  ns.Cnt("levelsNoDeath")
  ns.CntMax("bestLevelsNoDeath", ns.db.cnt.levelsNoDeath or 0)
  session.lastDingAt = ns.Now()
  Tracker:Event("DING", level, Tracker:PlayedNow() or "")
  Tracker:SendStatusSoon()
  ns:Fire("LEVELUP", level)
end

ns:On("PLAYER_LEVEL_UP", function(level)
  if not ns.isSecret(level) and type(level) == "number" then return onLevelUp(level) end
  -- the number is hidden (combat): read our level as soon as the game shows it again
  local before = Tracker:MyChar().dingDone or 0
  local tries = 0
  local function poll()
    tries = tries + 1
    local l = ns.S(UnitLevel, "player")
    if type(l) == "number" and l > before then return onLevelUp(l) end
    if tries < 60 then C_Timer.After(1, poll) end
  end
  C_Timer.After(0.5, poll)
end)

-- (1.5.5) deaths that aren't: a priest's Spirit of Redemption makes the game say "dead" when the
-- angel starts and again when it ends (one death), and a paladin's Divine Intervention is a sacrifice
-- (no death at all). Every PLAYER_DEAD handler asks this; one answer per death event.
local DI_SPELL = 19752
local lastReal, lastAsk, verdict, diAt = -100, -100, false, -100
ns:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
  if unit == "player" and spellID == DI_SPELL then diAt = GetTime() end
end)
function ns.OwnDeathIgnored()
  local t = GetTime()
  if t - lastAsk < 3 then return verdict end
  lastAsk = t
  if t - diAt < 15 then verdict = true
  elseif t - lastReal < 30 then verdict = true
  else verdict, lastReal = false, t end
  return verdict
end

ns:On("PLAYER_DEAD", function()
  if ns.OwnDeathIgnored() then return end
  local me = Tracker:Me()
  local loc = Tracker:Location()
  local zone = loc.zone ~= "" and loc.zone or "unknown place"
  if loc.sub and loc.sub ~= "" and loc.sub ~= zone and not loc.inInst then zone = loc.sub .. ", " .. zone end
  me.deathZone = zone
  me.deathAt = ns.Now()
  -- (1.4.70) battleground deaths don't count towards the week's deaths (only world PvP and PvE)
  local inBG = ns.Kills and ns.Kills.InPvPInstance and ns.Kills:InPvPInstance()
  if not inBG then
    session.deaths = session.deaths + 1
    Tracker:AddStat("Deaths", 1)
  end
  -- achievement-tellere
  ns.CntDay("deathsDay")
  ns.CntMax("bestDayDeaths", (ns.db.cnt.deathsDay or {})[date("%Y-%m-%d")] or 0)
  ns.db.cnt.deathsByZone = ns.db.cnt.deathsByZone or {}
  local dz = (loc.zone ~= "" and loc.zone) or "?"
  ns.db.cnt.deathsByZone[dz] = (ns.db.cnt.deathsByZone[dz] or 0) + 1
  ns.CntMax("maxDeathsZone", ns.db.cnt.deathsByZone[dz])
  if ns.Now() - session.start < 120 then ns.CntFlag("deathAfterLogin") end
  if session.lastDingAt and ns.Now() - session.lastDingAt < 120 then ns.CntFlag("deathAfterDing") end
  if loc.inInst then ns.CntFlag("deathDungeon") end
  if (ns.S(UnitLevel, "player") or 0) >= 60 then ns.CntFlag("deathAt60") end
  ns.db.cnt.levelsNoDeath = 0
  -- who/what killed me, and the funny line to go with it (picked here, so everyone sees the same).
  -- The game's death recap needs a moment to fill in, so this waits up to ~3 s before posting.
  Tracker.lastKiller = nil
  local dzone = zone
  local function post(k)
    local kb, kc, kd = "", "", ""
    if k then
      local idx = ns.Deaths:Pick(k.cat)
      if idx then
        kb, kc, kd = k.cat .. ":" .. idx, ns.Clean(k.killer or "", 40), ns.Clean(k.extra or "", 30)
        Tracker.lastKiller = k
        -- killed by an Alliance player: remember them a week, so killing them back is a "revenge" kill
        if k.cat == "PLAYER" and k.killer and k.killer ~= "" then
          ns.db.killedBy = ns.db.killedBy or {}
          ns.db.killedBy[ns.ShortName(k.killer):lower()] = ns.Now()
        end
      end
    end
    Tracker:Event("DEAD", ns.Clean(dzone, 40), kb, kc, kd)
  end
  -- battlegrounds and arenas: no death posts (only world PvP and PvE count)
  if ns.Kills and ns.Kills:InPvPInstance() then
    -- nothing posted
  elseif ns.Deaths and ns.Deaths.Resolve then
    ns.Deaths:Resolve(post)
  else
    post(nil)
  end
  Tracker:SendStats(2)
end)

ns:On("QUEST_TURNED_IN", function()
  session.quests = session.quests + 1
  Tracker:AddStat("Quests", 1)
  ns.CntDay("questsDay")
  ns.CntMax("bestDayQuests", (ns.db.cnt.questsDay or {})[date("%Y-%m-%d")] or 0)
  ns:MarkDirty()
end)

-- (1.4.70) money that only moved between people isn't "earned": gold taken from a player's mail
-- (your alt, a friend) or received in a trade. Auction house mail still counts.
local movedUntil = 0
local function markMoved() movedUntil = ns.Now() + 3 end
if hooksecurefunc then
  for _, fn in ipairs({ "TakeInboxMoney", "AutoLootMailItem" }) do
    if _G[fn] then
      hooksecurefunc(fn, function(i)
        local ok, _, _, sender, _, money, _, _, _, _, _, _, isGM = pcall(GetInboxHeaderInfo, i)
        if not ok or not money or money == 0 then return end
        -- auction house mail comes from the auction house, which isn't a player
        local ah = type(sender) == "string" and (sender:find("Auction") or sender:find("auction"))
        if not ah and not isGM then markMoved() end
      end)
    end
  end
end
ns:On("TRADE_SHOW", markMoved)
ns:On("TRADE_ACCEPT_UPDATE", markMoved)
ns:On("TRADE_CLOSED", markMoved)

ns:On("PLAYER_MONEY", function()
  local m = ns.S(GetMoney)
  if not m then return end
  if lastMoney and m > lastMoney and ns.Now() > movedUntil then
    local diff = m - lastMoney
    session.gold = session.gold + diff
    Tracker:AddStat("Gold", diff)
  end
  lastMoney = m
end)

for _, ev in ipairs({ "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "PLAYER_FLAGS_CHANGED" }) do
  ns:On(ev, function() Tracker:SendStatusSoon() end)
end

-- PvP-kills (honorable kills), hvis spillet gir addons tilgang
local lastHK
local function readHK()
  if not GetPVPLifetimeStats then return nil end
  local ok, hk = pcall(GetPVPLifetimeStats)
  if ok and type(hk) == "number" and not ns.isSecret(hk) then return hk end
end
function Tracker:InitKills() lastHK = readHK() end
ns:On("PLAYER_PVP_KILLS_CHANGED", function()
  local hk = readHK()
  if hk and lastHK and hk > lastHK then
    Tracker:AddStat("Kills", hk - lastHK)
    ns:MarkDirty()
  end
  if hk then lastHK = hk end
end)

ns:On("NEW_MOUNT_ADDED", function()
  Tracker:Event("MOUNT")
  ns.Cnt("mounts")
  if (ns.S(UnitLevel, "player") or 60) < 40 then ns.CntFlag("mountBefore40") end
end)

-- antall mounts du allerede har (hvis spillet gir tilgang)
function Tracker:CountMounts()
  if not (C_MountJournal and C_MountJournal.GetMountIDs) then return end
  local ok, ids = pcall(C_MountJournal.GetMountIDs)
  if not ok or type(ids) ~= "table" then return end
  local n = 0
  for _, id in ipairs(ids) do
    local ok2, _, _, _, _, _, _, _, _, _, _, collected = pcall(C_MountJournal.GetMountInfoByID, id)
    if ok2 and collected and not ns.isSecret(collected) then n = n + 1 end
  end
  ns.CntMax("mounts", n)
end

ns:On("SKILL_LINES_CHANGED", function()
  if not Tracker.profTimer then
    Tracker.profTimer = true
    C_Timer.After(10, function()
      Tracker.profTimer = nil
      Tracker:SendProfessions()
    end)
  end
end)

ns:On("TRADE_SKILL_LIST_UPDATE", function()
  if Tracker.recipeTimer then return end
  Tracker.recipeTimer = true
  C_Timer.After(2, function()
    Tracker.recipeTimer = nil
    Tracker:ScanRecipes()
  end)
end)

-- Loot: del episke (eller blå, om valgt) ting du får
local lootPatterns
local lootPushed = {}
local function buildLootPatterns()
  lootPatterns, lootPushed = {}, {}
  for _, key in ipairs({ "LOOT_ITEM_SELF", "LOOT_ITEM_SELF_MULTIPLE", "LOOT_ITEM_PUSHED_SELF", "LOOT_ITEM_PUSHED_SELF_MULTIPLE" }) do
    local s = _G[key]
    if type(s) == "string" then
      -- "%s" i Blizzards tekst blir til (.+), "%d" til tall
      local pat = s:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%s", "(.+)"):gsub("%%d", "%%d+")
      lootPatterns[#lootPatterns + 1] = "^" .. pat
      lootPushed[#lootPatterns] = key:find("PUSHED") and true or nil
    end
  end
end

-- blue (rare) and better drops go to the gang. Two ways in, so none is missed:
--  1) the loot line in chat ("You receive loot: …")
--  2) the bags themselves: in a dungeon the game can hide loot lines from addons (Midnight
--     engine), so a new blue+ item that shows up in the bags counts too
local LOOT_MIN = 3
local lootSeen = {}      -- itemID -> GetTime() of the last post (one post per drop)

local function qualityOf(itemID, link)
  local q = C_Item and C_Item.GetItemQualityByID and C_Item.GetItemQualityByID(itemID)
  if type(q) == "number" and not ns.isSecret(q) then return q end
  if type(link) == "string" then
    local n = link:match("|cnIQ(%d)")
    if n then return tonumber(n) end
    local hexc = link:match("|cff(%x%x%x%x%x%x)")
    local byHex = { ["1eff00"] = 2, ["0070dd"] = 3, ["a335ee"] = 4, ["ff8000"] = 5 }
    if hexc and byHex[hexc:lower()] then return byHex[hexc:lower()] end
  end
  return nil
end

-- only things worth showing off get posted: gear (weapons, armour), recipes, mounts and pets.
-- Not materials (enchanting shards …), writs, quest items, consumables, containers – whatever their colour.
local function isMaterial(itemID)
  local f = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  if not f then return false end
  local ok, _, _, _, _, _, classID, subID = pcall(f, itemID)
  if not ok or type(classID) ~= "number" or ns.isSecret(classID) then return false end
  if classID == 2 or classID == 4 or classID == 9 or classID == 17 then return false end   -- weapon, armour, recipe, battle pet
  if classID == 15 and (subID == 2 or subID == 5) then return false end                     -- companion pet, mount
  return true
end
Tracker.IsMaterial = isMaterial

local function postLoot(itemID, quality)
  if not itemID or not quality or quality < math.min(ns.db.settings.lootMinQuality or LOOT_MIN, LOOT_MIN) then return end
  if quality > 5 then return end   -- no heirlooms / tokens
  if isMaterial(itemID) then return end
  local last = lootSeen[itemID]
  if last and GetTime() - last < 20 then return end
  lootSeen[itemID] = GetTime()
  Tracker:Event("LOOT", itemID, quality)
  if quality >= 4 then ns.Cnt("epics") end
end
Tracker.PostLoot = postLoot

ns:On("CHAT_MSG_LOOT", function(text)
  if type(text) ~= "string" or ns.isSecret(text) then return end
  if not lootPatterns then buildLootPatterns() end
  for i, pat in ipairs(lootPatterns) do
    local link = text:match(pat)
    if link then
      local itemID = tonumber(link:match("item:(%d+)"))
      if not itemID then return end
      -- "You receive item: …" (pushed) also shows for vendor buys and mail: only count it as loot
      -- when no mailbox, vendor, auction house, trade or bank is (or just was) open
      if lootPushed[i] and Tracker.Busy and Tracker.Busy() then return end
      local q = qualityOf(itemID, link)
      if q then postLoot(itemID, q)
      else
        -- item not in the cache yet: ask once more in a moment
        C_Timer.After(1.5, function() postLoot(itemID, qualityOf(itemID, link)) end)
      end
      return
    end
  end
end)

-- the bags (plus what you wear, so swapping gear isn't "new"): count blue+ items
local bagCount, bagReady = nil, false
local busy = {}          -- bank, mail, trade, merchant, auction house open: items arriving there aren't drops
local function countBags()
  local out = {}
  local api = C_Container
  if not api or not api.GetContainerNumSlots then return nil end
  for bag = 0, 4 do
    local okN, n = pcall(api.GetContainerNumSlots, bag)
    for slot = 1, (okN and type(n) == "number" and n or 0) do
      local okI, info = pcall(api.GetContainerItemInfo, bag, slot)
      if okI and type(info) == "table" and info.itemID and not ns.isSecret(info.itemID)
        and type(info.quality) == "number" and not ns.isSecret(info.quality) and info.quality >= LOOT_MIN then
        out[info.itemID] = (out[info.itemID] or 0) + (info.stackCount or 1)
      end
    end
  end
  for slot = 1, 19 do
    local ok, id = pcall(GetInventoryItemID, "player", slot)
    if ok and type(id) == "number" and not ns.isSecret(id) then out[id] = (out[id] or 0) + 1 end
  end
  return out
end

local busyUntil = 0
local function isBusy()
  for _, v in pairs(busy) do if v then return true end end
  return GetTime() < busyUntil
end
Tracker.Busy = isBusy

-- the bags only count right after real looting: a loot window (corpse, chest, herb), a loot roll,
-- a quest reward, or a loot line the game hid from us. Crafting, mail, the auction house, trades,
-- vendors and the bank never open a loot window, so items from there are never "new gear".
local lootSignalAt = 0
for _, ev in ipairs({ "LOOT_OPENED", "LOOT_READY", "LOOT_SLOT_CLEARED", "LOOT_CLOSED", "LOOT_ROLLS_COMPLETE",
  "QUEST_TURNED_IN", "QUEST_LOOT_RECEIVED", "ENCOUNTER_LOOT_RECEIVED" }) do
  ns:On(ev, function() lootSignalAt = GetTime() end)
end
ns:On("CHAT_MSG_LOOT", function(text) if ns.isSecret(text) then lootSignalAt = GetTime() end end)
local function justLooted() return GetTime() - lootSignalAt < 6 end

local function rescan(post)
  local now = countBags()
  if not now then return end
  if post and bagCount and bagReady and not isBusy() and justLooted() then
    for id, n in pairs(now) do
      if n > (bagCount[id] or 0) then
        -- give the loot line a moment to post it first (no double post)
        C_Timer.After(2, function()
          local okQ, q = pcall(qualityOf, id)
          if okQ and q and q >= LOOT_MIN then postLoot(id, q) end
        end)
      end
    end
  end
  bagCount = now
end

local bagWait = false
ns:On("BAG_UPDATE_DELAYED", function()
  if bagWait then return end
  bagWait = true
  C_Timer.After(0.5, function() bagWait = false rescan(true) end)
end)
ns:On("PLAYER_ENTERING_WORLD", function()
  bagReady = false
  C_Timer.After(5, function() rescan(false) bagReady = true end)
end)
for open, close in pairs({ BANKFRAME_OPENED = "BANKFRAME_CLOSED", MAIL_SHOW = "MAIL_CLOSED", TRADE_SHOW = "TRADE_CLOSED",
  MERCHANT_SHOW = "MERCHANT_CLOSED", AUCTION_HOUSE_SHOW = "AUCTION_HOUSE_CLOSED", GUILDBANKFRAME_OPENED = "GUILDBANKFRAME_CLOSED" }) do
  ns:On(open, function() busy[open] = true end)
  -- after closing: take the new contents as the baseline, nothing from there is a drop
  ns:On(close, function()
    busy[open] = nil
    busyUntil = GetTime() + 3
    C_Timer.After(1, function() rescan(false) end)
  end)
end

ns:On("PLAYER_CAMPING", function()
  Tracker:SaveSession()
  local sum = Tracker:SessionSummary()
  -- (1.4.33) with recaps on, nothing pops up at logout: the recap is saved and offered at the next login
  if ns.Recap and ns.db.settings.recaps ~= false then
    if ns.Recap.SaveForLogin then pcall(ns.Recap.SaveForLogin) end
    return
  end
  ns:Fire("SHOW_SUMMARY", sum, false)
end)

ns:On("PLAYER_LOGOUT", function()
  Tracker:SaveSession()
  -- si ha det direkte (køen rekker ikke å gå), så de andre ser oss offline med en gang
  pcall(function() ns.Comm:SendBye() end)
  if ns.db then ns.db.lastSessionShown = false end
end)

-- Bytte av sone kan også bety bytte av layer (annen backend): koble til på nytt
ns:On("ZONE_CHANGED_NEW_AREA", function() ns.Comm:OnWorldChanged() end)
