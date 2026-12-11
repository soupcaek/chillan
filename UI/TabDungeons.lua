-- Chillan? – (1.4.90) the Dungeons tab: every dungeon from level 50 up and Forever's own as picture
-- tiles, sorted like the game's journal (what fits your level on top, then what's coming, the raids,
-- and the ones you've outlevelled at the bottom). Click one for its page: the gang's numbers, the
-- bosses with the gang's fastest kill of each, the leaderboard, every gang run and the loot.
local ADDON, ns = ...
local UI, C, hex = ns.UI, ns.C, ns.hex

local MASK = ns.TEX .. "PortraitMask"
local RING = ns.TEX .. "PortraitRing"
local PAD, GAP = 16, 10
local TILE_W, TILE_H = 250, 120
local PURPLE, GOLD = "A78BFA", "E0B04F"
-- the game's pictures: the Encounter Journal paintings show their picture in this part of the file;
-- the loading screens are 2992 x 1684, cut around 45 % down
local PAINT = { l = 10 / 256, r = 164 / 256, t = 10 / 128, b = 86 / 128 }
local SCREEN_W, SCREEN_H, SCREEN_MID = 2992, 1684, 0.45

local function mmss(s)
  s = math.floor(tonumber(s) or 0)
  if s >= 3600 then return string.format("%d:%02d:%02d", s / 3600, (s % 3600) / 60, s % 60) end
  return string.format("%d:%02d", s / 60, s % 60)
end
local function who(pid)
  local p = pid and ns:GetPerson(pid)
  return p and ns:ShortWho(p) or ns.Colorize("?", C.dim)
end
local function levelText(d)
  if d.raid then return ns.Colorize(d.raid .. " players", C.text2) end
  local range = d.lo == d.hi and tostring(d.lo) or (d.lo .. "–" .. d.hi)
  local mine = ns.S(UnitLevel, "player") or 60
  local lvl = mine < d.lo and d.lo or mine > d.hi and d.hi or mine
  local col = GetQuestDifficultyColor and GetQuestDifficultyColor(lvl)
  if col and col.r then return string.format("|cff%02x%02x%02x%s|r", col.r * 255, col.g * 255, col.b * 255, range) end
  return range
end
local function when(t)
  local today = date("%Y%m%d")
  if date("%Y%m%d", t) == today then return "Today " .. date("%H:%M", t) end
  if date("%Y%m%d", t + 86400) == today then return "Yesterday" end
  return date("%a %d %b", t)
end

-- the game's picture for a dungeon on a texture w x h (cut to fit, never stretched)
local function setArt(tex, d, w, h)
  local aspect = (h and h > 0) and (w / h) or 2
  if d.art then
    tex:SetTexture(d.art)
    local pw, ph = PAINT.r - PAINT.l, PAINT.b - PAINT.t
    local pa = (pw * 256) / (ph * 128)
    if aspect >= pa then
      local keep = ph * pa / aspect
      local mid = (PAINT.t + PAINT.b) / 2
      tex:SetTexCoord(PAINT.l, PAINT.r, mid - keep / 2, mid + keep / 2)
    else
      local keep = pw * aspect / pa
      local mid = (PAINT.l + PAINT.r) / 2
      tex:SetTexCoord(mid - keep / 2, mid + keep / 2, PAINT.t, PAINT.b)
    end
    tex:SetVertexColor(1, 1, 1)
    return true
  elseif d.screen then
    tex:SetTexture(d.screen)
    local half = math.min(0.5, (1 / aspect) * (SCREEN_W / SCREEN_H) / 2)
    local mid = math.max(half, math.min(1 - half, SCREEN_MID))
    tex:SetTexCoord(0, 1, mid - half, mid + half)
    tex:SetVertexColor(1, 1, 1)
    return true
  end
  tex:SetColorTexture(hex("2A2838"))
  tex:SetTexCoord(0, 1, 0, 1)
  return false
end

-- a 1 px frame around f
local function frameLines(f, col)
  f.lines = f.lines or {}
  local spec = { { "TOPLEFT", "TOPRIGHT", nil, 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 1 }, { "TOPLEFT", "BOTTOMLEFT", 1, nil }, { "TOPRIGHT", "BOTTOMRIGHT", 1, nil } }
  for i, s in ipairs(spec) do
    local l = f.lines[i] or f:CreateTexture(nil, "OVERLAY", nil, 2)
    f.lines[i] = l
    l:ClearAllPoints()
    l:SetPoint(s[1]) l:SetPoint(s[2])
    if s[3] then l:SetWidth(s[3]) else l:SetHeight(s[4]) end
    l:SetColorTexture(hex(col))
  end
end
local function setLines(f, col) for _, l in ipairs(f.lines or {}) do l:SetColorTexture(hex(col)) end end

local function pill(parent, text, fill, fg)
  local p = CreateFrame("Frame", nil, parent)
  p.bg = p:CreateTexture(nil, "ARTWORK")
  p.bg:SetAllPoints()
  p.bg:SetColorTexture(hex(fill))
  p.t = UI.Text(p, 10, "bold", fg)
  p.t:SetPoint("CENTER", 0, 0)
  p.t:SetText(text)
  p:SetSize(math.ceil(p.t:GetStringWidth()) + 12, 16)
  return p
end

-- a round boss portrait (the game's face, or initials)
local function portrait(parent, size, rare)
  local p = CreateFrame("Frame", nil, parent)
  p:SetSize(size, size)
  p.base = p:CreateTexture(nil, "BACKGROUND", nil, 1)
  p.base:SetPoint("TOPLEFT", 1, -1) p.base:SetPoint("BOTTOMRIGHT", -1, 1)
  p.base:SetTexture(MASK)
  p.base:SetVertexColor(hex("2A2838"))
  p.face = p:CreateTexture(nil, "ARTWORK")
  p.face:SetPoint("TOPLEFT", 2, -2) p.face:SetPoint("BOTTOMRIGHT", -2, 2)
  if p.face.SetMask then pcall(p.face.SetMask, p.face, MASK) end
  p.ring = p:CreateTexture(nil, "OVERLAY", nil, 1)
  p.ring:SetAllPoints()
  p.ring:SetTexture(RING)
  p.ini = UI.Text(p, math.max(9, math.floor(size / 3)), "bold", C.text)
  p.ini:SetPoint("CENTER")
  function p:Set(name, isRare)
    self.ring:SetVertexColor(hex(isRare and PURPLE or "6A6788"))
    local ok = ns.BossPortraits and ns.BossPortraits.Set(self.face, name)
    self.face:SetShown(ok and true or false)
    self.ini:SetShown(not ok)
    self.ini:SetText(ns.BossPortraits and ns.BossPortraits.Initials(name) or "?")
    self.ini:SetTextColor(hex(isRare and PURPLE or C.text))
  end
  return p
end

-- a simple pool of frames per kind
local function pool(make)
  local P = { list = {}, n = 0 }
  function P:Reset() for _, f in ipairs(self.list) do f:Hide() end self.n = 0 end
  function P:Get(...)
    self.n = self.n + 1
    local f = self.list[self.n]
    if not f then f = make(...) self.list[self.n] = f end
    f:Show()
    return f
  end
  return P
end

local function scroller(tab)
  local scroll = CreateFrame("ScrollFrame", nil, tab)
  local content = CreateFrame("Frame", nil, scroll)
  content:SetSize(700, 400)
  scroll:SetScrollChild(content)
  scroll:EnableMouseWheel(true)
  scroll:SetScript("OnMouseWheel", function(self, delta)
    local maxScroll = math.max(0, content:GetHeight() - self:GetHeight())
    self:SetVerticalScroll(math.min(maxScroll, math.max(0, self:GetVerticalScroll() - delta * 50)))
  end)
  return scroll, content
end

ns:RegisterTab("dungeons", "Dungeons", "Map", function(tab)
  local DJ = ns.DJ
  local view = { key = nil, autoFor = nil }

  ---------------------------------------------------------------------------
  -- the picker
  ---------------------------------------------------------------------------
  local pick = CreateFrame("Frame", nil, tab)
  pick:SetAllPoints()
  local search = UI.EditBox(pick, 240, 28, "Search dungeons or bosses …", function(self) self:ClearFocus() end)
  search:SetPoint("TOPLEFT", PAD, -12)
  local note = UI.Text(pick, 11, nil, C.dim)
  note:SetPoint("RIGHT", pick, "TOPRIGHT", -PAD, -26)
  local pScroll, pContent = scroller(pick)
  pScroll:SetPoint("TOPLEFT", PAD, -50)
  pScroll:SetPoint("BOTTOMRIGHT", -PAD, 10)

  local heads = pool(function()
    local h = UI.Text(pContent, 11, "bold", C.muted)
    h:SetJustifyH("LEFT")
    return h
  end)
  local tiles = pool(function()
    local t = CreateFrame("Button", nil, pContent)
    t.art = t:CreateTexture(nil, "BACKGROUND")
    t.art:SetAllPoints()
    t.shade = t:CreateTexture(nil, "BORDER")
    t.shade:SetPoint("BOTTOMLEFT") t.shade:SetPoint("BOTTOMRIGHT")
    t.shade:SetColorTexture(1, 1, 1, 1)
    if t.shade.SetGradient and CreateColor then
      t.shade:SetGradient("VERTICAL", CreateColor(0.04, 0.035, 0.055, 0.95), CreateColor(0.04, 0.035, 0.055, 0))
    else
      t.shade:SetColorTexture(0.04, 0.035, 0.055, 0.7)
    end
    t.name = UI.Text(t, 14, "bold", "FFFFFF")
    t.name:SetPoint("BOTTOMLEFT", 10, 24)
    t.name:SetPoint("RIGHT", -10, 0)
    t.name:SetJustifyH("LEFT")
    t.name:SetWordWrap(false)
    t.sub = UI.Text(t, 11, nil, C.muted)
    t.sub:SetPoint("BOTTOMLEFT", 10, 8)
    -- (dev2) the gang's numbers in a dark chip top right, the tags top left: nothing shares a line
    t.chip = CreateFrame("Frame", nil, t)
    t.chip:SetPoint("TOPRIGHT", -8, -8)
    t.chip:SetHeight(18)
    t.chip.bg = t.chip:CreateTexture(nil, "ARTWORK")
    t.chip.bg:SetAllPoints()
    t.chip.bg:SetColorTexture(0.05, 0.045, 0.07, 0.82)
    t.stats = UI.Text(t.chip, 11, nil, C.muted)
    t.stats:SetPoint("CENTER", 0, 0)
    t.stats:SetWordWrap(false)
    t.here = pill(t, "You are here", C.accent, "141319")
    t.here:SetPoint("TOPLEFT", 8, -8)
    t.new = pill(t, "Forever", "1E4F6E", "BDEBFF")
    frameLines(t, "3A3850")
    t:SetScript("OnEnter", function(self) setLines(self, C.accent) end)
    t:SetScript("OnLeave", function(self) setLines(self, self.isHere and C.accent or "3A3850") end)
    t:SetScript("OnClick", function(self) tab:Open(self.d.key) end)
    return t
  end)

  -- a dungeon matches the search by its name, zone or one of its bosses
  local function matches(d, q)
    if q == "" then return true end
    if d.name:lower():find(q, 1, true) or (d.zone or ""):lower():find(q, 1, true) then return true end
    for _, b in ipairs(DJ:Bosses(d.key)) do if b.name:lower():find(q, 1, true) then return true end end
    return false
  end

  function tab:RefreshPicker()
    heads:Reset() tiles:Reset()
    local W = math.max(500, math.floor(pScroll:GetWidth() + 0.5))
    pContent:SetWidth(W)
    -- (1.4.91) the tiles keep their size; a wider window fits more of them in a row
    local tw, th = TILE_W, TILE_H
    local cols = math.max(1, math.floor((W + GAP) / (tw + GAP)))
    local q = (search:GetText() or ""):lower()
    local here = DJ.Here()
    local level = ns.S(UnitLevel, "player") or 60
    note:SetText("sorted for level " .. level)
    local y = 0
    -- (1.6.0) your farming: the best spots by gold per hour, and the last days
    local F = ns.Farm
    local zones = (F and q == "") and F.ByZone() or {}
    if #zones > 0 then
      local h = heads:Get()
      h:ClearAllPoints()
      h:SetPoint("TOPLEFT", 0, -y)
      h:SetText("YOUR FARMING" .. ns.Colorize("  " .. #zones, C.dim))
      y = y + 20
      local G = F.GoldShort
      for i = 1, math.min(6, #zones) do
        local z = zones[i]
        local l = heads:Get()
        l:ClearAllPoints()
        l:SetPoint("TOPLEFT", 0, -y)
        l:SetText(ns.Colorize(z.zone, C.text) .. ns.Colorize("   " .. ns.Plural(z.n, "session") .. " · " .. ns.Duration(z.secs)
          .. " · " .. G(z.gold) .. " · ", C.muted) .. ns.Colorize(G(z.gph) .. "/h", C.green)
          .. ns.Colorize(" avg · best " .. G(z.bestGph) .. "/h", C.muted))
        y = y + 18
      end
      local days = {}
      for back = 0, 6 do
        local key = date("%Y-%m-%d", time() - back * 86400)
        local g = F.Day(key)
        if g > 0 then days[#days + 1] = date("%a", time() - back * 86400) .. " " .. G(g) end
      end
      if #days > 0 then
        local l = heads:Get()
        l:ClearAllPoints()
        l:SetPoint("TOPLEFT", 0, -y)
        l:SetText(ns.Colorize("Last 7 days   ", C.muted) .. ns.Colorize(table.concat(days, "  ·  "), C.text))
        y = y + 18
      end
      y = y + 12
    end
    for _, g in ipairs(DJ.Grouped(level, nil, function(d) return matches(d, q) end)) do
      local h = heads:Get()
      h:ClearAllPoints()
      h:SetPoint("TOPLEFT", 0, -y)
      h:SetText(g.title:upper() .. ns.Colorize("  " .. #g.list, C.dim))
      y = y + 20
      for i, d in ipairs(g.list) do
        local t = tiles:Get()
        local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
        t:ClearAllPoints()
        t:SetSize(tw, th)
        t:SetPoint("TOPLEFT", col * (tw + GAP), -(y + row * (th + GAP)))
        t.d = d
        setArt(t.art, d, tw, th)
        t.shade:SetHeight(math.floor(th * 0.75))
        t.name:SetText(d.name)
        local bosses = 0
        for _, b in ipairs(DJ:Bosses(d.key)) do if not b.rare then bosses = bosses + 1 end end
        t.sub:SetText(levelText(d) .. (bosses > 0 and ("  ·  " .. bosses .. " bosses") or ""))
        local n, fast = DJ:Summary(d.key)
        if n > 0 then
          t.stats:SetText(ns.Colorize(n .. (n == 1 and " run" or " runs"), C.text) .. (fast and ("  ·  best " .. ns.Colorize(mmss(fast), GOLD)) or ""))
        else
          t.stats:SetText(ns.Colorize("Nobody yet", C.dim))
        end
        t.chip:SetWidth(math.ceil(t.stats:GetStringWidth()) + 14)
        t.isHere = here == d.key
        t.here:SetShown(t.isHere)
        t.new:SetShown(d.new and true or false)
        t.new:ClearAllPoints()
        if t.isHere then t.new:SetPoint("TOPLEFT", t.here, "BOTTOMLEFT", 0, -4) else t.new:SetPoint("TOPLEFT", 8, -8) end
        setLines(t, t.isHere and C.accent or "3A3850")
      end
      y = y + math.ceil(#g.list / cols) * (th + GAP) + 10
    end
    if y == 0 then
      local h = heads:Get()
      h:ClearAllPoints()
      h:SetPoint("TOPLEFT", 0, 0)
      h:SetText(ns.Colorize("No dungeon or boss by that name.", C.dim))
      y = 20
    end
    pContent:SetHeight(y)
  end
  search.edit:HookScript("OnTextChanged", function() if pick:IsShown() then tab:RefreshPicker() end end)

  ---------------------------------------------------------------------------
  -- a dungeon's page
  ---------------------------------------------------------------------------
  local page = CreateFrame("Frame", nil, tab)
  page:SetAllPoints()
  page:Hide()
  local back = UI.Button(page, 120, 26, "‹ All dungeons", "ghost", function()
    view.key = nil
    tab:Refresh()
  end)
  back:SetPoint("TOPLEFT", PAD, -12)
  local since = UI.Text(page, 11, nil, C.dim)
  since:SetPoint("RIGHT", page, "TOPRIGHT", -PAD, -25)

  local banner = CreateFrame("Frame", nil, page)
  banner:SetPoint("TOPLEFT", PAD, -46)
  banner:SetPoint("TOPRIGHT", -PAD, -46)
  banner:SetHeight(112)
  banner.art = banner:CreateTexture(nil, "BACKGROUND")
  banner.art:SetAllPoints()
  banner.shade = banner:CreateTexture(nil, "BORDER")
  banner.shade:SetAllPoints()
  banner.shade:SetColorTexture(1, 1, 1, 1)
  if banner.shade.SetGradient and CreateColor then
    banner.shade:SetGradient("VERTICAL", CreateColor(0.04, 0.035, 0.055, 0.95), CreateColor(0.04, 0.035, 0.055, 0.25))
  else
    banner.shade:SetColorTexture(0.04, 0.035, 0.055, 0.6)
  end
  frameLines(banner, "3A3850")
  banner.name = UI.Text(banner, 20, "bold", "FFFFFF")
  banner.name:SetPoint("BOTTOMLEFT", 14, 30)
  banner.sub = UI.Text(banner, 11, nil, C.text2)
  banner.sub:SetPoint("BOTTOMLEFT", 14, 12)
  banner.new = pill(banner, "Forever", "1E4F6E", "BDEBFF")
  banner.new:SetPoint("TOPLEFT", 12, -10)
  banner.stats = {}
  for i = 1, 4 do
    local s = CreateFrame("Frame", nil, banner)
    s:SetSize(96, 40)
    s.v = UI.Text(s, 18, "bold", C.text)
    s.v:SetPoint("TOPLEFT", 0, 0)
    s.l = UI.Text(s, 10, nil, C.text2)
    s.l:SetPoint("TOPLEFT", s.v, "BOTTOMLEFT", 0, -3)
    s.l:SetWordWrap(false)
    banner.stats[i] = s
  end

  local gScroll, gContent = scroller(page)
  gScroll:SetPoint("TOPLEFT", PAD, -46 - 112 - 12)
  gScroll:SetPoint("BOTTOMRIGHT", -PAD, 10)

  local secBoss = UI.Section(gContent, "Bosses · gang records")
  local secRuns = UI.Section(gContent, "Run history")
  local secStats = UI.Section(gContent, "Dungeon stats")
  local secBoard = UI.Section(gContent, "Leaderboard")
  local statRows = pool(function()
    local r = CreateFrame("Frame", nil, secStats.body)
    r:SetHeight(20)
    r:EnableMouse(true)
    r.k = UI.Text(r, 12, nil, C.muted)
    r.k:SetPoint("LEFT", 0, 0)
    r.v = UI.Text(r, 12, "semi", C.text)
    r.v:SetPoint("RIGHT", 0, 0)
    r.v:SetJustifyH("RIGHT")
    r:SetScript("OnEnter", function(self)
      if not self.tip then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine(self.tip, 1, 1, 1, true)
      GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return r
  end)
  local secLoot = UI.Section(gContent, "Loot the gang got")

  -- boss rows
  local bossRows = pool(function()
    local r = CreateFrame("Frame", nil, secBoss.body)
    r:SetHeight(34)
    r.line = r:CreateTexture(nil, "BACKGROUND")
    r.line:SetPoint("TOPLEFT") r.line:SetPoint("TOPRIGHT") r.line:SetHeight(1)
    r.line:SetColorTexture(hex("26243A"))
    r.port = portrait(r, 28)
    r.port:SetPoint("LEFT", 0, 0)
    r.name = UI.Text(r, 12, "semi", C.text)
    r.name:SetPoint("LEFT", r.port, "RIGHT", 8, 0)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    r.n = UI.Text(r, 11, nil, C.muted)
    r.n:SetPoint("RIGHT", 0, 0)
    r.n:SetJustifyH("RIGHT")
    r.n:SetWidth(56)
    r.mine = UI.Text(r, 11, nil, C.muted)
    r.mine:SetPoint("RIGHT", r.n, "LEFT", -6, 0)
    r.mine:SetJustifyH("LEFT")
    r.mine:SetWidth(70)
    r.best = UI.Text(r, 11, nil, C.muted)
    r.best:SetPoint("RIGHT", r.mine, "LEFT", -6, 0)
    r.best:SetJustifyH("LEFT")
    r.best:SetWidth(132)
    r.best:SetWordWrap(false)
    r.name:SetPoint("RIGHT", r.best, "LEFT", -6, 0)
    return r
  end)
  local bossLabels = pool(function()
    local t = UI.Text(secBoss.body, 10, "bold", C.muted)
    t:SetJustifyH("LEFT")
    return t
  end)

  -- run rows (a header row and the runs)
  local RUN_COLS = { { "WHEN", 88 }, { "WHO", 0 }, { "TIME", 62 }, { "BOSSES", 70 }, { "DEATHS", 60 }, { "LOOT", 62 } }
  local function runRow(parent)
    local r = CreateFrame("Frame", nil, parent)
    r:SetHeight(24)
    r.line = r:CreateTexture(nil, "BACKGROUND")
    r.line:SetPoint("TOPLEFT") r.line:SetPoint("TOPRIGHT") r.line:SetHeight(1)
    r.line:SetColorTexture(hex("26243A"))
    r.cells = {}
    local right = nil
    -- right to left for the fixed columns, then WHEN on the left and WHO in between
    for i = #RUN_COLS, 3, -1 do
      local c = UI.Text(r, 12, nil, C.text)
      c:SetWidth(RUN_COLS[i][2])
      c:SetJustifyH("LEFT")
      c:SetWordWrap(false)
      if right then c:SetPoint("RIGHT", right, "LEFT", 0, 0) else c:SetPoint("RIGHT", 0, 0) end
      right = c
      r.cells[i] = c
    end
    r.cells[1] = UI.Text(r, 12, nil, C.muted)
    r.cells[1]:SetPoint("LEFT", 0, 0)
    r.cells[1]:SetWidth(RUN_COLS[1][2])
    r.cells[1]:SetJustifyH("LEFT")
    r.cells[1]:SetWordWrap(false)
    r.cells[2] = UI.Text(r, 12, nil, C.text)
    r.cells[2]:SetPoint("LEFT", r.cells[1], "RIGHT", 0, 0)
    r.cells[2]:SetPoint("RIGHT", right, "LEFT", -8, 0)
    r.cells[2]:SetJustifyH("LEFT")
    r.cells[2]:SetWordWrap(false)
    return r
  end
  local runHead = runRow(secRuns.body)
  for i, c in ipairs(RUN_COLS) do
    runHead.cells[i]:SetText(c[1])
    runHead.cells[i]:SetTextColor(hex(C.muted))
  end
  runHead.line:Hide()
  local runRows = pool(function() return runRow(secRuns.body) end)
  local runsFoot = UI.Text(secRuns.body, 10, nil, C.dim)
  runsFoot:SetJustifyH("LEFT")

  -- leaderboard rows
  local boardLabels = pool(function()
    local t = UI.Text(secBoard.body, 10, "bold", C.muted)
    t:SetJustifyH("LEFT")
    return t
  end)
  local boardRows = pool(function()
    local r = CreateFrame("Frame", nil, secBoard.body)
    r:SetHeight(20)
    r.rank = UI.Text(r, 12, "bold", C.muted)
    r.rank:SetPoint("LEFT", 0, 0)
    r.rank:SetWidth(16)
    r.rank:SetJustifyH("LEFT")
    r.name = UI.Text(r, 12, "semi", C.text)
    r.name:SetPoint("LEFT", r.rank, "RIGHT", 2, 0)
    r.name:SetWordWrap(false)
    r.sub = UI.Text(r, 10, nil, C.dim)
    r.sub:SetPoint("RIGHT", 0, 0)
    r.sub:SetWidth(54)
    r.sub:SetJustifyH("RIGHT")
    r.val = UI.Text(r, 12, "semi", C.text)
    r.val:SetPoint("RIGHT", r.sub, "LEFT", -4, 0)
    r.name:SetPoint("RIGHT", r.val, "LEFT", -6, 0)
    r.name:SetJustifyH("LEFT")
    return r
  end)
  local boardLines = pool(function()
    local l = secBoard.body:CreateTexture(nil, "ARTWORK")
    l:SetHeight(1)
    l:SetColorTexture(hex("26243A"))
    return l
  end)

  -- loot rows
  local lootRows = pool(function()
    local r = CreateFrame("Frame", nil, secLoot.body)
    r:SetHeight(24)
    r:EnableMouse(true)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(20, 20)
    r.icon:SetPoint("LEFT", 0, 0)
    r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    r.edge = CreateFrame("Frame", nil, r)
    r.edge:SetPoint("TOPLEFT", r.icon, -1, 1) r.edge:SetPoint("BOTTOMRIGHT", r.icon, 1, -1)
    frameLines(r.edge, "3A3850")
    r.ago = UI.Text(r, 10, nil, C.dim)
    r.ago:SetPoint("RIGHT", 0, 0)
    r.ago:SetWidth(64)
    r.ago:SetJustifyH("RIGHT")
    r.who = UI.Text(r, 12, "semi", C.text)
    r.who:SetPoint("RIGHT", r.ago, "LEFT", -4, 0)
    r.item = UI.Text(r, 12, nil, C.text)
    r.item:SetPoint("LEFT", r.icon, "RIGHT", 8, 0)
    r.item:SetPoint("RIGHT", r.who, "LEFT", -6, 0)
    r.item:SetJustifyH("LEFT")
    r.item:SetWordWrap(false)
    r:SetScript("OnEnter", function(self)
      if not self.id then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      pcall(GameTooltip.SetItemByID, GameTooltip, self.id)
      GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return r
  end)
  local lootFoot = UI.Text(secLoot.body, 10, nil, C.dim)
  lootFoot:SetJustifyH("LEFT")
  lootFoot:SetWordWrap(true)

  local waitingItems = false
  local function itemLine(id, q)
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local name, _, quality, _, _, _, _, _, _, icon
    if get then name, _, quality, _, _, _, _, _, _, icon = get(id) end
    if not name then
      waitingItems = true
      if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    end
    quality = quality or q
    local col = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    local h = col and col.hex and col.hex:gsub("^|cff", "") or C.text
    icon = icon or (GetItemIcon and GetItemIcon(id)) or 134400
    return ns.Colorize("[" .. (name or ("item " .. id)) .. "]", h), icon, h
  end

  local function sectionTitle(sec, t) sec:SetTitle(t) end

  function tab:RefreshPage()
    local d = DJ.byKey[view.key]
    if not d then view.key = nil return self:Refresh() end
    -- the banner
    local W = math.max(500, math.floor(banner:GetWidth() + 0.5))
    local hasArt = setArt(banner.art, d, W, 112)
    banner.shade:SetShown(hasArt)
    banner.name:SetText(d.name)
    banner.new:SetShown(d.new and true or false)
    local bosses = DJ:Bosses(d.key)
    local main, rares = 0, 0
    for _, b in ipairs(bosses) do if b.rare then rares = rares + 1 else main = main + 1 end end
    local bits = { levelText(d) }
    if d.zone then bits[#bits + 1] = d.zone end
    if main > 0 then bits[#bits + 1] = main .. " bosses" .. (rares > 0 and (", " .. rares .. (rares == 1 and " rare" or " rares")) or "") end
    if d.keyItem then bits[#bits + 1] = "key: " .. d.keyItem end
    banner.sub:SetText(table.concat(bits, "  ·  "))
    local n, fast, fastRun = DJ:Summary(d.key)
    local myN, myBest = DJ:Mine(d.key)
    local stats = {
      { tostring(n), "gang runs", C.text },
      { fast and mmss(fast) or "–", fastRun and ("fastest · " .. (ns:GetPerson(fastRun.by) and ns:PersonAlias(ns:GetPerson(fastRun.by)) or "gang")) or "fastest clear", GOLD },
      { tostring(myN), "your runs", C.text },
      { myBest and mmss(myBest) or "–", "your best", C.text },
    }
    local x = -14
    for i = 4, 1, -1 do
      local s = banner.stats[i]
      s.v:SetText(stats[i][1])
      s.v:SetTextColor(hex(stats[i][3]))
      s.l:SetText(stats[i][2])
      local w = math.max(56, math.ceil(math.max(s.v:GetStringWidth(), s.l:GetStringWidth())))
      s:SetWidth(w)
      s:ClearAllPoints()
      s:SetPoint("BOTTOMRIGHT", banner, "BOTTOMRIGHT", x, 12)
      x = x - w - 22
    end
    banner.name:SetPoint("RIGHT", banner.stats[1], "LEFT", -16, 0)
    banner.name:SetJustifyH("LEFT")
    banner.name:SetWordWrap(false)
    banner.sub:SetPoint("RIGHT", banner.stats[1], "LEFT", -16, 0)
    banner.sub:SetJustifyH("LEFT")
    banner.sub:SetWordWrap(false)
    since:SetText("counted since " .. date("%d %b %Y", DJ.Since()))

    -- the two columns
    local CW = math.max(500, math.floor(gScroll:GetWidth() + 0.5))
    gContent:SetWidth(CW)
    local rightW = math.floor((CW - 14) * 0.38)
    local leftW = CW - 14 - rightW

    -- bosses
    bossRows:Reset() bossLabels:Reset()
    secBoss:ClearAllPoints()
    secBoss:SetPoint("TOPLEFT", 0, 0)
    secBoss:SetWidth(leftW)
    secBoss.right:SetText("you · times down")
    local y, side, rareLabel = 0, nil, false
    local mainList, rareList = {}, {}
    for _, b in ipairs(bosses) do if b.rare then rareList[#rareList + 1] = b else mainList[#mainList + 1] = b end end
    local function label(t)
      local l = bossLabels:Get()
      l:ClearAllPoints()
      l:SetPoint("TOPLEFT", 0, -(y + 4))
      l:SetText(t)
      y = y + 20
    end
    local function bossRow(b)
      local r = bossRows:Get()
      r:ClearAllPoints()
      r:SetPoint("TOPLEFT", 0, -y)
      r:SetPoint("RIGHT", secBoss.body, "RIGHT", 0, 0)
      r.port:Set(b.name, b.rare)
      r.name:SetText(b.name)
      r.name:SetTextColor(hex(b.rare and PURPLE or C.text))
      if b.best then
        r.best:SetText("best " .. ns.Colorize(mmss(b.best.s), GOLD) .. " · " .. who(b.best.pid))
      else
        r.best:SetText(ns.Colorize("no time yet", C.dim))
      end
      r.mine:SetText(b.mine and ("you " .. mmss(b.mine)) or "")
      r.n:SetText(b.n > 0 and (b.n .. "× down") or ns.Colorize("–", C.dim))
      y = y + 34
    end
    for _, b in ipairs(mainList) do
      if b.side and b.side ~= side then side = b.side label(b.side:upper()) end
      bossRow(b)
    end
    if #rareList > 0 then
      label(ns.Colorize("RARES", PURPLE))
      for _, b in ipairs(rareList) do bossRow(b) end
    end
    if #bosses == 0 then label(ns.Colorize("No boss list for this one yet.", C.dim)) end
    secBoss:FitBody(y)

    -- run history
    runRows:Reset()
    secRuns:ClearAllPoints()
    secRuns:SetPoint("TOPLEFT", secBoss, "BOTTOMLEFT", 0, -14)
    secRuns:SetWidth(leftW)
    runHead:ClearAllPoints()
    runHead:SetPoint("TOPLEFT", 0, 0)
    runHead:SetPoint("RIGHT", secRuns.body, "RIGHT", 0, 0)
    runHead:SetHeight(18)
    y = 18
    local runs = DJ:Runs(d.key)
    local fastest = fastRun and fastRun.run
    for i, run in ipairs(runs) do
      if i > 15 then break end
      local r = runRows:Get()
      r:ClearAllPoints()
      r:SetPoint("TOPLEFT", 0, -y)
      r:SetPoint("RIGHT", secRuns.body, "RIGHT", 0, 0)
      r.cells[1]:SetText(when(run.t))
      local names = {}
      for _, pid in ipairs(run.who or {}) do names[#names + 1] = who(pid) end
      r.cells[2]:SetText(table.concat(names, ", "))
      local rec = run == fastest
      -- (1.4.91) the clear time (first pull to the last boss) when known, else the whole time
      r.cells[3]:SetText(ns.Colorize(mmss(DJ.RaceTime(run)) .. (rec and " ★" or ""), rec and GOLD or C.text))
      local cnt = "–"
      if run.raid then
        cnt = tostring(run.bosses or "?")
      elseif run.bosses then
        local _, total = ns.Bosses:Count(run.name, {})
        cnt = run.bosses .. " / " .. (total or "?")
      end
      r.cells[4]:SetText(cnt)
      if run.raid then
        r.cells[5]:SetText(ns.Colorize((run.wipes or 0) .. " wipes", (run.wipes or 0) > 0 and C.amber or C.muted))
      else
        r.cells[5]:SetText(ns.Colorize(tostring(run.deaths or 0), (run.deaths or 0) > 0 and C.red or C.muted))
      end
      r.cells[6]:SetText(run.value and run.value > 0 and ns.Colorize(math.floor(run.value / 10000 + 0.5) .. "g", GOLD) or ns.Colorize("–", C.dim))
      y = y + 24
    end
    runsFoot:ClearAllPoints()
    runsFoot:SetPoint("TOPLEFT", 0, -(y + 6))
    runsFoot:SetPoint("RIGHT", secRuns.body, "RIGHT", 0, 0)
    if #runs == 0 then
      runsFoot:SetText("No gang runs here yet. Runs show up once one of the gang finishes one.")
    else
      runsFoot:SetText(#runs .. (#runs == 1 and " run" or " runs") .. (#runs > 15 and " (the latest 15 shown)" or "") .. "  ·  ★ the gang's fastest whole run")
    end
    y = y + 22
    secRuns:FitBody(y)

    -- leaderboard
    statRows:Reset()
    secStats:ClearAllPoints()
    secStats:SetPoint("TOPLEFT", secBoss, "TOPRIGHT", 14, 0)
    secStats:SetWidth(rightW)
    local st = DJ:Stats(d.key)
    local function hm(sec)
      sec = math.floor(sec or 0)
      if sec >= 3600 then return math.floor(sec / 3600) .. "h " .. math.floor((sec % 3600) / 60) .. "m" end
      return math.floor(sec / 60) .. " min"
    end
    local srows = {
      { "Average loot a run", st.loot and ns.Colorize(ns.Money(st.loot), GOLD) or ns.Colorize("–", C.dim),
        "What one of the gang makes from a run here on average (vendor value, money looted included). From " .. st.lootN .. " runs; runs from 1.4.90 on count." },
      { "Average clear", st.clear and mmss(st.clear) or ns.Colorize("–", C.dim), "The average of " .. st.clearN .. " whole runs: first pull to the last boss (zone-in to the end for runs from before 1.4.91)." },
      { "Time spent here", st.time > 0 and hm(st.time) or ns.Colorize("–", C.dim), "All the gang's runs here added up." },
      { "Gang deaths here", tostring(st.deaths), "Deaths of gang members in this dungeon (pugs not counted)." },
    }
    if st.wipes > 0 then srows[#srows + 1] = { "Wipes", ns.Colorize(tostring(st.wipes), C.amber), "Group wipes in your own runs here." } end
    y = 0
    for _, row in ipairs(srows) do
      local r = statRows:Get()
      r:ClearAllPoints()
      r:SetPoint("TOPLEFT", 0, -y) r:SetPoint("RIGHT", secStats.body, "RIGHT", 0, 0)
      r.k:SetText(row[1]) r.v:SetText(row[2]) r.tip = row[3]
      y = y + 21
    end
    secStats:FitBody(y)

    boardLabels:Reset() boardRows:Reset() boardLines:Reset()
    secBoard:ClearAllPoints()
    secBoard:SetPoint("TOPLEFT", secStats, "BOTTOMLEFT", 0, -14)
    secBoard:SetWidth(rightW)
    local most, fastL, safe = DJ:Board(d.key)
    y = 0
    local MEDAL = { GOLD, "C0C0C0", "C7834B" }
    local function block(title, list, val, sub)
      if y > 0 then
        local l = boardLines:Get()
        l:ClearAllPoints()
        l:SetPoint("TOPLEFT", 0, -(y + 2)) l:SetPoint("TOPRIGHT", 0, -(y + 2))
        y = y + 8
      end
      local t = boardLabels:Get()
      t:ClearAllPoints()
      t:SetPoint("TOPLEFT", 0, -y)
      t:SetText(title)
      y = y + 16
      if #list == 0 then
        local r = boardRows:Get()
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 0, -y) r:SetPoint("RIGHT", secBoard.body, "RIGHT", 0, 0)
        r.rank:SetText("") r.name:SetText(ns.Colorize("nobody yet", C.dim)) r.val:SetText("") r.sub:SetText("")
        y = y + 20
      end
      for i = 1, math.min(3, #list) do
        local x = list[i]
        local r = boardRows:Get()
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 0, -y) r:SetPoint("RIGHT", secBoard.body, "RIGHT", 0, 0)
        r.rank:SetText(i)
        r.rank:SetTextColor(hex(MEDAL[i]))
        r.name:SetText(who(x.pid))
        r.val:SetText(val(x))
        r.sub:SetText(sub and sub(x) or "")
        y = y + 20
      end
    end
    block("MOST RUNS", most, function(x) return tostring(x.runs) end)
    block("FASTEST CLEAR", fastL, function(x) return mmss(x.fast) end, function(x) return x.with and x.with > 1 and ("with " .. (x.with - 1)) or "solo" end)
    block("FEWEST DEATHS A RUN", safe, function(x) return string.format("%.1f", x.avg) end, function(x) return x.counted .. " runs" end)
    local dh = {}
    for pid, x in pairs(DJ.DeathsHere(d.key)) do if x.deaths > 0 and ns.db.people[pid] then dh[#dh + 1] = { pid = pid, n = x.deaths } end end
    table.sort(dh, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.pid < b.pid end)
    block("MOST DEATHS", dh, function(x) return ns.Colorize(tostring(x.n), C.red) end)
    secBoard:FitBody(y)

    -- loot
    lootRows:Reset()
    waitingItems = false
    secLoot:ClearAllPoints()
    secLoot:SetPoint("TOPLEFT", secBoard, "BOTTOMLEFT", 0, -14)
    secLoot:SetWidth(rightW)
    local loot = DJ:Loot(d.key, 10)
    y = 0
    for i = 1, math.min(10, #loot) do
      local l = loot[i]
      local r = lootRows:Get()
      r:ClearAllPoints()
      r:SetPoint("TOPLEFT", 0, -y) r:SetPoint("RIGHT", secLoot.body, "RIGHT", 0, 0)
      local text, icon, col = itemLine(l.id, l.q)
      r.id = l.id
      r.icon:SetTexture(icon)
      setLines(r.edge, col)
      r.item:SetText(text)
      r.who:SetText(who(l.pid))
      r.ago:SetText(ns.Ago(l.t))
      y = y + 26
    end
    lootFoot:ClearAllPoints()
    lootFoot:SetPoint("TOPLEFT", 0, -(y + 4))
    lootFoot:SetPoint("RIGHT", secLoot.body, "RIGHT", 0, 0)
    lootFoot:SetText(#loot == 0 and "Blue and purple drops the gang loots here show up after the run."
      or ("blue and purple drops from gang runs here" .. (#loot > 10 and (" · " .. (#loot - 10) .. " more") or "")))
    y = y + 4 + math.ceil(lootFoot:GetStringHeight() or 12) + 2
    secLoot:FitBody(y)

    local leftH = secBoss:GetHeight() + 14 + secRuns:GetHeight()
    local rightH = secStats:GetHeight() + 14 + secBoard:GetHeight() + 14 + secLoot:GetHeight()
    gContent:SetHeight(math.max(leftH, rightH) + 4)
  end

  ---------------------------------------------------------------------------
  function tab:Open(key)
    view.key = key
    gScroll:SetVerticalScroll(0)
    self:Refresh()
  end

  function tab:Refresh()
    -- (Henrik's wish) walking into a dungeon, the tab opens on its page; "All dungeons" there keeps
    -- the list until you walk into another one
    local here = DJ.Here()
    if here ~= view.autoFor then
      view.autoFor = here
      if here then view.key = here gScroll:SetVerticalScroll(0) end
    end
    if view.key then
      pick:Hide() page:Show()
      self:RefreshPage()
    else
      page:Hide() pick:Show()
      self:RefreshPicker()
    end
  end

  tab:SetScript("OnSizeChanged", function() if tab:IsVisible() then tab:Refresh() end end)
  local soon = false
  local function later()
    if soon or not tab:IsVisible() then return end
    soon = true
    C_Timer.After(1, function() soon = false if tab:IsVisible() then tab:Refresh() end end)
  end
  ns:Listen("FEEDEVENT", later)
  ns:Listen("PULSE", later)
  local ev = CreateFrame("Frame")
  ev:RegisterEvent("GET_ITEM_INFO_RECEIVED")
  ev:RegisterEvent("ZONE_CHANGED_NEW_AREA")
  ev:SetScript("OnEvent", function(_, e)
    if not tab:IsVisible() then return end
    if e == "GET_ITEM_INFO_RECEIVED" and not waitingItems then return end
    if ev.pending then return end
    ev.pending = true
    C_Timer.After(0.3, function() ev.pending = false if tab:IsVisible() then tab:Refresh() end end)
  end)
end)
