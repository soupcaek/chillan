-- Chillan? – (1.6.15) the Raids tab: this week (the gang's lockouts, raid nights, loot, records), every
-- raid night, the gang's records per raid, and the loot from raids. Data in Raids.lua.
local ADDON, ns = ...
local UI, C, hex = ns.UI, ns.C, ns.hex
local R = ns.Raids

local PAD = 16
local LINE = 20

local function mmss(s)
  s = math.floor(tonumber(s) or 0)
  if s >= 3600 then return string.format("%d:%02d:%02d", s / 3600, (s % 3600) / 60, s % 60) end
  return string.format("%d:%02d", s / 60, s % 60)
end
local function dim(t) return ns.Colorize(t, C.dim) end
local function who(pid)
  local p = pid and ns:GetPerson(pid)
  return p and ns:ShortWho(p) or dim("?")
end
local function whoList(set)
  local list = {}
  for pid in pairs(set or {}) do list[#list + 1] = pid end
  table.sort(list, function(a, b) return a == ns.pid or (b ~= ns.pid and a < b) end)
  local out = {}
  for i, pid in ipairs(list) do
    if i > 4 then out[#out + 1] = dim("+" .. (#list - 4)) break end
    out[#out + 1] = who(pid)
  end
  return table.concat(out, ", ")
end
local function short(name)
  name = tostring(name or "")
  if name == "Onyxia's Lair" then return "Onyxia" end
  return (name:gsub("^The ", ""):gsub(" Summit$", ""))
end
local function when(t)
  local today = date("%Y%m%d")
  if date("%Y%m%d", t) == today then return "Today " .. date("%H:%M", t) end
  if date("%Y%m%d", t + 86400) == today then return "Yesterday " .. date("%H:%M", t) end
  return date("%a %d.%m", t)
end
local function left(sec)
  sec = math.max(0, math.floor(sec))
  local d, h = math.floor(sec / 86400), math.floor((sec % 86400) / 3600)
  if d > 0 then return d .. "d " .. h .. "h" end
  return h .. "h " .. math.floor((sec % 3600) / 60) .. "m"
end
local function itemText(id, q)
  local ok, name = pcall(C_Item.GetItemInfo, id)
  if not ok or not name then
    if C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    name = "item " .. id
  end
  return "|cff" .. (ns.QUALITY_HEX[q or 3] or "FFFFFF") .. "[" .. name .. "]|r"
end

-- a panel with a title and lines: each line left text plus up to three right-hand columns
local function makePanel(parent, title)
  local p = UI.Panel(parent, C.card or C.panel, C.line)
  p.title = UI.Text(p, 10, "bold", C.muted)
  p.title:SetPoint("TOPLEFT", 12, -10)
  p.title:SetText(title)
  p.right = UI.Text(p, 10, nil, C.dim)
  p.right:SetPoint("TOPRIGHT", -12, -10)
  p.lines = {}
  return p
end
local function line(p, i)
  local l = p.lines[i]
  if l then return l end
  l = CreateFrame("Frame", nil, p)
  l:SetHeight(LINE)
  l.a = UI.Text(l, 12, nil, C.text)
  l.a:SetPoint("LEFT", 0, 0)
  l.a:SetWordWrap(false)
  l.c = {}
  for k = 1, 4 do
    l.c[k] = UI.Text(l, 12, nil, C.text2)
    l.c[k]:SetJustifyH(k == 1 and "RIGHT" or "CENTER")
  end
  l:EnableMouse(true)
  l:SetScript("OnEnter", function(self)
    if not self.tip then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if self.tip.item then GameTooltip:SetItemByID(self.tip.item)
    else for _, t in ipairs(self.tip) do GameTooltip:AddLine(t, 0.85, 0.87, 0.9, true) end end
    GameTooltip:Show()
  end)
  l:SetScript("OnLeave", function() GameTooltip:Hide() end)
  p.lines[i] = l
  return l
end
-- cols: { {text, width}, … } from the right; first col right-aligned, the rest centred
local function fill(p, rows, top, colsW)
  local w = p:GetWidth() - 24
  for i, r in ipairs(rows) do
    local l = line(p, i)
    l:ClearAllPoints()
    l:SetPoint("TOPLEFT", 12, -(top or 30) - (i - 1) * LINE)
    l:SetWidth(w)
    l.a:SetText(r[1] or "")
    local x, used = 0, 0
    for k = 1, 4 do
      local col = l.c[k]
      local cw = colsW and colsW[k]
      if cw and r[k + 1] then
        col:ClearAllPoints()
        col:SetPoint("RIGHT", l, "RIGHT", -x, 0)
        col:SetWidth(cw)
        col:SetText(r[k + 1])
        col:Show()
        x = x + cw
        used = used + cw
      else
        col:Hide()
      end
    end
    l.a:SetWidth(math.max(40, w - used - 6))
    l.tip = r.tip
    l:Show()
  end
  for i = #rows + 1, #p.lines do p.lines[i]:Hide() end
  return (top or 30) + #rows * LINE
end

ns:RegisterTab("raids", "Raids", "Crown", function(tab)
  local view = 1
  local seg = UI.Seg(tab, { "This week", "Raid nights", "Records", "Loot" }, function() return view end, function(i) view = i tab:Refresh() end)
  seg:SetPoint("TOPLEFT", PAD, -12)
  tab.seg = seg
  local note = UI.Text(tab, 11, nil, C.dim)
  note:SetPoint("RIGHT", tab, "TOPRIGHT", -PAD, -26)

  local scroll = CreateFrame("ScrollFrame", nil, tab)
  local content = CreateFrame("Frame", nil, scroll)
  content:SetSize(700, 400)
  scroll:SetScrollChild(content)
  scroll:EnableMouseWheel(true)
  scroll:SetScript("OnMouseWheel", function(self, delta)
    local maxScroll = math.max(0, content:GetHeight() - self:GetHeight())
    self:SetVerticalScroll(math.min(maxScroll, math.max(0, self:GetVerticalScroll() - delta * 50)))
  end)
  scroll:SetPoint("TOPLEFT", PAD, -50)
  scroll:SetPoint("BOTTOMRIGHT", -PAD, 10)

  local P = {
    locks = makePanel(content, "LOCKOUTS"), nights = makePanel(content, "RAID NIGHTS THIS WEEK"),
    loot = makePanel(content, "LOOT THIS WEEK"), recs = makePanel(content, "RECORDS"),
    full = makePanel(content, ""),
  }
  tab.P = P
  -- the lockout grid's raid names, over the columns
  local heads = {}

  local function nightRows(nights, max)
    local rows = {}
    for _, n in ipairs(nights) do
      if max and #rows >= max * 3 then break end
      local wipes = n.wipes > 0 and (" · " .. ns.Plural(n.wipes, "wipe")) or ""
      rows[#rows + 1] = { ns.Colorize(n.name, C.text) .. dim("  " .. n.n .. " / " .. (n.tot or "?") .. " bosses" .. wipes), dim(when(n.t1)) }
      rows[#rows + 1] = { "   " .. whoList(n.who) .. ((n.t1 > n.t0) and dim(" · " .. ns.Duration(n.t1 - n.t0) .. " first to last kill") or "") }
      local best = n.loot[1]
      rows[#rows + 1] = best and { "   " .. dim("best drop ") .. itemText(best.id, best.q) .. dim(" · ") .. who(best.pid), tip = { item = best.id } }
        or { "   " .. dim("no drops seen") }
    end
    return rows
  end

  function tab:Refresh()
    if not R then return end
    seg:Refresh()
    local W = math.max(600, (tab:GetWidth() or 800) - 2 * PAD - 6)
    content:SetWidth(W)
    for _, p in pairs(P) do p:Hide() end
    for _, h in ipairs(heads) do h:Hide() end
    local raids = R.List()
    local week = R.WeekStart()
    note:SetText(dim("week since " .. date("%a %d.%m %H:%M", week)))
    local y = 0
    if view == 1 then
      local lw = math.floor(W * 0.56)
      local rw = W - lw - 12
      -- lockouts
      local p = P.locks
      p:SetWidth(lw)
      p:ClearAllPoints()
      p:SetPoint("TOPLEFT", 0, 0)
      p.right:SetText("shared by each Chillan")
      local colW = math.floor(math.min(90, (lw - 150) / math.max(1, #raids)))
      local cols = {}
      for i = 1, math.min(4, #raids) do cols[i] = colW end
      for i = 1, math.min(4, #raids) do
        local h = heads[i] or UI.Text(p, 10, "bold", C.dim)
        heads[i] = h
        h:SetParent(p)
        h:ClearAllPoints()
        h:SetPoint("TOPRIGHT", p, "TOPRIGHT", -12 - (math.min(4, #raids) - i) * colW, -30)
        h:SetWidth(colW)
        h:SetJustifyH("CENTER")
        h:SetText(short(raids[i].name):upper())
        h:Show()
      end
      local rows = {}
      local now = ns.Now()
      for _, row in ipairs(R.Board()) do
        local p2 = ns:GetPerson(row.pid)
        local name = p2 and ns:ShortWho(p2, row.char) or row.char
        local r = { name .. dim("  " .. ns.ShortName(row.char)) }
        local tip = { ns.ShortName(row.char) }
        -- the columns are filled right to left: the last raid is column 1
        for i = math.min(4, #raids), 1, -1 do
          local l = R.Of(row, raids[i].name)
          if l then
            local full = l.tot > 0 and l.k >= l.tot
            r[#r + 1] = ns.Colorize(l.k .. "/" .. l.tot, full and C.green or C.amber)
            tip[#tip + 1] = raids[i].name .. ": " .. l.k .. " of " .. l.tot .. " down, resets in " .. left(l.at - now)
          else
            r[#r + 1] = dim("free")
          end
        end
        r.tip = tip
        rows[#rows + 1] = r
      end
      if #rows == 0 then rows[1] = { dim("Nobody's saved to a raid this week (or their Chillan hasn't said yet).") } end
      -- the reset times, from anyone's lockout
      local resets = { dim("Resets") }
      for i = math.min(4, #raids), 1, -1 do
        local at
        for _, row in ipairs(R.Board()) do local l = R.Of(row, raids[i].name) if l and (not at or l.at < at) then at = l.at end end
        resets[#resets + 1] = at and dim(left(at - now)) or dim("–")
      end
      rows[#rows + 1] = resets
      local h1 = fill(p, rows, 50, cols)
      p:SetHeight(h1 + 10)
      p:Show()
      -- raid nights this week
      local nights = R.Nights(week)
      local n = P.nights
      n.title:SetText("RAID NIGHTS THIS WEEK")
      n:SetWidth(rw)
      n:ClearAllPoints()
      n:SetPoint("TOPLEFT", lw + 12, 0)
      n.right:SetText(#nights > 0 and (#nights .. (#nights == 1 and " night" or " nights")) or "")
      local nrows = nightRows(nights, 4)
      if #nrows == 0 then nrows[1] = { dim("No raid kills this week yet.") } end
      local h2 = fill(n, nrows, 30, { 90 })
      n:SetHeight(h2 + 10)
      n:Show()
      local y1 = math.max(h1, h2) + 22
      -- loot this week
      local lp = P.loot
      lp.title:SetText("LOOT THIS WEEK")
      lp:SetWidth(lw)
      lp:ClearAllPoints()
      lp:SetPoint("TOPLEFT", 0, -y1)
      local lrows = {}
      for _, nt in ipairs(nights) do
        for _, l in ipairs(nt.loot) do lrows[#lrows + 1] = { itemText(l.id, l.q), who(l.pid), dim(short(nt.name)), tip = { item = l.id }, t = l.t, q = l.q } end
      end
      table.sort(lrows, function(a, b) if a.q ~= b.q then return a.q > b.q end return a.t > b.t end)
      while #lrows > 8 do table.remove(lrows) end
      if #lrows == 0 then lrows[1] = { dim("No blue or epic drops from raids this week.") } end
      local h3 = fill(lp, lrows, 30, { 70, 90 })
      lp:SetHeight(h3 + 10)
      lp:Show()
      -- records of the raid the gang did last
      local rp = P.recs
      local key = nights[1] and nights[1].key or (raids[1] and raids[1].key)
      local d = key and ns.DJ.byKey[key]
      rp.title:SetText("RECORDS · " .. (d and short(d.name):upper() or ""))
      rp:SetWidth(rw)
      rp:ClearAllPoints()
      rp:SetPoint("TOPLEFT", lw + 12, -y1)
      local rrows = {}
      for _, b in ipairs(key and R.Records(key) or {}) do
        if b.best then rrows[#rrows + 1] = { b.name, who(b.best.pid), ns.Colorize(mmss(b.best.s), C.green) } end
        if #rrows >= 8 then break end
      end
      if #rrows == 0 then rrows[1] = { dim("No timed kills yet.") } end
      local h4 = fill(rp, rrows, 30, { 50, 80 })
      rp:SetHeight(h4 + 10)
      rp:Show()
      y = y1 + math.max(h3, h4) + 12
    else
      local p = P.full
      p:SetWidth(W)
      p:ClearAllPoints()
      p:SetPoint("TOPLEFT", 0, 0)
      local rows, cols = {}, nil
      if view == 2 then
        p.title:SetText("EVERY RAID NIGHT")
        local nights = R.Nights(0)
        p.right:SetText(#nights .. (#nights == 1 and " night" or " nights"))
        rows = nightRows(nights)
        cols = { 110 }
        if #rows == 0 then rows[1] = { dim("No raid kills seen yet.") } end
      elseif view == 3 then
        p.title:SetText("RECORDS · THE GANG'S FASTEST KILL OF EVERY BOSS")
        p.right:SetText("")
        cols = { 60, 110, 60 }
        for _, d in ipairs(raids) do
          rows[#rows + 1] = { ns.Colorize(d.name, C.amber), dim("kills"), dim("by"), dim("best") }
          for _, b in ipairs(R.Records(d.key)) do
            rows[#rows + 1] = { "   " .. b.name, dim(tostring(b.n)), b.best and who(b.best.pid) or dim("–"), b.best and ns.Colorize(mmss(b.best.s), C.green) or dim("–") }
          end
        end
        -- (the order: count, who, best from the right)
        for _, r in ipairs(rows) do r[2], r[4] = r[4], r[2] end
      else
        p.title:SetText("LOOT FROM RAIDS")
        local list = {}
        for _, nt in ipairs(R.Nights(0)) do
          for _, l in ipairs(nt.loot) do list[#list + 1] = { l = l, raid = nt.name } end
        end
        table.sort(list, function(a, b) return a.l.t > b.l.t end)
        p.right:SetText(#list .. " drops")
        cols = { 90, 80, 100 }
        for _, x in ipairs(list) do
          rows[#rows + 1] = { itemText(x.l.id, x.l.q), dim(when(x.l.t)), dim(short(x.raid)), who(x.l.pid), tip = { item = x.l.id } }
        end
        if #rows == 0 then rows[1] = { dim("No blue or epic drops from raids seen yet.") } end
      end
      local h = fill(p, rows, 30, cols)
      p:SetHeight(h + 10)
      p:Show()
      y = h + 20
    end
    content:SetHeight(math.max(y, 100))
  end

  tab:SetScript("OnShow", function() if R then R.Ask() end tab:Refresh() end)
  tab:SetScript("OnSizeChanged", function() if tab:IsVisible() then tab:Refresh() end end)
  local soon = false
  local function later()
    if soon or not tab:IsVisible() then return end
    soon = true
    C_Timer.After(1, function() soon = false if tab:IsVisible() then tab:Refresh() end end)
  end
  ns:Listen("FEEDEVENT", later)
  ns:Listen("RAIDLOCKS", later)
end)
