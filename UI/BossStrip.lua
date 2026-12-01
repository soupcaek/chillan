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

-- f.portData = { {name, killed, next, rare, secs, at}, … } (bosses in order, then the rares)
-- returns the new y
function BS.Place(f, y, pad)
  BS.Hide(f)
  local data = f.portData
  if not data or #data == 0 then return y end
  local width = f:GetWidth() - 2 * pad
  local main, rares = {}, {}
  for _, b in ipairs(data) do if b.rare then rares[#rares + 1] = b else main[#main + 1] = b end end
  local slot = SIZE + GAP
  local fit = math.max(3, math.floor((width + GAP) / slot))
  -- (1.4.84) the main bosses come first; rares only get the room that's left (killed ones first,
  -- the rest as a purple "+N")
  local mainRoom = #rares > 0 and math.min(#main, fit) or fit
  if #rares > 0 and #main < fit then mainRoom = #main end
  -- too many main bosses for one row: the done ones before the last two fold into "✓N", the end into "+N"
  local first, last = 1, #main
  if #main > mainRoom then
    local nextAt = #main
    for i, b in ipairs(main) do if b.next then nextAt = i break end end
    local room = mainRoom - 1   -- one slot for "+N"
    first = math.max(1, nextAt - 2)
    if first > 1 then room = room - 1 end
    last = math.min(#main, first + room - 1)
    if last == #main then first = math.max(1, last - room + 1) end
  end
  local usedSlots = (last - first + 1) + (first > 1 and 1 or 0) + (last < #main and 1 or 0)
  local rareSize = SIZE - 6
  local leftW = width - usedSlots * slot - 8
  local rareFit = math.max(0, math.floor((leftW + GAP) / (rareSize + GAP)))
  local showR, hiddenR = {}, 0
  if #rares > 0 then
    table.sort(rares, function(a, b) return (a.killed and 1 or 0) > (b.killed and 1 or 0) end)
    if #rares > rareFit then rareFit = math.max(0, rareFit - 1) end   -- room for "+N"
    for i, r in ipairs(rares) do if i <= rareFit then showR[#showR + 1] = r else hiddenR = hiddenR + 1 end end
  end
  local x = pad
  -- (1.4.85) more air: 6 px above the portraits, 12 below, 12 under NEXT
  y = y - 4
  local cy = y - SIZE / 2 - 2
  if first > 1 then
    f.portDone:ClearAllPoints()
    f.portDone:SetPoint("LEFT", f, "TOPLEFT", x, cy)
    f.portDone:SetText("✓" .. (first - 1))
    f.portDone:Show()
    x = x + math.max(SIZE, (f.portDone:GetStringWidth() or 20) + 4) + GAP
  end
  local k = 0
  local function put(b, size)
    k = k + 1
    local p = f.ports[k] or newPort(f)
    f.ports[k] = p
    p.boss = b
    p:SetSize(size, size)
    p:ClearAllPoints()
    p:SetPoint("LEFT", f, "TOPLEFT", x, cy)
    -- (a portrait that fails shows initials; it never stops the box from drawing)
    local okF, hasFace = pcall(function() return ns.BossPortraits and ns.BossPortraits.Set(p.face, b.name) end)
    hasFace = okF and hasFace
    p.face:SetShown(hasFace and true or false)
    p.ini:SetShown(not hasFace)
    p.ini:SetText(ns.BossPortraits and ns.BossPortraits.Initials(b.name) or "?")
    if p.face.SetDesaturated then p.face:SetDesaturated(b.killed and true or false) end
    local ringCol = b.rare and PURPLE or (b.next and GOLD or (b.killed and "3A4A3E" or "3B3852"))
    p.ring:SetVertexColor(hex(ringCol))
    p.ring:SetAlpha(b.rare and not b.killed and 0.7 or 1)
    p.face:SetAlpha(b.killed and 0.5 or 1)
    p.ini:SetAlpha(b.killed and 0.5 or 1)
    p.ini:SetTextColor(hex(b.rare and PURPLE or C.text))
    p.tick:SetShown(b.killed and true or false)
    p:Show()
    x = x + size + GAP
  end
  for i = first, last do put(main[i], SIZE) end
  if last < #main then
    f.portMore:ClearAllPoints()
    f.portMore:SetPoint("LEFT", f, "TOPLEFT", x, cy)
    f.portMore:SetText("+" .. (#main - last))
    f.portMore:Show()
    x = x + (f.portMore:GetStringWidth() or 16) + GAP + 2
  end
  if #rares > 0 then
    f.portLine:ClearAllPoints()
    f.portLine:SetPoint("LEFT", f, "TOPLEFT", x, cy)
    f.portLine:Show()
    x = x + 1 + GAP + 1
    for _, b in ipairs(showR) do put(b, rareSize) end
    if hiddenR > 0 then
      f.portRares = f.portRares or UI.Text(f, 11, "semi", PURPLE)
      f.portRares:ClearAllPoints()
      f.portRares:SetPoint("LEFT", f, "TOPLEFT", x, cy)
      f.portRares:SetText("+" .. hiddenR)
      f.portRares:Show()
    end
  end
  y = y - SIZE - 12
  -- (1.4.85) option B: deaths and wipes are small squares at the end of the NEXT row
  local right = f:GetWidth() - pad
  local chipsW = 0
  local leftmost
  local list = f.chipData or {}
  for i = #list, 1, -1 do
    local cd = list[i]
    local c = chip(f, i)
    c.t:SetText(cd.text)
    c.t:SetTextColor(hex(cd.color))
    c:SetColors(cd.color, cd.color, 0.10)
    c:SetWidth((c.t:GetStringWidth() or 20) + 16)
    c:SetHeight(24)
    c:ClearAllPoints()
    c:SetPoint("TOPRIGHT", f, "TOPLEFT", right - chipsW, y)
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
    leftmost = c
  end
  local nx = f.nextData
  if nx then
    f.nextBar:ClearAllPoints()
    f.nextBar:SetPoint("TOPLEFT", pad, y)
    if leftmost then f.nextBar:SetPoint("RIGHT", leftmost, "LEFT", -5, 0)
    else f.nextBar:SetPoint("RIGHT", f, "RIGHT", -pad, 0) end
    f.nextBar:SetHeight(24)
    f.nextBar.lbl:SetText(nx.label or "NEXT")
    f.nextBar.lbl:SetTextColor(hex(nx.color or GOLD))
    f.nextBar.name:SetText(nx.name or "")
    -- with squares beside it the row is narrower: the best time without the name (it's in the hover)
    f.nextBar.best:SetText((leftmost and nx.bestShort) or nx.best or "")
    f.nextBar:Show()
  end
  if nx or leftmost then y = y - 24 - 12 end
  -- a thin line above what comes under (the loot)
  f.stripSep = f.stripSep or UI.Track(f:CreateTexture(nil, "ARTWORK"))
  f.stripSep:SetColorTexture(hex(C.line or "3B3852"))
  f.stripSep:ClearAllPoints()
  f.stripSep:SetPoint("TOPLEFT", pad, y + 2)
  f.stripSep:SetPoint("RIGHT", f, "RIGHT", -pad, 0)
  f.stripSep:SetHeight(1)
  f.stripSep:Show()
  y = y - 8
  return y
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
  card:Hide()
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
  local data
  for _, b in ipairs(f.portData or {}) do if b.name == name then data = b end end
  if not data then
    local r = ns.Pulse:Run()
    local v = r and r.killed and r.killed[name]
    data = { name = name, killed = true, secs = type(v) == "number" and v or nil }
  end
  -- (1.4.85) in the middle of the screen, a third of the way down, for 10 seconds
  BS:ShowCard(nil, data, 10)
  card:ClearAllPoints()
  card:SetPoint("CENTER", UIParent, "TOP", 0, -math.floor((UIParent:GetHeight() or 768) / 3))
  C_Timer.After(10.1, function() if card.untilT and GetTime() >= card.untilT then BS:HideCard() end end)
end)
