-- Chillan? – (1.6.0) farm mode: /chill farm (or the ··· menu) starts a farm session until you stop
-- it. The tiles and the card turn into farm info: time, gold per hour, gold farmed (cash looted, items
-- at vendor or auction price, quest gold), mobs and items, the best item. In a dungeon the boss faces
-- stay and every reset is the next run; in the open world it's just the zone. The instance resets are
-- counted all the time (5 per hour; Forever has no daily cap). Stopping posts one line to the gang and keeps the
-- session for the history (per zone and per day). Ideas from KiwiFarm; our own code.
local ADDON, ns = ...

local F = {}
ns.Farm = F

-- WoW Forever: 5 fresh instances an hour (hotfix 20 Nov 2026), no daily cap
F.HOUR_CAP = 5

local function db()
  ns.db.farm = ns.db.farm or {}
  local d = ns.db.farm
  d.hist = d.hist or {}
  return d
end
F.DB = db
local function now() return ns.Now() end
local function zoneName()
  local ok, z = pcall(GetRealZoneText)
  return (ok and type(z) == "string" and z ~= "") and z or "Somewhere"
end
local function inInstance()
  local ok, inI, kind = pcall(IsInInstance)
  return ok and inI and (kind == "party" or kind == "raid") or false
end
local function myMoney()
  local ok, m = pcall(GetMoney)
  return (ok and type(m) == "number" and not ns.isSecret(m)) and m or nil
end

function F.Cur() return ns.db and ns.db.farm and ns.db.farm.cur or nil end
function F.On() return F.Cur() ~= nil end

-- seconds farmed: pauses don't count
function F.Secs(s)
  s = s or F.Cur()
  if not s then return 0 end
  local t = (s.stopAt or now()) - (s.start or now()) - (s.pauseSum or 0)
  if s.paused then t = t - ((s.stopAt or now()) - s.paused) end
  return math.max(0, t)
end
function F.Gold(s)
  s = s or F.Cur()
  if not s then return 0 end
  return (s.cash or 0) + (s.items or 0) + (s.quests or 0)
end
-- copper per hour, once there's a minute to go on
function F.PerHour(s)
  s = s or F.Cur()
  local secs = F.Secs(s)
  if secs < 60 then return nil end
  return math.floor(F.Gold(s) / secs * 3600)
end

---------------------------------------------------------------------------
-- start, pause, stop
---------------------------------------------------------------------------
function F:Start()
  if F.On() then return F.Cur() end
  local d = db()
  local s = { start = now(), pauseSum = 0, zone = zoneName(), day = date("%Y-%m-%d"),
    cash = 0, items = 0, quests = 0, mobs = 0, itemsN = 0, loot = {}, runs = 0, runSecs = 0 }
  if inInstance() then
    local r = ns.Extras and ns.Extras.CurrentRun and ns.Extras:CurrentRun()
    s.inst = (r and r.name) or s.zone
    s.zone = s.inst
  end
  d.cur = s
  F.money = myMoney()
  ns.Print("Farm mode on: " .. s.zone .. ". /chill farm again (or Stop on the card) ends it.")
  F:Changed()
  return s
end

function F:TogglePause()
  local s = F.Cur()
  if not s then return end
  if s.paused then
    s.pauseSum = (s.pauseSum or 0) + (now() - s.paused)
    s.paused = nil
  else
    s.paused = now()
  end
  F:Changed()
end

-- what the gang sees: "farmed Zul'Farrak · 1h 12m · 4 runs · 84g · 71g/h"
function F.Summary(s)
  return {
    zone = s.zone, inst = s.inst, secs = math.floor(F.Secs(s)), gold = F.Gold(s), gph = F.PerHour(s) or 0,
    cash = s.cash or 0, items = s.items or 0, quests = s.quests or 0, mobs = s.mobs or 0, itemsN = s.itemsN or 0,
    runs = s.runs or 0, runSecs = s.runSecs or 0, best = s.best, t = s.start, day = s.day,
  }
end

function F:Stop(quiet)
  local s = F.Cur()
  if not s then return end
  if s.paused then s.pauseSum = (s.pauseSum or 0) + (now() - s.paused) s.paused = nil end
  local d = db()
  d.cur = nil
  local sum = F.Summary(s)
  -- a minute or more is worth keeping
  if sum.secs >= 60 then
    ns.PushCapped(d.hist, sum, 300)
    if not quiet and ns.Tracker and ns.Tracker.Event and sum.gold > 0 then
      pcall(ns.Tracker.Event, ns.Tracker, "FARM", sum.zone, tostring(sum.secs), tostring(sum.gold),
        sum.runs .. "|" .. sum.gph .. "|" .. (sum.inst and "1" or "0"))
    end
  end
  if not quiet then
    ns.Print("Farm session ended: " .. sum.zone .. " · " .. ns.Duration(sum.secs) .. " · " .. F.GoldShort(sum.gold)
      .. (sum.gph > 0 and (" · " .. F.GoldShort(sum.gph) .. "/h") or ""))
  end
  F:Changed()
  return sum
end

function F:Toggle()
  if F.On() then F:Stop() else F:Start() end
end

function F:Changed()
  ns:Fire("PULSE")
  ns:Fire("FARM")
  if ns.Tiles and ns.Tiles.Layout then pcall(ns.Tiles.Layout, ns.Tiles) end
  if ns.NowCard and ns.NowCard.Update then pcall(ns.NowCard.Update, ns.NowCard) end
end

-- "84g 82s" / "71g"
function F.GoldShort(c) return ns.Coins(c, true) end

---------------------------------------------------------------------------
-- what a session counts
---------------------------------------------------------------------------
ns:On("PLAYER_MONEY", function()
  local m = myMoney()
  if not m then return end
  local before = F.money
  F.money = m
  local s = F.Cur()
  if not s or s.paused or not before then return end
  if F.InTown() then return end
  local delta = m - before
  if delta <= 0 then return end
  local src = ns.Pulse and ns.Pulse.GoldSource and ns.Pulse.GoldSource(delta) or "other in"
  if src == "loot" then s.cash = (s.cash or 0) + delta
  elseif src == "quest" then s.quests = (s.quests or 0) + delta
  else return end
  ns:Fire("PULSE")
end)
ns:On("PLAYER_LOGIN", function() F.money = myMoney() end)
-- (1.6.10) in town: trading (auction house, mail, vendor, trade, bank) or resting in a city or inn
function F.InTown()
  -- (1.6.11) inside a dungeon you're never in town (only a trade or vendor actually open there counts)
  local okI, inI = pcall(IsInInstance)
  if okI and inI then
    local k = ns.Pulse and ns.Pulse.Trading and ns.Pulse.Trading()
    return (k == "trade" or k == "vendor") and (TradeFrame and TradeFrame:IsShown() or MerchantFrame and MerchantFrame:IsShown()) and true or false
  end
  if ns.Pulse and ns.Pulse.Trading and ns.Pulse.Trading() then return true end
  local ok, r = pcall(IsResting)
  return ok and r and true or false
end

local lootPats
local function buildLoot()
  lootPats = {}
  for _, fmt in ipairs({ LOOT_ITEM_SELF_MULTIPLE or "You receive loot: %sx%d.", LOOT_ITEM_PUSHED_SELF_MULTIPLE or "You receive item: %sx%d.",
      LOOT_ITEM_SELF or "You receive loot: %s.", LOOT_ITEM_PUSHED_SELF or "You receive item: %s." }) do
    local f = fmt:gsub("%%s", "@S@"):gsub("%%d", "@D@")
    f = f:gsub("([%%%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
    f = f:gsub("@S@", "(.+)"):gsub("@D@", "(%%d+)")
    lootPats[#lootPats + 1] = "^" .. f .. "$"
  end
end
function F.ParseLoot(msg)
  if type(msg) ~= "string" or ns.isSecret(msg) then return nil end
  if not lootPats then buildLoot() end
  for _, p in ipairs(lootPats) do
    local link, n = msg:match(p)
    if link then return link, tonumber(n) or 1 end
  end
end
ns:On("CHAT_MSG_LOOT", function(msg)
  local s = F.Cur()
  if not s or s.paused then return end
  -- (1.6.10) an auction house buy, a trade, mail or a vendor isn't farming
  if F.InTown() then return end
  local link, n = F.ParseLoot(msg)
  if not link then return end
  local P = ns.Pulse
  local v = (P and P.ItemValue and P.ItemValue(link, n, true)) or 0
  s.items = (s.items or 0) + v
  s.itemsN = (s.itemsN or 0) + n
  s.loot = s.loot or {}
  s.loot[link] = (s.loot[link] or 0) + n
  local each = n > 0 and v / n or v
  if not s.best or each > (s.best.v or 0) then s.best = { link = link, v = math.floor(each) } end
  ns:Fire("PULSE")
end)
-- a kill by you or your group
ns:On("PARTY_KILL", function()
  local s = F.Cur()
  if not s or s.paused then return end
  s.mobs = (s.mobs or 0) + 1
end)
-- (1.6.3) the gold looted since the last run ended (or the session began), and which run this was
function F.RunGold()
  local s = F.Cur()
  if not s then return 0, 0 end
  local g = F.Gold(s) - (s.runGold0 or 0)
  s.runGold0 = F.Gold(s)
  s.runNo = (s.runNo or 0) + 1
  return math.max(0, g), s.runNo
end
-- a dungeon run done during the session (a reset ends one): the runs and their average time
ns:Listen("RUN_CARD", function(sum)
  local s = F.Cur()
  if not s or type(sum) ~= "table" or sum.raid then return end
  s.runs = (s.runs or 0) + 1
  s.runSecs = (s.runSecs or 0) + (tonumber(sum.dur) or 0)
  if not s.inst then s.inst = sum.name end
end)

---------------------------------------------------------------------------
-- (1.6.1) instance lockouts, counted the way the game does (and Naowh's tracker, read for ideas):
-- a copy counts once, when you go into it, and its hour runs from then. Going back into the same copy
-- doesn't count again until it's reset (the reset message) or an hour has passed. A /reload or login
-- inside doesn't count. A reset doesn't give an hour back.
---------------------------------------------------------------------------
local HOUR = 3600
-- (1.6.6) a copy's hour runs from when you LEFT it (or last left it, after going back in), not from
-- when you went in: Henrik's ZF copies freed a run's length later than Chillan and Naowh said. While
-- you're inside, it can't free.
-- (1.6.10) and a little sooner than that: from Henrik's runs the game freed copies up to a minute or
-- two before Chillan's hour was up. Every time you get into a copy while Chillan still counted 5, it
-- learns by how much (d.early, up to 3 min); a "too many instances" makes it careful again.
function F.FreeAt(e, t)
  if e.inn then return (t or time()) + HOUR end
  if e.freed then return e.freed end
  local d = ns.db and ns.db.farm
  return (e.out or e.t) + HOUR - ((d and d.early) or 0)
end
-- the newest entry for a copy
local function entryOf(d, name)
  for i = #(d.entries or {}), 1, -1 do local e = d.entries[i] if e.n == name and not e.guess then return e end end
end
-- you're out of every copy (left, or into a different one)
local function leaveAll(d, t, except)
  for _, e in ipairs(d.entries or {}) do
    if e.inn and e ~= except then e.inn = nil e.out = t end
  end
end
F.LeaveAll = function(t) leaveAll(db(), t or time()) end
local function prune(d)
  local t = time()
  d.entries = d.entries or {}
  while d.entries[1] and t - d.entries[1].t > 86400 do table.remove(d.entries, 1) end
  d.live = d.live or {}
  for k, v in pairs(d.live) do
    if type(v) ~= "table" then d.live[k] = nil
    else
      local e = entryOf(d, k)
      if t >= (e and F.FreeAt(e, t) or ((v.at or 0) + HOUR)) then d.live[k] = nil end
    end
  end
end
-- a copy entered at `at` (now by default); returns true when it counted
function F.NoteEntry(name, at)
  if not name or name == "" then return false end
  local d = db()
  prune(d)
  local t = at or time()
  local copy = d.live[name]
  if copy then
    -- back into the same copy: not a new one, but its hour starts again when you leave
    local e = entryOf(d, name)
    leaveAll(d, t, e)
    if e and not at then e.inn, e.out = true, nil end
    return false
  end
  leaveAll(d, t)
  -- (1.6.10) let in while Chillan still counted every slot taken: the soonest-freeing copy was free
  -- already. It goes, and Chillan learns how early the game is.
  if not at then
    local busy, soon = 0, nil
    for _, e in ipairs(d.entries) do
      if F.FreeAt(e, t) > t then
        busy = busy + 1
        if not e.inn and (not soon or F.FreeAt(e, t) < F.FreeAt(soon, t)) then soon = e end
      end
    end
    if busy >= F.HOUR_CAP and soon then
      if soon.guess then
        for i = #d.entries, 1, -1 do if d.entries[i] == soon then table.remove(d.entries, i) end end
      else
        local early = F.FreeAt(soon, t) - t
        d.early = math.min(180, math.max(d.early or 0, math.floor(early + 10)))
        soon.freed = t
      end
    end
  end
  d.live[name] = { at = t }
  -- a guess (see NoteCapHit) gives way to a real copy once we'd be over the cap
  if F.Lockouts().hour >= F.HOUR_CAP then
    for i = #d.entries, 1, -1 do if d.entries[i].guess and F.FreeAt(d.entries[i], t) > t then table.remove(d.entries, i) break end end
  end
  d.entries[#d.entries + 1] = { t = t, n = name, inn = (not at) or nil, out = at and t or nil }
  table.sort(d.entries, function(x, y) return x.t < y.t end)
  ns:Fire("PULSE")
  return true
end
F.NoteInstance = F.NoteEntry
-- a reset: the next time in is a new copy (the hour already used stays used)
function F.NoteReset(name)
  local d = db()
  d.live = d.live or {}
  d.live[name] = nil
end
-- a copy we didn't see change (someone else reset it): found out when a boss you killed is up again
function F.NoteMissedCopy(name, at)
  F.NoteReset(name)
  F.NoteEntry(name, at)
end
-- "You have entered too many instances recently.": the game says 5, so it's 5. A copy we missed gets the
-- clock of the newest one we know (not the oldest: then two would free at once, 5 -> 3); if a real copy
-- turns up later while we're at 5, the guess makes room for it.
function F.NoteCapHit()
  local d = db()
  prune(d)
  local L = F.Lockouts()
  if L.hour >= F.HOUR_CAP then return end
  local t = time()
  local newest, out
  for _, e in ipairs(d.entries) do
    if F.FreeAt(e, t) > t and (not newest or e.t > newest) then newest, out = e.t, (e.inn and t or e.out) end
  end
  newest = newest or t
  -- (1.6.10) Chillan thought a slot was free and the game said no: it had learnt too much
  if d.early and d.early > 0 then d.early = math.floor(d.early / 2) end
  -- (1.6.7) the usual reason is a copy freeing later than Chillan worked out, not a copy it missed: the
  -- stand-in frees in 10 minutes (if the game still says no then, it's added again), and going into
  -- a new copy proves a slot was free and drops it
  for _ = 1, F.HOUR_CAP - L.hour do d.entries[#d.entries + 1] = { t = newest, out = t - HOUR + 600, n = "?", guess = true } end
  table.sort(d.entries, function(x, y) return x.t < y.t end)
  ns:Fire("PULSE")
end
local resetPat, capTexts
ns:On("CHAT_MSG_SYSTEM", function(msg)
  if type(msg) ~= "string" or ns.isSecret(msg) then return end
  if not resetPat then
    local fmt = INSTANCE_RESET_SUCCESS or "%s has been reset."
    resetPat = "^" .. fmt:gsub("([%%%(%)%.%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%%%s", "(.+)") .. "$"
    capTexts = { "You have entered too many instances recently." }
    for _, k in ipairs({ "TRANSFER_ABORT_TOO_MANY_INSTANCES", "ERR_TOO_MANY_INSTANCES", "INSTANCE_UNAVAILABLE_TOO_MANY" }) do
      if type(_G[k]) == "string" then capTexts[#capTexts + 1] = _G[k] end
    end
  end
  local name = msg:match(resetPat)
  if name then
    F.NoteReset(name)
    F.ShareReset(name)
    return
  end
  for _, c in ipairs(capTexts) do if msg == c then F.NoteCapHit() return end end
end)
-- (1.6.4) only the one who resets sees the game's message: tell the group, so every Chillan in it knows
-- the next time in is a new copy (Naowh's tracker does the same for Nova users)
function F.ShareReset(name)
  if not (IsInGroup and IsInGroup()) or not ns.Comm then return end
  local scope = (IsInRaid and IsInRaid()) and "RAID" or "PARTY"
  pcall(ns.Comm.SendScope, ns.Comm, ns.Comm:Build("RST", name, ns.pid), scope, 1)
end
C_Timer.After(0, function()
  if not (ns.Comm and ns.Comm.Handle) then return end
  ns.Comm:Handle("RST", function(f)
    local name, pid = f[1], f[2]
    if type(name) ~= "string" or name == "" or pid == ns.pid then return end
    F.NoteReset(name)
    if ns.Extras and ns.Extras.OnReset then pcall(ns.Extras.OnReset, name) end
  end)
end)
-- the same message can come as a red error line
ns:On("UI_ERROR_MESSAGE", function(_, msg)
  if type(msg) == "string" and not ns.isSecret(msg) and msg:find("too many instances") then F.NoteCapHit() end
end)
-- going in: a dungeon or raid, not a /reload or login inside
-- (1.6.10) you leave a copy when its loading screen starts, not when the next place has loaded
ns:On("LOADING_SCREEN_ENABLED", function()
  local ok, inI, kind = pcall(IsInInstance)
  if ok and inI and (kind == "party" or kind == "raid") then F.loadOut = time() end
end)
ns:On("PLAYER_ENTERING_WORLD", function(isLogin, isReload)
  if not ns.db then return end
  local ok, inI, kind = pcall(IsInInstance)
  local d = db()
  if not (ok and inI and (kind == "party" or kind == "raid")) then
    -- out in the world: every copy you were in starts its hour now
    if not (isLogin or isReload) then
      local t = time()
      leaveAll(d, (F.loadOut and t - F.loadOut < 120) and F.loadOut or t)
    end
    F.loadOut = nil
    return
  end
  local okN, name = pcall(GetInstanceInfo)
  if not (okN and type(name) == "string" and not ns.isSecret(name)) then return end
  if isLogin or isReload then
    -- back inside after a login or reload: the copy is held again until you leave
    local e = d.live and d.live[name] and entryOf(d, name)
    if e then e.inn, e.out = true, nil end
    return
  end
  F.NoteEntry(name)
end)
-- logging out inside: its hour runs from then
ns:On("PLAYER_LOGOUT", function() if ns.db then leaveAll(db(), time()) end end)
-- { hour = n, day = n, nextFree = secs or nil }
function F.Lockouts()
  local d = ns.db and ns.db.farm
  local list = d and d.entries or {}
  local t = time()
  local hour, day, oldest = 0, 0, nil
  for _, e in ipairs(list) do
    if t - e.t < 86400 then day = day + 1 end
    local free = F.FreeAt(e, t)
    if free > t then
      hour = hour + 1
      if not e.inn and (not oldest or free < oldest) then oldest = free end
    end
  end
  local nextFree = (hour >= F.HOUR_CAP and oldest) and (oldest - t) or nil
  return { hour = hour, day = day, nextFree = nextFree, oldest = oldest and (oldest - t) or nil }
end
-- (1.6.6) once: copies from before this version get a leave time from their run (its start plus its
-- length), the closest Chillan can tell
ns:On("PLAYER_LOGIN", function() C_Timer.After(1.5, function()
  if not ns.db then return end
  local d = db()
  if d.lockV3 then return end
  d.lockV3 = true
  for _, e in ipairs(d.entries or {}) do
    if not e.out and not e.inn and not e.guess and F.RunFor then
      local r = F.RunFor(e)
      if r and r.dur then e.out = e.t + r.dur end
    end
  end
end) end)
-- (1.6.1) once: the list 1.6.0 kept (some copies twice, some clocks moved) is rebuilt from the runs you
-- did in the last hour (each run is a copy you went into, at its start)
ns:On("PLAYER_LOGIN", function() C_Timer.After(1, function()
  if not ns.db then return end
  local d = db()
  if d.lockV == 2 then return end
  d.lockV = 2
  local t = time()
  local fresh = {}
  for _, e in ipairs(d.entries or {}) do if t - e.t >= HOUR then fresh[#fresh + 1] = e end end
  local seen = {}
  local function add(r)
    if type(r) ~= "table" or not r.start or seen[r] then return end
    seen[r] = true
    if t - r.start < HOUR then fresh[#fresh + 1] = { t = r.start, n = r.name } end
  end
  for _, r in ipairs(ns.db.runs or {}) do add(r) end
  add(ns.db.curRun)
  table.sort(fresh, function(x, y) return x.t < y.t end)
  d.entries = fresh
  d.live = {}
  for _, e in ipairs(fresh) do if t - e.t < HOUR then d.live[e.n] = { at = e.t } end end
end) end)

---------------------------------------------------------------------------
-- history: per zone and per day
---------------------------------------------------------------------------
-- { zone = { n, secs, gold, bestGph } } sorted by gold per hour
function F.ByZone()
  local by, list = {}, {}
  for _, h in ipairs(ns.db.farm and ns.db.farm.hist or {}) do
    local z = h.zone or "?"
    local e = by[z]
    if not e then e = { zone = z, n = 0, secs = 0, gold = 0, bestGph = 0, inst = h.inst } by[z] = e list[#list + 1] = e end
    e.n, e.secs, e.gold = e.n + 1, e.secs + (h.secs or 0), e.gold + (h.gold or 0)
    if (h.gph or 0) > e.bestGph then e.bestGph = h.gph end
  end
  for _, e in ipairs(list) do e.gph = e.secs > 0 and math.floor(e.gold / e.secs * 3600) or 0 end
  table.sort(list, function(a, b) return a.gph > b.gph end)
  return list
end
-- the gold farmed on a day ("2026-12-11"), finished sessions plus the one running
function F.Day(day)
  day = day or date("%Y-%m-%d")
  local gold, secs, n = 0, 0, 0
  for _, h in ipairs(ns.db.farm and ns.db.farm.hist or {}) do
    if h.day == day then gold, secs, n = gold + (h.gold or 0), secs + (h.secs or 0), n + 1 end
  end
  local s = F.Cur()
  if s and s.day == day then gold, secs = gold + F.Gold(s), secs + F.Secs(s) end
  return gold, secs, n
end
function F.ZoneBefore(zone)
  for _, e in ipairs(F.ByZone()) do if e.zone == zone then return e end end
end

---------------------------------------------------------------------------
-- tooltips (the tiles)
---------------------------------------------------------------------------
function F.Tooltip(owner)
  local s = F.Cur()
  GameTooltip:SetOwner(owner, "ANCHOR_BOTTOM")
  GameTooltip:AddLine("Gold farmed this session", 1, 1, 1)
  if not s then GameTooltip:Show() return end
  local G = F.GoldShort
  GameTooltip:AddDoubleLine("Cash looted", G(s.cash), 0.75, 0.78, 0.82, 1, 1, 1)
  GameTooltip:AddDoubleLine("Items (vendor / AH)", G(s.items), 0.75, 0.78, 0.82, 1, 1, 1)
  GameTooltip:AddDoubleLine("Quests", G(s.quests), 0.75, 0.78, 0.82, 1, 1, 1)
  GameTooltip:AddDoubleLine("Mobs · items", ns.Num(s.mobs or 0) .. " · " .. ns.Num(s.itemsN or 0), 0.75, 0.78, 0.82, 1, 1, 1)
  -- the items worth most
  local list = {}
  for link, n in pairs(s.loot or {}) do
    local v = (ns.Pulse and ns.Pulse.ItemValue and ns.Pulse.ItemValue(link, n, true)) or 0
    list[#list + 1] = { link = link, n = n, v = v }
  end
  table.sort(list, function(a, b) return a.v > b.v end)
  if #list > 0 then
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Worth most", 0.6, 0.63, 0.66)
    for i = 1, math.min(8, #list) do
      local x = list[i]
      GameTooltip:AddDoubleLine(x.link .. (x.n > 1 and (" x" .. x.n) or ""), G(x.v), 1, 1, 1, 1, 1, 1)
    end
  end
  GameTooltip:Show()
end
-- (1.6.4) the run that went with a copy (started within two minutes of going in)
local function runFor(e)
  return F.RunFor(e)
end
function F.RunFor(e)
  local best
  local function try(r)
    if type(r) == "table" and r.name == e.n and r.start and math.abs(r.start - e.t) < 120 then best = r end
  end
  for _, r in ipairs(ns.db.runs or {}) do try(r) end
  try(ns.db.curRun)
  local cur = ns.Extras and ns.Extras.CurrentRun and ns.Extras:CurrentRun()
  try(cur)
  return best
end
function F.LockTooltip(owner)
  local L = F.Lockouts()
  GameTooltip:SetOwner(owner, "ANCHOR_BOTTOM")
  GameTooltip:AddLine("Instance resets", 1, 1, 1)
  GameTooltip:AddDoubleLine("This hour", L.hour .. " / " .. F.HOUR_CAP, 0.75, 0.78, 0.82, 1, 1, 1)
  if L.oldest then
    GameTooltip:AddDoubleLine(L.hour >= F.HOUR_CAP and "Next free in" or "Oldest frees in", ns.RaidMode.mmss(L.oldest), 0.75, 0.78, 0.82, 1, 1, 1)
  end
  -- (1.6.4) the copies this hour, newest first: when you went in, where, how the run went, when it frees
  local t = time()
  local list = {}
  for _, e in ipairs(ns.db.farm and ns.db.farm.entries or {}) do
    if F.FreeAt(e, t) > t then list[#list + 1] = e end
  end
  table.sort(list, function(a, b) return a.t > b.t end)
  if #list > 0 then GameTooltip:AddLine(" ") end
  for _, e in ipairs(list) do
    local where = e.guess and "(the game said not yet)" or tostring(e.n or "?")
    local r = not e.guess and runFor(e)
    local bits = {}
    if r and (r.bosses or 0) > 0 then bits[#bits + 1] = ns.Plural(r.bosses, "boss", "bosses") end
    if r and r.dur then bits[#bits + 1] = math.floor(r.dur / 60) .. "m" end
    local left = date("%H:%M", e.t) .. "  " .. where .. (#bits > 0 and ("  |cff78808A" .. table.concat(bits, " · ") .. "|r") or "")
    GameTooltip:AddDoubleLine(left, e.inn and "inside now" or ("frees " .. ns.RaidMode.mmss(F.FreeAt(e, t) - t)), 0.92, 0.92, 0.96, 0.6, 0.63, 0.66)
  end
  local earlier = L.day - L.hour
  if earlier > 0 then GameTooltip:AddLine(earlier .. " more earlier today", 0.52, 0.55, 0.57) end
  GameTooltip:Show()
end

-- "Resets 3 / 5 this hour · next free 18:40 · 9 / 30 today" (coloured near the cap)
function F.LockLine()
  local L = F.Lockouts()
  local C = ns.C
  local col = L.hour >= F.HOUR_CAP and C.red or (L.hour >= F.HOUR_CAP - 1 and C.amber or C.text)
  local line = ns.Colorize(L.hour .. " / " .. F.HOUR_CAP, col) .. ns.Colorize(" this hour", C.muted)
  if L.oldest then
    line = line .. ns.Colorize(L.hour >= F.HOUR_CAP and " · next free in " or " · oldest frees in ", C.muted) .. ns.RaidMode.mmss(L.oldest)
  end
  return line
end

-- (the feed, 1.6.3) one line per farm run: "Zul'Farrak run 4 · 8 bosses · 9g 40s · 14m"
function ns.FarmRunText(it)
  local bosses, n = tostring(it.d or ""):match("^(%d+)|(%d+)")
  local bits = { tostring(it.a or "?") .. (tonumber(n) and (" run " .. n) or "") }
  if tonumber(bosses) then bits[#bits + 1] = ns.Plural(tonumber(bosses), "boss", "bosses") end
  bits[#bits + 1] = F.GoldShort(tonumber(it.c) or 0)
  if tonumber(it.b) then bits[#bits + 1] = ns.Duration(tonumber(it.b)) end
  return table.concat(bits, " · ")
end
-- (the feed) "farmed Zul'Farrak · 1h 12m · 4 runs · 84g · 71g/h"
function ns.FarmText(it)
  local secs, gold = tonumber(it.b) or 0, tonumber(it.c) or 0
  local runs, gph = tostring(it.d or ""):match("^(%d+)|(%d+)")
  runs, gph = tonumber(runs) or 0, tonumber(gph) or 0
  local bits = { "farmed " .. tostring(it.a or "?"), ns.Duration(secs) }
  if runs > 0 then bits[#bits + 1] = ns.Plural(runs, "run") end
  bits[#bits + 1] = F.GoldShort(gold)
  if gph > 0 then bits[#bits + 1] = F.GoldShort(gph) .. "/h" end
  return table.concat(bits, " · ")
end
