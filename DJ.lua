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
  -- in the game's journal order (Naowh's list): by level, Forever's own among the classic ones
  { key = "RagefireChasm", name = "Ragefire Chasm", boss = "Ragefire Chasm", lo = 13, hi = 18, art = 608211, zone = "Orgrimmar", faction = "Horde" },
  { key = "HallOfThanes", name = "The Hall of Thanes", boss = "The Hall of Thanes", lo = 13, hi = 20, screen = 7963781, new = true, zone = "Ironforge", faction = "Alliance" },
  { key = "WailingCaverns", name = "Wailing Caverns", boss = "Wailing Caverns", lo = 15, hi = 24, art = 608229, zone = "The Barrens" },
  { key = "Deadmines", name = "The Deadmines", boss = "The Deadmines", lo = 17, hi = 26, art = 522352, zone = "Westfall" },
  { key = "RuinsOfLordaeron", name = "Ruins of Lordaeron", boss = "Ruins of Lordaeron", lo = 15, hi = 22, screen = 7963782, new = true, zone = "Tirisfal Glades", faction = "Horde" },
  { key = "ShadowfangKeep", name = "Shadowfang Keep", boss = "Shadowfang Keep", lo = 20, hi = 30, art = 522358, zone = "Silverpine Forest" },
  { key = "BlackfathomDeeps", name = "Blackfathom Deeps", boss = "Blackfathom Deeps", lo = 24, hi = 32, art = 608195, zone = "Ashenvale" },
  { key = "Stockade", name = "The Stockade", boss = "The Stockade", lo = 24, hi = 32, art = 608223, zone = "Stormwind City", faction = "Alliance" },
  { key = "ExcavationSite", name = "Excavation Site", boss = "Excavation Site: Wetlands", lo = 26, hi = 33, screen = 7963777, new = true, zone = "Wetlands" },
  { key = "Gnomeregan", name = "Gnomeregan", boss = "Gnomeregan", lo = 29, hi = 38, art = 608202, zone = "Dun Morogh" },
  { key = "RazorfenKraul", name = "Razorfen Kraul", boss = "Razorfen Kraul", lo = 29, hi = 38, art = 608213, zone = "The Barrens" },
  { key = "Dalaran", name = "City of Dalaran", boss = "City of Dalaran", lo = 28, hi = 35, screen = 7963775, new = true, zone = "Alterac Mountains" },
  { key = "SMGraveyard", name = "SM Graveyard", boss = "Scarlet Monastery", side = "Graveyard", lo = 30, hi = 38, art = 643262, zone = "Tirisfal Glades" },
  { key = "SMLibrary", name = "SM Library", boss = "Scarlet Monastery", side = "Library", lo = 33, hi = 41, art = 643262, zone = "Tirisfal Glades" },
  { key = "SMArmory", name = "SM Armory", boss = "Scarlet Monastery", side = "Armory", lo = 36, hi = 44, art = 608214, zone = "Tirisfal Glades" },
  { key = "SMCathedral", name = "SM Cathedral", boss = "Scarlet Monastery", side = "Cathedral", lo = 38, hi = 46, art = 608214, zone = "Tirisfal Glades" },
  { key = "RazorfenDowns", name = "Razorfen Downs", boss = "Razorfen Downs", lo = 37, hi = 46, art = 608212, zone = "The Barrens" },
  { key = "DrownedCity", name = "The Drowned City", boss = "The Drowned City", lo = 35, hi = 42, screen = 7963741, new = true, zone = "Stranglethorn Vale" },
  { key = "Uldaman", name = "Uldaman", boss = "Uldaman", lo = 41, hi = 51, art = 608225, zone = "Badlands" },
  { key = "Kroldok", name = "Krol'dok Stronghold", boss = "Krol'dok Stronghold", lo = 40, hi = 47, screen = 7963780, new = true, zone = "Riverglades" },
  { key = "ZulFarrak", name = "Zul'Farrak", boss = "Zul'Farrak", lo = 44, hi = 54, art = 608230, zone = "Tanaris" },
  { key = "Maraudon", name = "Maraudon", boss = "Maraudon", lo = 46, hi = 55, art = 608209, zone = "Desolace" },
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
-- the store: runs, boss kills and loot per dungeon, from the gang's posts
-- (1.4.90-dev2) plus what was already kept before the tab existed: your own runs (every boss and time),
-- everyone's run counts per dungeon (kept since 1.4.72) and the gang's records
---------------------------------------------------------------------------
local RUNS_KEPT, LOOT_KEPT = 60, 400
local function db()
  if not ns.db.dj or ns.db.dj.v ~= 2 then
    ns.db.dj = { v = 2, seen = {}, runs = {}, kills = {}, loot = {}, since = ns.Now() }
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
local function has(list, v) for _, x in ipairs(list or {}) do if x == v then return true end end return false end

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
  if k ~= "DUNGEON" and k ~= "RAID" and k ~= "BOSS" and k ~= "LOOT" and k ~= "DEAD" then return end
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
  if k == "DEAD" then
    -- a death in a dungeon (which side is found later from the runs, for Blackrock Spire and Dire Maul)
    s.dead = s.dead or {}
    if type(item.a) == "string" and item.a ~= "" then
      table.insert(s.dead, { t = item.t or ns.Now(), pid = item.pid, inst = item.a })
      while #s.dead > 600 do table.remove(s.dead, 1) end
    end
    return
  end
  if k == "BOSS" then
    local key = DJ.KeyFor(item.a, item.b)
    local d = key and DJ.byKey[key]
    if not d then return end
    s.kills[key] = s.kills[key] or {}
    table.insert(s.kills[key], { t = item.t or ns.Now(), boss = listName(d, tostring(item.b or "?")), s = tonumber(item.c), who = members(item) })
    while #s.kills[key] > 300 do table.remove(s.kills[key], 1) end
    return
  end
  local key = DJ.KeyFor(item.a)
  if not key then return end
  local bosses = tonumber(tostring(item.d or ""):match("^(%d+)"))
  local run = { t = item.t or ns.Now(), dur = tonumber(item.b) or 0, deaths = tonumber(item.c) or 0, bosses = bosses,
    name = tostring(item.a), by = item.pid, who = k == "RAID" and { item.pid } or members(item), raid = k == "RAID" or nil }
  if k == "RAID" then run.deaths, run.wipes = nil, tonumber(item.c) or 0 end
  -- (dev3) the poster's loot value, "~silver" at the end of the member list
  local v = tonumber(tostring(item.d or ""):match("~(%d+)"))
  if v then run.value = v * 100 end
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
end

---------------------------------------------------------------------------
-- your own runs (kept by the run tracker with every boss and its time): which dungeon each was
---------------------------------------------------------------------------
local ownCache, ownStamp = nil, nil
-- a gang member by a character's short name ("Lil" → Henrik's pid)
local charIndex, charStamp
function DJ.PidOfChar(char)
  char = tostring(char or ""):match("^([^%-]+)")
  if not char then return nil end
  local n = 0
  for _ in pairs(ns.db.people or {}) do n = n + 1 end
  if not charIndex or charStamp ~= n then
    charIndex, charStamp = {}, n
    for pid, p in pairs(ns.db.people or {}) do
      for full, ch in pairs(type(p.chars) == "table" and p.chars or {}) do
        local short = (type(ch) == "table" and ch.name) or tostring(full):match("^([^%-]+)")
        if short then
          charIndex[short:lower()] = pid
          local first = short:match("^(%S+)")
          if first and not charIndex[first:lower()] then charIndex[first:lower()] = pid end
        end
      end
      if p.main then charIndex[tostring(p.main):match("^([^%-]+)"):lower()] = pid end
    end
  end
  return charIndex[char:lower()]
end
local function ownKey(r)
  local key = DJ.KeyFor(r.name)
  if key then return key end
  for boss in pairs(type(r.killed) == "table" and r.killed or {}) do
    key = DJ.KeyFor(r.name, boss)
    if key then return key end
  end
  return r.lastBoss and DJ.KeyFor(r.name, r.lastBoss) or nil
end
-- { [key] = { run, … } } from ns.db.runs (and the run just ended); cached until they change
local function own()
  local list = ns.db.runs or {}
  local cur = ns.db.curRun
  local curDone = type(cur) == "table" and (cur.endAt or cur.leftAt) and cur or nil
  local stamp = #list .. ":" .. tostring(list[#list] and list[#list].start) .. ":" .. tostring(curDone and curDone.start)
  if ownCache and ownStamp == stamp then return ownCache end
  local out = {}
  local function add(r)
    if type(r) ~= "table" or not r.start or (tonumber(r.dur) or 0) <= 0 then return end
    local key = ownKey(r)
    local d = key and DJ.byKey[key]
    if not d then return end
    local killed = type(r.killed) == "table" and r.killed or {}
    local name = d.side and (d.boss .. " · " .. d.side) or r.name
    -- Stratholme's sides, BRD's routes: the side (or the smallest route) all its kills fit in, so a
    -- whole run counts as one
    local entry = not d.side and ns.Bosses.Entry(d.boss)
    if entry and entry.wings then
      local nk = 0
      for _ in pairs(killed) do nk = nk + 1 end
      local best, bestN, bestSize
      for _, w in ipairs(entry.wings) do
        local c = 0
        for boss in pairs(killed) do
          for _, b in ipairs(w.list) do if ns.Bosses.Same(b, boss) then c = c + 1 break end end
        end
        local fits = c == nk
        if c > 0 and (not best or (fits and not best.fits) or (fits == best.fits and (c > bestN or (c == bestN and #w.list < bestSize)))) then
          best, bestN, bestSize = { w = w, fits = fits }, c, #w.list
        end
      end
      if best then name = d.boss .. " · " .. best.w.name end
    end
    local n = 0
    for b in pairs(killed) do if not ns.Bosses.IsRare or not ns.Bosses.IsRare(d.boss, b) then n = n + 1 end end
    if n == 0 then n = tonumber(r.bosses) or 0 end
    local who = {}
    if type(r.members) == "table" then for _, pid in ipairs(r.members) do who[#who + 1] = pid end end
    if not has(who, ns.pid) then table.insert(who, 1, ns.pid) end
    out[key] = out[key] or {}
    -- each gang member's deaths (the run keeps them by character name, pugs too)
    local died
    if type(r.deathsBy) == "table" then
      died = {}
      for _, pid in ipairs(who) do died[pid] = 0 end
      for char, c in pairs(r.deathsBy) do
        local pid = DJ.PidOfChar(char)
        if pid and died[pid] then died[pid] = died[pid] + (tonumber(c) or 0) end
      end
    end
    table.insert(out[key], { t = r.endAt or r.leftAt or (r.start + r.dur), dur = r.dur, deaths = tonumber(r.deaths) or 0,
      wipes = tonumber(r.wipes), bosses = n, name = name, by = ns.pid, who = who, killed = killed, own = true, raid = r.raid or nil,
      value = tonumber(r.value), died = died, start = r.start })
  end
  for _, r in ipairs(list) do add(r) end
  if curDone and not (list[#list] and list[#list].start == curDone.start) then add(curDone) end
  ownCache, ownStamp = out, stamp
  return out
end
DJ.Own = own

---------------------------------------------------------------------------
-- what the pages show
---------------------------------------------------------------------------
-- a whole run of the dungeon (only those are a "fastest clear")
function DJ.Whole(run)
  if not run then return false end
  if run.raid then return run.dur and run.dur > 0 end
  return ns.Bosses:IsComplete(run.name, run.bosses)
end

-- every run here: the gang's posts and your own (one run once: your post and your own copy are the same)
function DJ:Runs(key)
  self:Backfill()
  local posted = db().runs[key] or {}
  local mine = own()[key] or {}
  local out = {}
  for _, r in ipairs(mine) do out[#out + 1] = r end
  for _, p in ipairs(posted) do
    local dup
    if has(p.who, ns.pid) then
      for _, r in ipairs(mine) do if math.abs((r.t or 0) - (p.t or 0)) < 900 then dup = r break end end
    end
    if dup then
      for _, pid in ipairs(p.who or {}) do if not has(dup.who, pid) then dup.who[#dup.who + 1] = pid end end
    else
      out[#out + 1] = p
    end
  end
  table.sort(out, function(a, b) return (a.t or 0) > (b.t or 0) end)
  return out
end

-- everyone's run count here, kept since 1.4.72 for the Player page (counts runs the details are gone of)
local function tallies(key)
  local out = {}
  local T = ns.db.pveTally
  for pid, x in pairs(T and T.p or {}) do
    local n = 0
    for name, c in pairs(type(x.where) == "table" and x.where or {}) do
      if DJ.KeyFor(name) == key then n = n + (tonumber(c) or 0) end
    end
    if n > 0 then out[pid] = n end
  end
  return out
end
DJ.Tallies = tallies

-- the gang's record run here (kept for good): { s, pid } — the fastest of its sides or routes
local function record(key)
  local d = DJ.byKey[key]
  if not d then return nil end
  local b, side = bare(d.boss), d.side and bare(d.side)
  local best
  for k, r in pairs(ns.db.runRec or {}) do
    k = tostring(k):gsub("^the", "")
    if type(r) == "table" and r.s and k:sub(1, #b) == b then
      local rest = k:sub(#b + 1)
      local ok
      if side then ok = rest:sub(1, #side) == side
      else
        -- a dungeon of its own (BRD routes, Strat's sides) but not another dungeon in the same instance
        ok = true
        for _, o in ipairs(byBoss[b] or {}) do if o ~= d and o.side and rest:sub(1, #bare(o.side)) == bare(o.side) then ok = false end end
        if rest == "" and byBoss[b] and #byBoss[b] > 1 then ok = false end
      end
      if ok and (not best or r.s < best.s) then best = { s = r.s, pid = r.pid } end
    end
  end
  return best
end
DJ.Record = record

-- the tile's numbers: runs (the most anyone has, or the runs known, whichever is more), the fastest
-- whole run (secs, run or record)
function DJ:Summary(key)
  local runs = self:Runs(key)
  -- the runs known in detail, plus each one's counted runs that aren't among them (Kenny's and Eirik's
  -- separate runs are two, not "the most anyone has")
  local n = #runs
  for pid, c in pairs(tallies(key)) do
    local known = 0
    for _, r in ipairs(runs) do if has(r.who, pid) then known = known + 1 end end
    if c > known then n = n + (c - known) end
  end
  local fast
  for _, r in ipairs(runs) do
    if DJ.Whole(r) and r.dur > 0 and (not fast or r.dur < fast.dur) then fast = { dur = r.dur, by = r.by, run = r } end
  end
  local rec = record(key)
  if rec and (not fast or rec.s < fast.dur) then fast = { dur = rec.s, by = rec.pid } end
  return n, fast and fast.dur, fast
end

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
  local t = tallies(key)[pid]
  if t and t > n then n = t end
  return n, best
end

-- each gang member's deaths here: { [pid] = { deaths, runs } } — from your own runs (who died, by name)
-- and the gang's death posts made in this dungeon that your runs don't already hold
local function deathsHere(key)
  local d = DJ.byKey[key]
  local per = {}
  local function get(pid) local x = per[pid] if not x then x = { deaths = 0, runs = 0 } per[pid] = x end return x end
  local mine = own()[key] or {}
  for _, r in ipairs(mine) do
    if r.died then for pid, c in pairs(r.died) do local x = get(pid) x.deaths = x.deaths + c x.runs = x.runs + 1 end end
  end
  local runs = DJ:Runs(key)
  for _, e in ipairs(db().dead or {}) do
    local k = DJ.KeyFor(e.inst)
    local inRun
    if not k and d and bare((ns.Bosses.Split(e.inst))) == bare(d.boss) then
      -- Blackrock Spire / Dire Maul: the side from a run of theirs at that time
      for _, r in ipairs(runs) do
        if has(r.who, e.pid) and e.t >= r.t - (r.dur or 0) - 60 and e.t <= r.t + 120 then k = key break end
      end
    end
    if k == key then
      for _, r in ipairs(mine) do
        if r.died and r.died[e.pid] and e.t >= r.t - r.dur - 60 and e.t <= r.t + 300 then inRun = true break end
      end
      if not inRun then get(e.pid).deaths = get(e.pid).deaths + 1 end
    end
  end
  return per
end
DJ.DeathsHere = deathsHere

-- the dungeon's numbers: average loot a run, average whole run, time spent, deaths, the most deaths
function DJ:Stats(key)
  local runs = self:Runs(key)
  local st = { lootN = 0, lootSum = 0, clearN = 0, clearSum = 0, time = 0, deaths = 0, wipes = 0, runs = #runs }
  for _, r in ipairs(runs) do
    if r.value and r.value > 0 then st.lootN = st.lootN + 1 st.lootSum = st.lootSum + r.value end
    if DJ.Whole(r) and (r.dur or 0) > 0 then st.clearN = st.clearN + 1 st.clearSum = st.clearSum + r.dur end
    st.time = st.time + (r.dur or 0)
    st.wipes = st.wipes + (tonumber(r.wipes) or 0)
  end
  st.loot = st.lootN > 0 and math.floor(st.lootSum / st.lootN) or nil
  st.clear = st.clearN > 0 and math.floor(st.clearSum / st.clearN) or nil
  local most
  for pid, x in pairs(deathsHere(key)) do
    if ns.db.people and ns.db.people[pid] then
      st.deaths = st.deaths + x.deaths
      if x.deaths > 0 and (not most or x.deaths > most.n) then most = { pid = pid, n = x.deaths } end
    end
  end
  st.most = most
  return st
end

-- the leaderboard: most runs, fastest whole run, fewest deaths a run (3 runs or more)
function DJ:Board(key)
  local per = {}
  local function get(pid)
    local x = per[pid]
    if not x then x = { pid = pid, runs = 0, deaths = 0, counted = 0 } per[pid] = x end
    return x
  end
  for _, r in ipairs(self:Runs(key)) do
    for _, pid in ipairs(r.who or {}) do
      local x = get(pid)
      x.runs = x.runs + 1
      if r.deaths then x.deaths = x.deaths + r.deaths x.counted = x.counted + 1 end
      if DJ.Whole(r) and r.dur > 0 and (not x.fast or r.dur < x.fast) then x.fast, x.with = r.dur, #(r.who or {}) end
    end
  end
  for pid, c in pairs(tallies(key)) do
    local x = get(pid)
    if c > x.runs then x.runs = c end
  end
  -- deaths a run: each one's own deaths (known for your runs), not the whole group's
  for pid, x in pairs(per) do x.deaths, x.counted = 0, 0 end
  for _, r in ipairs(own()[key] or {}) do
    if r.died then for pid, c in pairs(r.died) do local x = get(pid) x.deaths = x.deaths + c x.counted = x.counted + 1 end end
  end
  local rec = record(key)
  if rec and rec.pid then
    local x = get(rec.pid)
    if not x.fast or rec.s < x.fast then x.fast, x.with = rec.s, nil end
  end
  local most, fast, safe = {}, {}, {}
  for _, x in pairs(per) do
    if ns.db.people and ns.db.people[x.pid] then
      most[#most + 1] = x
      if x.fast then fast[#fast + 1] = x end
      if x.counted >= 3 then x.avg = x.deaths / x.counted safe[#safe + 1] = x end
    end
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
  -- kills: your own runs (each boss with its time) and the gang's boss posts you weren't in
  local count, mineBest, gangBest = {}, {}, {}
  local function kill(name, secs, who)
    count[name] = (count[name] or 0) + 1
    secs = tonumber(secs)
    if secs and secs >= (ns.PvETally and ns.PvETally.MIN_BOSS or 30) then
      for _, pid in ipairs(who or {}) do
        if pid == ns.pid and (not mineBest[name] or secs < mineBest[name]) then mineBest[name] = secs end
        if not gangBest[name] or secs < gangBest[name].s then gangBest[name] = { s = secs, pid = pid } end
      end
    end
  end
  for _, r in ipairs(own()[key] or {}) do
    for boss, secs in pairs(r.killed or {}) do kill(listName(d, boss), secs, r.who) end
  end
  local mine = own()[key] or {}
  for _, k in ipairs(db().kills[key] or {}) do
    -- a kill you were in is already in your own run (when that run is still kept)
    local dup = false
    if has(k.who, ns.pid) then
      for _, r in ipairs(mine) do if k.t >= r.t - r.dur - 60 and k.t <= r.t + 300 then dup = true break end end
    end
    if not dup then kill(k.boss, k.s, k.who) end
  end
  local out = {}
  for _, l in ipairs(lists) do
    for _, b in ipairs(l.list) do
      local name = (tostring(b):gsub("^%?", ""):match("^[^|]+"))
      local rec = ns.Bosses:BossRecord(d.boss, name)
      local best = rec and { s = rec.s, pid = rec.pid } or gangBest[name]
      if best and gangBest[name] and gangBest[name].s < best.s then best = gangBest[name] end
      local isRare = tostring(b):sub(1, 1) == "?" or (ns.Bosses.IsRare and ns.Bosses.IsRare(d.boss, name)) or false
      out[#out + 1] = { name = name, rare = isRare, side = l.name, n = count[name] or 0, best = best, mine = mineBest[name] }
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

-- the oldest thing counted: your first kept run, or the tally's start
function DJ.Since()
  local t = db().since
  for _, r in ipairs(ns.db.runs or {}) do if r.start and r.start < t then t = r.start end end
  return t
end

ns:On("PLAYER_LOGIN", function()
  if not ns.db then return end
  C_Timer.After(8, function() pcall(DJ.Backfill, DJ) end)
end)
