-- Chillan? – the event window on screen: everything happening in the gang,
-- gjengchat, reaksjoner (samlet) og et felt for å skrive til gjengen.
local ADDON, ns = ...
local UI, C = ns.UI, ns.C
local hex = ns.hex

local E = {}
ns.EventWindow = E

local MAX_KEEP = 200
local FILTERS = { { "all", "All" }, { "ev", "Events" }, { "chat", "Chat" } }

E.entries = {}
E.pendingRx = {}

local function stamp(t)
  return ns.Colorize(date("%H:%M", t or time()), "6E747B") .. "  "
end

-- (1.4.76) "dungeon only": inside a dungeon or raid, gang chat and what your own group does
local function hereOnly()
  if not ns.db.settings.feedHere then return false end
  local m = ns.Pulse and ns.Pulse.Mode and ns.Pulse:Mode()
  return m == "dungeon" or m == "raid"
end
local function visible(kind, e)
  if kind == "sep" then return true end
  if e and kind ~= "chat" and hereOnly() then
    local pid = e.pid or (e.item and e.item.pid)
    if not pid then return false end
    if pid ~= ns.pid and not ns.InMyGroup(ns:GetPerson(pid)) then return false end
  end
  local f = ns.db.settings.evFilter or "all"
  if f == "all" then return kind ~= "chat" or ns.db.settings.feedChat end
  if f == "ev" then return kind == "ev" or kind == "rx" end
  return kind == "chat"
end

-- Reaksjoner som «brikker» på egen linje under hendelsen: Hahaha! 2   F   RIP
-- (hold musa over en brikke for å se hvem). Linja oppdaterer seg selv.
local function chips(item)
  if not item or not item.reacts or #item.reacts == 0 then return "" end
  local order, counts = {}, {}
  for _, r in ipairs(item.reacts) do
    local label = ns.ReactionText(item, r.idx)
    if not counts[label] then
      counts[label] = 0
      order[#order + 1] = { label = label, idx = r.idx }
    end
    counts[label] = counts[label] + 1
  end
  local parts = {}
  for _, o in ipairs(order) do
    local n = counts[o.label]
    -- [ Grats! 2 ] – brackets in a dim colour so each reaction stands apart
    local br = ns.C.activeLine
    parts[#parts + 1] = "|Hchillanrx:" .. tostring(item.id) .. ":" .. tostring(o.idx) .. "|h"
      .. ns.Colorize("[ ", br) .. ns.Colorize(o.label, C.purple) .. (n > 1 and ns.Colorize(" " .. n, C.muted) or "")
      .. ns.Colorize(" ]", br) .. "|h"
  end
  -- own line under the event: a small corner, then the reactions
  local corner = UI.InlineIcon("Corner", C.muted, 12)
  return "\n            " .. corner .. " " .. table.concat(parts, "  ")
end

-- "react" on others' dings, deaths, kills and trophies you haven't reacted to (1.0.1): a death that
-- didn't pop up (popup rules) can still get its laugh or F from here
local REACTABLE = setmetatable({}, { __index = function(_, k) return ns.REACTABLE and ns.REACTABLE[k] end })
local function reactLink(item)
  if not item or not item.id or not REACTABLE[item.kind] or item.pid == ns.pid then return "" end
  for _, r in ipairs(item.reacts or {}) do if r.pid == ns.pid then return "" end end
  if (ns.Now() - (item.t or 0)) > 1800 then return "" end
  return " |Hchillanreact:" .. tostring(item.id) .. "|h" .. UI.InlineIcon("Star", C.purple, 11) .. "|h"
end
E.ReactLink = reactLink

local function render(e)
  return stamp(e.t) .. e.base .. reactLink(e.item) .. chips(e.item)
end

-- a run of kills or deaths by the same person (15 min) becomes one line that counts up (1.1.0)
local BURST = 900
local function burstText(e)
  local it = e.item
  local p = ns:GetPerson(it.pid) or {}
  local who = ns:PersonLinked(p, ns:ShortWho(p, it.char))
  local since = ns.Colorize("  since " .. date("%H:%M", e.firstT), C.dim)
  if it.kind == "KILL" then
    return UI.InlineIcon("Target", C.gold, 12) .. "  " .. who .. ns.Colorize(" killed " .. e.count .. " Alliance" .. ((it.a and it.a ~= "") and (" · " .. it.a) or ""), C.text2) .. since
  end
  return UI.InlineIcon("Skull", C.red, 12) .. "  " .. who .. ns.Colorize(" died " .. e.count .. " times" .. ((it.a and it.a ~= "") and (" · " .. it.a) or ""), C.text2) .. since
end
E.BurstText = burstText

function E:Add(kind, text, t, item, pid)
  -- (1.4.3) the ding takes the place of "is 2 % from level X"
  if kind == "ev" and item and item.kind == "DING" then
    for i = #self.entries, 1, -1 do
      local x = self.entries[i]
      if x.item and x.item.kind == "NEARDING" and x.item.pid == item.pid then table.remove(self.entries, i) end
    end
  end
  -- (1.4.3) a run's bosses and a battleground's flags/revenges/result: one line that counts up
  if kind == "ev" and item and ns.FeedGroupKey(item) then
    local g, gid, gkind = ns.FeedGroupOf(item, ns.db.feed or {})
    if g then
      -- (1.4.10) the line this group had before goes, even if the group's first item has since
      -- dropped out of the feed (its id changes then): same key, ended within the group's gap
      local key = ns.FeedGroupKey(item)
      local gap = ns.FEED_GROUP_GAP and ns.FEED_GROUP_GAP[gkind] or 900
      local ok, line = pcall(ns.FeedGroupLine, g, gkind)
      local e = { kind = "ev", base = ok and line or text, t = t or time(), item = ns.FeedGroupItem(g), gid = gid, gkey = key }
      local at, atT
      for i = #self.entries, 1, -1 do
        local x = self.entries[i]
        -- (1.4.20) a finished run or battleground line (its own result came) stays: a new match of the
        -- same battleground or a new run of the same dungeon gets its own line
        local xi = x.item
        local done = x.gid ~= gid and xi and ((xi.group and xi.group.closed)
          or (not xi.group and (xi.kind == "BGEND" or xi.kind == "DUNGEON" or xi.kind == "RAID")))
        local partOf = false
        for _, id in ipairs(g.segIds or {}) do if x.gid == id then partOf = true end end
        if x.gid == gid or partOf or (not done and x.gkey == key and (x.t or 0) >= (g[1].firstT or g[1].t or 0) - gap) then
          table.remove(self.entries, i)
          at, atT = i, x.t
        end
      end
      -- (1.4.11) a kill count is updated where it stands; a run or BG line moves to the bottom
      if gkind == "KILL" and at then
        e.t = atT or e.t
        table.insert(self.entries, math.min(at, #self.entries + 1), e)
      else
        ns.PushCapped(self.entries, e, MAX_KEEP)
      end
      self:Redraw()
      if self.frame and not self.frame:IsMouseOver() then self:Flash() end
      return
    end
  end
  -- (1.4.7) deaths are no longer merged into "died 2 times": each gets its own line with its funny text
  if kind == "ev" and item and item.kind == "KILL" then
    local now = t or time()
    for i = #self.entries, math.max(1, #self.entries - 8), -1 do
      local x = self.entries[i]
      if x.kind == "ev" and not x.old and x.item and x.item.kind == item.kind and x.item.pid == item.pid
        and now - (x.firstT or x.t) < BURST then
        x.count = (x.count or 1) + 1
        x.firstT = x.firstT or x.t
        x.t = now
        -- (1.4.8) the line stands for every kill in the burst: all their reactions show on it
        x.items = x.items or { x.item }
        x.items[#x.items + 1] = item
        x.item = ns.FeedGroupItem(x.items)
        x.base = burstText(x)
        table.remove(self.entries, i)
        ns.PushCapped(self.entries, x, MAX_KEEP)
        self:Redraw()
        if self.frame and not self.frame:IsMouseOver() then self:Flash() end
        return
      end
    end
  end
  local e = { kind = kind, base = text, t = t or time(), item = item, pid = pid }
  e.text = render(e)
  ns.PushCapped(self.entries, e, MAX_KEEP)
  if self.msg and visible(kind, e) then
    self.msg:AddMessage(e.text, e)
    if ns.db.settings.evMin and kind ~= "sep" then
      self.missed = (self.missed or 0) + 1
      self:UpdateCount()
    end
    if self.frame and not self.frame:IsMouseOver() then self:Flash() end
  end
end

-- (1.4.30) price lines written before the game knew an item are redrawn once it does
ns:On("GET_ITEM_INFO_RECEIVED", function(id, ok)
  local pend = ns.pendingItemLines
  if not (pend and id and pend[id]) or ok == false then return end
  pend[id] = nil
  if E.redrawPending then return end
  E.redrawPending = true
  C_Timer.After(0.3, function()
    E.redrawPending = nil
    local changed = false
    for _, e in ipairs(E.entries or {}) do
      if e.item and e.item.kind == "PRICE" and ns.FeedShort then
        local ok2, line = pcall(ns.FeedShort, e.item)
        if ok2 and line and line ~= e.base then e.base = line e.text = render(e) changed = true end
      end
    end
    if changed then E:Redraw() end
  end)
end)

function E:Redraw()
  if not self.msg then return end
  local off = self.msg.GetScrollOffset and self.msg:GetScrollOffset() or 0
  self.msg:Clear()
  for _, e in ipairs(self.entries) do
    if e.base then e.text = render(e) end
    if visible(e.kind, e) then self.msg:AddMessage(e.text, e) end
  end
  if off > 0 and self.msg.SetScrollOffset then pcall(self.msg.SetScrollOffset, self.msg, off) end
  for key, btn in pairs(self.filterBtns or {}) do
    local on = (ns.db.settings.evFilter or "all") == key
    UI.Track(btn.text):SetTextColor(hex(on and C.text or C.dim))
    btn.line:SetShown(on)
  end
end

-- Gjengchat: klikkbart navn (åpner spillersiden)
local function chatText(item)
  local p = ns:GetPerson(item.pid) or {}
  local name = "|Hchillan:" .. tostring(item.pid) .. "|h" .. ns:ShortWho(p, item.char) .. "|h"
  if item.mention then
    return UI.InlineIcon("At", C.gold, 12) .. "  " .. name .. ns.Colorize(": ", C.dim) .. ns.RenderChatText(item.text, C.gold)
  end
  return UI.InlineIcon("Chat", "8FB8C9", 12) .. "  " .. name .. ns.Colorize(": ", C.dim) .. ns.RenderChatText(item.text, "D9F0F7")
end

-- Reaksjoner samles i ~5 sek per hendelse, gruppert per reaksjon med hvem som ga den:
-- "★ Adee · «Populær»   Hahaha! Svenna, Olav  ·  GZ! Kenny"
function E:QueueReaction(item, rp, char, idx)
  if not item or not item.id then return end
  local q = self.pendingRx[item.id]
  if not q then
    q = { item = item, order = {}, by = {}, seen = {} }
    self.pendingRx[item.id] = q
    C_Timer.After(5, function() E:FlushReaction(item.id) end)
  end
  local label = ns.ReactionText(item, idx)
  if not q.by[label] then q.by[label] = {} q.order[#q.order + 1] = label end
  local key = (rp and rp.pid or "?") .. label
  if q.seen[key] then return end
  q.seen[key] = true
  table.insert(q.by[label], rp and ns:ShortWho(rp, char) or "?")
end

local function whatText(it)
  if it.kind == "ACH" then
    local d = ns.Ach and ns.Ach.byId[it.a]
    local tier = d and ns.Ach.TIERS[d.tier] or ns.Ach.TIERS.B
    return ns.AchLink(it.a, "«" .. (d and d.name or tostring(it.a)) .. "»", tier.color)
  elseif it.kind == "DING" then
    return ns.Colorize("level " .. tostring(it.a), C.green)
  elseif it.kind == "DEAD" then
    return ns.Colorize("died", C.red)
  end
  return ns.Colorize(tostring(it.kind):lower(), C.text2)
end

function E:OnReaction(item, rp, char, idx)
  if not item or not item.id then return end
  for i = #self.entries, 1, -1 do
    local e = self.entries[i]
    local inGroup = false
    if e.item and e.item.group then
      for _, x in ipairs(e.item.group) do if x.id == item.id then inGroup = true end end
    end
    if e.item and (e.item.id == item.id or inGroup) then
      if not inGroup then e.item = item end
      if not self.redrawPending then
        self.redrawPending = true
        C_Timer.After(0.3, function() E.redrawPending = false E:Redraw() end)
      end
      if self.frame and not self.frame:IsMouseOver() then self:Flash() end
      return
    end
  end
  -- the event is too old to be in the window: show the reaction on a line of its own
  -- (1.4.8: not for kills and deaths – those were the spam lines; they show on Home)
  if item.kind == "KILL" or item.kind == "DEAD" then return end
  self:QueueReaction(item, rp, char, idx)
end

function E:FlushReaction(id)
  local q = self.pendingRx[id]
  self.pendingRx[id] = nil
  if not q then return end
  local parts = {}
  for _, label in ipairs(q.order) do
    local names = q.by[label]
    local shown = {}
    for i = 1, math.min(4, #names) do shown[i] = names[i] end
    local more = #names > 4 and ns.Colorize(" +" .. (#names - 4), C.dim) or ""
    parts[#parts + 1] = ns.Colorize(label, C.purple) .. " " .. table.concat(shown, ns.Colorize(", ", C.dim)) .. more
  end
  local target = ns:ShortWho(ns:GetPerson(q.item.pid) or {}, q.item.char)
  self:Add("rx", UI.InlineIcon("Star", C.purple, 11) .. "  " .. target .. ns.Colorize(" · ", C.dim) .. whatText(q.item)
    .. "     " .. table.concat(parts, ns.Colorize("   ·   ", C.dim)))
end

function E:Flash()
  if not self.frame or not self.frame:IsShown() then return end
  self.frame:SetAlpha(1)
  self.idleAt = GetTime()
end

function E:Create()
  local S = ns.db.settings
  local f = UI.OverlayPanel(UIParent, C.window, C.line, false)
  f:SetFrameStrata("MEDIUM")
  local sz = S.evSize or { w = 380, h = 210 }
  f:SetSize(sz.w, sz.h)
  f:SetResizable(true)
  if f.SetResizeBounds then f:SetResizeBounds(280, 130, 800, 600) end
  self.frame = f

  -- Topplinje (dra her for å flytte)
  local head = CreateFrame("Frame", nil, f)
  head:SetPoint("TOPLEFT", 0, 0)
  head:SetPoint("TOPRIGHT", 0, 0)
  head:SetHeight(28)
  UI.Movable(head, "eventwin", function(fr) fr:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 40, 260) end, f)

  self.head = head
  local logo = UI.Icon(head, "Feed", 14, C.accent)
  self.logoIcon = logo
  logo:SetPoint("LEFT", 10, 0)
  local title = UI.Text(head, 12, "semi", C.text)
  title:SetPoint("LEFT", logo, "RIGHT", 6, 0)
  title:SetText("Chillan?")
  self.title = title
  self.count = UI.Text(head, 11, nil, C.muted)
  self.count:SetPoint("LEFT", title, "RIGHT", 6, 0)
  -- (1.4.48) hover the count while paused for why
  local countHit = CreateFrame("Frame", nil, head)
  countHit:SetAllPoints(self.count)
  countHit:SetScript("OnEnter", function(hit)
    if not (ns.PausedLabel and ns.PausedLabel()) then return end
    GameTooltip:SetOwner(hit, "ANCHOR_BOTTOM")
    GameTooltip:AddLine(ns.PausedLabel())
    GameTooltip:AddLine(ns.PAUSED_TIP, 1, 1, 1, true)
    GameTooltip:Show()
  end)
  countHit:SetScript("OnLeave", function() GameTooltip:Hide() end)

  local close = UI.IconButton(head, 20, "Close", "Hide – right-click the Chillan? bar or minimap button (or /chill events) to bring it back", function()
    ns.db.settings.eventFeed = false
    E:Apply()
    ns.Print("Event window hidden. Right-click the Chillan? bar or the minimap button to bring it back.")
  end)
  close:SetPoint("RIGHT", -6, 0)
  self.closeBtn = close
  -- attach/detach to the Chillan? bar
  local dock = UI.IconButton(head, 20, "Up", "Attach to the Chillan? bar", function()
    E:SetDocked(not ns.db.settings.evDocked)
  end)
  self.dockBtn = dock
  -- "–" folds the window down to just the header
  local mini = CreateFrame("Button", nil, head)
  mini:SetSize(20, 20)
  mini:SetPoint("RIGHT", close, "LEFT", -2, 0)
  dock:SetPoint("RIGHT", mini, "LEFT", -2, 0)
  mini.bar = mini:CreateTexture(nil, "OVERLAY")
  mini.bar:SetSize(10, 2)
  mini.bar:SetPoint("CENTER", 0, 0)
  UI.Track(mini.bar):SetColorTexture(hex(C.muted))
  mini:SetScript("OnEnter", function(self)
    UI.Track(self.bar):SetColorTexture(hex(C.text))
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(ns.db.settings.evMin and "Expand" or "Minimize to header")
    GameTooltip:Show()
  end)
  mini:SetScript("OnLeave", function(self) UI.Track(self.bar):SetColorTexture(hex(C.muted)) GameTooltip:Hide() end)
  mini:SetScript("OnClick", function() E:SetMinimized(not ns.db.settings.evMin) end)
  self.miniBtn = mini
  -- double-click the header does the same
  head:SetScript("OnMouseUp", function(_, btn)
    if btn ~= "LeftButton" then return end
    local now = GetTime()
    if E.lastHeadClick and now - E.lastHeadClick < 0.35 then
      E.lastHeadClick = nil
      E:SetMinimized(not ns.db.settings.evMin)
    else
      E.lastHeadClick = now
    end
  end)
  self.missed = 0

  -- Filtre
  self.filterBtns = {}
  local prev
  for i = #FILTERS, 1, -1 do
    local key, label = FILTERS[i][1], FILTERS[i][2]
    local b = CreateFrame("Button", nil, head)
    b.text = UI.Text(b, 11, "semi", C.dim)
    b.text:SetPoint("CENTER")
    b.text:SetText(label)
    b:SetSize(b.text:GetStringWidth() + 12, 22)
    b.line = b:CreateTexture(nil, "ARTWORK")
    UI.Track(b.line):SetColorTexture(hex(C.accent))
    b.line:SetHeight(1)
    b.line:SetPoint("BOTTOMLEFT", 6, 2)
    b.line:SetPoint("BOTTOMRIGHT", -6, 2)
    if prev then b:SetPoint("RIGHT", prev, "LEFT", 0, 0) else b:SetPoint("RIGHT", dock, "LEFT", -4, 0) end
    b:SetScript("OnClick", function() ns.db.settings.evFilter = key E:Redraw() end)
    self.filterBtns[key] = b
    -- (1.6.0) attached (the usual), no header: don't flash the filters before it docks
    if S.evDocked then b:Hide() end
    prev = b
  end

  local sep = f:CreateTexture(nil, "ARTWORK")
  self.sep = sep
  UI.Track(sep):SetColorTexture(hex(C.line))
  sep:SetHeight(1)
  sep:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 8, 0)
  sep:SetPoint("TOPRIGHT", head, "BOTTOMRIGHT", -8, 0)

  -- Skrivefelt
  local input = UI.EditBox(f, 100, 26, "Click to write to the gang …", function(eb)
    local txt = eb:GetText()
    -- (1.4.75) /roll in the gang chat: a 1-100 roll (or /roll 50, /roll 10-20) the whole gang sees
    local roll = txt and ns.GangRoll and ns.GangRoll(txt)
    if roll then txt = roll end
    if txt and txt ~= "" then ns.Data:SendChat(txt) end
    eb:SetText("")
    eb:ClearFocus()
  end)
  UI.AttachMentions(input)
  input:SetPoint("BOTTOMLEFT", 8, 8)
  input:SetPoint("BOTTOMRIGHT", -22, 8)
  self.input = input

  -- Meldinger
  local m = UI.FeedRows(f)
  m:SetSpacing(3)
  m:SetPoint("TOPLEFT", sep, "BOTTOMLEFT", 2, -6)
  m:SetPoint("BOTTOMRIGHT", input, "TOPRIGHT", 12, 6)
  m.onLinkClick = (function(_, link, text, button)
    if type(link) == "string" and link:find("^item:") then
      ns.ItemLinkClick(link, text, button)
      return
    end
    if type(link) == "string" and link:find("^chillanrecap:") then
      if ns.Recap then ns.Recap:Open(tonumber(link:match("^chillanrecap:(%d+)"))) end
      return
    end
    if type(link) == "string" and link:find("^chillanreact:") then
      local item = ns.Data.FindFeed and ns.Data:FindFeed(link:match("^chillanreact:(.+)$"))
      if not item then return end
      local list, picks = ns.ReactionList(item), ns.PickReactions(item, 4)
      local items = {}
      for _, i in ipairs(picks) do
        items[#items + 1] = { text = ns.Emotes and ns.Emotes:Render(list[i], 14) or list[i], func = function() ns.Data:React(item, i) end }
      end
      UI.Menu(m, items)
      return
    end
    if ns.PersonCard:OnLinkClick(link) then return end
    if type(link) == "string" and link:find("^chillantitle:") and ns.Window then
      ns.Window:Create()
      ns.Window.frame:Show()
      ns.Window:Select("titles")
    end
  end)
  self.msg = m

  -- Hjørne for å endre størrelse
  local grip = CreateFrame("Button", nil, f)
  self.grip = grip
  grip:SetSize(14, 14)
  grip:SetPoint("BOTTOMRIGHT", -3, 3)
  local gt = grip:CreateTexture(nil, "OVERLAY")
  gt:SetAllPoints()
  gt:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  UI.Track(gt):SetVertexColor(hex(C.muted))
  grip:SetShown(not UI.IsLocked() and not ns.db.settings.evMin)
  ns:Listen("LOCK_CHANGED", function(v) grip:SetShown(not v and not ns.db.settings.evMin) end)
  grip:SetScript("OnMouseDown", function(g)
    if UI.IsLocked() then return end
    if f.noMove then
      -- attached: sideways = width of the whole bar group, up/down = height of the chat
      local S = ns.db.settings
      local sc = f:GetEffectiveScale()
      local cx, cy = GetCursorPosition()
      local startW = ns.Overlays.minibar and ns.Overlays.minibar:GetWidth() or 372
      local startH = f:GetHeight()
      g.docking = true
      g:SetScript("OnUpdate", function()
        local x, y = GetCursorPosition()
        local w = math.floor(math.max(E.DOCK_MIN_W, math.min(E.DOCK_MAX_W, startW + (x - cx) / sc)))
        local h = math.floor(math.max(130, math.min(600, startH - (y - cy) / sc)))
        if w ~= S.evDockW then
          S.evDockW = w
          if ns.Tiles and ns.Tiles.holder then ns.Tiles:Layout() else ns.Overlays:FitMinibar() end
        end
        if h ~= S.evDockH then S.evDockH = h f:SetHeight(h) end
      end)
      return
    end
    f.sizing = true
    f:StartSizing("BOTTOMRIGHT")
  end)
  grip:SetScript("OnMouseUp", function(g)
    if g.docking then
      g.docking = nil
      g:SetScript("OnUpdate", nil)
      E:Redraw()
      return
    end
    if not f.sizing then return end
    f.sizing = nil
    f:StopMovingOrSizing()
    ns.db.settings.evSize = { w = math.floor(f:GetWidth()), h = math.floor(f:GetHeight()) }
    UI.RestorePos(f)
    E:Redraw()
  end)

  -- Toner seg ned når ingenting skjer, kommer fram ved musepeker/nye linjer
  self.idleAt = GetTime()
  f:SetScript("OnUpdate", function(self, el)
    self.acc = (self.acc or 0) + el
    if self.acc < 0.1 then return end
    self.acc = 0
    local active = self:IsMouseOver() or input.edit:HasFocus()
    if active then E.idleAt = GetTime() end
    local target = 1
    if not active and ns.db.settings.evFade and (GetTime() - E.idleAt) > 20 then target = 0.45 end
    local a = self:GetAlpha() or 1
    if math.abs(a - target) > 0.01 then self:SetAlpha(a + (target - a) * 0.25) end
  end)

  self:Redraw()
  if ns.db.settings.evMin then self:SetMinimized(true, true) end
  if ns.db.settings.evDocked then C_Timer.After(0.2, function() E:SetDocked(true) end) end
end

-- Fold to header / unfold. Keeps the header where it is on screen.
function E:SetMinimized(on, silent)
  local f = self.frame
  if not f then return end
  local S = ns.db.settings
  S.evMin = on and true or nil
  local top, left = f:GetTop(), f:GetLeft()
  local sz = S.evSize or { w = 380, h = 210 }
  for _, r in ipairs({ self.msg, self.input, self.sep, self.grip }) do
    if r then r:SetShown(not on) end
  end
  if self.grip and not on then self.grip:SetShown(not UI.IsLocked()) end
  for _, b in pairs(self.filterBtns or {}) do b:SetShown(not on and not f.noMove) end
  f:SetHeight(on and 28 or (f.noMove and (S.evDockH or sz.h)) or sz.h)
  if top and left and not silent and not f.noMove then
    -- re-anchor by the top-left corner so the header doesn't jump
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
    S.pos = S.pos or {}
    S.pos.eventwin = { point = "TOPLEFT", rel = "BOTTOMLEFT", x = math.floor(left + 0.5), y = math.floor(top + 0.5) }
  end
  if self.miniBtn then
    self.miniBtn.bar:SetSize(on and 8 or 10, on and 8 or 2)
  end
  if f.noMove and self.grip then self.grip:SetShown(not on and not UI.IsLocked()) end
  if ns.Overlays.UpdateGroup then ns.Overlays:UpdateGroup() end
  if not on then
    self.missed = 0
    self:Redraw()
  end
  self:UpdateCount()
  -- (1.4.50) in a battleground the feed area shows the objectives instead
  if ns.BGPanel then ns.BGPanel:Apply() end
end

function E:SetHeaderShown(on)
  if not self.head then return end
  self.head:SetHeight(on and 28 or 4)
  for _, w in ipairs({ self.logoIcon, self.title, self.closeBtn, self.dockBtn, self.miniBtn, self.sep }) do
    if w then w:SetShown(on) end
  end
  for _, b in pairs(self.filterBtns or {}) do b:SetShown(on) end
end

-- Docking: the window hangs under the bar (or the pinned cards), same width, one shared background
function E:SetDocked(on)
  ns.db.settings.evDocked = on and true or nil
  -- (detaching is done by Reanchor via the bar's UpdateGroup, after the bar lets go of us)
  if ns.Tiles and ns.Tiles.holder then ns.Tiles:Layout() elseif ns.Overlays.UpdateGroup then ns.Overlays:UpdateGroup() end
  if self.dockBtn then
    self.dockBtn.tooltip = on and "Detach from the Chillan? bar" or "Attach to the Chillan? bar"
  end
  self:Redraw()
end

E.DOCK_MIN_W, E.DOCK_MAX_W = 270, 700

-- called by the bar when its layout changes; returns true if the window is attached under `anchor`
function E:Reanchor(anchor)
  local f = self.frame
  if not f then return false end
  local m = ns.Overlays.minibar
  local want = ns.db.settings.evDocked and f:IsShown() and m and m:IsShown()
  if not want then
    if f.noMove then
      f.noMove = nil
      if self.count then self.count:Show() end
      if self.title then self.title:SetText("Chillan?") end
      self:SetHeaderShown(true)
      f.ofill, f.oline = C.window, C.line
      f:SetColors(C.window, C.line, UI.OverlayAlpha())
      if self.topLine then self.topLine:Hide() end
      self:FeedCard(false)
      -- back to the detached window's own size and place, whatever size it had while attached
      local sz = ns.db.settings.evSize or { w = 380, h = 210 }
      f:SetSize(sz.w, ns.db.settings.evMin and 28 or sz.h)
      UI.RestorePos(f)
      if self.grip then self.grip:SetShown(not UI.IsLocked() and not ns.db.settings.evMin) end
    end
    return false
  end
  f.noMove = true
  f.ofill, f.oline = nil, nil          -- the bar's background shows through
  f:SetColors(nil, nil)
  f:SetFrameLevel(m:GetFrameLevel() + 5)
  f:ClearAllPoints()
  f:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, 0)
  f:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, 0)
  local aw = anchor:GetWidth()
  if aw and aw > 0 then f:SetWidth(aw) end
  if not self.topLine then
    self.topLine = f:CreateTexture(nil, "ARTWORK")
    self.topLine:SetHeight(1)
    self.topLine:SetPoint("TOPLEFT", 8, 0)
    self.topLine:SetPoint("TOPRIGHT", -8, 0)
  end
  UI.Track(self.topLine):SetColorTexture(hex(C.line))
  self.topLine:SetShown(false)   -- (1.4.66) the feed is its own card now
  self:FeedCard(true)
  if self.count then self.count:Hide() end   -- the bar above already shows who's online
  if self.title then self.title:SetText("Gang feed") end   -- the bar above already says Chillan?
  -- Gang pulse (1.1.0): attached, the feed has no header – filters and buttons are in the bar's ⋯
  self:SetHeaderShown(false)
  ns.db.settings.evMin = nil
  -- attached height is remembered separately from the detached window's size
  local S = ns.db.settings
  -- (1.4.55) in PvP mode the battleground panel sets the height
  if ns.BGPanel and ns.BGPanel.on then
    ns.BGPanel:Fit()
  else
    f:SetHeight(S.evMin and 28 or (S.evDockH or (S.evSize and S.evSize.h) or 210))
    if self.grip then self.grip:SetShown(not UI.IsLocked() and not S.evMin) end
  end
  return true
end

-- (1.4.66) attached under the Pulse cards, the feed is a card too: "GANG FEED" in a light panel,
-- the write box under it
function E:FeedCard(on)
  local f = self.frame
  if not f or not self.msg then return end
  if on and not self.feedCard then
    local c = UI.Backplate(f, "Gang feed")
    c:ClearAllPoints()
    c:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -8)
    c:SetPoint("BOTTOMRIGHT", self.input, "TOPRIGHT", 14, 6)
    c.shouldShow = function() return f.noMove and not (ns.BGPanel and ns.BGPanel.on) and not ns.db.settings.evMin end
    self.feedCard = c
    -- (1.4.76) "all ▾" / "dungeon only ▾" on the right of the title, inside a dungeon or raid
    local sw = CreateFrame("Button", nil, f)
    sw:SetSize(96, 16)
    sw:SetPoint("RIGHT", f, "TOPRIGHT", -20, -(8 + 1 + (c.stripH or 22) / 2 - 1))
    sw.t = UI.Text(sw, 10, nil, C.dim)
    sw.t:SetPoint("RIGHT")
    sw:SetScript("OnClick", function()
      ns.db.settings.feedHere = not ns.db.settings.feedHere or nil
      E:Redraw() E:HereSwitch()
    end)
    sw:SetScript("OnEnter", function(b)
      b.t:SetTextColor(hex(C.text))
      GameTooltip:SetOwner(b, "ANCHOR_BOTTOM")
      GameTooltip:AddLine("Dungeon only", 1, 1, 1)
      GameTooltip:AddLine("While you're inside: gang chat and what your own group does. Everything else waits until you click back.", 0.8, 0.8, 0.8, true)
      GameTooltip:Show()
    end)
    sw:SetScript("OnLeave", function(b) b.t:SetTextColor(hex(C.dim)) GameTooltip:Hide() end)
    self.hereBtn = sw
  end
  local c = self.feedCard
  self.msg:ClearAllPoints()
  if self.msg.SetClipsChildren then self.msg:SetClipsChildren(true) end
  if on then
    self.msg:SetPoint("TOPLEFT", f, "TOPLEFT", 20, c.top)
    self.msg:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", -12, 8)
  else
    self.msg:SetPoint("TOPLEFT", self.sep, "BOTTOMLEFT", 2, -6)
    self.msg:SetPoint("BOTTOMRIGHT", self.input, "TOPRIGHT", 12, 6)
  end
  if c then c:SetShown(on and f:IsShown() and not (ns.BGPanel and ns.BGPanel.on) and not ns.db.settings.evMin) end
  self.feedCardOn = on
  self:HereSwitch()
end

-- the switch shows only on the feed card, inside a dungeon or raid
function E:HereSwitch()
  local b = self.hereBtn
  if not b then return end
  local m = ns.Pulse and ns.Pulse.Mode and ns.Pulse:Mode()
  local inside = m == "dungeon" or m == "raid"
  b.t:SetText(ns.db.settings.feedHere and "dungeon only ▼" or "all ▼")
  b:SetShown(self.feedCardOn and inside and self.frame:IsShown() and not ns.db.settings.evMin and true or false)
end

function E:UpdateCount()
  if not self.count then return end
  local n = ns.Window and ns.Window.OnlineCount and ns.Window:OnlineCount() or 0
  local paused = ns.PausedLabel and ns.PausedLabel()
  local txt = ns.Colorize("· ", C.dim) .. (paused and ns.Colorize(paused, C.muted) or ns.Colorize(n .. " online", n > 0 and C.green or C.muted))
  if ns.db.settings.evMin and (self.missed or 0) > 0 then
    txt = txt .. ns.Colorize("  · ", C.dim) .. ns.Colorize(self.missed .. " new", C.accent)
  end
  self.count:SetText(txt)
end

function E:Apply()
  if not self.frame then return end
  -- (1.5.9) raid mode: the feed folds to one line (UI/RaidMode.lua) until you open it
  local slim = ns.RaidMode and ns.RaidMode.Folded()
  self.frame:SetShown(ns.db.settings.eventFeed and ns.codeHash ~= nil and not slim)
  if ns.Overlays.UpdateGroup then ns.Overlays:UpdateGroup() end
end

-- right-click on the bar / minimap button: bring it back if hidden or folded, otherwise hide it
function E:ShowOrToggle()
  local S = ns.db.settings
  if not S.eventFeed then
    S.eventFeed = true
    self:Apply()
    if S.evMin then self:SetMinimized(false) end
  elseif S.evMin then
    self:SetMinimized(false)
  else
    S.eventFeed = false
    self:Apply()
  end
end

function E:Toggle()
  ns.db.settings.eventFeed = not ns.db.settings.eventFeed
  self:Apply()
end

-- Litt historikk ved innlogging så vinduet ikke er tomt
function E:Backfill()
  local items = {}
  for _, x in ipairs(ns.FeedEntries(ns.db.feed or {}, 1)) do items[#items + 1] = { t = x.t, kind = "ev", it = x.item, line = x.line, gid = x.gid } end
  for _, it in ipairs(ns.db.chat or {}) do items[#items + 1] = { t = it.t, kind = "chat", it = it } end
  table.sort(items, function(a, b) return a.t < b.t end)
  local cutoff = time() - 12 * 3600
  local added = 0
  local first = math.max(1, #items - 30)
  while first <= #items and items[first].t < cutoff do first = first + 1 end
  if first <= #items then
    ns.PushCapped(self.entries, { kind = "sep", text = ns.Colorize("·  ·  ·   earlier today   ·  ·  ·", "5A6067"), t = time() }, MAX_KEEP)
  end
  for i = first, #items do
    local x = items[i]
    if x.t >= cutoff then
      local ok, text = true, x.line
      if not text then ok, text = pcall(x.kind == "chat" and chatText or ns.FeedShort, x.it) end
      if ok and text then
        -- tidligere hendelser vises dempet, så de ikke ser ut som nye
        local e = { kind = x.kind, base = ns.Colorize(text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""), "7A8088"), t = x.t, item = x.kind == "ev" and x.it or nil, old = true, gid = x.gid, gkey = x.gid and x.it and ns.FeedGroupKey(x.it) or nil }
        e.text = render(e)
        ns.PushCapped(self.entries, e, MAX_KEEP)
        added = added + 1
      end
    end
  end

end

function E:Init()
  local S = ns.db.settings
  -- 0.6.0: hendelser flyttes fra vanlig chat til eget vindu
  if not ns.db.migr060 then
    S.chatMirror, S.activityMirror = false, false
    S.eventFeed, S.feedChat = true, true
    ns.db.migr060 = true
  end
  if S.evFade == nil then S.evFade = true end
  self:Backfill()
  self:Create()
  self:UpdateCount()
  self:Apply()

  ns:Listen("FEEDEVENT", function(text, item) E:Add("ev", text, nil, item) end)
  ns:Listen("ITEMINFO", function()
    for _, e in ipairs(E.entries) do
      if e.chatItem then e.base = chatText(e.chatItem) e.text = render(e)
      elseif e.item and e.item.kind == "LOOT" then e.base = ns.FeedShort(e.item) e.text = render(e) end
    end
    E:Redraw()
  end)
  ns:Listen("CHAT", function(item)
    if (ns.Now() - (item.t or 0)) > 120 then return end
    E:Add("chat", chatText(item), item.t, nil, item.pid)
    local last = E.entries[#E.entries]
    if last and last.kind == "chat" then last.chatItem = item end
  end)
  ns:Listen("REACTION", function(item, rp, char, idx) E:OnReaction(item, rp, char, idx) end)
  ns:Listen("CODE_CHANGED", function() E:Apply() end)
  C_Timer.NewTicker(10, function() E:UpdateCount() end)
end

-- (1.4.76) going in or out of a dungeon: the "dungeon only" switch and filter follow
ns:On("PLAYER_ENTERING_WORLD", function()
  C_Timer.After(1.5, function()
    if ns.EventWindow and ns.EventWindow.msg then ns.EventWindow:HereSwitch() ns.EventWindow:Redraw() end
  end)
end)
