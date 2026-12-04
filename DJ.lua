-- Chillan? – (1.4.90) the Dungeon Journal's data: the dungeons it lists (level 50+ and Forever's own),
-- sorted like the game's journal by your level, and what the gang did in each: runs, boss kills and
-- the loot. Kept from the gang's run, boss and loot posts as they arrive (the feed only holds the
-- latest 150), and once from what the feed still has.
local ADDON, ns = ...
local DJ = {}
ns.DJ = DJ

-- key, name, the boss list's name (and side), levels, picture, zone, key item, side of the world
--  art: a number = the game's Encounter Journal painting (classic); screen = a Forever loading screen
--  faction: listed only for that side (dungeons inside a capital city)
DJ.LIST = {
  -- in the game's journal order (Naowh's list): by level, Forever's own after the classic ones
  { key = "SunkenTemple", name = "Sunken Temple", boss = "Sunken Temple", lo = 50, hi = 60, art = 608217, zone = "Swamp of Sorrows" },
  { key = "AlcazPrison", name = "Alcaz Prison", boss = "Alcaz Prison", lo = 48, hi = 55, screen = 7963734, new = true, zone = "Dustwallow Marsh" },
  { key = "BlackrockDepths", name = "Blackrock Depths", boss = "Blackrock Depths", lo = 52, hi = 60, art = 608196, zone = "Blackrock Mountain", keyItem = "Shadowforge Key" },
  { key = "DireMaulEast", name = "Dire Maul East", boss = "Dire Maul", side = "East", lo = 54, hi = 60, art = 608200, zone = "Feralas" },
  { key = "DireMaulWest", name = "Dire Maul West", boss = "Dire Maul", side = "West", lo = 56, hi = 60, art = 608200, zone = "Feralas", keyItem = "Crescent Key" },
  { key = "DireMaulNorth", name = "Dire Maul North", boss = "Dire Maul", side = "North", lo = 56, hi = 60, art = 608200, zone = "Feralas", keyItem = "Crescent Key" },
  { key = "LowerBlackrockSpire", name = "Lower Blackrock Spire", boss = "Blackrock Spire", side = "Lower", lo = 55, hi = 60, art = 608197, zone = "Blackrock Mountain" },
  { key = "Scholomance", name = "Scholomance", boss = "Scholomance", lo = 58, hi = 60, art = 608215, zone = "Western Plaguelands", keyItem = "Skeleton Key" },
  { key = "Stratholme", name = "Stratholme", boss = "Stratholme", lo = 58, hi = 60, art = 608216, zone = "Eastern Plaguelands" },
  { key = "UpperBlackrockSpire", name = "Upper Blackrock Spire", boss = "Blackrock Spire", side = "Upper", lo = 59, hi = 60, art = 608197, zone = "Blackrock Mountain", keyItem = "Seal of Ascension" },
  { key = "BlackmawHold", name = "Blackmaw Hold", boss = "Blackmaw Hold", lo = 55, hi = 60, screen = 7963784, new = true, zone = "Azshara" },
  { key = "ShapersTerrace", name = "Shaper's Terrace", boss = "Shaper's Terrace", lo = 58, hi = 60, screen = 7963783, new = true, zone = "Un'Goro Crater" },
  { key = "OnyxiasLair", name = "Onyxia's Lair", boss = "Onyxia's Lair", lo = 60, hi = 60, raid = 40, art = 1396589, zone = "Dustwallow Marsh", keyItem = "Drakefire Amulet" },
  { key = "BarrowDeeps", name = "The Barrow Deeps", boss = "The Barrow Deeps", lo = 60, hi = 60, raid = 10, new = true, zone = "Mount Hyjal" },
  { key = "HyjalSummit", name = "Hyjal Summit", boss = "Hyjal Summit", lo = 60, hi = 60, raid = 20, new = true, zone = "Mount Hyjal" },
  { key = "HallOfThanes", name = "The Hall of Thanes", boss = "The Hall of Thanes", lo = 13, hi = 20, screen = 7963781, new = true, zone = "Ironforge", faction = "Alliance" },
  { key = "RuinsOfLordaeron", name = "Ruins of Lordaeron", boss = "Ruins of Lordaeron", lo = 15, hi = 22, screen = 7963782, new = true, zone = "Tirisfal Glades", faction = "Horde" },
  { key = "ExcavationSite", name = "Excavation Site", boss = "Excavation Site: Wetlands", lo = 26, hi = 33, screen = 7963777, new = true, zone = "Wetlands" },
  { key = "Dalaran", name = "City of Dalaran", boss = "City of Dalaran", lo = 28, hi = 35, screen = 7963775, new = true, zone = "Alterac Mountains" },
  { key = "DrownedCity", name = "The Drowned City", boss = "The Drowned City", lo = 35, hi = 42, screen = 7963741, new = true, zone = "Stranglethorn Vale" },
  { key = "Kroldok", name = "Krol'dok Stronghold", boss = "Krol'dok Stronghold", lo = 40, hi = 47, screen = 7963780, new = true, zone = "Riverglades" },
}
DJ.byKey = {}
for i, d in ipairs(DJ.LIST) do d.order = i DJ.byKey[d.key] = d end

-- the groups, top to bottom (like the game's journal): what fits your level, what's coming, the raids,
-- and the dungeons you've outlevelled at the bottom
DJ.GROUPS = { "For your level", "Coming up", "Raids", "Low level" }
DJ.FOR_YOU, DJ.COMING, DJ.RAIDS, DJ.LOW = 1, 2, 3, 4
function DJ.GroupOf(d, level)
  if d.raid then return DJ.RAIDS end
  level = level or ns.S(UnitLevel, "player") or 60
  if level < d.lo then return DJ.COMING end
  if level > d.hi then return DJ.LOW end
  return DJ.FOR_YOU
end
-- a dungeon inside a capital city only for that side
function DJ.Shown(d, side)
  if not d.faction then return true end
  side = side or ns.S(UnitFactionGroup, "player")
  return side == nil or side == d.faction
end
-- the list in groups: { { title, list }, … } (empty groups left out)
function DJ.Grouped(level, side, filter)
  local out = {}
  for g, title in ipairs(DJ.GROUPS) do
    local list = {}
    for _, d in ipairs(DJ.LIST) do
      if DJ.GroupOf(d, level) == g and DJ.Shown(d, side) and (not filter or filter(d)) then list[#list + 1] = d end
    end
    -- the low ones by level (Alcaz Prison, the newest of them, sits in the list among the 50+ ones)
    if g == DJ.LOW then table.sort(list, function(a, b) if a.lo ~= b.lo then return a.lo < b.lo end return a.order < b.order end) end
    if #list > 0 then out[#out + 1] = { title = title, group = g, list = list } end
  end
  return out
end

---------------------------------------------------------------------------
-- names: the feed's run names ("Blackrock Spire · Upper", "Dire Maul · East", "Stratholme · Main Gate")
-- and the instance names in boss posts → our key
---------------------------------------------------------------------------
local function bare(s) return (tostring(s or ""):lower():gsub("’", "'"):gsub("^the ", ""):gsub("[^%w]", "")) end
DJ.bare = bare
local byBoss = {}
for _, d in ipairs(DJ.LIST) do
  local k = bare(d.boss)
  byBoss[k] = byBoss[k] or {}
  table.insert(byBoss[k], d)
end
-- the side's first word: "Upper · Rend run" → "upper"
local function sideWord(s) return bare((tostring(s or ""):match("^(%S+)"))) end
function DJ.KeyFor(name, bossName)
  if type(name) ~= "string" or name == "" then return nil end
  local base, side = ns.Bosses.Split(name)
  local list = byBoss[bare(base)]
  if not list then
    -- "Scarlet Monastery - Library", journal names with more words: the longest known name it starts with
    local k, best = bare(base), nil
    for bk, l in pairs(byBoss) do if #bk > 5 and k:sub(1, #bk) == bk and (not best or #bk > #best) then best = bk end end
    list = best and byBoss[best]
  end
  if not list then return nil end
  if #list == 1 then return list[1].key end
  -- one instance, two or three dungeons (Blackrock Spire, Dire Maul): the side in the name, or the boss's side
  if side then
    local w = sideWord(side)
    for _, d in ipairs(list) do if bare(d.side) == w then return d.key end end
  end
  if bossName and ns.Bosses.WingOf then
    local entry = ns.Bosses.Entry(base)
    local wi = ns.Bosses.WingOf(base, bossName)
    local wname = wi and entry and entry.wings and entry.wings[wi] and entry.wings[wi].name
    if wname then
      for _, d in ipairs(list) do if bare(d.side) == bare(wname) then return d.key end end
    end
  end
  return nil
end

-- the dungeon you're standing in (nil outside, or in one the journal doesn't list)
function DJ.Here()
  local inInst, kind = ns.S(IsInInstance)
  if not inInst or (kind ~= "party" and kind ~= "raid") then return nil end
  local name = ns.Bosses and ns.Bosses.curInstName or ns.S(GetInstanceInfo)
  if type(name) ~= "string" or ns.isSecret(name) then return nil end
  local key = DJ.KeyFor(name)
  if key then return key end
  -- Blackrock Spire / Dire Maul: the side you're on (where you stand, or what's been killed)
  local entry = ns.Bosses.Entry(name)
  if entry and entry.wings and ns.Bosses.WingHere then
    local wi = ns.Bosses.WingHere(name, entry)
    local wname = wi and entry.wings[wi] and entry.wings[wi].name
    if wname then return DJ.KeyFor(name .. " · " .. wname) end
  end
  local run = ns.db and ns.db.curRun
  if run and run.killed then
    for boss in pairs(run.killed) do
      local k = DJ.KeyFor(name, boss)
      if k then return k end
    end
  end
  return nil
end

---------------------------------------------------------------------------
-- the store: runs, boss kills and loot per dungeon
---------------------------------------------------------------------------
local RUNS_KEPT, LOOT_KEPT = 40, 400
local function db()
  if not ns.db.dj or ns.db.dj.v ~= 1 then
    ns.db.dj = { v = 1, seen = {}, runs = {}, kills = {}, loot = {}, since = ns.Now() }
  end
  return ns.db.dj
end
DJ.db = db

-- the pids in a post: the poster plus the list at the end of d ("7|pid,pid" for a run, "0:1:3:pid,pid" for a boss)
local function members(item)
  local out, seen = {}, {}
  local function add(pid) if pid and pid ~= "" and not seen[pid] then seen[pid] = true out[#out + 1] = pid end end
  add(item.pid)
  local list = tostring(item.d or ""):match("([^|:]*)$") or ""
  for pid in list:gmatch("[^,]+") do if ns.db.people and ns.db.people[pid] then add(pid) end end
  return out
end
DJ.Members = members

-- the boss's name as the dungeon's list writes it ("Ring of Law" for any arena boss)
local function listName(d, boss)
  local entry = ns.Bosses.Entry(d.boss)
  if entry then
    local lists = {}
    if entry.wings then for _, w in ipairs(entry.wings) do lists[#lists + 1] = w.list end else lists[1] = entry end
    for _, l in ipairs(lists) do
      for _, b in ipairs(l) do
        if ns.Bosses.Same(b, boss) then return (tostring(b):gsub("^%?", ""):match("^[^|]+")) end
      end
    end
  end
  return boss
end
DJ.ListName = listName

function DJ:Add(item)
  if not item or not item.id or not ns.Bosses then return end
  local k = item.kind
  if k ~= "DUNGEON" and k ~= "RAID" and k ~= "BOSS" and k ~= "LOOT" then return end
  local s = db()
  if s.seen[item.id] then return end
  s.seen[item.id] = item.t or true
  if k == "LOOT" then
    local q = tonumber(item.b) or 0
    local id = tonumber(item.a)
    if id and q >= 3 then
      table.insert(s.loot, { t = item.t or ns.Now(), pid = item.pid, id = id, q = q })
      while #s.loot > LOOT_KEPT do table.remove(s.loot, 1) end
    end
    return
  end
  if k == "BOSS" then
    local key = DJ.KeyFor(item.a, item.b)
    local d = key and DJ.byKey[key]
    if not d then return end
    s.kills[key] = s.kills[key] or {}
    local name = listName(d, tostring(item.b or "?"))
    local x = s.kills[key][name]
    if not x then x = { n = 0, best = {} } s.kills[key][name] = x end
    x.n = x.n + 1
    local secs = tonumber(item.c)
    if secs and secs >= (ns.PvETally and ns.PvETally.MIN_BOSS or 30) then
      for _, pid in ipairs(members(item)) do
        if not x.best[pid] or secs < x.best[pid] then x.best[pid] = math.floor(secs) end
      end
    end
    return
  end
  -- a run (or a raid): "bosses|pid,pid" in d for runs; raids post "n/total|count"
  local key = DJ.KeyFor(item.a)
  if not key then return end
  local bosses = tonumber(tostring(item.d or ""):match("^(%d+)"))
  local run = { t = item.t or ns.Now(), dur = tonumber(item.b) or 0, deaths = tonumber(item.c) or 0, bosses = bosses,
    name = tostring(item.a), by = item.pid, who = k == "RAID" and { item.pid } or members(item), raid = k == "RAID" or nil }
  if k == "RAID" then run.deaths, run.wipes = nil, tonumber(item.c) or 0 end
  s.runs[key] = s.runs[key] or {}
  table.insert(s.runs[key], run)
  table.sort(s.runs[key], function(a, b) return a.t > b.t end)
  while #s.runs[key] > RUNS_KEPT do table.remove(s.runs[key]) end
end

-- what the feed still holds, once
function DJ:Backfill()
  local s = db()
  if s.filled then return end
  s.filled = true
  local items = {}
  for _, it in ipairs(ns.db.feed or {}) do items[#items + 1] = it end
  table.sort(items, function(a, b) return (a.t or 0) < (b.t or 0) end)
  for _, it in ipairs(items) do pcall(self.Add, self, it) end
  local first = items[1] and items[1].t
  if first and first < s.since then s.since = first end
end

---------------------------------------------------------------------------
-- what the pages show
---------------------------------------------------------------------------
-- a whole run of the dungeon (only those are a "fastest clear")
function DJ.Whole(run)
  if not run or run.raid then return run and run.dur and run.dur > 0 end
  return ns.Bosses:IsComplete(run.name, run.bosses)
end

-- the tile's numbers: runs, the fastest whole run (secs, run)
function DJ:Summary(key)
  self:Backfill()
  local runs = db().runs[key] or {}
  local fast
  for _, r in ipairs(runs) do
    if DJ.Whole(r) and r.dur > 0 and (not fast or r.dur < fast.dur) then fast = r end
  end
  return #runs, fast and fast.dur, fast
end

function DJ:Runs(key)
  self:Backfill()
  return db().runs[key] or {}
end

local function has(list, v) for _, x in ipairs(list or {}) do if x == v then return true end end return false end
-- a person's runs here and their fastest whole one
function DJ:Mine(key, pid)
  pid = pid or ns.pid
  local n, best = 0, nil
  for _, r in ipairs(self:Runs(key)) do
    if has(r.who, pid) then
      n = n + 1
      if DJ.Whole(r) and r.dur > 0 and (not best or r.dur < best) then best = r.dur end
    end
  end
  return n, best
end

-- the leaderboard: most runs, fastest whole run, fewest deaths a run (3 runs or more)
function DJ:Board(key)
  local per = {}
  for _, r in ipairs(self:Runs(key)) do
    for _, pid in ipairs(r.who or {}) do
      local x = per[pid]
      if not x then x = { pid = pid, runs = 0, deaths = 0, counted = 0 } per[pid] = x end
      x.runs = x.runs + 1
      if r.deaths then x.deaths = x.deaths + r.deaths x.counted = x.counted + 1 end
      if DJ.Whole(r) and r.dur > 0 and (not x.fast or r.dur < x.fast) then x.fast, x.with = r.dur, #(r.who or {}) end
    end
  end
  local most, fast, safe = {}, {}, {}
  for _, x in pairs(per) do
    most[#most + 1] = x
    if x.fast then fast[#fast + 1] = x end
    if x.counted >= 3 then x.avg = x.deaths / x.counted safe[#safe + 1] = x end
  end
  table.sort(most, function(a, b) if a.runs ~= b.runs then return a.runs > b.runs end return a.pid < b.pid end)
  table.sort(fast, function(a, b) if a.fast ~= b.fast then return a.fast < b.fast end return a.pid < b.pid end)
  table.sort(safe, function(a, b) if a.avg ~= b.avg then return a.avg < b.avg end return a.pid < b.pid end)
  return most, fast, safe
end

-- the bosses, in the journal's order: { name, rare, side, n, best = { s, pid }, mine }
function DJ:Bosses(key)
  local d = DJ.byKey[key]
  if not d then return {} end
  local entry = ns.Bosses.Entry(d.boss)
  local lists = {}
  if entry and entry.wings then
    for _, w in ipairs(entry.wings) do
      if not d.side or bare(w.name) == bare(d.side) then lists[#lists + 1] = { name = not d.side and w.name or nil, list = w.list } end
    end
  elseif entry then
    lists[1] = { list = entry }
  end
  local kills = db().kills[key] or {}
  local out = {}
  for _, l in ipairs(lists) do
    for _, b in ipairs(l.list) do
      local name = (tostring(b):gsub("^%?", ""):match("^[^|]+"))
      local x = kills[name]
      local rec = ns.Bosses:BossRecord(d.boss, name)
      local mine = x and x.best[ns.pid]
      -- the gang's record (kept for good) or the best of what's here
      local best = rec and { s = rec.s, pid = rec.pid } or nil
      if not best and x then
        for pid, s in pairs(x.best) do if not best or s < best.s then best = { s = s, pid = pid } end end
      end
      out[#out + 1] = { name = name, rare = tostring(b):sub(1, 1) == "?", side = l.name, n = x and x.n or 0, best = best, mine = mine }
    end
  end
  return out
end

-- the loot the gang got here: blue or better, matched to a run by who looted it and when
function DJ:Loot(key, max)
  local runs = self:Runs(key)
  local out = {}
  local loot = db().loot
  for i = #loot, 1, -1 do
    local l = loot[i]
    for _, r in ipairs(runs) do
      if r.dur and r.dur > 0 and l.t >= r.t - r.dur - 60 and l.t <= r.t + 180 and has(r.who, l.pid) then
        out[#out + 1] = l
        break
      end
    end
    if max and #out >= max * 3 then break end
  end
  -- epics first, then the newest
  table.sort(out, function(a, b) if a.q ~= b.q then return a.q > b.q end return a.t > b.t end)
  return out
end

function DJ.Since() return db().since end

ns:On("PLAYER_LOGIN", function()
  if not ns.db then return end
  C_Timer.After(8, function() pcall(DJ.Backfill, DJ) end)
end)
