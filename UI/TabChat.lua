-- Chillan? – "Chat": gang chat with the feed beside it
local ADDON, ns = ...
local UI, C, hex = ns.UI, ns.C, ns.hex

-- (1.3.12) short dungeon names in feed lines; hover shows the full name
local SHORT = {
  ["Ragefire Chasm"] = "RFC", ["Wailing Caverns"] = "WC", ["The Deadmines"] = "VC", ["Deadmines"] = "VC",
  ["Shadowfang Keep"] = "SFK", ["Blackfathom Deeps"] = "BFD", ["The Stockade"] = "Stocks",
  ["Gnomeregan"] = "Gnomer", ["Razorfen Kraul"] = "RFK", ["Scarlet Monastery"] = "SM",
  ["Razorfen Downs"] = "RFD", ["Uldaman"] = "Ulda", ["Zul'Farrak"] = "ZF", ["Maraudon"] = "Mara",
  ["Sunken Temple"] = "ST", ["The Temple of Atal'Hakkar"] = "ST", ["Blackrock Depths"] = "BRD",
  ["Lower Blackrock Spire"] = "LBRS", ["Upper Blackrock Spire"] = "UBRS", ["Blackrock Spire"] = "BRS",
  ["Dire Maul"] = "DM", ["Scholomance"] = "Scholo", ["Stratholme"] = "Strat",
}
-- (1.4.19) what a battleground result line says after "Won/Lost <bg>": with 2+ of the gang there, the
-- gang MVP; alone, the MVP would just be you, so your own HKs, honor and time instead
function ns.BGEndBits(it)
  local mvp, hk, honor, gangN, dur = tostring(it.d or ""):match("^([^:]*):?(%d*):?(%d*):?(%d*):?(%d*)")
  hk, honor, gangN, dur = tonumber(hk) or 0, tonumber(honor) or 0, tonumber(gangN), tonumber(dur)
  local me = it.char and ns.ShortName(it.char) or nil
  local solo = (gangN and gangN <= 1) or (not gangN and mvp ~= "" and me and mvp == me)
  local out = {}
  if solo or not mvp or mvp == "" then
    if hk > 0 then out[#out + 1] = ns.Plural(hk, "HK") end
    if honor > 0 then out[#out + 1] = ns.Num(honor) .. " honor" end
    if dur and dur >= 60 then out[#out + 1] = ns.Duration(dur) end
  else
    out[#out + 1] = "MVP " .. mvp .. (hk > 0 and (" (" .. hk .. " HKs)") or "")
  end
  return out
end

function ns.ShortDungeonPlain(name)
  name = tostring(name or "?")
  return SHORT[name] or name
end
-- (1.4.76) the side or run in the short name: UBRS, Strat UD, DM North, BRD Arena, Mara Orange
local SIDE = {
  ["Blackrock Spire"] = { Lower = "LBRS", Upper = "UBRS" },
  Stratholme = { ["Main Gate"] = "Strat Live", ["Service Entrance"] = "Strat UD" },
}
function ns.RunLabel(name, killed)
  local base, side = ns.Bosses.Split(name)
  if not side and killed and next(killed) then
    local _, wing = ns.Bosses:For(base, killed, false)
    side = wing
  end
  if not side then return ns.ShortDungeon(base) end
  -- "Upper · Rend run" → "UBRS Rend"
  local main, sub = side:match("^(.-) · (.+)$")
  main = main or side
  local short = (SIDE[base] and SIDE[base][main]) or ((SHORT[base] or base) .. " " .. main)
  if sub then short = short .. " " .. sub:gsub(" run$", "") end
  return "|Hchillantip:" .. base .. "|h" .. short .. "|h"
end
function ns.ShortDungeon(name)
  name = tostring(name or "?")
  if name:find(" · ", 1, true) then return ns.RunLabel(name) end
  local short = SHORT[name]
  if not short then
    local base, wing = name:match("^(.-)%s*[%-–:]%s*(.+)$")
    if base and SHORT[base] then short = SHORT[base] .. " " .. wing end
  end
  if not short then return name end
  return "|Hchillantip:" .. name .. "|h" .. short .. "|h"
end


-- (1.4.0) lines for bosses, raids, battlegrounds and "about to ding"
local function mmss(secs)
  secs = tonumber(secs) or 0
  if secs <= 0 then return nil end
  if secs >= 3600 then return ns.Duration(secs) end
  return string.format("%d:%02d", math.floor(secs / 60), secs % 60)
end
function ns.SceneLine(it, who)
  local C = ns.C
  if it.kind == "PRICE" then
    -- (1.4.24) answer to "?price <item>" from the gang's scanned auction prices
    local M = ns.Market
    local res = M and M.ParsePrice(it.d) or {}
    local coins = function(c) return (M and M.Coins) and M.Coins(c) or ns.Money(c) end
    local head = ns.Colorize(it.c == "1" and "Price update: " or "Price check: ", C.amber)
    if #res == 0 then
      return "Diamond", "E0C068", head .. ns.Colorize("no scanned price for \"" .. tostring(it.a or "?") .. "\" yet. The next auction house scan will answer it.", C.text2)
    end
    local bits = {}
    for _, r in ipairs(res) do
      -- (1.4.30) an item the game hasn't loaded yet still gets a real (clickable) link; the line is
      -- redrawn in the item's quality colour as soon as the game has it
      -- (1.4.83) a suffix ("… of the Tiger") links that exact item
      local base, suf = r.id, nil
      if M and M.Split then base, suf = M.Split(r.id) end
      local name = suf and M.LinkOf(r.id) or (not suf and ns.ItemLink(r.id)) or nil
      if not name then
        local str = suf and ("item:" .. base .. ":0:0:0:0:0:" .. suf) or ("item:" .. base .. "::::::::::::::")
        name = "|cffffffff|H" .. str .. "|h[" .. (r.name ~= "" and r.name or ("item " .. base)) .. "]|h|r"
        ns.pendingItemLines = ns.pendingItemLines or {}
        ns.pendingItemLines[base] = true
        if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, base) end
      end
      -- (1.4.78) who scanned it, by their alias when the gang knows the character
      local by = r.by
      if by and by ~= "" and by ~= "you" then
        local p = ns:PersonByChar(by)
        local alias = p and ns:PersonAlias(p)
        if alias then by = alias end
      end
      bits[#bits + 1] = name .. " " .. ns.Colorize(coins(r.v), C.text)
        .. ns.Colorize(" (" .. ns.Ago((it.t or ns.Now()) - r.ago) .. ((by and by ~= "") and (", " .. by) or "") .. ")", C.dim)
    end
    local more = (tonumber(it.b) or 0) - #res
    return "Diamond", "E0C068", head .. table.concat(bits, ns.Colorize(" · ", C.dim))
      .. (more > 0 and ns.Colorize("  +" .. more .. " more on the Market tab", C.dim) or "")
  end
  if it.kind == "BOSS" then
    local deaths, tries, gangN = tostring(it.d or ""):match("^(%d*):?(%d*):?(%d*)")
    deaths, tries, gangN = tonumber(deaths) or 0, tonumber(tries) or 1, tonumber(gangN) or 1
    local subject = gangN > 1 and "Gang" or who
    local bits = { ns.Colorize(" killed ", C.text2) .. ns.Colorize(tostring(it.b or "?"), C.text) }
    local t = mmss(it.c)
    if t then bits[#bits + 1] = t end
    if deaths == 0 then bits[#bits + 1] = ns.Colorize("no deaths", C.green)
    else bits[#bits + 1] = ns.Plural(deaths, "death") end
    if tries > 1 then bits[#bits + 1] = ns.Colorize((tries == 2 and "2nd" or tries == 3 and "3rd" or (tries .. "th")) .. " try", C.amber) end
    return "Shield", "8FB8E8", subject .. table.concat(bits, ns.Colorize(" · ", C.dim))
      .. ns.Colorize(" · " .. ns.ShortDungeon(it.a), C.dim)
  elseif it.kind == "RAID" then
    local bosses, gangN = tostring(it.d or ""):match("^([^|]*)|?(%d*)")
    return "Crown", "F0A060", who .. ns.Colorize(" · raid night in " .. tostring(it.a) .. " · " .. (bosses or "?") .. " bosses · "
      .. ns.Duration(tonumber(it.b) or 0) .. " · " .. ns.Plural(tonumber(it.c) or 0, "wipe"), C.text2)
  elseif it.kind == "NEARDING" then
    return "Up", "E0B04F", who .. ns.Colorize(" is " .. (tonumber(it.b) or 2) .. " % from level " .. tostring(it.a) .. " – get your grats ready", C.text2)
  elseif it.kind == "BGEND" then
    if it.a == "streak" then
      return "Trophy", "E0C068", who .. ns.Colorize(" won " .. tostring(it.b) .. " battlegrounds in a row today", C.text2)
    end
    local won = tostring(it.b) == "1"
    local line = ns.Colorize(won and "Won " or "Lost ", won and C.green or C.red) .. ns.Colorize(tostring(it.a), C.text)
      .. ((it.c and it.c ~= "") and ns.Colorize(" " .. it.c, C.text2) or "")
    local extra = ns.BGEndBits(it)
    if #extra > 0 then line = line .. ns.Colorize(" · " .. table.concat(extra, " · "), C.text2) end
    return "Trophy", won and "5FD18B" or "F2777A", who .. ns.Colorize(" · ", C.dim) .. line
  elseif it.kind == "BGREV" then
    return "Target", "5FD18B", who .. ns.Colorize(" got Revenge on ", C.text2) .. ns.Colorize(tostring(it.a), C.red)
      .. ((it.b and it.b ~= "") and ns.Colorize(" · " .. it.b, C.dim) or "")
  elseif it.kind == "FLAG" then
    return "Star", "E0C068", who .. ns.Colorize(it.a == "cap" and " captured the flag" or " returned the flag", C.text2)
      .. ((it.b and it.b ~= "") and ns.Colorize(" · " .. it.b, C.dim) or "")
  end
end


---------------------------------------------------------------------------
-- (1.4.3) feed groups: lines that belong together become one line that counts up
--  * a dungeon/raid run: every boss kill updates one line ("WC 4 / 8 bosses · last Skum 0:36");
--    the end-of-run line takes its place when the run is done
--  * a battleground: flags, revenges and the result for everyone in the gang become one line
--  * "is 2 % from level 23" goes away when the ding comes
---------------------------------------------------------------------------
local GROUP_GAP = { RUN = 4 * 3600, BG = 45 * 60, KILL = 15 * 60 }
ns.FEED_GROUP_GAP = GROUP_GAP
function ns.FeedGroupKey(it)
  if type(it) ~= "table" then return nil end
  local k = it.kind
  if k == "BOSS" or k == "DUNGEON" or k == "RAID" then return "RUN:" .. tostring(it.pid) .. ":" .. tostring((ns.Bosses.Split(it.a))), "RUN" end
  if k == "KILL" then return "KILL:" .. tostring(it.pid), "KILL" end
  if k == "FLAG" or k == "BGREV" then return "BG:" .. tostring(it.b or ""), "BG" end
  if k == "BGEND" and it.a ~= "streak" then return "BG:" .. tostring(it.a or ""), "BG" end
end

-- (1.4.81) a run's segments for one dungeon, for every member who posted there (each oldest first)
local function runSegments(items, keys, base)
  local byKey = {}
  for i, x in ipairs(items) do
    local k = keys and keys[i]
    if k == nil then k = ns.FeedGroupKey(x) or false end
    if k and k:sub(1, 4) == "RUN:" and k:match("^RUN:[^:]*:(.*)$") == base then
      byKey[k] = byKey[k] or {}
      table.insert(byKey[k], x)
    end
  end
  local segs = {}
  for k, list in pairs(byKey) do
    table.sort(list, function(a, b) return (a.t or 0) < (b.t or 0) end)
    local cur
    for _, x in ipairs(list) do
      -- (1.4.84) a boss from the other side or wing (LBRS after UBRS), or one already down in this
      -- segment, means a new instance: a new line
      local newRun = false
      if cur and x.kind == "BOSS" then
        local w = ns.Bosses.WingOf and ns.Bosses.WingOf(x.a, tostring(x.b))
        if w and cur.wing and w ~= cur.wing then newRun = true end
        for _, y in ipairs(cur) do if y.kind == "BOSS" and tostring(y.b) == tostring(x.b) then newRun = true end end
      end
      if not cur or newRun or (x.t or 0) - (cur[#cur].t or 0) > GROUP_GAP.RUN or cur.closed then
        cur = { key = k }
        segs[#segs + 1] = cur
      end
      if x.kind == "BOSS" and not cur.wing then cur.wing = ns.Bosses.WingOf and ns.Bosses.WingOf(x.a, tostring(x.b)) end
      cur[#cur + 1] = x
      if x.kind == "DUNGEON" or x.kind == "RAID" then cur.closed = true end
    end
  end
  return segs
end
ns.FeedRunSegments = runSegments

-- the gang members a run line names besides its poster (a boss's "others", an end line's members)
local function linePids(x)
  local out = {}
  if x.kind == "BOSS" then
    local field = select(4, tostring(x.d or ""):match("^([^:]*):?([^:]*):?([^:]*):?(.*)$"))
    for pid in tostring(field or ""):gmatch("[^,]+") do if pid:sub(1, 1) ~= "#" then out[pid] = true end end
  elseif x.kind == "DUNGEON" then
    for pid in tostring((tostring(x.d or ""):match("|(.*)$")) or ""):gmatch("[^,]+") do out[pid] = true end
  end
  return out
end
-- two members' segments are one group: the same boss down within 90 s, one names the other, or the
-- same run ending within 5 minutes with the same number of bosses (when one side posted no bosses)
-- (1.6.15) a raid boss line's lockout ID ("#id" among the names)
local function lockOf(x)
  if x.kind ~= "BOSS" then return nil end
  return (tostring(x.d or ""):match("#(%w+)"))
end
-- (1.6.15) the gang a segment says was in its group (the poster and the names its lines carry), or
-- nil when its lines never named anyone
local function listed(seg)
  local set, any = {}, false
  for _, x in ipairs(seg) do
    set[x.pid or ""] = true
    -- (only a name besides the poster's own says anything: a list of just yourself may be a miss)
    for pid in pairs(linePids(x)) do set[pid] = true if pid ~= x.pid then any = true end end
  end
  return any and set or nil
end
local function sameGroup(a, b)
  -- (1.5.8) one person's own segments are separate runs by construction (a boss again, a run end):
  -- never joined. A run's end lists its members, the poster too, which joined every run of the day
  -- into one "ZF 8/9" line.
  if a.key == b.key then return false end
  -- (1.6.15) two raids of the gang in the same place: different lockouts are different raids, the
  -- same lockout is the same raid
  local la, lb
  for _, x in ipairs(a) do la = la or lockOf(x) end
  for _, y in ipairs(b) do lb = lb or lockOf(y) end
  if la and lb then return la == lb end
  -- (1.6.15) a segment that names its group, and the other's poster isn't in it: not the same group
  -- (the same boss down within 90 s of each other happens when two raids clear side by side)
  local sa, sb = listed(a), listed(b)
  local pa, pb = a[1] and a[1].pid, b[1] and b[1].pid
  if (sa and pb and not sa[pb]) or (sb and pa and not sb[pa]) then
    -- unless one of them names the other
    if not ((sa and sa[pb]) or (sb and sb[pa])) then return false end
  end
  for _, x in ipairs(a) do
    for _, y in ipairs(b) do
      if x.kind == "BOSS" and y.kind == "BOSS" and tostring(x.b) == tostring(y.b) and math.abs((x.t or 0) - (y.t or 0)) <= 90 then return true end
      if math.abs((x.t or 0) - (y.t or 0)) <= GROUP_GAP.RUN and (linePids(x)[y.pid] or linePids(y)[x.pid]) then return true end
      if x.kind == "DUNGEON" and y.kind == "DUNGEON" and x.a == y.a and math.abs((x.t or 0) - (y.t or 0)) <= 300
        and tostring(x.d or ""):match("^(%d+)") == tostring(y.d or ""):match("^(%d+)") then return true end
    end
  end
  return false
end
local function segId(sg) return sg.key .. ":" .. tostring(sg[1].t) end

-- the group an item belongs to: the list of items (oldest first), its id and its kind
-- (1.4.81) a run: everyone in the gang in the same group shares one line (their segments join)
function ns.FeedGroupOf(it, items, keys)
  local key, kind = ns.FeedGroupKey(it)
  if not key then return nil end
  if kind == "RUN" then
    local segs = runSegments(items, keys, key:match("^RUN:[^:]*:(.*)$"))
    local mine
    for _, sg in ipairs(segs) do for _, x in ipairs(sg) do if x == it then mine = sg end end end
    if not mine then return nil end
    -- grow the group: every segment linked to one already in it
    -- (1.5.8) one segment per person: a friend's run can't pull in another run of yours; the
    -- nearest in time is tried first
    local t0 = mine[1].t or 0
    table.sort(segs, function(a, b) return math.abs((a[1].t or 0) - t0) < math.abs((b[1].t or 0) - t0) end)
    local inG, list, keyIn = { [mine] = true }, { mine }, { [mine.key or ""] = true }
    local grew = true
    while grew do
      grew = false
      for _, sg in ipairs(segs) do
        if not inG[sg] and not keyIn[sg.key or ""] then
          for _, g2 in ipairs(list) do
            if sameGroup(sg, g2) then inG[sg] = true keyIn[sg.key or ""] = true list[#list + 1] = sg grew = true break end
          end
        end
      end
    end
    local found, ids = {}, {}
    table.sort(list, function(a, b) return (a[1].t or 0) < (b[1].t or 0) end)
    for _, sg in ipairs(list) do
      ids[#ids + 1] = segId(sg)
      for _, x in ipairs(sg) do found[#found + 1] = x end
      if sg.closed then found.closed = true end
    end
    table.sort(found, function(a, b) return (a.t or 0) < (b.t or 0) end)
    found.segIds = ids
    return found, ids[1], kind
  end
  local list = {}
  for i, x in ipairs(items) do
    local k = keys and keys[i]
    if k == nil then k = ns.FeedGroupKey(x) or false end
    if k == key then list[#list + 1] = x end
  end
  table.sort(list, function(a, b) return (a.t or 0) < (b.t or 0) end)
  local cur, found
  for _, x in ipairs(list) do
    -- (1.5.8) the same boss again is a new run (a reset dungeon farmed again): a new group
    local again = cur and x.kind == "BOSS" and cur.bosses and cur.bosses[tostring(x.b)]
    if not cur or (x.t or 0) - (cur[#cur].t or 0) > GROUP_GAP[kind] or cur.closed or again then
      if found then break end
      cur = { bosses = {} }
    end
    cur[#cur + 1] = x
    if x.kind == "BOSS" then cur.bosses[tostring(x.b)] = true end
    if x.kind == "DUNGEON" or x.kind == "RAID" or x.kind == "BGEND" then cur.closed = true end
    if x == it then found = cur end
  end
  if not found then return nil end
  return found, key .. ":" .. tostring(found[1].t), kind
end

-- one item standing in for the group: the newest item, with every reaction in the group
function ns.FeedGroupItem(g)
  local latest = g[#g]
  return setmetatable({ group = g }, { __index = function(_, k)
    if k == "reacts" then
      local all = {}
      for _, x in ipairs(g) do for _, r in ipairs(x.reacts or {}) do all[#all + 1] = r end end
      return all
    end
    return latest[k]
  end })
end

local function names(pids)
  local out, seen = {}, {}
  for _, pid in ipairs(pids) do
    if pid and pid ~= "" and not seen[pid] then
      seen[pid] = true
      local p = ns:GetPerson(pid)
      -- (1.4.85) the alias (in class colour), like the rest of the feed
      if p then out[#out + 1] = ns:PersonLinked(p, ns:ShortWho(p)) end
    end
  end
  if #out == 0 then return "?" end
  if #out == 1 then return out[1] end
  if #out <= 3 then return table.concat(out, ", ", 1, #out - 1) .. " & " .. out[#out] end
  return out[1] .. ", " .. out[2] .. " +" .. (#out - 2)
end
local function bossPids(x)
  local list = { x.pid }
  local field = select(4, tostring(x.d or ""):match("^([^:]*):?([^:]*):?([^:]*):?(.*)$"))
  for pid in tostring(field or ""):gmatch("[^,]+") do if pid:sub(1, 1) ~= "#" then list[#list + 1] = pid end end
  return list
end

function ns.FeedGroupLine(g, kind)
  local C = ns.C
  local I = function(name, color) return UI.InlineIcon(name, color, 12) .. "  " end
  local last = g[#g]
  if kind == "KILL" then
    -- one kill: its own funny line; more: one line that counts up
    local total = 0
    for _, x in ipairs(g) do total = total + (x.n or 1) end
    if total == 1 then return ns.FeedShort(last) end
    local p = ns:GetPerson(last.pid) or {}
    local who = ns:PersonLinked(p, ns:ShortWho(p, last.char))
    return I("Target", C.gold) .. who .. ns.Colorize(" killed " .. total .. " Alliance" .. ((last.a and last.a ~= "") and (" · " .. last.a) or ""), C.text2)
      .. ns.Colorize("  since " .. date("%H:%M", g[1].firstT or g[1].t or time()), C.dim)
  end
  if kind == "RUN" then
    if last.kind == "DUNGEON" or last.kind == "RAID" then
      local killed = {}
      for _, x in ipairs(g) do if x.kind == "BOSS" then killed[tostring(x.b)] = true end end
      -- (1.4.81) more of the gang posted the end of the same run: one line with all of them, the longest time
      local ends, pids, rec = {}, {}, last.rec
      for _, x in ipairs(g) do
        if x.kind == last.kind then
          ends[#ends + 1] = x
          pids[#pids + 1] = x.pid
          if x.rec then rec = x.rec end
        end
      end
      if #ends > 1 and last.kind == "DUNGEON" then
        local dur, bosses, deaths = 0, 0, 0
        for _, x in ipairs(ends) do
          dur = math.max(dur, tonumber(x.b) or 0)
          bosses = math.max(bosses, tonumber((tostring(x.d or ""):match("^(%d+)"))) or 0)
          deaths = math.max(deaths, tonumber(x.c) or 0)
        end
        local line = I("Shield", "8FB8E8") .. names(pids) .. ns.Colorize(" ran " .. ns.RunLabel(last.a, killed) .. " · " .. ns.Duration(dur)
          .. (bosses > 0 and (" · " .. bosses .. " boss" .. (bosses == 1 and "" or "es")) or "")
          .. (deaths > 0 and (" · " .. deaths .. " death" .. (deaths == 1 and "" or "s")) or ""), C.text2)
        if rec then line = line .. ns.Colorize(" · gang record! (was " .. ns.Duration(rec) .. ")", C.gold) end
        return line
      end
      local line = ns.FeedShort(setmetatable({ label = ns.RunLabel(last.a, killed) }, { __index = last }))
      if last.rec then line = line .. ns.Colorize(" · gang record! (was " .. ns.Duration(last.rec) .. ")", C.gold) end
      return line
    end
    local killed, pids, lastBoss = {}, {}, nil
    for _, x in ipairs(g) do
      if x.kind == "BOSS" then
        killed[tostring(x.b)] = tonumber(x.c) or true
        lastBoss = x
        for _, pid in ipairs(bossPids(x)) do pids[#pids + 1] = pid end
      end
    end
    local n, total, _, extra = ns.Bosses:Count(last.a, killed)
    local secs = lastBoss and tonumber(lastBoss.c)
    local t = (secs and secs > 0) and string.format(" %d:%02d", math.floor(secs / 60), secs % 60) or ""
    -- (1.4.76) not a record: how far off the gang's best it was
    if lastBoss and not lastBoss.rec and secs and secs > 0 then
      local rec = ns.Bosses:BossRecord(last.a, lastBoss.b)
      if rec and rec.s and rec.s < secs then
        local p = rec.pid and ns:GetPerson(rec.pid)
        t = t .. ns.Colorize(string.format(" (best %d:%02d%s)", math.floor(rec.s / 60), rec.s % 60, p and (" " .. ns:PersonFirst(p)) or ""), C.dim)
      end
    end
    return I("Shield", "8FB8E8") .. names(pids) .. ns.Colorize(" · ", C.dim) .. ns.Colorize(ns.RunLabel(last.a, killed) .. " ", C.text)
      .. ns.Colorize(ns.Bosses.CountText(n, total, extra) .. " bosses", C.text)
      .. (lastBoss and ns.Colorize(" · last " .. tostring(lastBoss.b) .. t, C.text2) or "")
      .. ((lastBoss and lastBoss.rec) and ns.Colorize(string.format(" · gang record! (was %d:%02d)", math.floor(lastBoss.rec / 60), lastBoss.rec % 60), C.gold) or "")
      .. ns.Colorize(" · since " .. date("%H:%M", g[1].t or time()), C.dim)
  end
  -- a battleground
  local pids, flags, revs, result = {}, {}, {}, nil
  for _, x in ipairs(g) do
    pids[#pids + 1] = x.pid
    if x.kind == "FLAG" then
      flags[x.pid] = flags[x.pid] or { cap = 0, ret = 0 }
      if x.a == "cap" then flags[x.pid].cap = flags[x.pid].cap + 1 else flags[x.pid].ret = flags[x.pid].ret + 1 end
    elseif x.kind == "BGREV" then
      revs[x.pid] = revs[x.pid] or {}
      table.insert(revs[x.pid], tostring(x.a))
    elseif x.kind == "BGEND" then
      result = x
    end
  end
  local bits = {}
  for pid, f in pairs(flags) do
    local p = ns:GetPerson(pid)
    local w = {}
    if f.cap > 0 then w[#w + 1] = ns.Plural(f.cap, "flag capture") end
    if f.ret > 0 then w[#w + 1] = ns.Plural(f.ret, "flag return") end
    bits[#bits + 1] = (p and ns:PersonFirst(p) or "?") .. " " .. table.concat(w, ", ")
  end
  for pid, v in pairs(revs) do
    local p = ns:GetPerson(pid)
    bits[#bits + 1] = (p and ns:PersonFirst(p) or "?") .. " revenge on " .. ns.Colorize(table.concat(v, ", "), C.red)
  end
  local bg = result and result.a or last.b or "?"
  local head
  if result then
    local won = tostring(result.b) == "1"
    head = ns.Colorize(won and "Won " or "Lost ", won and C.green or C.red) .. ns.Colorize(tostring(bg), C.text)
      .. ((result.c and result.c ~= "") and ns.Colorize(" " .. result.c, C.text2) or "")
    for _, x in ipairs(ns.BGEndBits(result)) do bits[#bits + 1] = x end
  else
    head = ns.Colorize(tostring(bg), C.text)
  end
  return I(result and "Trophy" or "Target", result and (tostring(result.b) == "1" and "5FD18B" or "F2777A") or "E0C068")
    .. names(pids) .. ns.Colorize(" · ", C.dim) .. head
    .. (#bits > 0 and ns.Colorize(" · " .. table.concat(bits, " · "), C.text2) or "")
end

-- the lines to draw for a list of feed items (from index first): groups once, at their newest item
function ns.FeedEntries(items, first)
  local keys = {}
  for i, x in ipairs(items) do keys[i] = ns.FeedGroupKey(x) or false end
  local out = {}
  for i = math.max(1, first or 1), #items do
    local it = items[i]
    if keys[i] then
      local g, gid, kind = ns.FeedGroupOf(it, items, keys)
      if g and it == g[#g] then
        local ok, line = pcall(ns.FeedGroupLine, g, kind)
        if ok and line then out[#out + 1] = { line = line, item = ns.FeedGroupItem(g), t = it.t, gid = gid } end
      end
    else
      local ok, line = pcall(ns.FeedShort, it)
      if ok and line then out[#out + 1] = { line = line, item = it, t = it.t } end
    end
  end
  return out
end

-- Tekst for en feed-hendelse (brukes også i Feed-fanen)
function ns.FeedLine(it, withTime)
  local p = ns:GetPerson(it.pid) or {}
  local c = (p.chars and p.chars[it.char]) or ns:PersonChar(p) or {}
  local who = ns:PersonLinked(p, ns:PersonLabel(p, it.char))
  local icon, color, text = "Star", C.purple, ""
  local sIcon, sColor, sLine = ns.SceneLine(it, who)
  if sIcon then
    local line = UI.InlineIcon(sIcon, sColor, 13) .. "  " .. sLine
    if it.reacts and #it.reacts > 0 then line = line .. ns.Colorize(" · " .. #it.reacts .. (#it.reacts == 1 and " reaction" or " reactions"), C.purple) end
    if withTime then line = line .. ns.Colorize("  " .. ns.Ago(it.t), C.dim) end
    return line
  end
  if it.kind == "DING" then
    icon, color = "Up", C.green
    text = "reached level " .. tostring(it.a)
    local played = tonumber(it.b)
    if played then text = text .. " · played " .. ns.Duration(played) end
    if it.first then text = text .. ns.Colorize(" · first in the gang!", C.gold)
    elseif it.place and tonumber(it.a) and tonumber(it.a) % 10 == 0 then text = text .. " · no. " .. it.place .. " in the gang" end
    if it.reacts and #it.reacts > 0 then
      text = text .. ns.Colorize(" · " .. #it.reacts .. (#it.reacts == 1 and " reaction" or " reactions"), C.purple)
    end
  elseif it.kind == "KILL" and ns.Kills then
    local funny = ns.Kills:Line(it, ns.Kills:Names(it, true), C.text2)
    local line = UI.InlineIcon("Target", C.gold, 13) .. "  " .. (funny or (who .. " killed " .. tostring(it.c)))
    if it.reacts and #it.reacts > 0 then
      line = line .. ns.Colorize(" · " .. #it.reacts .. (#it.reacts == 1 and " reaction" or " reactions"), C.gold)
    end
    if withTime then line = line .. ns.Colorize("  " .. ns.Ago(it.t), C.dim) end
    return line
  elseif it.kind == "DEAD" then
    icon, color = "Skull", C.dim
    local funny = ns.Deaths and ns.Deaths:Line(it, who, C.text2)
    if funny then
      local line = UI.InlineIcon(icon, color, 13) .. "  " .. funny
      if it.reacts and #it.reacts > 0 then
        line = line .. ns.Colorize(" · " .. #it.reacts .. (#it.reacts == 1 and " reaction" or " reactions"), C.red)
      end
      if withTime then line = line .. ns.Colorize("  " .. ns.Ago(it.t), C.dim) end
      return line
    end
    text = "died in " .. tostring(it.a or "?")
    if it.reacts and #it.reacts > 0 then
      text = text .. ns.Colorize(" · " .. #it.reacts .. (#it.reacts == 1 and " reaction" or " reactions"), C.red)
    end
  elseif it.kind == "LOOT" then
    icon, color = "Diamond", ns.QUALITY_HEX[tonumber(it.b) or 4] or C.purple
    text = "got " .. (ns.ItemLink(it.a) or ns.Colorize("an item (loading…)", C.dim))
  elseif it.kind == "MOUNT" then
    icon, color = "Star", C.amber
    text = it.first and ("got a mount – " .. ns.Colorize("first in the gang!", C.gold)) or "got a mount"
  elseif it.kind == "SOS" then
    icon, color = "SOS", C.red
    text = "sent an SOS in " .. tostring(it.a or "?")
  elseif it.kind == "ACH" then
    local d = ns.Ach and ns.Ach.byId[it.a]
    local tier = d and ns.Ach.TIERS[d.tier] or ns.Ach.TIERS.B
    icon, color = "Trophy", tier.color
    text = "unlocked " .. ns.AchLink(it.a, "«" .. (d and d.name or tostring(it.a)) .. "»", tier.color) .. ns.Colorize(" (" .. tier.name:lower() .. ")", C.dim)
    if it.c and it.c ~= "" then text = text .. ns.Colorize(" · " .. it.c, C.text2) end
    if it.reacts and #it.reacts > 0 then
      text = text .. ns.Colorize(" · " .. #it.reacts .. (#it.reacts == 1 and " reaction" or " reactions"), C.purple)
    end
  elseif it.kind == "CUNT" then
    icon, color = "Skull", C.red
    text = "put " .. ns.Colorize(tostring(it.a), C.red) .. " on the Cunt List" .. ns.Colorize(" – " .. tostring(it.b or ""), C.dim)
  elseif it.kind == "ENSEEN" then
    icon, color = "Target", C.red
    text = "saw the enemy " .. tostring(it.a) .. " in " .. tostring(it.b or "?")
  elseif it.kind == "FARM" then
    icon, color = "Diamond", C.gold
    text = ns.FarmText(it)
  elseif it.kind == "FARMRUN" then
    icon, color = "Diamond", C.gold
    text = ns.FarmRunText(it)
  elseif it.kind == "DUNGEON" then
    icon, color = "Shield", "8FB8E8"
    local members = ns.Extras:RunMembers(it)
    if #members > 1 then
      local names = {}
      for _, mp in ipairs(members) do names[#names + 1] = ns:ShortWho(mp) end
      who = table.concat(names, ns.Colorize(", ", C.dim))
    end
    local bosses = tostring(it.d or ""):match("^(%d+)")
    text = "finished " .. ns.ShortDungeon(it.a) .. " · " .. ns.Duration(tonumber(it.b) or 0)
      .. " · " .. (tonumber(it.c) or 0) .. " deaths" .. (bosses and (" · " .. bosses .. " bosses") or "")
    if it.first then text = text .. ns.Colorize(" · first in the gang!", C.gold) end
  else
    text = tostring(it.kind)
  end
  local line = UI.InlineIcon(icon, color, 13) .. "  " .. who .. " " .. ns.Colorize(text, C.text2)
  if withTime then line = line .. ns.Colorize("  " .. ns.Ago(it.t), C.dim) end
  return line
end

-- Kort variant til hendelsesfeeden på skjermen
function ns.FeedShort(it)
  local p = ns:GetPerson(it.pid) or {}
  local who = ns:PersonLinked(p, ns:ShortWho(p, it.char))
  local I = function(name, color) return UI.InlineIcon(name, color, 12) .. "  " end
  local sIcon, sColor, sLine = ns.SceneLine(it, who)
  if sIcon then return I(sIcon, sColor) .. sLine end
  if it.kind == "DING" then return I("Up", C.green) .. who .. ns.Colorize(" · level " .. tostring(it.a), C.text2) end
  if it.kind == "KILL" and ns.Kills then
    local funny = ns.Kills:Line(it, ns.Kills:Names(it, true), C.text2)
    return I("Target", C.gold) .. (funny or (who .. ns.Colorize(" killed " .. tostring(it.c), C.text2)))
  end
  if it.kind == "DEAD" then
    local funny = ns.Deaths and ns.Deaths:Line(it, who, C.text2)
    if funny then return I("Skull", C.red) .. funny end
    return I("Skull", C.red) .. who .. ns.Colorize(" died · " .. tostring(it.a or "?"), C.text2)
  end
  if it.kind == "ACH" then
    local d = ns.Ach and ns.Ach.byId[it.a]
    local tier = d and ns.Ach.TIERS[d.tier] or ns.Ach.TIERS.B
    return I("Trophy", tier.color) .. who .. " · " .. ns.AchLink(it.a, d and d.name or tostring(it.a), tier.color)
      .. ((it.c and it.c ~= "") and ns.Colorize(" · " .. it.c, C.text2) or "")
  end
  if it.kind == "LOOT" then
    -- ekte item-lenke (riktig kvalitetsfarge + tooltip når du holder musa over)
    local qhex = ns.QUALITY_HEX[tonumber(it.b) or 4] or ns.QUALITY_HEX[4]
    return I("Diamond", qhex) .. who .. " · " .. (ns.ItemLink(it.a) or ns.Colorize("a nice drop (loading…)", C.dim))
  end
  if it.kind == "SOS" then return I("SOS", C.red) .. ns.Colorize("SOS: ", C.red) .. who .. ns.Colorize(" · " .. tostring(it.a or "?"), C.text2) end
  if it.kind == "MOUNT" then return I("Star", C.amber) .. who .. ns.Colorize(" got a mount", C.text2) end
  if it.kind == "CUNT" then return I("Skull", C.red) .. who .. ns.Colorize(" put ", C.text2) .. ns.Colorize(tostring(it.a), C.red) .. ns.Colorize(" on the Cunt List", C.text2) end
  if it.kind == "ENSEEN" then return I("Target", C.red) .. "Enemy " .. tostring(it.a) .. ns.Colorize(" seen by", C.text2) .. who end
  if it.kind == "FARM" then return I("Diamond", C.gold) .. who .. ns.Colorize(" " .. ns.FarmText(it), C.text2) end
  if it.kind == "FARMRUN" then return I("Diamond", C.gold) .. who .. ns.Colorize(" · " .. ns.FarmRunText(it), C.text2) end
  if it.kind == "DUNGEON" then
    local bosses = tonumber(((it.d or ""):match("^(%d+)")))
    local deaths = tonumber(it.c) or 0
    return I("Shield", "8FB8E8") .. who .. ns.Colorize(" ran " .. (it.label or ns.ShortDungeon(it.a)) .. " · " .. ns.Duration(tonumber(it.b) or 0)
      .. (bosses and (" · " .. bosses .. " boss" .. (bosses == 1 and "" or "es")) or "")
      .. (deaths > 0 and (" · " .. deaths .. " death" .. (deaths == 1 and "" or "s")) or ""), C.text2)
  end
  return I("Star", C.accent) .. who .. " · " .. tostring(it.kind)
end

function ns.ChatLine(it)
  local p = ns:GetPerson(it.pid) or {}
  local c = (p.chars and p.chars[it.char]) or ns:PersonChar(p) or {}
  local line = ns.Colorize(ns.Clock(it.t), C.dim) .. "  " .. ns:PersonLinked(p, ns:PersonLabel(p, it.char))
    .. "  " .. ns.RenderChatText(it.text, it.mention and C.gold or "D4D7DB")
  if it.mention then line = UI.InlineIcon("At", C.gold, 13) .. " " .. line end
  return line
end

ns:RegisterTab("chat", "Chat", "Chat", function(tab)
  local FEED_W = 0   -- the feed moved to Stats → History → Feed; chat takes the full width

  -- (1.4.66) the Kit look: the chat in a panel, the tip and the feed link in its title strip,
  -- the write box and Send under it
  local cp = UI.Section(tab, "Gang chat")
  cp:SetPoint("TOPLEFT", 12, -12)
  cp:SetPoint("BOTTOMRIGHT", -12, 52)
  local hint = UI.Text(cp, 11, nil, C.dim)
  hint:SetPoint("LEFT", cp.title, "RIGHT", 12, 0)
  hint:SetText("/cg text sends straight from normal chat")
  local msgs = UI.MessageFrame(cp.body, 13)
  msgs:SetPoint("TOPLEFT", 0, 0)
  msgs:SetPoint("BOTTOMRIGHT", 0, 0)

  local input
  local function send()
    ns.Data:SendChat(input:GetText())
    input:SetText("")
  end
  input = UI.EditBox(tab, 300, 28, "Write to the gang …", send)
  UI.AttachMentions(input)
  input:SetPoint("BOTTOMLEFT", 12, 12)
  input:SetPoint("RIGHT", tab, "RIGHT", -12 - 80 - 8, 0)
  input.edit:SetScript("OnEnterPressed", function(self) send() self:SetFocus() end)
  local sendBtn = UI.Button(tab, 80, 28, "Send", "primary", send)
  sendBtn:SetPoint("LEFT", input, "RIGHT", 8, 0)

  local feedLink = UI.Button(cp, 100, 20, "Gang feed ›", "ghost", function()
    ns.Window:Select("history")
    local st = ns.Window.tabs.stats
    if st and st.SetPage then st:SetPage("history", "feed") end
  end)
  feedLink:SetPoint("RIGHT", cp, "TOPRIGHT", -6, -(1 + cp.stripH / 2))

  local lastChatKey
  ns:Listen("ITEMINFO", function() if tab:IsShown() then tab:Refresh() end end)
  function tab:Refresh()
    local key = ns.chatRev or 0
    if key ~= lastChatKey then
      lastChatKey = key
      msgs:Clear()
      if #ns.db.chat == 0 then
        msgs:AddMessage(ns.Colorize("No messages yet. Say hi to the gang!", C.dim))
      end
      -- a line whenever the day changes ("Yesterday", "Today", or the date)
      local lastDay
      local today, yday = date("%Y-%m-%d"), date("%Y-%m-%d", time() - 86400)
      for _, it in ipairs(ns.db.chat) do
        local d = date("%Y-%m-%d", it.t or 0)
        if d ~= lastDay then
          lastDay = d
          local label = d == today and "Today" or (d == yday and "Yesterday" or date("%A %d.%m", it.t or 0))
          msgs:AddMessage(ns.Colorize("—— " .. label .. " ——", C.dim))
        end
        msgs:AddMessage(ns.ChatLine(it))
      end
    end
  end
end)
