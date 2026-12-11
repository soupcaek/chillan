-- Chillan? – the Now card (1.1.0, Gang pulse): under the four fixed boxes, what matters for what
-- you're doing right now. 1.4.0: one layout per scenario –
--   open world: level bar, this session (+ what you gathered), "Died to" players near you
--   dungeon: next boss + boss track, pace against the gang's best run, deaths and wipes, loot
--   raid: next boss + boss track, the gang here, the gang's loot tonight, your own raid prep
--   battleground: your kills/deaths/streak, the gang's K/D here, this week's honor, wins today
-- and a "moment" that takes over the card for a while: the ding, the end of a run or raid night,
-- the end of a battleground. In combat the boxes and this card fold away (unless pinned).
local ADDON, ns = ...
local UI, C, hex = ns.UI, ns.C, ns.hex
local N = {}
ns.NowCard = N

local PAD = 20          -- (1.4.66) 8 px to the card + 12 px inside it
local MAX_LINES = 6
local MOMENT_SECS = { ding = 20, run = 60, bg = 45 }

function N:Collapsed()
  return self.inCombat and not ns.db.settings.pulsePin
end
-- (1.6.2) the rep / XP card (out in the world) has a + / – like the Watching box: pick the reputation
-- it shows, or hide it (⋯ › Show the rep / XP card brings it back). Dungeon, raid, battleground, farm cards and moments still show.
function N:WorldHidden()
  if ns.db.settings.worldCard ~= false or self.moment then return false end
  if ns.Farm and ns.Farm.On() then return false end
  return ns.Pulse:Mode() == "world"
end
function N:WorldMenu(anchor)
  local items = {}
  local P = ns.Pulse
  if P.AtMax and P.AtMax() then
    local pick = ns.db.settings.cardFaction
    items[#items + 1] = { text = "REPUTATION ON THE CARD", color = C.muted, func = function() end }
    items[#items + 1] = { text = (pick and "   " or "• ") .. "The one you watch in the game", color = C.text2, func = function()
      ns.db.settings.cardFaction = nil N:Update() end }
    local list = P.RepList()
    local gained = P.sess and P.sess.rep or {}
    table.sort(list, function(a, b)
      local ga, gb = gained[a.name] or 0, gained[b.name] or 0
      if ga ~= gb then return ga > gb end
      if (a.reaction or 0) ~= (b.reaction or 0) then return (a.reaction or 0) > (b.reaction or 0) end
      return a.name < b.name
    end)
    for i = 1, math.min(20, #list) do
      local r = list[i]
      local name = r.name
      items[#items + 1] = { text = (pick == name and "• " or "   ") .. ns.ShortFaction(name)
          .. ns.Colorize("  " .. tostring(P.StandingName(r.reaction)), C.dim), func = function()
        ns.db.settings.cardFaction = name N:Update() end }
    end
  end
  items[#items + 1] = { text = "Hide the rep / XP card", color = C.dim, func = function() N:SetWorldCard(false) end }
  UI.Menu(anchor, items, true)
end
function N:SetWorldCard(on)
  ns.db.settings.worldCard = on and true or false
  if ns.Overlays.UpdateGroup then ns.Overlays:UpdateGroup() end
  self:Update()
  if not on then ns.Print("The rep / XP card is hidden. Bring it back with … › Show the rep / XP card.") end
end

local function goldText(copper)
  if not copper then return "–" end
  local neg = copper < 0
  copper = math.abs(copper)
  -- (1.6.0) coin colours
  return (neg and "−" or "") .. ns.Coins(copper, true)
end

local function freeBags()
  local free = 0
  local api = C_Container
  for bag = 0, 4 do
    local ok, f = pcall(api and api.GetContainerNumFreeSlots or GetContainerNumFreeSlots, bag)
    if ok and type(f) == "number" and not ns.isSecret(f) then free = free + f end
  end
  return free
end

local function mmss(secs)
  if not secs then return "" end
  if secs >= 3600 then return ns.Duration(secs) end
  return string.format("%d:%02d", math.floor(secs / 60), secs % 60)
end

local function dim(t) return ns.Colorize(t, C.dim) end

function N:Create()
  local m = ns.Overlays.minibar
  if not m or self.frame then return end
  local f = CreateFrame("Frame", "ChillanNow", UIParent)
  f:SetFrameStrata("MEDIUM")
  f:SetFrameLevel(m:GetFrameLevel() + 5)
  f:SetSize(330, 60)
  f:EnableMouse(true)
  self.frame = f
  f.head = UI.Text(f, 10, "bold", C.text2)
  -- (1.4.66) the canvas Pulse card: a light panel with a title strip, behind the card's own text
  f.card = UI.Backplate(f, "")
  -- (1.4.65) a small see-through title strip behind the card's heading (the light Market look)
  f.strip = UI.Track(f:CreateTexture(nil, "BACKGROUND", nil, 2))
  f.strip:SetColorTexture(hex(C.strip or C.cardHover))
  f.strip:SetAlpha(0.55)
  f.strip:SetPoint("TOPLEFT", f, "TOPLEFT", 1, 0)
  f.strip:SetPoint("RIGHT", f, "RIGHT", -1, 0)
  f.strip:SetPoint("BOTTOM", f.head, "BOTTOM", 0, -5)
  f.strip:Hide()
  f.big = UI.Text(f, 18, "bold", C.text)
  f.bigSub = UI.Text(f, 11, nil, C.muted)
  f.right = UI.Text(f, 11, nil, C.muted)
  f.right:SetJustifyH("RIGHT")
  f.meter = CreateFrame("Frame", nil, f)
  f.meter:SetHeight(5)
  f.meter.bg = f.meter:CreateTexture(nil, "ARTWORK")
  f.meter.bg:SetAllPoints()
  UI.Track(f.meter.bg):SetColorTexture(hex(C.active))
  f.meter.fill = f.meter:CreateTexture(nil, "OVERLAY")
  f.meter.fill:SetPoint("TOPLEFT")
  f.meter.fill:SetPoint("BOTTOMLEFT")
  UI.Track(f.meter.fill):SetColorTexture(hex(C.accent))
  f.lines = {}
  for i = 1, MAX_LINES do
    local l = UI.Text(f, 11, nil, C.text2)
    l:SetJustifyH("LEFT")
    l:SetWordWrap(false)
    f.lines[i] = l
  end
  -- (1.4.73) a right-aligned companion per line (pace, last split)
  f.linesR = {}
  for i = 1, MAX_LINES do
    local r = UI.Text(f, 11, nil, C.text2)
    r:SetJustifyH("RIGHT")
    r:SetWordWrap(false)
    f.linesR[i] = r
  end
  -- (1.4.73) the Baron run's 45 minutes, as a red chip in the title
  f.baron = UI.Text(f, 10, "semi", "F2777A")
  f.baron:Hide()
  -- the boss track: one small block per boss (green = dead, accent = next)
  f.track = CreateFrame("Frame", nil, f)
  f.track:SetHeight(10)
  f.track.blocks = {}
  -- (1.4.2) hover the track: the list of bosses (green = killed, accent = next)
  f.track:EnableMouse(true)
  f.track:SetScript("OnEnter", function(self) GameTooltip:Hide() if ns.Tiles and ns.Tiles.BossList then ns.Tiles:BossList(self) end end)
  f.track:SetScript("OnLeave", function() if ns.Tiles and ns.Tiles.bossFrame then ns.Tiles.bossFrame:Hide() end end)
  f.track:SetScript("OnMouseUp", function() end)
  f.btn = UI.Button(f, 96, 20, "Ready check", "secondary", function() ns.Extras:StartReadyCheck() end)
  f.btn.label:SetFont(ns.FONT_SEMI or ns.FONT, 11, "")
  f.btn.tooltip = "Bags, durability and food/drink for everyone in your group"
  f.btnNote = UI.Text(f, 11, nil, C.dim)
  -- (1.4.73) the ready check is a small check mark in the title line (hover for what it does)
  f.rc = UI.IconButton(f, 18, "Check", nil, function() ns.Extras:StartReadyCheck() end)
  f.rc:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("Ready check", 1, 1, 1)
    GameTooltip:AddLine("Click: bags, durability and food/drink for everyone in your group.", 0.8, 0.8, 0.8, true)
    if f.lastBoss then GameTooltip:AddLine("Last boss: " .. f.lastBoss, 0.6, 0.6, 0.65, true) end
    GameTooltip:Show()
  end)
  f.rc:SetScript("OnLeave", function() GameTooltip:Hide() end)
  f.rc:Hide()
  -- (1.4.76) the rolling boss list: done ones fold away, the next is lit, two after it
  f.brows = {}
  for i = 1, 6 do
    local r = {}
    r.bg = UI.Track(f:CreateTexture(nil, "BACKGROUND", nil, 4))
    r.bg:SetColorTexture(hex(C.amber))
    r.bg:SetAlpha(0.09)
    r.mark = UI.Text(f, 11, "semi", C.dim)
    r.mark:SetWidth(12)
    r.name = UI.Text(f, 11, nil, C.text2)
    r.name:SetWordWrap(false)
    r.name:SetJustifyH("LEFT")
    r.right = UI.Text(f, 10, nil, C.dim)
    r.right:SetJustifyH("RIGHT")
    r.right:SetWordWrap(false)
    f.brows[i] = r
  end
  -- (1.4.76) the choices at the door (the sides of Strat, the usual BRD runs …)
  f.doors = {}
  for i = 1, 4 do
    -- (1.4.84) a button: click to pick the side (or run) before the first boss
    local d = CreateFrame("Button", nil, f)
    d:SetScript("OnClick", function(self) if self.choice then N:PickDoor(self.choice) end end)
    d:SetScript("OnEnter", function(self) self.edge:SetColorTexture(hex(C.accent)) end)
    d:SetScript("OnLeave", function(self) self.edge:SetColorTexture(hex(C.active)) end)
    d.edge = UI.Track(d:CreateTexture(nil, "BACKGROUND", nil, 3))
    d.edge:SetAllPoints()
    d.edge:SetColorTexture(hex(C.active))
    d.fill = UI.Track(d:CreateTexture(nil, "BACKGROUND", nil, 4))
    d.fill:SetPoint("TOPLEFT", 1, -1)
    d.fill:SetPoint("BOTTOMRIGHT", -1, 1)
    d.fill:SetColorTexture(hex(C.window))
    d.t = UI.Text(d, 11, "semi", C.text)
    d.t:SetPoint("TOPLEFT", 7, -5)
    d.t:SetPoint("RIGHT", d, "RIGHT", -6, 0)
    d.t:SetWordWrap(false)
    d.s = UI.Text(d, 10, nil, C.dim)
    d.s:SetPoint("TOPLEFT", 7, -19)
    d.s:SetPoint("RIGHT", d, "RIGHT", -6, 0)
    d.s:SetWordWrap(false)
    d:SetHeight(34)
    d:Hide()
    f.doors[i] = d
  end
  -- (1.4.76) the pull timer in the title: "Pull" to start it (leader/tank), "Pull in 4" while it runs
  f.pull = CreateFrame("Button", nil, f)
  f.pull:SetSize(54, 16)
  f.pull.bg = UI.Track(f.pull:CreateTexture(nil, "BACKGROUND"))
  f.pull.bg:SetAllPoints()
  f.pull.bg:SetColorTexture(hex(C.amber))
  f.pull.t = UI.Text(f.pull, 10, "semi", C.amber)
  f.pull.t:SetPoint("CENTER")
  f.pull:SetScript("OnClick", function() if not ns.Extras.pullEnds then ns.Extras:Pull(5) end end)
  f.pull:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    -- (1.4.86) short
    GameTooltip:AddLine("Pull timer · /pull 8", 1, 1, 1)
    GameTooltip:Show()
  end)
  f.pull:SetScript("OnLeave", function() GameTooltip:Hide() end)
  f.pull:Hide()
  -- (1.6.0) farm mode: pause and stop chips in the card's strip
  local function chip(label, color, tip, fn)
    local b = CreateFrame("Button", nil, f)
    b:SetSize(40, 16)
    b.bg = UI.Track(b:CreateTexture(nil, "BACKGROUND"))
    b.bg:SetAllPoints()
    b.bg:SetColorTexture(hex(color))
    b.bg:SetAlpha(0.12)
    b.t = UI.Text(b, 10, "semi", color)
    b.t:SetPoint("CENTER")
    b.t:SetText(label)
    b:SetScript("OnClick", fn)
    b:SetScript("OnEnter", function(self) self.bg:SetAlpha(0.25) GameTooltip:SetOwner(self, "ANCHOR_LEFT") GameTooltip:AddLine(tip, 1, 1, 1) GameTooltip:Show() end)
    b:SetScript("OnLeave", function(self) self.bg:SetAlpha(0.12) GameTooltip:Hide() end)
    b:Hide()
    return b
  end
  -- (1.6.2) + / – on the rep / XP card, like the Watching box
  f.wmore = CreateFrame("Button", nil, f)
  f.wmore:SetSize(40, 16)
  f.wmore.t = UI.Text(f.wmore, 10, "semi", C.dim)
  f.wmore.t:SetPoint("RIGHT")
  f.wmore.t:SetText("+ / –")
  f.wmore:SetScript("OnClick", function(b) N:WorldMenu(b) end)
  f.wmore:SetScript("OnEnter", function(b) b.t:SetTextColor(hex(C.text)) end)
  f.wmore:SetScript("OnLeave", function(b) b.t:SetTextColor(hex(C.dim)) end)
  f.wmore:Hide()
  f.fstop = chip("Stop", C.red, "End the farm session (it goes to the history and the gang feed)", function() ns.Farm:Stop() end)
  f.fpause = chip("Pause", C.text2 or C.text, "Pause or carry on (the clock stops)", function() ns.Farm:TogglePause() end)
  -- (1.4.76) loot so far: hover for who got what
  f.lootHit = CreateFrame("Frame", nil, f)
  f.lootHit:EnableMouse(true)
  f.lootHit:SetScript("OnEnter", function(self) N:LootTooltip(self) end)
  f.lootHit:SetScript("OnLeave", function() GameTooltip:Hide() end)
  f.lootHit:Hide()
  -- (1.4.82) hover the Gathered row: a small × resets it
  f.gatherHit = CreateFrame("Frame", nil, f)
  f.gatherHit:EnableMouse(true)
  f.gatherReset = UI.IconButton(f, 16, "Close", "Reset gathered", function()
    if ns.Pulse and ns.Pulse.sess then ns.Pulse.sess.gather = nil end
    if ns.Pulse then ns.Pulse.seenNodes = {} end
    f.gatherReset:Hide()
    ns:Fire("PULSE")
  end)
  f.gatherReset:Hide()
  local function hideLater()
    C_Timer.After(0.15, function()
      if not (f.gatherHit:IsMouseOver() or f.gatherReset:IsMouseOver()) then f.gatherReset:Hide() end
    end)
  end
  f.gatherHit:SetScript("OnEnter", function() if f.gatherHit:IsShown() then f.gatherReset:Show() end end)
  f.gatherHit:SetScript("OnLeave", hideLater)
  f.gatherReset:HookScript("OnLeave", hideLater)
  f.gatherHit:Hide()
  -- (1.4.77) one icon per rare/epic drop: hover for the item itself and who got it
  f.lootIcons = {}
  for i = 1, 6 do
    local b = CreateFrame("Button", nil, f)
    b:SetSize(20, 20)
    b.tex = b:CreateTexture(nil, "ARTWORK")
    b.tex:SetAllPoints()
    b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.edge = b:CreateTexture(nil, "BACKGROUND")
    b.edge:SetPoint("TOPLEFT", -1, 1)
    b.edge:SetPoint("BOTTOMRIGHT", 1, -1)
    b:SetScript("OnEnter", function(self)
      local d = self.drop
      if not d then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      pcall(GameTooltip.SetHyperlink, GameTooltip, d.link)
      GameTooltip:AddLine(" ")
      GameTooltip:AddDoubleLine("Looted by", (d.who or "?") .. (N.HowWon(d) and (" · " .. N.HowWon(d)) or ""), 0.6, 0.63, 0.66, 1, 1, 1)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", function(self)
      if self.drop and IsModifiedClick and IsModifiedClick() and HandleModifiedItemClick then HandleModifiedItemClick(self.drop.link) end
    end)
    b:Hide()
    f.lootIcons[i] = b
  end
  f.lootMore = UI.Text(f, 10, nil, C.dim)
  f.lootMore:Hide()
  -- (1.4.84) the boss strip (portraits, NEXT, chips)
  ns.BossStrip.Build(f)
  -- (1.4.86) the bosses wrap by the width: draw again when the window is made wider or narrower
  f:HookScript("OnSizeChanged", function(self, w)
    if type(w) ~= "number" or math.abs(w - (self.lastW or 0)) < 2 then return end
    self.lastW = w
    if self.portData and not self.redrawSoon then
      self.redrawSoon = true
      C_Timer.After(0.05, function() self.redrawSoon = nil N:Update() end)
    end
  end)
  f:SetScript("OnMouseUp", function(_, btn)
    if N.moment then N.moment = nil N:Update() if ns.Overlays.UpdateGroup then ns.Overlays:UpdateGroup() end return end   -- a click closes the moment

    ns.Window:Toggle("stats")
  end)
  f:SetScript("OnEnter", function(self) N:Tooltip(self) end)
  f:SetScript("OnLeave", function() GameTooltip:Hide() end)

  ns:Listen("PULSE", function() N:Update() end)
  ns:Listen("PULSE_MODE", function() N:Update() if ns.Overlays.UpdateGroup then ns.Overlays:UpdateGroup() end end)
  ns:Listen("DATA", function() N:Update() end)
  ns:Listen("LEVEL_RECAP", function(x) N:Moment("ding", x) end)
  ns:Listen("RUN_CARD", function(x) N:Moment("run", x) end)
  ns:Listen("BG_CARD", function(x) N:Moment("bg", x) end)
  ns:On("PLAYER_REGEN_DISABLED", function() N.inCombat = true N:Relayout() end)
  ns:On("PLAYER_REGEN_ENABLED", function() N.inCombat = false N:Relayout() end)
  C_Timer.NewTicker(2, function() N:Update() end)
  self:Update()
end

function N:Moment(kind, data)
  if not data then return end
  if ns.RaidQuiet and ns.RaidQuiet() then return end   -- (1.5.9) raid mode
  if kind == "run" and ns.RaidMode and ns.RaidMode.TakesCard(data) then return end
  self.moment = { kind = kind, data = data, untilT = GetTime() + (MOMENT_SECS[kind] or 30) }
  -- (1.6.2) a hidden rep / XP card still shows a moment
  if ns.Overlays.UpdateGroup then ns.Overlays:UpdateGroup() end
  self:Update()
end

function N:Relayout()
  if ns.Tiles and ns.Tiles.holder then ns.Tiles:Layout() elseif ns.Overlays.UpdateGroup then ns.Overlays:UpdateGroup() end
end

local function drawTrack(f, list, width, full)
  local tr = f.track
  for _, b in ipairs(tr.blocks) do b:Hide() end
  if not list or #list == 0 then tr:Hide() return 0 end
  local n = #list
  local bw = full and math.max(4, math.floor((width + 3) / n) - 3) or math.max(4, math.min(14, math.floor((width + 3) / n) - 3))
  local nextDone = false
  for i, b in ipairs(list) do
    local t = tr.blocks[i]
    if not t then t = tr:CreateTexture(nil, "ARTWORK") tr.blocks[i] = t end
    t:ClearAllPoints()
    t:SetSize(bw, full and 8 or 6)
    t:SetPoint("LEFT", tr, "LEFT", (i - 1) * (bw + 3), 0)
    if b.killed then t:SetColorTexture(hex("5FD18B"))
    elseif not nextDone then nextDone = true t:SetColorTexture(hex(C.accent))
    else t:SetColorTexture(hex(C.active)) end
    t:Show()
  end
  local w = n * (bw + 3) - 3
  tr:SetWidth(w)
  tr:Show()
  return w
end

-- place the parts top-down and size the card
local function place(f, rows, track)
  local width = f:GetWidth()
  f.head:ClearAllPoints() f.big:ClearAllPoints() f.bigSub:ClearAllPoints() f.right:ClearAllPoints() f.meter:ClearAllPoints()
  f.track:ClearAllPoints()
  -- the heading sits in the card's title strip
  f.strip:Hide()
  f.head:SetPoint("LEFT", f, "TOPLEFT", PAD, -(8 + 1 + f.card.stripH / 2 - 1))
  f.head:SetPoint("RIGHT", f, "TOPRIGHT", -PAD, -(8 + 1 + f.card.stripH / 2 - 1))
  f.head:SetWordWrap(false)
  f.head:Show()
  local y = f.card.top
  if f.big:GetText() and f.big:GetText() ~= "" then
    f.big:SetPoint("TOPLEFT", PAD, y)
    f.bigSub:SetPoint("BOTTOMLEFT", f.big, "BOTTOMRIGHT", 6, 2)
    f.bigSub:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
    f.bigSub:SetJustifyH("LEFT")
    f.bigSub:SetWordWrap(false)
    f.right:SetPoint("TOPRIGHT", -PAD, y - 5)
    y = y - 24
    f.big:Show() f.bigSub:Show() f.right:Show()
  else
    f.big:Hide() f.bigSub:Hide() f.right:Hide()
  end
  if f.meter.pct then
    f.meter:SetPoint("TOPLEFT", PAD, y)
    f.meter:SetPoint("TOPRIGHT", -PAD, y)
    f.meter.fill:SetWidth(math.max(1, (width - 2 * PAD) * math.min(1, f.meter.pct)))
    f.meter:Show()
    y = y - 11
  else
    f.meter:Hide()
  end
  local trackW = 0
  if track and f.trackFull then
    -- (1.4.73) option A: the boss track runs the full width on its own row, the lines below it
    drawTrack(f, track, width - 2 * PAD, true)
    f.track:SetPoint("TOPLEFT", PAD, y - 2)
    y = y - 16
  elseif track then trackW = drawTrack(f, track, math.floor((width - 2 * PAD) * 0.45)) else drawTrack(f, nil) end
  -- (1.4.76) the choices at the door, two to a row
  for _, d in ipairs(f.doors) do d:Hide() end
  if f.doorData then
    local colW = math.floor((width - 2 * PAD - 6) / 2)
    for i, c in ipairs(f.doorData) do
      local d = f.doors[i]
      if not d then break end
      d:ClearAllPoints()
      local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
      d:SetPoint("TOPLEFT", PAD + col * (colW + 6), y - row * 40)
      d:SetWidth(colW)
      d.choice = c
      d.t:SetText(c.name)
      d.s:SetText(c.sub or "")
      d:Show()
    end
    y = y - math.ceil(#f.doorData / 2) * 40 - 2
  end
  -- (1.4.84) the boss strip
  -- (an error in the strip must never stop the rest of the box from drawing)
  local okS, ny = pcall(ns.BossStrip.Place, f, y, PAD)
  if okS and type(ny) == "number" then y = ny elseif not okS and ns.debug then print("Chillan strip:", ny) end
  -- (1.4.76) the rolling boss list
  for _, r in ipairs(f.brows) do r.bg:Hide() r.mark:Hide() r.name:Hide() r.right:Hide() end
  for i, b in ipairs(f.bossData or {}) do
    local r = f.brows[i]
    if not r then break end
    r.mark:ClearAllPoints() r.name:ClearAllPoints() r.right:ClearAllPoints() r.bg:ClearAllPoints()
    r.mark:SetPoint("TOPLEFT", PAD + 4, y - 2)
    r.right:SetPoint("TOPRIGHT", -PAD - 4, y - 2)
    r.name:SetPoint("TOPLEFT", PAD + 20, y - 2)
    r.name:SetPoint("RIGHT", r.right, "LEFT", -8, 0)
    r.mark:SetText(b.mark or "")
    r.name:SetText(b.name or "")
    r.right:SetText(b.right or "")
    r.mark:Show() r.name:Show() r.right:Show()
    if b.lit then
      r.bg:SetPoint("TOPLEFT", PAD, y)
      r.bg:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
      r.bg:SetHeight(17)
      r.bg:Show()
    end
    y = y - 18
  end
  if f.bossData and #f.bossData > 0 then y = y - 3 end
  local rightT = f.rowsRight or {}
  for i, l in ipairs(f.lines) do
    l:ClearAllPoints()
    local rr = f.linesR[i]
    rr:ClearAllPoints()
    rr:Hide()
    if rows[i] and rightT[i] then
      rr:SetPoint("TOPRIGHT", -PAD, y)
      rr:SetText(rightT[i])
      rr:Show()
    end
    if rows[i] then
      l:SetPoint("TOPLEFT", PAD, y)
      -- the first line shares its row with the boss track
      if rows[i] and rightT[i] then
        l:SetPoint("RIGHT", rr, "LEFT", -8, 0)
      elseif i == 1 and trackW > 0 then
        f.track:SetPoint("RIGHT", f, "TOPRIGHT", -PAD, y - 6)
        l:SetPoint("RIGHT", f.track, "LEFT", -8, 0)
      else
        l:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
      end
      l:SetText(rows[i])
      l:Show()
      if f.gatherRow == i then
        f.gatherHit:ClearAllPoints()
        f.gatherHit:SetPoint("TOPLEFT", PAD, y + 1)
        f.gatherHit:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
        f.gatherHit:SetHeight(16)
        f.gatherHit:Show()
        f.gatherReset:ClearAllPoints()
        f.gatherReset:SetPoint("RIGHT", f.gatherHit, "RIGHT", 0, 0)
        f.gatherReset:SetFrameLevel(f.gatherHit:GetFrameLevel() + 2)
      end
      if f.lootRow == i then
        y = y - 2
        l:ClearAllPoints()
        l:SetPoint("TOPLEFT", PAD, y - 4)
        f.lootHit:ClearAllPoints()
        f.lootHit:SetPoint("TOPLEFT", PAD, y + 2)
        f.lootHit:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
        f.lootHit:SetHeight(24)
        f.lootHit:Show()
        local x = PAD + math.floor((l:GetStringWidth() or 30) + 6)
        for k, b in ipairs(f.lootIcons) do
          local d = f.lootDrops and f.lootDrops[k]
          if d then
            b.drop = d
            local id = tonumber(tostring(d.link):match("item:(%d+)"))
            b.tex:SetTexture((id and C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or 134400)
            local q = ns.Pulse.LinkQuality(d.link)
            b.edge:SetColorTexture(hex(q >= 4 and "A335EE" or "0070DD"))
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", f, "TOPLEFT", x, y)
            b:SetFrameLevel(f.lootHit:GetFrameLevel() + 2)
            b:Show()
            x = x + 23
          else
            b.drop = nil
            b:Hide()
          end
        end
        if f.lootExtra and f.lootExtra > 0 then
          f.lootMore:ClearAllPoints()
          f.lootMore:SetPoint("LEFT", f, "TOPLEFT", x + 2, y - 10)
          f.lootMore:SetText("+" .. f.lootExtra)
          f.lootMore:Show()
        else
          f.lootMore:Hide()
        end
        y = y - 6
      end
      y = y - 17
    else
      l:Hide()
    end
  end
  f.btn:Hide() f.btnNote:Hide()
  if not f.gatherRow then f.gatherHit:Hide() f.gatherReset:Hide() end
  if not f.lootRow then
    f.lootHit:Hide()
    for _, b in ipairs(f.lootIcons) do b:Hide() end
    f.lootMore:Hide()
  end
  f.rc:ClearAllPoints()
  f.baron:ClearAllPoints()
  local headRight = nil
  if f.showBtn then
    f.rc:SetPoint("RIGHT", f, "TOPRIGHT", -PAD + 4, -(8 + 1 + f.card.stripH / 2 - 1))
    headRight = f.rc
    f.rc:Show()
  else
    f.rc:Hide()
  end
  if f.baronText then
    f.baron:SetText(f.baronText)
    if headRight then f.baron:SetPoint("RIGHT", headRight, "LEFT", -8, 0)
    else f.baron:SetPoint("RIGHT", f, "TOPRIGHT", -PAD, -(8 + 1 + f.card.stripH / 2 - 1)) end
    headRight = f.baron
    f.baron:Show()
  else
    f.baron:Hide()
  end
  -- (1.4.76) the pull chip
  f.pull:ClearAllPoints()
  if f.pullText then
    f.pull.t:SetText(f.pullText)
    f.pull:SetWidth(math.max(34, (f.pull.t:GetStringWidth() or 30) + 12))
    f.pull.bg:SetAlpha(f.pullLive and 0.22 or 0.08)
    if headRight then f.pull:SetPoint("RIGHT", headRight, "LEFT", -6, 0)
    else f.pull:SetPoint("RIGHT", f, "TOPRIGHT", -PAD, -(8 + 1 + f.card.stripH / 2 - 1)) end
    headRight = f.pull
    f.pull:Show()
  else
    f.pull:Hide()
  end
  -- (1.6.0) farm: three small coin tiles at the bottom (cash, items, quests)
  if f.farmTiles then
    if not f.ftiles then
      f.ftiles = {}
      for i = 1, 3 do
        local t = CreateFrame("Frame", nil, f)
        t:SetHeight(36)
        -- (dev3) the same colour as the stat tiles, with a thin border
        t.bg = UI.Track(t:CreateTexture(nil, "BACKGROUND"))
        t.bg:SetAllPoints()
        t.bg:SetColorTexture(hex(C.window))
        t.lines = {}
        for i, sp in ipairs({ { "TOPLEFT", "TOPRIGHT", nil, 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 1 }, { "TOPLEFT", "BOTTOMLEFT", 1, nil }, { "TOPRIGHT", "BOTTOMRIGHT", 1, nil } }) do
          local l = UI.Track(t:CreateTexture(nil, "BORDER"))
          l:SetPoint(sp[1]) l:SetPoint(sp[2])
          if sp[3] then l:SetWidth(sp[3]) else l:SetHeight(sp[4]) end
          l:SetColorTexture(hex(C.line))
          t.lines[i] = l
        end
        t.v = UI.Text(t, 13, "bold", C.text)
        t.v:SetPoint("TOPLEFT", 8, -5)
        t.dot = t:CreateTexture(nil, "ARTWORK")
        t.dot:SetSize(6, 6)
        t.dot:SetPoint("BOTTOMLEFT", 8, 7)
        t.l = UI.Text(t, 9, nil, C.muted)
        t.l:SetPoint("LEFT", t.dot, "RIGHT", 4, 0)
        t:EnableMouse(true)
        t:SetScript("OnEnter", function(self) ns.Farm.Tooltip(self) end)
        t:SetScript("OnLeave", function() GameTooltip:Hide() end)
        f.ftiles[i] = t
      end
    end
    local w = f:GetWidth() - 2 * PAD
    local tw = math.floor((w - 2 * 6) / 3)
    y = y - 4
    for i, t in ipairs(f.ftiles) do
      local d = f.farmTiles[i]
      t:ClearAllPoints()
      t:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + (i - 1) * (tw + 6), y)
      t:SetWidth(tw)
      t.v:SetText(ns.Coins(d[2], true))
      t.dot:SetColorTexture(hex(d[3]))
      t.l:SetText(d[1])
      t:Show()
    end
    y = y - 36 - 4
  elseif f.ftiles then
    for _, t in ipairs(f.ftiles) do t:Hide() end
  end
  -- (1.6.2) the rep / XP card's + / –
  f.wmore:ClearAllPoints()
  if f.worldBtn and not f.farmBtns then
    if headRight then f.wmore:SetPoint("RIGHT", headRight, "LEFT", -6, 0)
    else f.wmore:SetPoint("RIGHT", f, "TOPRIGHT", -PAD, -(8 + 1 + f.card.stripH / 2 - 1)) end
    f.wmore:Show()
    headRight = f.wmore
  else
    f.wmore:Hide()
  end
  -- (1.6.0) farm: pause and stop
  f.fstop:ClearAllPoints() f.fpause:ClearAllPoints()
  if f.farmBtns then
    local s = ns.Farm.Cur()
    f.fpause.t:SetText(s and s.paused and "Go on" or "Pause")
    if headRight then f.fstop:SetPoint("RIGHT", headRight, "LEFT", -6, 0)
    else f.fstop:SetPoint("RIGHT", f, "TOPRIGHT", -PAD, -(8 + 1 + f.card.stripH / 2 - 1)) end
    f.fpause:SetPoint("RIGHT", f.fstop, "LEFT", -4, 0)
    f.fstop:Show() f.fpause:Show()
    headRight = f.fpause
  else
    f.fstop:Hide() f.fpause:Hide()
  end
  if headRight then f.head:SetPoint("RIGHT", headRight, "LEFT", -6, 0) end
  f:SetHeight(-y + 8)
end

---------------------------------------------------------------------------
-- the moments
---------------------------------------------------------------------------
local function momentRows(f, mo)
  local x, rows = mo.data, {}
  if mo.kind == "ding" then
    f.head:SetText("DING! LEVEL " .. tostring(x.to or "?"))
    f.head:SetTextColor(hex("E0B04F"))
    f.big:SetText(x.time and ns.Duration(x.time) or "–")
    f.bigSub:SetText("for level " .. tostring(x.from or "?") .. (x.vsPrev and (x.vsPrev < 0 and (" · " .. ns.Duration(-x.vsPrev) .. " faster than the last") or "") or ""))
    local bits = {}
    if (x.quests or 0) > 0 then bits[#bits + 1] = ns.Plural(x.quests, "quest") end
    if (x.money or 0) > 0 then bits[#bits + 1] = goldText(x.money) end
    bits[#bits + 1] = ns.Plural(x.deaths or 0, "death")
    if x.xph then bits[#bits + 1] = ns.Num(x.xph) .. " XP/h" end
    rows[#rows + 1] = table.concat(bits, dim(" · "))
    if x.rank and x.rank.of and x.rank.of > 1 then
      rows[#rows + 1] = (x.rank.place == 1 and ns.Colorize("Fastest in the gang for this level", C.green)
        or ("No. " .. x.rank.place .. " of " .. x.rank.of .. " in the gang for this level"))
    end
    rows[#rows + 1] = dim("The gang can react in the feed · click to close")
  elseif mo.kind == "run" then
    local head = x.raid and ("RAID NIGHT · " .. tostring(x.name):upper()) or "RUN DONE"
    if x.record then head = head .. " · NEW GANG RECORD" end
    f.head:SetText(head)
    f.head:SetTextColor(hex(x.raid and "F0A060" or "8FB8E8"))
    f.big:SetText(ns.Duration(x.dur or 0))
    f.bigSub:SetText(ns.Bosses.CountText(x.bosses, x.total, x.extra) .. " bosses" .. ((x.best and x.record) and (" · old record " .. ns.Duration(x.best)) or (x.best and (" · gang best " .. ns.Duration(x.best)) or "")))
    local bits = {}
    if (x.xp or 0) > 0 then bits[#bits + 1] = ns.Num(x.xp) .. " XP" end
    if (x.value or 0) > 0 then bits[#bits + 1] = goldText(x.value) .. " loot" end
    bits[#bits + 1] = ns.Plural(x.deaths or 0, "death")
    bits[#bits + 1] = ns.Plural(x.wipes or 0, "wipe")
    rows[#rows + 1] = table.concat(bits, dim(" · "))
    if x.drop then rows[#rows + 1] = dim("Best drop  ") .. x.drop end
    if x.raid and x.gangLoot and #x.gangLoot > 0 then rows[#rows + 1] = dim("Gang epics  ") .. #x.gangLoot end
    if x.floor and (x.floorN or 0) > 0 then rows[#rows + 1] = dim(x.raid and "Lava enjoyer  " or "Floor inspector  ") .. x.floor .. dim("  " .. ns.Plural(x.floorN, "death")) end
    if x.fast then rows[#rows + 1] = dim("Fastest boss  ") .. x.fast .. dim("  " .. mmss(x.fastSecs)) end
  elseif mo.kind == "bg" then
    f.head:SetText((x.won and "VICTORY" or "DEFEAT") .. (x.score and (" · " .. x.score) or "") .. " · " .. math.floor((x.dur or 0) / 60) .. " MIN")
    f.head:SetTextColor(hex(x.won and "5FD18B" or "F2777A"))
    f.big:SetText(x.honor and ("+" .. ns.Num(x.honor)) or "–")
    f.bigSub:SetText("honor · " .. (x.wonToday or 0) .. " / " .. (x.played or 0) .. " won today"
      .. ((x.streak or 0) > 1 and (" · " .. x.streak .. " in a row") or ""))
    if x.mvp and #(x.gang or {}) <= 1 then
      -- (1.4.19) alone: your own match, not "Gang MVP: you"
      rows[#rows + 1] = dim("Your match  ") .. ns.Plural(x.mvp.hk, "HK") .. dim(" · ") .. ns.Plural(x.mvp.deaths, "death")
        .. ((x.mvp.kb or 0) > 0 and (dim(" · ") .. ns.Plural(x.mvp.kb, "killing blow")) or "")
    elseif x.mvp then rows[#rows + 1] = dim("Gang MVP  ") .. x.mvp.name .. dim("  " .. x.mvp.hk .. " HKs · " .. ns.Plural(x.mvp.deaths, "death")) end
    if x.hero and x.heroFlags then
      local fl = {}
      if x.heroFlags.cap > 0 then fl[#fl + 1] = ns.Plural(x.heroFlags.cap, "capture") end
      if x.heroFlags.ret > 0 then fl[#fl + 1] = ns.Plural(x.heroFlags.ret, "return") end
      rows[#rows + 1] = dim("Flag hero  ") .. x.hero .. dim("  " .. table.concat(fl, ", "))
    end
    if x.revs and #x.revs > 0 then rows[#rows + 1] = dim("Revenge  ") .. ns.Colorize(table.concat(x.revs, ", "), C.green) end
    -- (1.4.61) no third line: the kill streak is gone, a win streak rides on the honor line
  end
  return rows
end

---------------------------------------------------------------------------
-- raid prep: your own fire resist (Molten Core), flask, and the raids you're saved to
---------------------------------------------------------------------------
local function savedTo()
  local out = {}
  if not GetNumSavedInstances or not GetSavedInstanceInfo then return out end
  local ok, n = pcall(GetNumSavedInstances)
  if not ok or type(n) ~= "number" then return out end
  for i = 1, n do
    local ok2, name, _, _, _, locked = pcall(GetSavedInstanceInfo, i)
    if ok2 and locked and type(name) == "string" then out[#out + 1] = ns.ShortDungeonPlain and ns.ShortDungeonPlain(name) or name end
  end
  return out
end
local function hasFlask()
  if not C_UnitAuras or not C_UnitAuras.GetAuraDataByIndex then return nil end
  for i = 1, 40 do
    local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
    if not ok or not a then break end
    local nm = a.name
    if type(nm) == "string" and not ns.isSecret(nm) and nm:find("Flask") then return true end
  end
  return false
end

---------------------------------------------------------------------------
-- (1.4.76) the dungeon card: the choices at the door, or a boss list that rolls along with the run
---------------------------------------------------------------------------
local function holder(rec)
  local p = rec and rec.pid and ns:GetPerson(rec.pid)
  return p and ns:PersonFirst(p) or nil
end
local function vsRec(secs, rec)
  if not (secs and rec and rec.s) then return "" end
  local d = secs - rec.s
  return "  " .. (d <= 0 and ns.Colorize("−" .. mmss(-d), C.green) or ns.Colorize("+" .. mmss(d), C.red))
end
N.MAX_LOOT = 6
function N:DungeonRows(f, r, pr, rows)
  local B = ns.Bosses
  local list, wing, _, doors = B:For(r.name, r.killed, true)
  local n = 0
  for _, b in ipairs(list) do if b.killed then n = n + 1 end end
  f.head:SetText((r.name .. (wing and (" · " .. wing) or "")):upper())
  -- at the door: the sides or the usual runs, each with its size and the gang's best
  if doors and n == 0 then
    f.doorData = {}
    local isRun = B.RoutesFor(r.name) ~= nil
    for _, d in ipairs(doors) do
      local cnt = 0
      for _, x in ipairs(d.list or {}) do if tostring(x):sub(1, 1) ~= "?" then cnt = cnt + 1 end end
      local best = ns.Extras:BestFor(r.name .. " · " .. d.name, "DUNGEON")
      local sub = d.open and "ends at the Emperor" or ns.Plural(cnt, "boss", "bosses")
      if best then sub = sub .. " · best " .. ns.Duration(best) end
      f.doorData[#f.doorData + 1] = { name = d.name, sub = sub, run = isRun, inst = r.name }
    end
    rows[#rows + 1] = dim(isRun and "Which run? It settles at the first kills." or "Which side? The list fills in at the first boss.")
    return rows
  end
  -- (1.4.84) the boss strip: every boss in order (rares after, counted once killed), the next one lit
  local port, nextB = {}, nil
  local rares = {}
  for _, b in ipairs(list) do
    local e = { name = b.name, killed = b.killed, secs = b.secs, rare = b.opt and true or nil }
    if b.opt then
      -- chests and the like aren't bosses to show; a rare is a creature
      if not tostring(b.name):find("Chest") and not tostring(b.name):find("Safe$") and not tostring(b.name):find("Tribute$") then rares[#rares + 1] = e end
    else
      if not b.killed and not nextB then nextB = e e.next = true end
      port[#port + 1] = e
    end
  end
  for _, e in ipairs(rares) do port[#port + 1] = e end
  f.portData = port
  if ns.Extras.inEncounter then
    f.nextData = { label = "FIGHT", name = ns.Colorize("Boss fight", C.amber), color = C.amber }
  elseif nextB then
    local rec = B:BossRecord(r.name, nextB.name)
    local who = holder(rec)
    f.nextData = { name = nextB.name, best = rec and rec.s and ("best " .. mmss(rec.s) .. (who and (" · " .. who) or "")) or nil,
      bestShort = rec and rec.s and ("best " .. mmss(rec.s)) or nil }
  elseif n > 0 then
    f.nextData = { label = "DONE", name = ns.Colorize("All bosses down", C.green), color = C.green }
  end
  -- chips: deaths and wipes, once there are any (small squares at the end of the NEXT row;
  -- hover for who died how often)
  local chips = {}
  local tip = { "Deaths this run" }
  local byWho = {}
  for name, k in pairs(r.deathsBy or {}) do byWho[#byWho + 1] = { name, k } end
  table.sort(byWho, function(a, b) return a[2] > b[2] end)
  for _, x in ipairs(byWho) do tip[#tip + 1] = { x[1], tostring(x[2]) } end
  if (r.wipes or 0) > 0 then tip[#tip + 1] = { "Wipes", tostring(r.wipes) } end
  if (r.deaths or 0) > 0 then
    -- (1.4.85) a solid skull of our own (the old outline one read as a blob at this size)
    chips[#chips + 1] = { text = UI.InlineIcon("Death", C.red, 13) .. " " .. r.deaths, color = C.red, tip = tip }
  end
  if (r.wipes or 0) > 0 then chips[#chips + 1] = { text = ns.Plural(r.wipes, "wipe"), color = C.amber, tip = tip } end
  f.chipData = chips
  -- loot so far: rare and epic drops for the group (6, then +N), your take on the right
  local drops = pr and pr.drops or {}
  local icons = {}
  for i = #drops, math.max(1, #drops - N.MAX_LOOT + 1), -1 do
    local id = tonumber(tostring(drops[i].link):match("item:(%d+)"))
    local tex = id and C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)
    icons[#icons + 1] = "|T" .. tostring(tex or 134400) .. ":16:16:0:0:64:64:5:59:5:59|t"
  end
  local take = pr and ns.Pulse:LootValue(pr) or 0
  if ns.db.settings.dgLoot ~= false and (#drops > 0 or take > 0) then
    f.lootDrops = {}
    for i = #drops, math.max(1, #drops - N.MAX_LOOT + 1), -1 do f.lootDrops[#f.lootDrops + 1] = drops[i] end
    f.lootExtra = math.max(0, #drops - N.MAX_LOOT)
    rows[#rows + 1] = dim("Loot:") .. (#drops == 0 and dim(" nothing rare yet") or "")
    -- (1.4.84) your take is in its own tile above; the strip is just the drops
    f.rowsRight[#rows] = ""
    f.lootRow = #rows
  end
  f.lootLine = table.concat(icons, "")
  return rows
end

-- (1.4.84) a side picked by hand at the door: the boss strip shows that side's bosses until where you
-- stand (or the first kill) says otherwise. A usual run (BRD, Mara) opens the whole dungeon's list.
function N:PickDoor(c)
  local B = ns.Bosses
  if c.run then
    B.openPick = c.inst
  else
    B.PickWing(c.inst, c.name)
  end
  N:Update()
  N:Relayout()
end

-- "Need 87" from the loot rolls, for a drop
function N.HowWon(d)
  local R = ns.LootRolls
  local id = tostring(d and d.link or ""):match("item:(%d+)")
  for _, h in ipairs(R and R.history or {}) do
    if h.item == id and h.winner then
      for _, p in ipairs(h.players or {}) do
        if p.won and p.choice then return p.choice .. (p.roll and (" " .. p.roll) or "") end
      end
    end
  end
end

-- hover the loot line: each rare/epic drop, who got it and how (from the loot rolls)
function N:LootTooltip(owner)
  local _, pr = ns.Pulse:Run()
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  GameTooltip:AddLine("Loot so far", 1, 1, 1)
  local drops = pr and pr.drops or {}
  if #drops == 0 then GameTooltip:AddLine("No rare or epic drop yet.", 0.7, 0.7, 0.7) end
  for i = #drops, 1, -1 do
    local d = drops[i]
    local how
    local R = ns.LootRolls
    local id = tostring(d.link):match("item:(%d+)")
    for _, h in ipairs(R and R.history or {}) do
      if h.item == id and h.winner then
        for _, p in ipairs(h.players or {}) do
          if p.won then how = (p.choice or "") .. (p.roll and (" " .. p.roll) or "") end
        end
      end
    end
    GameTooltip:AddDoubleLine(d.link, (d.who or "?") .. (how and how ~= "" and (" · " .. how) or ""), 1, 1, 1, 0.75, 0.75, 0.75)
  end
  if pr then GameTooltip:AddLine(" ") ns.Pulse:LootTooltip(pr, goldText) end
  GameTooltip:Show()
end

-- the pull chip's countdown (Extras ticks this while a pull runs)
function N:PullTick()
  local f = self.frame
  if not f or not f:IsShown() then return end
  local X = ns.Extras
  if X.pullEnds then
    local left = X.pullEnds - GetTime()
    f.pull.t:SetText(left > 0.05 and ("Pull in " .. math.ceil(left)) or "Pull!")
    f.pull.bg:SetAlpha(0.22)
  end
end

function N:Update()
  local f = self.frame
  if not f or not f:IsShown() then return end
  local P = ns.Pulse
  local mode = P:Mode()
  local rows, track = {}, nil
  f.meter.pct, f.showBtn = nil, false
  f.trackFull, f.rowsRight, f.baronText = nil, nil, nil
  f.doorData, f.bossData, f.lootRow, f.pullText, f.pullLive = nil, nil, nil, nil, nil
  f.portData, f.nextData, f.chipData = nil, nil, nil
  f.gatherRow = nil
  f.lootDrops, f.lootExtra = nil, nil
  f.worldBtn = (mode == "world" and not self.moment) or nil
  f.head:SetText("") f.big:SetText("") f.bigSub:SetText("") f.right:SetText("")
  f.head:SetTextColor(hex(C.text2))
  local dg = P:Danger()

  if self.moment and GetTime() > self.moment.untilT then self.moment = nil end
  -- (1.6.2) the moment is over and the rep / XP card is hidden: away it goes
  if self:WorldHidden() then
    if ns.Overlays.UpdateGroup then ns.Overlays:UpdateGroup() end
    return
  end
  if self.moment then
    rows = momentRows(f, self.moment)

  elseif mode == "world" then
    local d = ns.Tracker:S3Data() or {}
    local c = ns.Tracker:MyChar() or {}
    local lvl = ns.S(UnitLevel, "player") or c.level or 0
    local maxLvl = 60   -- WoW Forever caps at 60 (the engine may report a higher cap)
    if type(lvl) == "number" and lvl < maxLvl then
      local pct = (d.xp and d.xpMax and d.xpMax > 0) and math.floor(d.xp / d.xpMax * 100) or nil
      f.big:SetText(pct and (pct .. " %") or "–")
      f.bigSub:SetText("of level " .. (c.level or "?"))
      -- (1.1.6) the XP left, not a guess at quests
      local left = (d.xp and d.xpMax) and (d.xpMax - d.xp) or nil
      f.right:SetText(left and (ns.Num(left) .. " XP left") or "")
      if d.xp and d.xpMax and d.xpMax > 0 then f.meter.pct = d.xp / d.xpMax end
    end
    local s = P.sess
    local gold = P:SessionGold()
    if P.AtMax and P.AtMax() then
      -- (1.4.17) level 60: PvP rank progress up top, and a session line about honor, rep and bosses
      local rank, rname, prog = P:Rank()
      -- (1.4.37) the faction you picked with "Show as Experience Bar" in the reputation window
      local wf = P.WatchedRep and P.WatchedRep()
      if wf then
        -- (1.4.66) as on the canvas: "FROSTWOLF · FRIENDLY", 4 772 / 6 000, the rate on the right
        f.head:SetText((ns.ShortFaction(wf.name) .. " · " .. tostring(wf.standing)):upper())
        f.big:SetText(wf.exalted and "Exalted" or ns.Num(wf.into))
        f.bigSub:SetText(wf.exalted and "" or ("/ " .. ns.Num(wf.span)))
        f.meter.pct = wf.pct
        f.right:SetText(wf.perHour and (ns.Num(wf.perHour) .. " /h") or "")
      elseif rank or prog then
        f.big:SetText(rank and ("Rank " .. rank) or (math.floor((prog or 0) * 100) .. " %"))
        f.bigSub:SetText(rname or "PvP rank")
        if prog then
          f.meter.pct = prog
          f.right:SetText(math.floor(prog * 100) .. " % to rank " .. ((rank or 0) + 1))
        end
      else
        f.big:SetText("60")
        f.bigSub:SetText("max level")
      end
      local hk, honor = P:SessionHonor()
      local fac, repN = P:TopRep()
      local bits = {}
      if (hk or 0) > 0 or (honor or 0) > 0 then bits[#bits + 1] = ns.Num(hk or 0) .. " HKs · " .. ns.Num(honor or 0) .. " honor" end
      -- (1.4.58) not when it's the card's own faction (its rate is up top, its total in the rep box)
      if fac and not (wf and wf.name == fac) then bits[#bits + 1] = "+" .. ns.Num(repN) .. " " .. ns.ShortFaction(fac) end
      if (s.bosses or 0) > 0 then bits[#bits + 1] = ns.Plural(s.bosses, "boss", "bosses") end
      if gold and gold ~= 0 then bits[#bits + 1] = ns.Colorize(goldText(gold), gold > 0 and C.text2 or C.red) end
      -- (1.4.66) the session's honor, rep and gold are in the boxes above; only what they don't show
      -- (1.6.0) no 'bosses this session' line under the rep bar
    else
    local rested = ns.Pct(d.rested or 0, d.xpMax)
    rows[#rows + 1] = dim("This session: ") .. s.quests .. " quests · " .. s.mobs .. " mobs"
      .. (gold and gold ~= 0 and (" · " .. ns.Colorize(goldText(gold), gold > 0 and C.text2 or C.red)) or "")
      .. ((rested and rested > 0 and f.meter.pct) and dim("   rested " .. rested .. " %") or "")
    end
    -- (1.4.0) what you gathered, with its Market value
    local g = s.gather
    if g and ((g.nodes or 0) > 0 or (g.n or 0) > 0) then
      -- (1.4.82) counted in nodes
      rows[#rows + 1] = dim("Nodes: ") .. ns.Num(g.nodes or 0) .. (g.value > 0 and (dim("  ≈ ") .. goldText(g.value)) or "")
      f.gatherRow = #rows
    end
    if dg then
      rows[#rows + 1] = ns.Colorize("! " .. dg.name .. " nearby", C.red) .. dim("  killed the gang " .. dg.n .. "× · revenge counts")
    end

  elseif mode == "dungeon" or mode == "raid" then
    local r, pr = P:Run()
    -- (1.5.9) raid mode v2: a raid gets the dungeon card (faces + next boss); its own rows only when raid mode is off
    local dgLike = mode == "dungeon" or (ns.RaidMode and ns.RaidMode.On())
    if r then
      local n, total, list = ns.Bosses:Count(r.name, r.killed)
      track = {}
      for _, b in ipairs(list) do if b.killed or not b.opt then track[#track + 1] = b end end
      local nextB = ns.Bosses:Next(r.name, r.killed)
      -- (1.4.73) option A: the track on its own row; next boss + pace, then deaths + your last split
      f.trackFull = true
      f.rowsRight = {}
      local _, wing = ns.Bosses:For(r.name, r.killed, true)
      f.head:SetText((r.name .. (wing and (" · " .. wing) or "")):upper())
      -- (1.4.76) the pull timer: running → "Pull in 4", idle → "Pull" for the leader or the tank in a group
      local X = ns.Extras
      if X.pullEnds and GetTime() < X.pullEnds + 2 then
        local left = X.pullEnds - GetTime()
        f.pullText, f.pullLive = (left > 0.05 and ("Pull in " .. math.ceil(left)) or "Pull!"), true
      elseif ns.db.settings.dgPull ~= false and (ns.S(GetNumGroupMembers) or 0) > 0 and X.CanPull and X.CanPull() and not ns.Extras.inEncounter then
        f.pullText = "Pull"
      end
      if r.baronEnds then
        local left = r.baronEnds - ns.Now()
        if left > 0 and not (r.killed and r.killed["Baron Rivendare"]) then
          f.baronText = "Baron " .. string.format("%d:%02d", math.floor(left / 60), left % 60)
        end
      end
      if dgLike then
        rows = N:DungeonRows(f, r, pr, rows)
        -- (1.4.84) the portraits stand in for the bar
        if f.doorData or f.portData then track = nil end
      elseif ns.Extras.inEncounter then
        rows[#rows + 1] = ns.Colorize("Boss fight", C.amber) .. dim("  · gang news waits until it's dead")
      elseif nextB then
        rows[#rows + 1] = dim("Next  ") .. ns.Colorize(nextB, C.text)
      else
        rows[#rows + 1] = n > 0 and ns.Colorize("All bosses down", C.green) or dim("No boss yet")
      end
      if dgLike then
        -- (pace and deaths are on the two lines above)
      else
        local gang = ns.Extras.GangInGroup and ns.Extras.GangInGroup() or {}
        local size = ns.S(GetNumGroupMembers) or 0
        rows[#rows + 1] = dim("Gang here  ") .. #gang .. (size > 0 and dim(" of " .. size) or "")
        local gl = r.gangLoot or {}
        if #gl > 0 then
          local who, seen = {}, {}
          for _, g in ipairs(gl) do if not seen[g.who] then seen[g.who] = true who[#who + 1] = g.who end end
          rows[#rows + 1] = dim("Gang loot tonight  ") .. ns.Colorize(ns.Plural(#gl, "epic"), "A335EE") .. dim("  · " .. table.concat(who, ", "))
        end
      end
      -- deaths and wipes: the funny bit (a dungeon has them on its second line)
      if not dgLike then
        local most, mostN = nil, 0
        for name, k in pairs(r.deathsBy or {}) do if k > mostN then most, mostN = name, k end end
        rows[#rows + 1] = dim("Deaths  ") .. (r.deaths or 0) .. ((most and mostN > 1) and dim("  · most: ") .. most .. " " .. mostN or "")
          .. dim("   ·   wipes ") .. (r.wipes or 0)
      end
    end
    if dgLike then
      -- (1.4.76) the loot line is built in N:DungeonRows
    else
      -- your own raid prep
      local prep = {}
      if r and tostring(r.name):find("Molten") and UnitResistance then
        local ok, _, total = pcall(UnitResistance, "player", 2)
        if ok and type(total) == "number" and not ns.isSecret(total) then prep[#prep + 1] = "fire resist " .. total end
      end
      if (ns.S(UnitLevel, "player") or 0) >= 60 then
        local fl = hasFlask()
        if fl == false then prep[#prep + 1] = ns.Colorize("no flask", C.amber) elseif fl then prep[#prep + 1] = ns.Colorize("flask", C.green) end
      end
      local saved = savedTo()
      if #saved > 0 then prep[#prep + 1] = "saved: " .. table.concat(saved, ", ") end
      if #prep > 0 then rows[#rows + 1] = dim("You  ") .. table.concat(prep, dim(" · ")) end
    end
    -- your own bags and durability, only when low
    local warn = {}
    local free = freeBags()
    if free < 4 then warn[#warn + 1] = ns.Colorize(free .. " bag slot" .. (free == 1 and "" or "s") .. " left", C.red) end
    local dura = ns.Durability and ns.Durability()
    if dura and dura < 50 then warn[#warn + 1] = ns.Colorize(math.floor(dura) .. " % durability", dura < 20 and C.red or C.amber) end
    if #warn > 0 then rows[#rows + 1] = table.concat(warn, dim("   ·   ")) end
    if dgLike then
      f.showBtn = true
      f.lastBoss = r and r.lastBoss or nil
    end

  elseif mode == "bg" then
    local b = P.bg
    local kills = P:BGNumbers()
    local me = b and b.me
    local hk = me and me.hk or kills
    f.big:SetText(tostring(hk or 0))
    -- (1.4.55) HKs and deaths, always both, so the line keeps its shape (no kill streak)
    local deaths = (me and me.deaths) or (b and b.deaths) or 0
    f.bigSub:SetText("HKs  ·  " .. ns.Plural(deaths, "death"))
    f.right:SetText("")
    -- (1.4.34) the bar shows the battleground's reputation instead of XP
    local rep = P:BGRep()
    if rep then
      -- (1.4.68) the faction goes up in the card's title ("ALTERAC VALLEY · FROSTWOLF"); the right
      -- side keeps only the standing and the numbers
      f.head:SetText(((b and b.name or ns.S(GetInstanceInfo) or "Battleground") .. " · " .. rep.short):upper())
      if rep.exalted then
        f.meter.pct = 1
        f.right:SetText("Exalted")
      else
        local span = math.max(1, (rep.max or 0) - (rep.min or 0))
        f.meter.pct = math.max(0, math.min(1, ((rep.value or 0) - (rep.min or 0)) / span))
        f.right:SetText(rep.standing .. " · " .. ns.Num((rep.value or 0) - (rep.min or 0)) .. " / " .. ns.Num(span))
        -- (1.4.48) rep left and the average per win are in the tooltip (hover the card)
      end
    end
    local t = P.Today()
    -- (1.4.48) today in this battleground only, from the recorded games
    local st = P.PvPStats("today")
    local here = st[P.BGKey(b and b.name or ns.S(GetInstanceInfo))]
    if here then
      -- (1.4.55) just the games won here today: honor and streak read as totals, which they weren't
      rows[#rows + 1] = dim("Today  ") .. here.won .. " / " .. here.played .. " won"
    end
    if dg then rows[#rows + 1] = ns.Colorize("Revenge: " .. dg.name .. " is here", C.green) .. dim("  killed the gang " .. dg.n .. "×") end
  end
  -- (1.6.0) farm mode: the card turns into the farm card (a dungeon keeps its boss faces on top)
  f.farmBtns, f.farmTiles = nil, nil
  if not self.moment and ns.Farm and ns.Farm.On() and mode ~= "bg" and mode ~= "raid" then
    local clear
    rows, clear = N:FarmRows(f, rows, mode)
    if clear then track = nil end
  end
  -- (1.4.66) every card has a title in its strip
  if (f.head:GetText() or "") == "" then
    local r = P.Run and select(1, P:Run())
    local bgName = P.bg and P.bg.name
    local lvl = ns.S(UnitLevel, "player")
    local t
    if mode == "bg" then t = bgName or "Battleground"
    elseif (mode == "dungeon" or mode == "raid") and r then t = r.name
    elseif type(lvl) == "number" and lvl < 60 then t = "Level " .. lvl
    else t = "Now" end
    f.head:SetText(tostring(t):upper())
  end
  place(f, rows, track)
  if self.lastH ~= math.floor(f:GetHeight()) then
    self.lastH = math.floor(f:GetHeight())
    if ns.Overlays.UpdateGroup then ns.Overlays:UpdateGroup() end
  end
end

-- (1.6.0) the farm card: in a dungeon the boss faces and the rares, then three small coin tiles (cash,
-- items, quests); in the open world just the tiles. Returns rows and whether the card's own bits go.
function N:FarmRows(f, rows, mode)
  local F = ns.Farm
  local s = F.Cur()
  f.big:SetText("") f.bigSub:SetText("") f.right:SetText("")
  f.meter.pct = nil
  f.nextData, f.chipData, f.doorData = nil, nil, nil
  f.lootRow, f.gatherRow, f.lootDrops, f.lootExtra = nil, nil, nil, nil
  f.rowsRight = nil
  if mode ~= "dungeon" then
    f.portData = nil
    f.head:SetText(("Farm · " .. tostring(s.zone or "")):upper())
  else
    local r = ns.Extras and ns.Extras.CurrentRun and ns.Extras:CurrentRun()
    local nm = (r and r.name and r.name ~= "" and r.name) or s.zone or ""
    local secs = r and (ns.Now() - ns.Extras.RunFrom(r)) or nil
    local head = nm .. " · run " .. ((s.runs or 0) + 1)
    if (s.runs or 0) > 0 then head = head .. " · avg " .. math.floor(s.runSecs / s.runs / 60) .. "m" end
    f.head:SetText(head:upper())
    if secs then f.baronText = ns.RaidMode.mmss(secs) end
  end
  if s.paused then f.head:SetText(f.head:GetText() .. " · PAUSED") f.head:SetTextColor(hex(C.amber)) end
  f.farmTiles = { { "Cash", s.cash or 0, "E6C35C" }, { "Items", s.items or 0, "8FB8E8" }, { "Quests", s.quests or 0, "7FD58B" } }
  f.farmBtns = true
  return {}, true
end

function N:Tooltip(owner)
  local P = ns.Pulse
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  local mode = P:Mode()
  GameTooltip:AddLine(P.MODES[mode] .. (mode ~= "world" and (" · " .. P:Place()) or ""), 1, 1, 1)
  if mode == "dungeon" or mode == "raid" then
    local r, pr = P:Run()
    if pr and #pr.items > 0 then
      GameTooltip:AddLine("Loot this run", 0.6, 0.63, 0.66)
      for i = #pr.items, math.max(1, #pr.items - 9), -1 do GameTooltip:AddLine(pr.items[i]) end
    end
    if r and r.gangLoot and #r.gangLoot > 0 then
      GameTooltip:AddLine("Gang epics", 0.6, 0.63, 0.66)
      for i = #r.gangLoot, math.max(1, #r.gangLoot - 9), -1 do GameTooltip:AddDoubleLine(r.gangLoot[i].link, r.gangLoot[i].who, 1, 1, 1, 0.6, 0.63, 0.66) end
    end
    if r then
      local most = {}
      for name, k in pairs(r.deathsBy or {}) do most[#most + 1] = { name = name, k = k } end
      table.sort(most, function(a, b) return a.k > b.k end)
      if #most > 0 then
        GameTooltip:AddLine("Deaths", 0.6, 0.63, 0.66)
        for i = 1, math.min(5, #most) do GameTooltip:AddDoubleLine(most[i].name, tostring(most[i].k), 1, 1, 1, 1, 1, 1) end
      end
    end
  elseif mode == "world" then
    local d = ns.Tracker:S3Data() or {}
    GameTooltip:AddLine("Session " .. ns.Duration(d.sessSec or 0), 0.6, 0.63, 0.66)
  elseif mode == "bg" then
    -- (1.4.48) the details that left the card
    local rep = P:BGRep()
    if rep and not rep.exalted then
      GameTooltip:AddDoubleLine(rep.short, ns.Num(rep.left or 0) .. " rep left", 1, 1, 1, 1, 1, 1)
      if (rep.wN or 0) > 0 then GameTooltip:AddDoubleLine("Average per win", "+" .. ns.Num(rep.avgW) .. " (" .. (rep.avgLast and ("last " .. rep.avgLast .. " wins") or ns.Plural(rep.wN, "win")) .. ")", 0.6, 0.63, 0.66, 1, 1, 1) end
      if (rep.game or 0) > 0 then GameTooltip:AddDoubleLine("This game", "+" .. ns.Num(rep.game), 0.6, 0.63, 0.66, 0.4, 0.85, 0.5) end
    end
    local wk, rank, prog = P:Week()
    if wk then GameTooltip:AddDoubleLine("This week", ns.Num(wk) .. " honor", 0.6, 0.63, 0.66, 1, 1, 1) end
    if rank then GameTooltip:AddDoubleLine("Rank", rank .. (prog and (" " .. prog .. " %") or ""), 0.6, 0.63, 0.66, 1, 1, 1) end
  end
  if mode ~= "dungeon" and mode ~= "raid" then
    GameTooltip:AddLine(N.moment and "Click: close" or "Click: the Stats page", 0.52, 0.55, 0.57)
  end
  GameTooltip:Show()
end

-- (1.4.73) the Baron run: when Baron Rivendare first yells in Stratholme the 45 minutes start
ns:On("CHAT_MSG_MONSTER_YELL", function(text, sender)
  if ns.isSecret(sender) or type(sender) ~= "string" or not sender:find("Rivendare", 1, true) then return end
  local r = ns.Pulse and ns.Pulse.Run and select(1, ns.Pulse:Run())
  if r and tostring(r.name):find("Stratholme", 1, true) and not r.baronEnds then
    r.baronEnds = ns.Now() + 45 * 60
  end
end)
