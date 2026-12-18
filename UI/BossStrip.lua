-- Chillan? – (1.4.84) the dungeon box's boss strip: one round portrait per boss (dimmed with a green
-- tick once down, a gold ring on the next one), the rares after a thin line (purple, counted once
-- killed), "+N" when the row is full; the NEXT bar with the gang's best; chips for deaths, wipes and
-- XP (rep at 60). Hover a portrait, or kill a boss, for the small boss card.
local ADDON, ns = ...
local UI, C, hex = ns.UI, ns.C, ns.hex

local BS = {}
ns.BossStrip = BS

local SIZE, GAP = 34, 5
-- (1.4.84) our own smooth 128 px circles (the game's small mask and a stretched 8 px square looked jagged)
local MASK = ns.TEX .. "PortraitMask"
local RING = ns.TEX .. "PortraitRing"
local GREEN, GOLD, PURPLE, RED, BLUE = "5FD18B", "E0B04F", "A78BFA", "F2777A", "6FA8F2"

local function mmss(s)
  s = math.floor(tonumber(s) or 0)
  if s >= 3600 then return string.format("%d:%02d:%02d", s / 3600, (s % 3600) / 60, s % 60) end
  return string.format("%d:%02d", s / 60, s % 60)
end
BS.mmss = mmss

local function circle(t)
  if t.SetMask then pcall(t.SetMask, t, MASK) end
  return t
end

local function newPort(f)
  local p = CreateFrame("Frame", nil, f)
  p:SetSize(SIZE, SIZE)
  p:EnableMouse(true)
  p.base = UI.Track(p:CreateTexture(nil, "BACKGROUND", nil, 1))
  p.base:SetPoint("TOPLEFT", 1, -1)
  p.base:SetPoint("BOTTOMRIGHT", -1, 1)
  p.base:SetTexture(MASK)
  p.base:SetVertexColor(hex("2A2838"))
  p.face = circle(p:CreateTexture(nil, "ARTWORK"))
  p.face:SetPoint("TOPLEFT", 2, -2)
  p.face:SetPoint("BOTTOMRIGHT", -2, 2)
  -- the ring sits over the face's edge, so the cut is hidden under a smooth line
  p.ring = UI.Track(p:CreateTexture(nil, "OVERLAY", nil, 1))
  p.ring:SetAllPoints()
  p.ring:SetTexture(RING)
  p.ini = UI.Text(p, 10, "bold", C.text)
  p.ini:SetPoint("CENTER")
  p.tick = CreateFrame("Frame", nil, p)
  p.tick:SetSize(13, 13)
  p.tick:SetPoint("BOTTOMRIGHT", 3, -3)
  p.tick.bg = p.tick:CreateTexture(nil, "ARTWORK")
  p.tick.bg:SetAllPoints()
  p.tick.bg:SetTexture(MASK)
  p.tick.bg:SetVertexColor(hex(GREEN))
  p.tick.t = UI.Text(p.tick, 9, "bold", "0E1A12")
  p.tick.t:SetPoint("CENTER", 0, 0)
  p.tick.t:SetText("✓")
  p:SetScript("OnEnter", function(self) if self.boss then BS:ShowCard(self, self.boss, nil) end end)
  p:SetScript("OnLeave", function() BS:HideCard(true) end)
  -- (1.6.14) click to target and skull it
  if ns.BossTarget then ns.BossTarget.Register(p) end
  return p
end

function BS.Build(f)
  f.ports = {}
  f.portLine = UI.Track(f:CreateTexture(nil, "ARTWORK"))
  f.portLine:SetColorTexture(hex(C.line or "3B3852"))
  f.portLine:SetSize(1, SIZE - 6)
  f.portMore = UI.Text(f, 11, "semi", C.dim)
  f.portDone = UI.Text(f, 11, "semi", GREEN)
  -- the NEXT bar
  f.nextBar = UI.Panel(f, GOLD, GOLD, 4, 0.08)
  f.nextBar.lbl = UI.Text(f.nextBar, 9, "bold", GOLD)
  f.nextBar.lbl:SetPoint("LEFT", 8, 0)
  f.nextBar.name = UI.Text(f.nextBar, 12, "semi", C.text)
  f.nextBar.name:SetPoint("LEFT", f.nextBar.lbl, "RIGHT", 7, 0)
  f.nextBar.name:SetWordWrap(false)
  f.nextBar.best = UI.Text(f.nextBar, 10, nil, C.muted)
  f.nextBar.best:SetPoint("RIGHT", -8, 0)
  f.nextBar.best:SetJustifyH("RIGHT")
  f.nextBar.name:SetPoint("RIGHT", f.nextBar.best, "LEFT", -6, 0)
  f.nextBar:Hide()
  -- chips
  f.chips = {}
end

local function chip(f, i)
  local c = f.chips[i]
  if c then return c end
  -- (1.4.85) square corners, like the NEXT bar
  c = UI.Panel(f, "FFFFFF", "FFFFFF", 4, 0.06)
  c.t = UI.Text(c, 10, "semi", C.text)
  c.t:SetPoint("CENTER", 0, 0)
  c:SetHeight(18)
  f.chips[i] = c
  return c
end

function BS.Hide(f)
  if not f.ports then return end
  for _, p in ipairs(f.ports) do p:Hide() end
  f.portLine:Hide() f.portMore:Hide() f.portDone:Hide() f.nextBar:Hide()
  if f.portRares then f.portRares:Hide() end
  if f.stripSep then f.stripSep:Hide() end
  for _, c in ipairs(f.chips) do c:Hide() end
end

-- f.portData = { {name, killed, rare, secs}, … } (bosses in order, then the rares)
-- (1.4.86) no NEXT (skipped bosses made it wrong): every boss shown, wrapping onto more rows as the
-- window's width needs; the rares in their own section under them; deaths and wipes as squares on
-- the right of that section's title line. Returns the new y.
local RSIZE = 26
function BS.Place(f, y, pad)
  BS.Hide(f)
  local data = f.portData
  if not data or #data == 0 then return y end
  local width = f:GetWidth() - 2 * pad
  local main, rares = {}, {}
  for _, b in ipairs(data) do if b.rare then rares[#rares + 1] = b else main[#main + 1] = b end end
  local k = 0
  local function put(b, size, x, cy)
    k = k + 1
    local p = f.ports[k] or newPort(f)
    f.ports[k] = p
    p.boss = b
    p:SetSize(size, size)
    p:ClearAllPoints()
    p:SetPoint("LEFT", f, "TOPLEFT", x, cy)
    local okF, hasFace = pcall(function() return ns.BossPortraits and ns.BossPortraits.Set(p.face, b.name) end)
    hasFace = okF and hasFace
    p.face:SetShown(hasFace and true or false)
    p.ini:SetShown(not hasFace)
    p.ini:SetText(ns.BossPortraits and ns.BossPortraits.Initials(b.name) or "?")
    if p.face.SetDesaturated then p.face:SetDesaturated(b.killed and true or false) end
    p.ring:SetVertexColor(hex(b.rare and PURPLE or (b.killed and "3A4A3E" or "4A4766")))
    p.ring:SetAlpha(b.rare and not b.killed and 0.75 or 1)
    p.face:SetAlpha(b.killed and 0.5 or 1)
    p.ini:SetAlpha(b.killed and 0.5 or 1)
    p.ini:SetTextColor(hex(b.rare and PURPLE or C.text))
    p.tick:SetShown(b.killed and true or false)
    p:Show()
  end
  -- the bosses: as many rows as it takes
  y = y - 6
  local slot = SIZE + GAP
  local perRow = math.max(1, math.floor((width + GAP) / slot))
  for i, b in ipairs(main) do
    local row, col = math.floor((i - 1) / perRow), (i - 1) % perRow
    put(b, SIZE, pad + col * slot, y - row * (SIZE + 6) - SIZE / 2)
  end
  if #main > 0 then y = y - math.ceil(#main / perRow) * (SIZE + 6) - 6 end
  -- the rares' title line (RARES 2 / 8) with the deaths and wipes on its right
  local list = f.chipData or {}
  if #rares > 0 or #list > 0 then
    if #rares > 0 then
      local down = 0
      for _, r in ipairs(rares) do if r.killed then down = down + 1 end end
      f.portRares = f.portRares or UI.Text(f, 9, "bold", PURPLE)
      f.portRares:ClearAllPoints()
      f.portRares:SetPoint("LEFT", f, "TOPLEFT", pad, y - 10)
      f.portRares:SetText("RARES  " .. ns.Colorize(down .. " / " .. #rares, C.muted))
      f.portRares:Show()
    end
    local chipsW = 0
    for i = #list, 1, -1 do
      local cd = list[i]
      local c = chip(f, i)
      c.t:SetText(cd.text)
      c.t:SetTextColor(hex(cd.color))
      c:SetColors(cd.color, cd.color, 0.10)
      c:SetWidth((c.t:GetStringWidth() or 20) + 16)
      c:SetHeight(20)
      c:ClearAllPoints()
      c:SetPoint("TOPRIGHT", f, "TOPLEFT", pad + width - chipsW, y)
      c.tip = cd.tip
      c:EnableMouse(cd.tip ~= nil)
      c:SetScript("OnEnter", function(self)
        if not self.tip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        for li, l in ipairs(self.tip) do
          if li == 1 then GameTooltip:AddLine(l, 1, 1, 1) else GameTooltip:AddDoubleLine(l[1], l[2], 0.75, 0.75, 0.78, 1, 1, 1) end
        end
        GameTooltip:Show()
      end)
      c:SetScript("OnLeave", function() GameTooltip:Hide() end)
      c:Show()
      chipsW = chipsW + c:GetWidth() + 5
    end
    y = y - 24
  end
  -- the rares, smaller, as many rows as it takes
  if #rares > 0 then
    local rslot = RSIZE + GAP
    local rPer = math.max(1, math.floor((width + GAP) / rslot))
    for i, b in ipairs(rares) do
      local row, col = math.floor((i - 1) / rPer), (i - 1) % rPer
      put(b, RSIZE, pad + col * rslot, y - row * (RSIZE + 5) - RSIZE / 2)
    end
    y = y - math.ceil(#rares / rPer) * (RSIZE + 5) - 6
  end
  -- a thin line above what comes under (the loot) – only when something does
  if not f.lootRow then return y + 4 end
  f.stripSep = f.stripSep or UI.Track(f:CreateTexture(nil, "ARTWORK"))
  f.stripSep:SetColorTexture(hex(C.line or "3B3852"))
  f.stripSep:ClearAllPoints()
  f.stripSep:SetPoint("TOPLEFT", pad, y)
  f.stripSep:SetPoint("RIGHT", f, "RIGHT", -pad, 0)
  f.stripSep:SetHeight(1)
  f.stripSep:Show()
  return y - 10
end

---------------------------------------------------------------------------
-- the boss card: on hover, and for a few seconds after a kill
---------------------------------------------------------------------------
local card
local function line(i)
  local l = card.rows[i]
  if l then return l end
  l = { k = UI.Text(card.panel, 11, nil, C.muted), v = UI.Text(card.panel, 11, nil, C.text) }
  l.v:SetJustifyH("RIGHT")
  card.rows[i] = l
  return l
end
local function makeCard()
  card = CreateFrame("Frame", "ChillanBossCard", UIParent)
  card:SetFrameStrata("TOOLTIP")
  card:SetSize(230, 80)
  card.panel = UI.Panel(card, "17161F", C.line or "3B3852")
  card.panel:SetAllPoints()
  card.panel:SetFrameLevel(card:GetFrameLevel())
  -- (text on the panel itself: the panel is a frame of its own and would hide the card's text)
  card.title = UI.Text(card.panel, 12, "bold", C.text)
  card.title:SetPoint("TOPLEFT", 10, -8)
  card.title:SetPoint("RIGHT", card, "RIGHT", -10, 0)
  card.title:SetWordWrap(false)
  card.foot = UI.Text(card.panel, 10, "semi", GOLD)
  card.rows = {}
  -- (1.4.89) after a kill: an × to close it, and it can be dragged where you want it (remembered)
  card.close = CreateFrame("Button", nil, card.panel)
  card.close:SetSize(18, 18)
  card.close:SetPoint("TOPRIGHT", -3, -3)
  card.close.t = UI.Text(card.close, 14, "bold", C.muted)
  card.close.t:SetPoint("CENTER", 0, 1)
  card.close.t:SetText("×")
  card.close:SetScript("OnEnter", function(self) self.t:SetTextColor(hex(C.text)) end)
  card.close:SetScript("OnLeave", function(self) self.t:SetTextColor(hex(C.muted)) end)
  card.close:SetScript("OnClick", function() card.untilT = nil card:Hide() end)
  card.close:Hide()
  card:SetMovable(true)
  card:SetClampedToScreen(true)
  card:RegisterForDrag("LeftButton")
  card:SetScript("OnDragStart", function(self) if self.popup then self:StartMoving() end end)
  card:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local x, y = self:GetCenter()
    if x and y then ns.db.bossCardPos = { x = math.floor(x), y = math.floor(y) } end
  end)
  card:Hide()
end
-- hover (beside a portrait, clicks go through) or popup (after a kill: × and dragging)
local function cardMode(popup)
  card.popup = popup
  card:EnableMouse(popup and true or false)
  card.close:SetShown(popup and true or false)
  card.title:SetPoint("RIGHT", card, "RIGHT", popup and -24 or -10, 0)
end

-- the facts for one boss: its fight, the gang's best, when in the run it died
function BS.Info(runName, b, run)
  local B = ns.Bosses
  local rec = B:BossRecord(runName, b.name)
  local who = rec and rec.pid and ns:GetPerson(rec.pid)
  local rows, foot = {}, nil
  if b.killed and b.secs then
    local v = mmss(b.secs)
    if rec and rec.s and not (rec.pid == ns.pid and rec.s == b.secs) then
      local d = b.secs - rec.s
      v = v .. "  " .. (d <= 0 and ns.Colorize("−" .. mmss(-d), GREEN) or ns.Colorize("+" .. mmss(d), RED))
    end
    rows[#rows + 1] = { "Fight", v }
  end
  if rec and rec.s then
    rows[#rows + 1] = { "Gang best", mmss(rec.s) .. (who and (" · " .. ns:PersonFirst(who)) or "") }
    if b.killed and rec.pid == ns.pid and rec.s == b.secs then foot = "Gang record!" end
  end
  local at = run and run.killAt and run.killAt[b.name]
  if b.killed and at then rows[#rows + 1] = { "Down at", mmss(at) .. " into the run" } end
  if not b.killed then rows[#rows + 1] = { b.rare and "Rare" or "Not down yet", b.rare and "counts once killed" or "" } end
  return rows, foot
end

function BS:ShowCard(anchor, b, secs)
  if not card then makeCard() end
  local r = ns.Pulse and ns.Pulse:Run()
  local rows, foot = BS.Info(r and r.name or "", b, r)
  card.title:SetText(b.name .. (b.killed and ns.Colorize("  ✓", GREEN) or ""))
  for _, l in ipairs(card.rows) do l.k:Hide() l.v:Hide() end
  local y = -28
  for i, row in ipairs(rows) do
    local l = line(i)
    l.k:ClearAllPoints() l.v:ClearAllPoints()
    l.k:SetPoint("TOPLEFT", 10, y)
    l.v:SetPoint("TOPRIGHT", -10, y)
    l.k:SetText(row[1]) l.v:SetText(row[2])
    l.k:Show() l.v:Show()
    y = y - 15
  end
  if foot then
    card.foot:ClearAllPoints()
    card.foot:SetPoint("TOPLEFT", 10, y - 2)
    card.foot:SetText(foot)
    card.foot:Show()
    y = y - 17
  else
    card.foot:Hide()
  end
  card:SetHeight(-y + 6)
  card:ClearAllPoints()
  if anchor then card:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -6) end
  card:SetClampedToScreen(true)
  card.untilT = secs and (GetTime() + secs) or nil
  cardMode(secs ~= nil)
  card:SetAlpha(1)
  card:Show()
end
function BS:HideCard(fromHover)
  if not card then return end
  if fromHover and card.untilT and GetTime() < card.untilT then return end
  card.untilT = nil
  card:Hide()
end
-- after a kill: the card shows in the top third of the screen for 10 seconds
ns:Listen("BOSS_DOWN", function(name)
  local f = ns.NowCard and ns.NowCard.frame
  if not f or not f:IsShown() or ns.db.settings.dgBossCard == false then return end
  if ns.RaidQuiet and ns.RaidQuiet() then return end   -- (1.5.9) raid mode: no kill card
  local data
  for _, b in ipairs(f.portData or {}) do if b.name == name then data = b end end
  if not data then
    local r = ns.Pulse:Run()
    local v = r and r.killed and r.killed[name]
    data = { name = name, killed = true, secs = type(v) == "number" and v or nil }
  end
  -- (1.4.89) high up in the middle of the screen (or where you dragged it), for 10 seconds – longer
  -- while the mouse is on it
  BS:ShowCard(nil, data, 10)
  card:ClearAllPoints()
  local pos = ns.db.bossCardPos
  if pos and pos.x and pos.y then
    card:SetPoint("CENTER", UIParent, "BOTTOMLEFT", pos.x, pos.y)
  else
    card:SetPoint("CENTER", UIParent, "TOP", 0, -math.floor((UIParent:GetHeight() or 768) / 7))
  end
  local function check()
    if not card:IsShown() or not card.untilT then return end
    if card:IsMouseOver() then card.untilT = GetTime() + 2 end
    if GetTime() >= card.untilT then BS:HideCard() else C_Timer.After(0.5, check) end
  end
  C_Timer.After(10.1, check)
end)
