-- Chillan? – group radar, ready check, dungeon log, chronicle and gang notes on the map
local ADDON, ns = ...
local X = {}
ns.Extras = X
local Comm = ns.Comm

---------------------------------------------------------------------------
-- Gruppe-radar: kompis på omtrent samme level i samme sone, og dere er ikke i gruppe
---------------------------------------------------------------------------
local radarSeen = {}
function X:Radar()
  if not ns.db.settings.radar or not ns.codeHash then return end
  local me = ns.Tracker:Me()
  local L = me.live or {}
  if L.inInst or not L.zone or L.zone == "" then return end
  -- (1.4.75) already in a group: no "quest together?" popups
  if (IsInGroup and IsInGroup()) or (GetNumGroupMembers and (GetNumGroupMembers() or 0) > 0) then return end
  local myLvl = ns.S(UnitLevel, "player") or 0
  for pid, p in pairs(ns.db.people) do
    local pl = p.live or {}
    local c = ns:PersonChar(p) or {}
    if pid ~= ns.pid and p.main and ns:IsOnline(p) and not pl.inInst and pl.zone == L.zone
      and c.level and math.abs(c.level - myLvl) <= 3 and not ns.InMyGroup(p) then
      local key = pid .. "|" .. L.zone
      if not radarSeen[key] or (ns.Now() - radarSeen[key]) > 1800 then
        radarSeen[key] = ns.Now()
        ns:Fire("TOAST", { kind = "radar", pid = pid, char = pl.char or p.main,
          title = ns:ShortWho(p) .. " is also in " .. L.zone,
          text = "Level " .. c.level .. (pl.sub and pl.sub ~= "" and (" · " .. pl.sub) or "") .. " – quest together?" })
      end
    end
  end
end

---------------------------------------------------------------------------
-- Klar-sjekk før dungeon: bag-plasser, holdbarhet, mat og drikke
---------------------------------------------------------------------------
function X:MyReadiness()
  local free, total = 0, 0
  local food = 0
  local api = C_Container
  for bag = 0, 4 do
    local nSlots = api and ns.S(api.GetContainerNumSlots, bag) or 0
    local nFree = api and ns.S(api.GetContainerNumFreeSlots, bag) or 0
    total, free = total + (nSlots or 0), free + (nFree or 0)
    for slot = 1, (nSlots or 0) do
      local info = api.GetContainerItemInfo and ns.S(api.GetContainerItemInfo, bag, slot)
      if type(info) == "table" and info.itemID then
        local _, _, _, _, _, classID, subclassID = ns.S(C_Item.GetItemInfoInstant, info.itemID)
        if classID == 0 and subclassID == 5 then food = food + (info.stackCount or 1) end
      end
    end
  end
  local low
  for slot = 1, 18 do
    local cur, max = ns.S(GetInventoryItemDurability, slot)
    if cur and max and max > 0 then
      local pct = cur / max * 100
      if not low or pct < low then low = pct end
    end
  end
  return { free = free, total = total, dur = low and math.floor(low) or 100, food = food }
end

X.ready = {}
function X:StartReadyCheck()
  if not ns.codeHash then return end
  local id = Comm:NewId()
  self.readyId = id
  self.ready = { [ns.pid] = self:MyReadiness() }
  self.readyGroup = (ns.S(GetNumGroupMembers) or 0) > 0
  Comm:Broadcast(Comm:Build("RC", id, ns.pid, self.readyGroup), 1)
  ns:Fire("READY_UPDATE")
  if ns.Overlays.ShowReady then ns.Overlays:ShowReady() end
end

Comm:Handle("RC", function(f, sender)
  local id, pid, group = f[1], f[2], f[3] == "1"
  if not pid or pid == ns.pid then return end
  local p = ns:GetPerson(pid)
  if group and not ns.InMyGroup(p) then return end
  local r = X:MyReadiness()
  Comm:SendTo(sender, Comm:Build("RR", id, ns.pid, r.free, r.total, r.dur, r.food), 1)
end)

Comm:Handle("RR", function(f)
  if f[1] ~= X.readyId or not f[2] then return end
  X.ready[f[2]] = { free = tonumber(f[3]) or 0, total = tonumber(f[4]) or 0, dur = tonumber(f[5]) or 100, food = tonumber(f[6]) or 0 }
  ns:Fire("READY_UPDATE")
end)

---------------------------------------------------------------------------
-- Dungeon-logg: tid, dødsfall, bosser og hvem fra gjengen som var med
---------------------------------------------------------------------------
local run
-- the dungeon or raid run in progress (Gang pulse reads time, bosses and deaths from it)
function X:CurrentRun() return run end
local function gangInGroup()
  local pids = { ns.pid }
  local n = ns.S(GetNumGroupMembers) or 0
  if n == 0 then return pids end
  local byName = {}
  for pid, p in pairs(ns.db.people) do
    for _, c in pairs(p.chars or {}) do if c.name then byName[c.name] = pid end end
  end
  local prefix = (ns.S(IsInRaid) and "raid") or "party"
  local seen = { [ns.pid] = true }
  local hidden = false
  for i = 1, n do
    local name = ns.S(UnitName, prefix .. i)
    if name == nil and ns.S(UnitExists, prefix .. i) ~= false then hidden = true end
    local pid = name and byName[name]
    if pid and not seen[pid] then seen[pid] = true pids[#pids + 1] = pid end
  end
  -- (1.4.81) inside instances the game hides party names: the gang members seen in this group before
  -- (while names showed) still count, so only one of you posts the run's lines
  local mem = X.groupMem
  if hidden then
    -- more remembered than the group holds now: someone left, so the list can't be trusted
    if mem and #mem > n then mem = nil end
    if mem then for _, pid in ipairs(mem) do if not seen[pid] then seen[pid] = true pids[#pids + 1] = pid end end end
  else
    X.groupMem = { unpack(pids) }
    ns.db.groupMem = X.groupMem
  end
  -- (1.6.15) the gang members whose Chillan we've heard on the party/raid channel lately are in this
  -- group, names hidden or not (in a raid the game hides them, so each of you posted every boss)
  if ns.Comm and ns.db.roster then
    local t = ns.Now()
    for _, r in pairs(ns.db.roster) do
      if r.pid and r.party and t - r.party <= 180 and not seen[r.pid] then seen[r.pid] = true pids[#pids + 1] = r.pid end
    end
  end
  return pids
end
ns:On("GROUP_LEFT", function() X.groupMem = nil if ns.db then ns.db.groupMem = nil
  for _, r in pairs(ns.db.roster or {}) do r.party = nil end end end)
ns:On("PLAYER_LOGIN", function() X.groupMem = ns.db and ns.db.groupMem or nil end)
X.GangInGroup = gangInGroup

-- (1.6.15) the lockout ID of a raid you're saved to, by its name
function X.LockId(name)
  if not (GetNumSavedInstances and GetSavedInstanceInfo) or type(name) ~= "string" then return nil end
  local base = ns.Bosses and ns.Bosses.Split and ns.Bosses.Split(name) or name
  for i = 1, (GetNumSavedInstances() or 0) do
    local ok, nm, id, reset, _, locked = pcall(GetSavedInstanceInfo, i)
    if ok and nm == base and id and not ns.isSecret(id) and (reset or 0) > 0 then return tostring(id) end
  end
end

-- one of the gang in the group posts (the lowest id), so lines don't come twice
local function iPost()
  local m = gangInGroup()
  table.sort(m)
  return m[1] == ns.pid, #m
end

-- (1.4.0) the gang's best time for this dungeon/raid before this run (from the feed)
function X:BestFor(name, kind)
  local rr = ns.Bosses and ns.Bosses.RunRecord and ns.Bosses:RunRecord(name)
  local best = (kind or "DUNGEON") == "DUNGEON" and rr and rr.s or nil
  for _, it in ipairs(ns.db.feed or {}) do
    if it.kind == (kind or "DUNGEON") and it.a == name then
      local d = tonumber(it.b)
      -- (1.4.76) whole runs only
      local whole = (kind or "DUNGEON") ~= "DUNGEON" or ns.Bosses:IsComplete(name, tostring(it.d or ""):match("^(%d+)"))
      if whole and d and d > 0 and (not best or d < best) then best = d end
    end
  end
  return best
end

-- the card when a run ends: bosses, time, XP, loot value, deaths, wipes, best drop, most deaths…
function X:RunSummary(r)
  r = r or run
  if not r then return nil end
  local n, total, _, extra = ns.Bosses:Count(r.name, r.killed)
  -- (1.4.81) the run's own loot and XP: when the card comes as you leave, the run is already closed
  local pr = ns.Pulse.RunFor and ns.Pulse:RunFor(r.start)
  if not pr then pr = select(2, ns.Pulse:Run()) end
  local floorName, floorN = nil, 0
  for name, k in pairs(r.deathsBy or {}) do if k > floorN then floorName, floorN = name, k end end
  local fastName, fastSecs
  for name, secs in pairs(r.killed or {}) do
    if type(secs) == "number" and secs > 5 and (not fastSecs or secs < fastSecs) then fastName, fastSecs = name, secs end
  end
  local bestDrop, bestQ = nil, -1
  for _, link in ipairs(pr and pr.items or {}) do
    local q = ns.Pulse.LinkQuality(link)
    if q > bestQ then bestDrop, bestQ = link, q end
  end
  for _, g in ipairs(r.gangLoot or {}) do
    local q = ns.Pulse.LinkQuality(g.link)
    if q > bestQ then bestDrop, bestQ = g.link, q end
  end
  local dur = (r.endAt or ns.Now()) - X.RunFrom(r)
  local best = self:BestFor(r.name, r.raid and "RAID" or "DUNGEON")
  return { name = r.name, raid = r.raid, dur = dur, bosses = n, total = total, extra = extra, deaths = r.deaths or 0,
    wipes = r.wipes or 0, xp = pr and pr.xp or 0, value = ns.Pulse:LootValue(pr),
    floor = floorName, floorN = floorN, fast = fastName, fastSecs = fastSecs,
    drop = bestDrop, dropQ = bestQ, record = best and dur < best and n >= (total or n) or false, best = best,
    gangLoot = r.gangLoot }
end

-- (1.4.90) the run's loot value (vendor, in copper) for the Dungeons tab; travels with the run's post as
-- "~silver" at the end of the member list (old versions find no person by that and skip it)
local function runValue(r)
  local pr = ns.Pulse and ns.Pulse.RunFor and ns.Pulse:RunFor(r.start)
  return pr and math.floor(ns.Pulse:LootValue(pr) or 0) or nil
end
local function withValue(members, r)
  local v = runValue(r)
  local list = table.concat(members, ",")
  if v and v > 0 then list = list .. ",~" .. math.floor(v / 100) end
  return list
end

local function finishRun()
  if not run then return end
  local r = run
  run = nil
  ns.db.curRun = nil
  local dur = (r.endAt or ns.Now()) - X.RunFrom(r)
  if dur < 180 or r.bosses == 0 then return end
  r.dur = dur
  r.members = gangInGroup()
  r.value = runValue(r)
  local pr = ns.Pulse and ns.Pulse.RunFor and ns.Pulse:RunFor(r.start)
  r.xp = pr and tonumber(pr.xp) or nil
  ns.db.runs = ns.db.runs or {}
  -- (1.4.90) 500 runs (~630 bytes each, ~300 KB) for the Dungeons tab; past the latest 100 only what
  -- the stats use is kept (the strangers in the group, how each kill was seen and tries go)
  ns.PushCapped(ns.db.runs, r, 500)
  local old = ns.db.runs[#ns.db.runs - 100]
  if old then old.outGroup, old.outN, old.killHow, old.tries, old.seen, old.cardShown, old.pullName, old.baronEnds = nil, nil, nil, nil, nil, nil, nil, nil end
  table.sort(r.members)
  -- (1.4.91) into the gang run ledger, and your record to the friends online
  if ns.Ledger then
    local ok, rec = pcall(ns.Ledger.FromOwn, ns.Ledger, r)
    if ok and rec then pcall(ns.Ledger.Share, ns.Ledger, rec) end
  end
  -- the card, if the last boss didn't already show it (none in farm mode)
  if not r.cardShown and not (ns.Farm and ns.Farm.On and ns.Farm.On()) then
    local sum = X:RunSummary(r)
    if sum then ns:Fire("RUN_CARD", sum) end
  end
  if r.members[1] == ns.pid and not r.posted then
    if r.raid then
      local _, total = ns.Bosses:Count(r.name, r.killed)
      ns.Tracker:Event("RAID", r.name, math.floor(dur), r.wipes or 0, r.bosses .. "/" .. (total or "?") .. "|" .. #r.members)
    else
      ns.Tracker:Event("DUNGEON", ns.Bosses:RunName(r.name, r.killed), math.floor(dur), r.deaths, r.bosses .. "|" .. withValue(r.members, r))
    end
  end
end

-- a new run (or the saved one after /reload)
function X.StartRun(name, raid, keep)
  run = keep or { name = name, start = ns.Now(), deaths = 0, bosses = 0, char = ns.Comm:MyFull() }
  run.raid = raid and true or false
  run.killed = run.killed or {}
  run.deathsBy = run.deathsBy or {}
  run.wipes = run.wipes or 0
  run.gangLoot = run.gangLoot or {}
  run.seen = ns.Now()
  ns.db.curRun = run
  X.foughtAt = {}
end
-- (1.4.91) a run's time runs from the first pull after zoning in (buffing and waiting at the door
-- don't count); before the first pull, from zoning in
function X.RunFrom(r) return r and (r.firstPull or r.start) or ns.Now() end

-- (1.4.91) a run saved before a logout, /reload or crash that isn't carried on: kept like any ended
-- run (it used to be dropped, so the run was lost)
function X.FinishSaved(saved)
  if type(saved) ~= "table" or saved == run or not saved.start then return end
  if ns.db.curRun == saved then ns.db.curRun = nil end
  local stop = saved.endAt or saved.leftAt or saved.seen or saved.start
  local dur = stop - X.RunFrom(saved)
  if dur < 180 or (saved.bosses or 0) == 0 then return end
  saved.endAt = stop
  saved.endWhy = saved.endWhy or "not carried on"
  saved.dur = dur
  saved.members = saved.members or { ns.pid }
  ns.db.runs = ns.db.runs or {}
  for _, r in ipairs(ns.db.runs) do if r.start == saved.start then return end end
  ns.PushCapped(ns.db.runs, saved, 500)
  if ns.Ledger then pcall(ns.Ledger.FromOwn, ns.Ledger, saved) end
end
local function onWorld()
  local inInst, kind = ns.S(IsInInstance)
  if inInst and (kind == "party" or kind == "raid") then
    local name = ns.S(GetInstanceInfo)
    local instID = select(8, ns.S(GetInstanceInfo))
    ns.Bosses.curInstID = (type(instID) == "number" and not ns.isSecret(instID)) and instID or nil
    ns.Bosses.curInstName = (type(name) == "string" and not ns.isSecret(name)) and name or nil
    if name and (not run or run.name ~= name) then
      finishRun()
      -- after /reload inside the same dungeon: carry on with the saved run (time, bosses, deaths)
      local saved = ns.db.curRun
      local resetAt = ns.db.resetAt and ns.db.resetAt[name]
      if saved and saved.name == name and saved.char == ns.Comm:MyFull() and (ns.Now() - (saved.seen or 0)) < 1800
        and not (resetAt and resetAt >= (saved.leftAt or saved.seen or 0)) then
        run = saved
      else
        run = nil
        X.FinishSaved(saved)
      end
      X.StartRun(name, kind == "raid", run)
    end
  elseif run then
    -- left the dungeon: often just a death + corpse run or a hearth to repair. (1.4.62) The run
    -- ends at once when you leave the group, the group is mostly new people, the dungeon is reset
    -- or you queue for another; otherwise after 5 minutes outside (not counting time dead).
    if not run.leftAt then
      run.leftAt = ns.Now()
      run.outGroup, run.outN = X.GroupNames()
    end
  end
  if run and inInst and (kind == "party" or kind == "raid") then
    -- (1.5.8) back inside: when you last walked out (the end of the run if this turns out to be a new copy)
    if run.leftAt then run.lastOut = run.leftAt end
    run.leftAt, run.outGroup, run.outN, run.deadFor = nil, nil, nil, nil
  end
  X.CheckRunEnd()
end

-- the names in your group right now (outside a dungeon they can be read)
function X.GroupNames()
  local out, n = {}, 0
  local num = ns.S(GetNumGroupMembers) or 0
  local raid = ns.S(IsInRaid)
  for i = 1, math.min(40, num) do
    local u = raid and ("raid" .. i) or (i == 1 and "player" or ("party" .. (i - 1)))
    local nm = ns.S(UnitName, u)
    if type(nm) == "string" and nm ~= "" then out[nm] = true n = n + 1 end
  end
  return out, n
end

X.RUN_FALLBACK = 300
local function endRun(why)
  if not run then return end
  run.endAt = run.leftAt or ns.Now()
  run.endWhy = why
  finishRun()
end
-- (1.4.62) has the run you walked out of ended? Only while you're outside it
function X.CheckRunEnd()
  if not run or not run.leftAt then return end
  -- left the group (or it broke up); a solo run waits for the fallback (corpse runs)
  if (run.outN or 0) > 1 and not ns.S(IsInGroup) then return endRun("left the group") end
  -- the group is mostly new people
  local was = run.outGroup
  if was then
    local now, n = X.GroupNames()
    local new = 0
    for nm in pairs(now) do if not was[nm] then new = new + 1 end end
    if n > 1 and new * 2 > n then return endRun("new group") end
  end
  -- queued for another dungeon
  if GetLFGMode and LE_LFG_CATEGORY_LFD then
    local ok, mode = pcall(GetLFGMode, LE_LFG_CATEGORY_LFD)
    if ok and (mode == "queued" or mode == "proposal") then return endRun("queued") end
  end
end

C_Timer.NewTicker(5, function()
  if not run or not run.leftAt then return end
  X.CheckRunEnd()
  if not run or not run.leftAt then return end
  -- time spent dead outside doesn't count (a corpse run)
  if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then
    run.deadFor = (run.deadFor or 0) + 5
    return
  end
  if ns.Now() - run.leftAt - (run.deadFor or 0) > X.RUN_FALLBACK then endRun("5 minutes outside") end
end)
ns:On("GROUP_ROSTER_UPDATE", function() C_Timer.After(1, X.CheckRunEnd) pcall(gangInGroup) end)
ns:On("GROUP_LEFT", function() C_Timer.After(1, X.CheckRunEnd) end)
ns:On("LFG_UPDATE", function() C_Timer.After(1, X.CheckRunEnd) end)
-- "Wailing Caverns has been reset."
ns:On("CHAT_MSG_SYSTEM", function(msg)
  if type(msg) ~= "string" or ns.isSecret(msg) then return end
  local fmt = INSTANCE_RESET_SUCCESS or "%s has been reset."
  local pat = "^" .. fmt:gsub("([%%%(%)%.%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%%%s", "(.+)") .. "$"
  local name = msg:match(pat)
  if not name then return end
  X.OnReset(name)
end)
-- (1.6.4) a reset: yours (the game's message) or your group's (a Chillan friend's reset, sent to the group)
function X.OnReset(name)
  -- (1.6.0) remember the reset: a run saved before it (a /reload outside) is never carried on
  ns.db.resetAt = ns.db.resetAt or {}
  ns.db.resetAt[name] = ns.Now()
  if run and name == run.name then
    endRun("reset")
  else
    local saved = ns.db.curRun
    if saved and saved ~= run and saved.name == name then
      saved.endAt = saved.endAt or saved.leftAt or saved.seen
      saved.endWhy = "reset"
      pcall(X.FinishSaved, saved)
      -- its card (and the farm's run count), like any run that ends
      if not saved.cardShown and saved.dur then
        local ok, sum = pcall(X.RunSummary, X, saved)
        if ok and sum then ns:Fire("RUN_CARD", sum) end
      end
    end
  end
end

-- (1.5.8) a reset dungeon is a new copy of it. The game doesn't always say "has been reset" (only to
-- the one who reset it, and not at all when a copy times out), but every creature's GUID carries the
-- copy it lives in ("Creature-0-server-map-copy-npc-spawn"). Seeing mobs of another copy of the
-- dungeon you're running (twice, to be sure) ends the old run and starts a new one.
local copySeen, copyHits = nil, 0
function X.CopyOf(guid)
  if type(guid) ~= "string" or ns.isSecret(guid) then return nil end
  local kind, map, copy = guid:match("^(%a+)%-%d+%-%d+%-(%d+)%-(%d+)%-%d+%-")
  if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
  return map .. ":" .. copy, tonumber(map)
end
function X.SeeGUID(guid)
  if not run or run.leftAt then return end
  -- what a GUID looks like on this client (kept for checking the copy detection)
  if type(guid) == "string" and not ns.isSecret(guid) and not (ns.db.guidProbe and ns.db.guidProbe.n >= 5) then
    ns.db.guidProbe = ns.db.guidProbe or { n = 0, list = {} }
    ns.db.guidProbe.n = ns.db.guidProbe.n + 1
    table.insert(ns.db.guidProbe.list, guid .. " | here=" .. tostring(ns.Bosses and ns.Bosses.curInstID))
  elseif ns.isSecret(guid) then
    ns.db.guidProbe = ns.db.guidProbe or { n = 0, list = {} }
    ns.db.guidProbe.secret = (ns.db.guidProbe.secret or 0) + 1
  end
  local key, map = X.CopyOf(guid)
  if not key then return end
  local here = ns.Bosses and ns.Bosses.curInstID
  if here and map ~= here then return end
  if not run.copy then run.copy = key copySeen, copyHits = nil, 0 return end
  if key == run.copy then copySeen, copyHits = nil, 0 return end
  if copySeen ~= key then copySeen, copyHits = key, 1 return end
  copyHits = copyHits + 1
  if copyHits < 2 then return end
  -- a fresh copy: the old run ended when you left it
  local name, raid = run.name, run.raid
  copySeen, copyHits = nil, 0
  run.endAt = run.endAt or run.lastOut or ns.Now()
  run.endWhy = "reset"
  finishRun()
  X.StartRun(name, raid)
  run.copy = key
  ns:Fire("PULSE")
end
local function seeUnit(unit)
  local ok, g = pcall(UnitGUID, unit)
  if ok then X.SeeGUID(g) end
end
ns:On("NAME_PLATE_UNIT_ADDED", function(unit) seeUnit(unit) end)
ns:On("PLAYER_TARGET_CHANGED", function() seeUnit("target") end)
ns:On("UPDATE_MOUSEOVER_UNIT", function() seeUnit("mouseover") end)
ns:On("UNIT_DIED", function(guid) X.SeeGUID(guid) end)

ns:On("PLAYER_ENTERING_WORLD", function() C_Timer.After(2, onWorld) end)
ns:On("PLAYER_LOGIN", function()
  C_Timer.After(20, function()
    local saved = ns.db and ns.db.curRun
    if saved and saved ~= run and (ns.Now() - (saved.leftAt or saved.seen or 0)) > X.RUN_FALLBACK then pcall(X.FinishSaved, saved) end
  end)
end)
ns:On("ZONE_CHANGED_NEW_AREA", function() C_Timer.After(2, onWorld) end)
C_Timer.NewTicker(60, function() if run then run.seen = ns.Now() end end)
ns:On("PLAYER_LOGOUT", function() if run then run.seen = ns.Now() end end)

-- (1.4.0) deaths in the group: who's dead now vs a second ago (the combat log is closed to addons)
local deadNow = {}
local function groupUnits()
  local units = { "player" }
  local n = ns.S(GetNumGroupMembers) or 0
  if ns.S(IsInRaid) then
    for i = 1, math.min(40, n) do units[#units + 1] = "raid" .. i end
  else
    for i = 1, math.min(4, math.max(0, n - 1)) do units[#units + 1] = "party" .. i end
  end
  return units
end
-- (1.4.76) one death per person per 30 s: a priest's Spirit of Redemption is "dead", then an angel
-- for 15 s, then dead again – that's one death
local lastDeathOf = {}
local function countDeath(name)
  if not run then return end
  if lastDeathOf[name] and GetTime() - lastDeathOf[name] < 30 then return end
  lastDeathOf[name] = GetTime()
  run.deaths = (run.deaths or 0) + 1
  run.deathsBy[name] = (run.deathsBy[name] or 0) + 1
  if run.pullAt then run.fightDeaths = (run.fightDeaths or 0) + 1 end
  ns:Fire("PULSE")
end
local lastOwnDeath = 0
C_Timer.NewTicker(1, function()
  if not run or run.leftAt then deadNow = {} return end
  local now = {}
  for _, u in ipairs(groupUnits()) do
    local name = ns.S(UnitName, u)
    local dead = ns.S(UnitIsDeadOrGhost, u)
    if type(name) == "string" and name ~= "" and dead == true then
      now[name] = true
      if not deadNow[name] then
        if u == "player" then
          if not (ns.OwnDeathIgnored and ns.OwnDeathIgnored()) then countDeath(name) end
          lastOwnDeath = GetTime()
        else
          countDeath(name)
        end
      end
    end
  end
  deadNow = now
end)
-- your own death, in case the group check can't see it (secret value mid-fight)
ns:On("PLAYER_DEAD", function()
  if not run or GetTime() - lastOwnDeath < 5 then return end
  lastOwnDeath = GetTime()
  if ns.OwnDeathIgnored and ns.OwnDeathIgnored() then return end
  countDeath(ns.S(UnitName, "player") or "you")
end)

-- (1.4.82) a boss is down, from whichever sign came first: the encounter ending, an "X dies" line,
-- a unit death or party kill with the creature's ID, or the dead boss on your target or a nameplate.
-- Each boss counts once per run; a later, better time (the encounter's pull to kill) replaces a rough one.
local ENC_ALSO = { [3063] = { "Gyth" } }   -- Rend's encounter: Gyth went down in it too
X.engagedAt = {}
X.combatAt = nil
function X:BossDown(name, secs, how, fightDeaths)
  if not run or type(name) ~= "string" or name == "" then return false end
  local had = run.killed[name]
  -- (1.5.8) a boss you already killed, killed again after you walked out and back in: the dungeon was
  -- reset (no reset message seen, e.g. a group member reset it). The run ended when you walked out;
  -- the kills since then belong to the new run.
  local killedAt = had and run.killAt and run.killAt[name] and (run.start or 0) + run.killAt[name]
  if had and killedAt and run.lastOut and killedAt < run.lastOut then
    local old, out = run, run.lastOut
    local moved = {}
    for b, at in pairs(old.killAt or {}) do
      if (old.start or 0) + at >= out and old.killed[b] then
        moved[b] = { old.killed[b], old.killHow and old.killHow[b], (old.start or 0) + at }
        old.killed[b], old.killAt[b] = nil, nil
        if old.killHow then old.killHow[b] = nil end
        old.bosses = math.max(0, (old.bosses or 0) - 1)
      end
    end
    old.endAt = out
    old.endWhy = "reset"
    finishRun()
    X.StartRun(old.name, old.raid)
    run.start = out
    -- (1.6.1) that was a copy we didn't see change: it counts toward the hour (from when you went back in)
    if ns.Farm and ns.Farm.NoteMissedCopy then pcall(ns.Farm.NoteMissedCopy, old.name, math.floor(out)) end
    for b, v in pairs(moved) do
      run.killed[b] = v[1]
      run.killAt = run.killAt or {}
      run.killAt[b] = math.max(0, v[3] - out)
      if v[2] then run.killHow = run.killHow or {}; run.killHow[b] = v[2] end
      run.bosses = run.bosses + 1
    end
    had = nil
  end
  if had then
    -- already counted: keep the encounter's own time when it comes after a rougher one
    if how == "encounter" and secs and (had == true or run.killHow and run.killHow[name] ~= "encounter") then
      run.killed[name] = secs
      run.killHow = run.killHow or {}
      run.killHow[name] = how
      ns:Fire("PULSE")
    end
    return false
  end
  -- (1.4.84) a boss from the other side (LBRS after UBRS) or the other wing: that's a new instance,
  -- so the run so far ends and a new one starts with this kill
  local okW, wNew = pcall(function() return ns.Bosses.WingOf and ns.Bosses.WingOf(run.name, name) end)
  if not okW then wNew = nil end
  if wNew and run.bosses > 0 then
    local other = false
    for k in pairs(run.killed) do
      local w = ns.Bosses.WingOf(run.name, k)
      if w and w ~= wNew then other = true end
    end
    if other then
      local nm, raid, pullAt = run.name, run.raid, run.pullAt
      run.endAt = ns.Now()
      run.endWhy = "other side"
      finishRun()
      X.StartRun(nm, raid)
      run.pullAt = pullAt
      run.firstPull = ns.Now()
    end
  end
  if not secs then
    local from = X.engagedAt[name] or run.pullAt or X.combatAt
    if from then secs = math.max(1, math.floor(GetTime() - from + 0.5)) end
  end
  run.bosses = run.bosses + 1
  run.lastBoss = name
  run.killed[name] = secs or true
  -- (1.4.84) when in the run it died (the boss card), and the card pops out
  run.killAt = run.killAt or {}
  run.killAt[name] = math.max(0, ns.Now() - (run.start or ns.Now()))
  C_Timer.After(0.5, function() ns:Fire("BOSS_DOWN", name) end)
  run.killHow = run.killHow or {}
  run.killHow[name] = how
  run.tries = run.tries or {}
  local tries = (run.tries[name] or 0) + 1
  fightDeaths = fightDeaths or run.fightDeaths or 0
  ns.Bosses:Learn(run.name, name)
  -- the line for the gang, after the fight (addon messages are blocked during a boss fight)
  local poster, gangN = iPost()
  if poster then
    local others = {}
    for _, pid in ipairs(gangInGroup()) do if pid ~= ns.pid then others[#others + 1] = pid end end
    local r = run
    -- (1.6.15) a raid's lockout ID, the same for everyone in that raid: two raids of the gang in the
    -- same place at the same time stay two lines. Sent as "#id" among the names (older Chillans skip it).
    if r.raid and RequestRaidInfo then pcall(RequestRaidInfo) end
    C_Timer.After(3, function()
      local lock = r.raid and X.LockId(r.name)
      if lock then others[#others + 1] = "#" .. lock end
      local t = r.killed[name]
      ns.Tracker:Event("BOSS", r.name or "", name, type(t) == "number" and t or 0,
        fightDeaths .. ":" .. tries .. ":" .. gangN .. ":" .. table.concat(others, ","))
    end)
  end
  -- last boss down: the run card
  local n, total = ns.Bosses:Count(run.name, run.killed)
  -- (1.6.10) farm mode: a full clear is just a run like the others, posted at the reset (one farm line)
  local farming = ns.Farm and ns.Farm.On and ns.Farm.On()
  if total and n >= total and not run.cardShown and not farming then
    run.cardShown = true
    run.endAt = ns.Now()
    local sum = X:RunSummary(run)
    run.endAt = nil
    C_Timer.After(2, function() if sum then ns:Fire("RUN_CARD", sum) end end)
    -- (1.4.3) the end-of-run line right away, not when you leave
    local r = run
    C_Timer.After(5, function()
      if r.posted then return end
      r.posted = true
      local dur = math.floor(ns.Now() - X.RunFrom(r))
      local members = gangInGroup()
      table.sort(members)
      if members[1] ~= ns.pid then return end
      if r.raid then
        ns.Tracker:Event("RAID", r.name, dur, r.wipes or 0, r.bosses .. "/" .. (total or "?") .. "|" .. #members)
      else
        ns.Tracker:Event("DUNGEON", ns.Bosses:RunName(r.name, r.killed), dur, r.deaths, r.bosses .. "|" .. withValue(members, r))
      end
    end)
  end
  ns:Fire("PULSE")
  return true
end

-- the creature ID in a unit's id ("Creature-0-…-9816-…"), when the game shows it
local function npcOf(guid)
  if type(guid) ~= "string" or ns.isSecret(guid) then return nil end
  local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
  if kind == "Creature" or kind == "Vehicle" then return tonumber(id) end
end
X.NpcOf = npcOf
local function bossOfUnit(unit)
  local ok, guid = pcall(UnitGUID, unit)
  local npc = ok and npcOf(guid)
  return npc and ns.BOSS_NPC and ns.BOSS_NPC[npc]
end
-- a boss's name from a line or event: only bosses we know
local BOSS_NAMES
local function isBossName(name)
  if type(name) ~= "string" or ns.isSecret(name) then return false end
  if not BOSS_NAMES then
    BOSS_NAMES = {}
    for _, n in pairs(ns.BOSS_NPC or {}) do BOSS_NAMES[n] = true end
  end
  return BOSS_NAMES[name] == true
end
-- a boss that's dead now on a unit: counts only when it was fought just now (not an old corpse
-- from earlier in the same lockout)
-- (1.4.88) fought this run (kept until the run ends), or any fight ended in the last 3 minutes
X.foughtAt = {}
-- window: how long after a fight ended still counts (dying as combat ends: 15 s; looted: 3 min;
-- a corpse just looked at: 0 – only a boss fought earlier in the run)
function X.Recent(name, window)
  local t = GetTime()
  if name and X.foughtAt[name] and t - X.foughtAt[name] < 900 then return true end
  if X.combatAt and (window or 0) > 0 then return true end
  return (window or 0) > 0 and X.combatEndAt ~= nil and t - X.combatEndAt < window
end
local function checkDead(u, dyingNow)
  local name = bossOfUnit(u)
  if not name or run.killed[name] then return end
  -- seen in this fight, or (a hidden party kill just now) something died this very moment in combat.
  -- (1.4.86) A rare needn't be: it has no encounter, and its corpse in this instance is this run's.
  -- (1.4.88) also: fought earlier in this run, or a fight ended in the last 3 minutes (the last mob's
  -- nameplate goes just after combat ends; a corpse is looked at after the fight), or a boss with no
  -- encounter (Ogom)
  local fresh = X.engagedAt[name] or (dyingNow and X.combatAt) or X.Recent(name, dyingNow and 15 or 0)
  local rare = (ns.Bosses.IsRare and ns.Bosses.IsRare(run.name, name)) or (ns.Bosses.NoEncounter and ns.Bosses.NoEncounter(name))
  if not fresh and not rare then return end
  local okD, dead = pcall(UnitIsDead, u)
  if okD and dead == true then X:BossDown(name, nil, "seen") end
end
-- look at the target, mouseover, boss frames and nameplates for a boss that's dead now
local SCAN = { "target", "mouseover", "focus", "boss1", "boss2", "boss3", "boss4", "boss5" }
for i = 1, 40 do SCAN[#SCAN + 1] = "nameplate" .. i end
function X.ScanDead(dyingNow)
  if not run then return end
  for _, u in ipairs(SCAN) do pcall(checkDead, u, dyingNow) end
end
-- a boss in the fight: the time it took is from here
local function noteEngaged(unit)
  if not run then return end
  local name = bossOfUnit(unit)
  if not name or X.engagedAt[name] then return end
  -- (a corpse isn't being fought)
  local okD, dead = pcall(UnitIsDead, unit)
  if okD and dead == true then return end
  local ok, inCombat = pcall(UnitAffectingCombat, unit)
  if ok and inCombat == true then X.engagedAt[name] = GetTime() X.foughtAt[name] = GetTime() end
end
-- (1.4.86) a nameplate goes when its unit dies: look at it one last time
ns:On("NAME_PLATE_UNIT_REMOVED", function(unit)
  if run and type(unit) == "string" and not ns.isSecret(unit) then pcall(checkDead, unit, true) end
end)
-- (1.4.86) looting a rare's corpse: the loot says which creature it came from
local function rareFromLoot()
  if not run or not GetLootSourceInfo or not GetNumLootItems then return end
  local okN, n = pcall(GetNumLootItems)
  if not okN or type(n) ~= "number" then return end
  for slot = 1, n do
    local ok, guid = pcall(GetLootSourceInfo, slot)
    local npc = ok and npcOf(guid)
    local name = npc and ns.BOSS_NPC and ns.BOSS_NPC[npc]
    -- (1.4.88) any boss of this dungeon: a rare or one with no encounter always; a main boss when
    -- it was fought or a fight just ended (looting its corpse right after the fight)
    if name and not run.killed[name] and ns.Bosses:InDungeon(run.name, name)
      and (ns.Bosses.IsRare(run.name, name) or ns.Bosses.NoEncounter(name) or X.Recent(name, 180)) then
      X:BossDown(name, nil, "loot")
    end
  end
end
ns:On("LOOT_READY", function() pcall(rareFromLoot) end)
ns:On("LOOT_OPENED", function() pcall(rareFromLoot) end)
for _, ev in ipairs({ "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT", "NAME_PLATE_UNIT_ADDED", "UNIT_TARGET" }) do
  ns:On(ev, function(unit)
    if ev == "PLAYER_TARGET_CHANGED" then unit = "target" elseif ev == "UPDATE_MOUSEOVER_UNIT" then unit = "mouseover" end
    if type(unit) == "string" and not ns.isSecret(unit) then
      if ev == "UNIT_TARGET" then unit = unit .. "target" end
      pcall(noteEngaged, unit)
      if run and ev ~= "UNIT_TARGET" then pcall(checkDead, unit) end
    end
  end)
end
ns:On("PLAYER_REGEN_DISABLED", function()
  X.combatAt = GetTime()
  -- (1.4.91) the run's first pull: the clear time runs from here to the last boss
  if run and not run.leftAt and not run.firstPull then run.firstPull = ns.Now() end
  -- the bosses in this fight from the start (their nameplates were up before it began)
  C_Timer.After(0.5, function() if run then for _, u in ipairs(SCAN) do pcall(noteEngaged, u) end end end)
end)
ns:On("PLAYER_REGEN_ENABLED", function()
  X.combatEndAt = GetTime()
  pcall(X.ScanDead)
  C_Timer.After(1, function() pcall(X.ScanDead) X.combatAt = nil X.engagedAt = {} end)
end)
-- a unit died / a party member killed something: by its creature ID, or (hidden) by what's dead around you
ns:On("UNIT_DIED", function(guid)
  local npc = npcOf(guid)
  local name = npc and ns.BOSS_NPC and ns.BOSS_NPC[npc]
  if name then X:BossDown(name, nil, "died") end
end)
ns:On("PARTY_KILL", function(_, guid)
  local npc = npcOf(guid)
  local name = npc and ns.BOSS_NPC and ns.BOSS_NPC[npc]
  if name then X:BossDown(name, nil, "party") return end
  C_Timer.After(0.3, function() pcall(X.ScanDead, true) end)
end)
-- "Gyth dies." / "You have slain Solakar Flamewreath!" / "Goraluk Anvilcrack is slain by Kenny!"
local deathPats
ns:On("CHAT_MSG_COMBAT_HOSTILE_DEATH", function(text)
  if not run or type(text) ~= "string" or ns.isSecret(text) then return end
  if not deathPats then
    deathPats = {}
    for _, g in ipairs({ UNITDIESOTHER or "%s dies.", SELFKILLOTHER or "You have slain %s!", PARTYKILLOTHER or "%s is slain by %s!" }) do
      local p = g:gsub("([%%%(%)%.%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%%%s", "(.+)")
      deathPats[#deathPats + 1] = "^" .. p .. "$"
    end
  end
  for _, p in ipairs(deathPats) do
    local who = text:match(p)
    if who and isBossName(who) then X:BossDown(who, nil, "chat") return end
  end
end)

-- (1.4.82) the last 30 boss events as the game sent them, to find kills that go missing
local function encLog(ev, id, name, success)
  local function show(v) if ns.isSecret(v) then return "secret" end return tostring(v) end
  ns.db.encLog = ns.db.encLog or {}
  ns.PushCapped(ns.db.encLog, {
    t = ns.Now(), ev = ev, id = show(id), name = show(name), ok = show(success),
    run = run and run.name or "-", sub = show(GetSubZoneText and GetSubZoneText()),
  }, 30)
end
ns:On("ENCOUNTER_START", function(id, name) pcall(encLog, "start", id, name) end)
ns:On("ENCOUNTER_END", function(id, name, _, _, success) pcall(encLog, "end", id, name, success) end)

-- boss pulls and kills: the time each kill took, wipes, and a line in the feed
ns:On("ENCOUNTER_START", function(id, name)
  if not run then return end
  run.pullAt, run.pullName, run.fightDeaths = GetTime(), (type(name) == "string" and not ns.isSecret(name)) and name or nil, 0
  X.inEncounter = true
  ns:Fire("PULSE")
end)
ns:On("ENCOUNTER_END", function(id, name, _, _, success)
  X.inEncounter = false
  X.lastEncounter = (ns.isSecret(name) and "?" or tostring(name)) .. " (" .. (ns.isSecret(success) and "?" or tostring(success)) .. ") " .. date("%H:%M")
  if not run then return end
  -- (1.4.12) the journal's name for this encounter, so the list and the kill always match
  local canon = (not ns.isSecret(id)) and ns.Bosses.EncounterName(id)
  if canon then name = canon end
  local okName = type(name) == "string" and not ns.isSecret(name) and name ~= ""
  if ns.isSecret(success) then success = nil end
  local secs = run.pullAt and math.floor(GetTime() - run.pullAt + 0.5) or nil
  local fightDeaths = run.fightDeaths or 0
  run.pullAt = nil
  if success == 1 then
    if okName then
      X:BossDown(name, secs, "encounter", fightDeaths)
      for _, extra in ipairs(ENC_ALSO[tonumber(id) or -1] or {}) do X:BossDown(extra, nil, "encounter") end
    else
      run.bosses = run.bosses + 1
    end
  elseif success == 0 then
    -- (1.5.3) the game also ends an encounter "failed" when a boss resets or leashes, or a scripted
    -- event restarts, with nobody dead. A wipe is a failed pull where at least half the group died.
    local size = math.max(1, tonumber(ns.S(GetNumGroupMembers)) or 1)
    if fightDeaths >= math.ceil(size / 2) then
      run.wipes = (run.wipes or 0) + 1
      if okName then run.tries = run.tries or {} run.tries[name] = (run.tries[name] or 0) + 1 end
    end
  end
  ns:Fire("PULSE")
end)

-- loot the gang gets in a raid (the gang's epics, not the whole raid's)
local otherLoot
ns:On("CHAT_MSG_LOOT", function(msg)
  if not run or not run.raid or type(msg) ~= "string" or ns.isSecret(msg) then return end
  if not otherLoot then
    local f = (LOOT_ITEM or "%s receives loot: %s."):gsub("([%%%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
    f = f:gsub("%%%%s", "(.+)")
    otherLoot = "^" .. f
  end
  local who, link = msg:match(otherLoot)
  if not who then return end
  link = link:gsub("x%d+$", "")
  if ns.Pulse.LinkQuality(link) < 4 then return end
  local gang = false
  for _, p in pairs(ns.db.people) do
    for _, c in pairs(p.chars or {}) do if c.name == who then gang = true end end
  end
  if gang then
    ns.PushCapped(run.gangLoot, { who = who, link = link, t = ns.Now() }, 20)
    ns:Fire("PULSE")
  end
end)

-- Raskeste run per dungeon (fra feeden)
function X:DungeonRecords()
  local best = {}
  for _, it in ipairs(ns.db.feed or {}) do
    if it.kind == "DUNGEON" and it.a then
      local dur = tonumber(it.b)
      if dur and (not best[it.a] or dur < best[it.a].dur) then best[it.a] = { name = it.a, dur = dur, item = it } end
    end
  end
  local out = {}
  for _, v in pairs(best) do out[#out + 1] = v end
  table.sort(out, function(a, b) return a.name < b.name end)
  return out
end

function X:RunMembers(it)
  local list = {}
  local _, members = (it.d or ""):match("^(%d*)|?(.*)$")
  for _, pid in ipairs(ns.Split(members or "", ",")) do
    local p = pid ~= "" and ns:GetPerson(pid)
    if p then list[#list + 1] = p end
  end
  return list
end

---------------------------------------------------------------------------
-- Krønike: gjengens store øyeblikk, eldste først
---------------------------------------------------------------------------
local FIRST_TEXT = {
  MOUNT = "first in the gang with a mount", EPIC = "first in the gang with an epic drop",
}
function X:Chronicle()
  local out = {}
  for key, f in pairs(ns.db.firsts or {}) do
    local lvl = key:match("^L(%d+)$")
    local dg = key:match("^DG:(.+)$")
    local text, icon, color
    if lvl then text, icon, color = "first in the gang to level " .. lvl, "Up", "5FD18B"
    elseif dg then text, icon, color = "first through " .. dg, "Shield", "8FB8E8"
    elseif FIRST_TEXT[key] then text, icon, color = FIRST_TEXT[key], "Star", key == "EPIC" and "A335EE" or "E0B04F" end
    if text then out[#out + 1] = { t = f.t, pid = f.pid, char = f.char, text = text, icon = icon, color = color } end
  end
  for _, e in ipairs(ns.db.chronicle or {}) do out[#out + 1] = e end
  table.sort(out, function(a, b) return (a.t or 0) > (b.t or 0) end)
  return out
end

function X:AddChronicle(key, t, pid, char, text, icon, color)
  ns.db.chronicle = ns.db.chronicle or {}
  for _, e in ipairs(ns.db.chronicle) do if e.key == key then return end end
  ns.PushCapped(ns.db.chronicle, { key = key, t = t, pid = pid, char = char, text = text, icon = icon, color = color }, 200)
end

---------------------------------------------------------------------------
-- Gjeng-notater på kartet (Alt + høyreklikk på verdenskartet)
---------------------------------------------------------------------------
X.NOTE_KINDS = {
  { key = "gank", name = "Ganked here", icon = "Target", color = "F2777A" },
  { key = "rare", name = "Rare", icon = "Star", color = "B9AEDB" },
  { key = "herb", name = "Herbs / ore", icon = "Star", color = "5FD18B" },
  { key = "meet", name = "Meeting spot", icon = "Friends", color = "8FB8E8" },
  { key = "text", name = "Note", icon = "Mail", color = "E0B04F" },
}
X.noteKind = {}
for _, k in ipairs(X.NOTE_KINDS) do X.noteKind[k.key] = k end

local function buildNote(n)
  return Comm:Build("MN", n.id, n.pid, n.char, n.mapID, math.floor(n.x * 1000), math.floor(n.y * 1000), n.kind,
    math.max(0, math.floor(n.exp - ns.Now())), ns.Clean(n.text or "", 80))
end

function X:AddNote(mapID, x, y, kind, text, days)
  if not ns.codeHash or not mapID then return end
  days = math.max(1, math.min(7, tonumber(days) or 3))
  local n = { id = Comm:NewId(), pid = ns.pid, char = Comm:MyFull(), mapID = mapID, x = x, y = y, kind = kind,
    text = ns.Clean(text or "", 80), exp = ns.Now() + days * 86400, t = ns.Now() }
  ns.db.notes = ns.db.notes or {}
  ns.db.notes[n.id] = n
  Comm:Seen(n.id)
  Comm:Broadcast(buildNote(n), 2)
  ns:Fire("MAP_PINS")
  ns.Print("Gang note added (" .. (X.noteKind[kind] or X.noteKind.text).name .. ", " .. days .. " d).")
end

function X:RemoveNote(id)
  local n = ns.db.notes and ns.db.notes[id]
  if not n then return end
  ns.db.notes[id] = nil
  Comm:Broadcast(Comm:Build("MD", id), 2)
  ns:Fire("MAP_PINS")
end

function X:ExpireNotes()
  for id, n in pairs(ns.db.notes or {}) do
    if (n.exp or 0) < ns.Now() then ns.db.notes[id] = nil end
  end
end

function X:SendNotes(target)
  self:ExpireNotes()
  for _, n in pairs(ns.db.notes or {}) do Comm:SendTo(target, buildNote(n), 3) end
end

Comm:Handle("MN", function(f)
  local id = f[1]
  if not id or id == "" then return end
  ns.db.notes = ns.db.notes or {}
  local isNew = ns.db.notes[id] == nil
  local left = tonumber(f[8]) or 0
  if left <= 0 then return end
  ns.db.notes[id] = { id = id, pid = f[2], char = f[3], mapID = tonumber(f[4]), x = (tonumber(f[5]) or 0) / 1000,
    y = (tonumber(f[6]) or 0) / 1000, kind = f[7], exp = ns.Now() + left, text = f[9] or "" }
  -- bare ferske notater (rett etter at de ble laget) varsles i hendelsesvinduet
  if isNew and f[7] == "gank" and (left % 86400) > 86400 - 900 then
    local p = ns:GetPerson(f[2]) or {}
    local zone = C_Map.GetMapInfo and ns.S(C_Map.GetMapInfo, tonumber(f[4]) or 0)
    ns:Fire("FEEDEVENT", ns.UI.InlineIcon("Target", "F2777A", 12) .. "  " .. ns:ShortWho(p, f[3])
      .. ns.Colorize(" got ganked" .. ((type(zone) == "table" and zone.name) and (" in " .. zone.name) or ""), ns.C.text2)
      .. ((f[9] and f[9] ~= "") and (": " .. f[9]) or ""))
  end
  ns:Fire("MAP_PINS")
end)

Comm:Handle("MD", function(f)
  if ns.db.notes and f[1] then ns.db.notes[f[1]] = nil ns:Fire("MAP_PINS") end
end)

function X:Start()
  self:ExpireNotes()
  C_Timer.NewTicker(60, function() X:Radar() end)
  C_Timer.NewTicker(600, function() X:ExpireNotes() end)
end

---------------------------------------------------------------------------
-- (1.4.76) pull timer: the leader or the tank starts "Pull in 5" for the whole group.
-- The game's own countdown when the client has it (everyone sees that, Chillan or not), plus a chip
-- on Pulse for everyone with Chillan (sent to the group; addon messages work in dungeons).
---------------------------------------------------------------------------
local function grouped() return (ns.S(GetNumGroupMembers) or 0) > 0 end
local function leadOrTank(unitOrName)
  local okL, lead = pcall(UnitIsGroupLeader, unitOrName)
  if okL and lead == true then return true end
  local okR, role = pcall(UnitGroupRolesAssigned, unitOrName)
  return okR and role == "TANK"
end
function X.CanPull() return not grouped() or leadOrTank("player") end
function X:ShowPull(secs, who)
  self.pullEnds, self.pullBy = GetTime() + secs, who
  if self.pullTicker then self.pullTicker:Cancel() end
  self.pullTicker = C_Timer.NewTicker(0.2, function()
    if ns.NowCard and ns.NowCard.PullTick then ns.NowCard:PullTick() end
    if GetTime() > (X.pullEnds or 0) + 2 and X.pullTicker then
      X.pullTicker:Cancel() X.pullEnds = nil X.pullTicker = nil ns:Fire("PULSE")
    end
  end)
  ns:Fire("PULSE")
end
function X:Pull(arg)
  local secs = math.max(3, math.min(15, tonumber(arg) or 5))
  if not X.CanPull() then ns.Print("Pull timer: only the group leader or the tank can start it.") return end
  if C_PartyInfo and C_PartyInfo.DoCountdown and grouped() then pcall(C_PartyInfo.DoCountdown, secs) end
  self:ShowPull(secs, ns.pid)
  if grouped() then
    local scope = (IsInRaid and IsInRaid()) and "RAID" or "PARTY"
    if IsInGroup and LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) and not (IsInGroup(LE_PARTY_CATEGORY_HOME)) then scope = "INSTANCE_CHAT" end
    Comm:SendScope(Comm:Build("PL", secs, ns.pid), scope, 0)
  end
end
Comm:Handle("PL", function(f, sender)
  local secs, pid = tonumber(f[1]), f[2]
  if not secs or pid == ns.pid then return end
  local name = type(sender) == "string" and (Ambiguate and Ambiguate(sender, "none") or sender:match("^[^-]+")) or nil
  if not name or not leadOrTank(name) then return end
  X:ShowPull(math.max(3, math.min(15, secs)), pid)
end)
