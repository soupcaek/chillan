-- Chillan? – "Stats": race to 60, level over time, table and fun facts
local ADDON, ns = ...
local UI, C, hex = ns.UI, ns.C, ns.hex

ns:RegisterTab("stats", "Stats", "Board", function(tab)
  local RIGHT_W = 214
  local page = "overview"
  local histMode = "milestones"
  local mode = "week"
  local sortKey = "level"

  local left = CreateFrame("Frame", nil, tab)
  left:SetPoint("TOPLEFT", 16, -14)
  left:SetPoint("BOTTOMRIGHT", -RIGHT_W - 30, 14)

  -- Underfaner
  local pageBtns = {}
  local PAGES = { { "overview", "Overview" }, { "graph", "Progress" }, { "titles", "Titles" }, { "history", "History" }, { "legend", "Legend book" } }
  local pages = {}
  local function paintPages()
    for k, b in pairs(pageBtns) do
      local on = k == page
      b.panel:SetColors(on and C.active or nil, on and C.activeLine or C.inputLine)
      UI.Track(b.label):SetTextColor(hex(on and C.text or C.muted))
      b.style = { fill = on and C.active or nil, line = on and C.activeLine or C.inputLine, text = on and C.text or C.muted, hover = on and C.activeHover or C.card }
    end
    for k, f in pairs(pages) do f:SetShown(k == page) end
    -- (1.1.7) the side cards only on Overview; the other pages get the full width
    if tab.rightCol then
      tab.rightCol:SetShown(page == "table")
      left:SetPoint("BOTTOMRIGHT", page == "table" and (-RIGHT_W - 30) or -16, 14)
    end
  end
  local prev
  for _, def in ipairs(PAGES) do
    local b = UI.Button(left, 10, 28, def[2], "ghost", function() page = def[1] paintPages() tab:Refresh() end)
    b:SetWidth(b.label:GetStringWidth() + 22)
    if prev then b:SetPoint("LEFT", prev, "RIGHT", 6, 0) else b:SetPoint("TOPLEFT", 0, 2) end
    prev = b
    b:Hide()   -- (1.1.7) these pages are pills in the window's page bar now (Progress section)
  end

  local function newPage(key)
    local f = CreateFrame("Frame", nil, left)
    f:SetPoint("TOPLEFT", 0, 0)
    f:SetPoint("BOTTOMRIGHT", 0, 0)
    pages[key] = f
    return f
  end

  -------------------------------------------------------------------------
  -- 1) Race til 60
  -------------------------------------------------------------------------
  local medal = { C.gold, C.silver, C.bronze }
  local racePage = newPage("race")
  local function createRace(list)
    local row = CreateFrame("Button", nil, list)
    row.panel = UI.Panel(row, C.card, C.line, false)
    row.panel:SetAllPoints()
    row.panel:SetFrameLevel(row:GetFrameLevel())
    row.rank = UI.Text(row, 13, "bold", C.dim)
    row.rank:SetPoint("LEFT", 12, 0)
    row.name = UI.Text(row, 13, "semi", C.text)
    row.name:SetPoint("TOPLEFT", 38, -7)
    row.name:SetWidth(170)
    row.sub = UI.Text(row, 11, nil, C.muted)
    row.sub:SetPoint("BOTTOMLEFT", 38, 7)
    row.sub:SetWidth(170)
    row.lvl = UI.Text(row, 15, "bold", C.text)
    row.lvl:SetPoint("RIGHT", -12, 0)
    row.track = row:CreateTexture(nil, "ARTWORK")
    row.track:SetTexture(ns.TEX .. "RoundedSmall")
    UI.Track(row.track):SetVertexColor(hex(C.active))
    row.track:SetHeight(8)
    row.track:SetPoint("LEFT", 214, 0)
    row.track:SetPoint("RIGHT", -48, 0)
    row.bar = row:CreateTexture(nil, "OVERLAY")
    row.bar:SetTexture(ns.TEX .. "RoundedSmall")
    row.bar:SetHeight(8)
    row.bar:SetPoint("LEFT", row.track, "LEFT")
    row:SetScript("OnEnter", function(self)
      self.panel:SetColors(C.cardHover, C.line)
      if self.item then ns.Overlays:ShowProfile(self, self.item.pid) end
    end)
    row:SetScript("OnLeave", function(self) self.panel:SetColors(C.card, C.line) ns.Overlays:HideProfile() end)
    return row
  end
  local function updateRace(row, p, idx)
    local c = ns:PersonChar(p) or {}
    local lvl = ns:PersonMaxLevel(p)
    row.rank:SetText(idx)
    UI.Track(row.rank):SetTextColor(hex(medal[idx] or C.dim))
    row.name:SetText(ns:PersonLabelFull(p))
    local played = ns:PersonPlayed(p)
    row.sub:SetText((played > 0 and ("Played " .. ns.Duration(played)) or "Played: unknown") .. (p.pid == ns.pid and "  ·  you" or ""))
    row.lvl:SetText(lvl)
    row.bar:SetVertexColor(ns.ClassColor(c.class))
    local w = row.track:GetWidth()
    if not w or w <= 0 then w = 160 end
    row.bar:SetWidth(math.max(2, w * math.min(lvl, 60) / 60))
  end
  local raceList = UI.List(racePage, 42, 6, createRace, updateRace)
  raceList:SetAllPoints()
  raceList.emptyText = "No data yet."

  -------------------------------------------------------------------------
  -- 2) Level over tid (linjegraf)
  -------------------------------------------------------------------------
  local graphPage = newPage("graph")
  -- (1.4.82) the chart's settings: by date or by time played, alts too, who's hidden
  local function cs()
    ns.db.chart = ns.db.chart or { mode = 1, alts = false, hidden = {} }
    ns.db.chart.hidden = ns.db.chart.hidden or {}
    return ns.db.chart
  end
  local drawGraph
  local G = { series = {}, highlight = nil }
  local seg = UI.Seg(graphPage, { { "By date", "When each level came" }, { "By time played", "Hours played at each level: everyone starts at 0, the steepest line levelled fastest" },
    { "Speed", "Hours each level took (time played, smoothed over 3 levels): lower is faster. A ring marks each person's slowest level" } },
    function() return cs().mode end, function(i) cs().mode = i G.view = { 0, 1 } drawGraph() end, 24)
  seg:SetPoint("TOPLEFT", 0, 0)
  local alts = UI.Check(graphPage, "Alts too", function() return cs().alts end, function(v) cs().alts = v drawGraph() end)
  alts:SetWidth(110)
  alts:SetPoint("LEFT", seg, "RIGHT", 16, 0)
  local hint = UI.Text(graphPage, 11, nil, C.dim)
  hint:SetPoint("LEFT", alts, "RIGHT", 4, 0)
  G.HINT = "Click a name below to hide or show it · wheel to zoom, drag to move"
  hint:SetText(G.HINT)
  local zoomBtn = UI.Button(graphPage, 90, 22, "Reset zoom", "mkSec", function()
    G.view = { 0, 1 }
    drawGraph()
  end)
  zoomBtn:SetPoint("TOPRIGHT", 0, -1)
  zoomBtn:Hide()

  local graph = UI.Panel(graphPage, C.card, C.line, false)
  graph:SetPoint("TOPLEFT", 0, -32)
  graph:SetPoint("BOTTOMRIGHT", 0, 58)
  local plot = CreateFrame("Frame", nil, graph)
  plot:SetPoint("TOPLEFT", 36, -14)
  plot:SetPoint("BOTTOMRIGHT", -14, 26)
  local gridLines, gridLabels, legend = {}, {}, {}
  for i = 1, 7 do
    local g = plot:CreateTexture(nil, "BACKGROUND")
    UI.Track(g):SetColorTexture(hex(C.line))
    g:SetHeight(1)
    gridLines[i] = g
    local l = UI.Text(graph, 10, nil, C.dim)
    l:SetJustifyH("RIGHT")
    gridLabels[i] = l
  end
  local xStart = UI.Text(graph, 10, nil, C.dim)
  xStart:SetPoint("BOTTOMLEFT", plot, "BOTTOMLEFT", 0, -18)
  local xEnd = UI.Text(graph, 10, nil, C.dim)
  xEnd:SetPoint("BOTTOMRIGHT", plot, "BOTTOMRIGHT", 0, -18)
  xEnd:SetText("now")
  -- hours along the bottom in the time-played view
  local xTicks = {}
  for i = 1, 8 do
    local t = UI.Text(graph, 10, nil, C.dim)
    t:SetJustifyH("CENTER")
    xTicks[i] = t
  end
  local graphEmpty = UI.Text(graph, 12, nil, C.muted)
  graphEmpty:SetPoint("CENTER")
  graphEmpty:SetWordWrap(true)
  graphEmpty:SetWidth(320)
  graphEmpty:SetJustifyH("CENTER")
  graphEmpty:SetText("Fills in as you level")
  -- the legend: a name per line, click to hide or show it (six a row, up to three rows)
  local LEG = 18
  for i = 1, LEG do
    local b = CreateFrame("Button", nil, graphPage)
    b:SetHeight(16)
    b.t = UI.Text(b, 11, "semi", C.text)
    b.t:SetPoint("LEFT")
    b:SetScript("OnClick", function(self)
      if not self.key then return end
      local h = cs().hidden
      h[self.key] = not h[self.key] or nil
      drawGraph()
    end)
    b:Hide()
    legend[i] = b
  end

  -- one set of line segments per person, so a whole line can be highlighted on hover (1.1.0)
  local seriesLines = {}
  -- (1.4.82) lines are drawn on a layer clipped to the chart, so a zoomed line stops at the edge
  plot:SetClipsChildren(true)
  local clip = CreateFrame("Frame", nil, plot)
  clip:SetAllPoints()
  local function getLine(si, i)
    seriesLines[si] = seriesLines[si] or {}
    local ln = seriesLines[si][i]
    if not ln then
      ln = clip:CreateLine(nil, "ARTWORK")
      ln:SetThickness(2)
      seriesLines[si][i] = ln
    end
    return ln
  end
  local dots = {}
  local function getDot(i)
    local d = dots[i]
    if not d then
      d = clip:CreateTexture(nil, "OVERLAY")
      d:SetTexture(ns.TEX .. "Circle")
      d:SetSize(7, 7)
      dots[i] = d
    end
    return d
  end
  local hoverDot = plot:CreateTexture(nil, "OVERLAY", nil, 7)
  hoverDot:SetTexture(ns.TEX .. "Circle")
  hoverDot:SetSize(10, 10)
  hoverDot:Hide()
  -- (1.6.8) the hover snaps to a level: a guide line down through it
  local guide = plot:CreateTexture(nil, "OVERLAY", nil, 6)
  guide:SetWidth(1)
  guide:SetColorTexture(0.88, 0.69, 0.31, 0.55)
  guide:Hide()

  -- players of the same class get lighter/darker shades so their lines can be told apart
  local function shade(r, g, b, k)
    if k == 0 then return r, g, b end
    local f = ({ 0.45, -0.35, 0.7, -0.55 })[k] or 0
    if f > 0 then return r + (1 - r) * f, g + (1 - g) * f, b + (1 - b) * f end
    return r * (1 + f), g * (1 + f), b * (1 + f)
  end

  -- the points of the line: in time order, and only the latest run of the character (a character
  -- deleted and made again, or a broken sync, would otherwise draw a line going down)
  -- (1.4.82) x is the date, or the hours played at that level (points without it are left out)
  local function cleanPoints(hist, played)
    local pts = {}
    for _, h in ipairs(hist) do
      if h.t and h.l and (not played or tonumber(h.p)) then pts[#pts + 1] = { t = h.t, l = h.l, x = played and tonumber(h.p) or h.t } end
    end
    table.sort(pts, function(a, b) if a.t ~= b.t then return a.t < b.t end return a.l < b.l end)
    local start = 1
    for i = 2, #pts do if pts[i].l < pts[i - 1].l or pts[i].x < pts[i - 1].x then start = i end end
    local out = {}
    for i = start, #pts do out[#out + 1] = pts[i] end
    -- (1.1.7) a lone first point far below the next one (history that started late) draws a wall
    while #out >= 3 and out[2].l - out[1].l > 5 do table.remove(out, 1) end
    return out
  end

  local function paintHighlight()
    for si, s in ipairs(G.series) do
      local on = not G.highlight or G.highlight == si
      local a = (on and 1 or 0.18) * (s.alt and 0.8 or 1)
      for _, ln in ipairs(seriesLines[si] or {}) do
        if ln:IsShown() then
          ln:SetColorTexture(s.r, s.g, s.b, a)
          ln:SetThickness((G.highlight == si) and 3 or (s.alt and 1.5 or 2))
        end
      end
      if s.dot then s.dot:SetVertexColor(s.r, s.g, s.b, a) end
    end
  end

  local levelAt
  local function hoursText(sec) return tostring(math.floor(sec / 3600 + 0.5)) .. " h" end

  drawGraph = function()
    for _, list in pairs(seriesLines) do for _, ln in ipairs(list) do ln:Hide() end end
    for _, d in ipairs(dots) do d:Hide() end
    for _, lg in ipairs(legend) do lg:Hide() lg.key = nil end
    for _, t in ipairs(xTicks) do t:Hide() end
    seg:Refresh() alts:Refresh()
    G.series, G.highlight = {}, nil
    hoverDot:Hide()
    guide:Hide()
    local speed = cs().mode == 3
    hint:SetText(G.HINT)
    local played = cs().mode >= 2
    local hidden = cs().hidden
    local people = ns:SortedPeople()
    table.sort(people, function(a, b) return ns:PersonMaxLevel(a) > ns:PersonMaxLevel(b) end)
    local all, shown = {}, {}
    local classCount = {}
    local function add(p, c, key, isAlt, base)
      local pts = (c and c.hist) and cleanPoints(c.hist, played) or {}
      if #pts < 2 or #all >= LEG then return end
      local r, g, b
      if isAlt then
        -- an alt: a lighter shade of its owner's line, dashed
        r, g, b = base.r + (1 - base.r) * 0.45, base.g + (1 - base.g) * 0.45, base.b + (1 - base.b) * 0.45
      else
        local k = classCount[c.class or "?"] or 0
        classCount[c.class or "?"] = k + 1
        r, g, b = ns.ClassColor(c.class)
        r, g, b = shade(r, g, b, k)
      end
      local s = { p = p, c = c, pts = pts, r = r, g = g, b = b, key = key, alt = isAlt, hidden = hidden[key] and true or false }
      all[#all + 1] = s
      if not s.hidden then shown[#shown + 1] = s end
      return s
    end
    for _, p in ipairs(people) do
      local c = ns:PersonChar(p)
      -- bruk karakteren med høyest level
      for _, ch in pairs(p.chars) do if (ch.level or 0) > ((c and c.level) or 0) then c = ch end end
      local main = add(p, c, p.pid or tostring(p), false)
      if cs().alts and main then
        for k, ch in pairs(p.chars) do
          if ch ~= c then add(p, ch, (p.pid or tostring(p)) .. ":" .. tostring(k), true, main) end
        end
      end
    end
    -- the legend: everyone, hidden ones struck through; (1.4.82) names flow one after another and
    -- wrap to the next row when the row is full (fixed columns let long alt names run into each other)
    local rowW = graphPage:GetWidth()
    if not rowW or rowW <= 0 then rowW = 900 end
    local lx, lrow = 0, 0
    for i, s in ipairs(all) do
      local lg = legend[i]
      local hx = string.format("%02X%02X%02X", math.floor(s.r * 255), math.floor(s.g * 255), math.floor(s.b * 255))
      local name = s.alt and ((s.c.name or "?") .. " (" .. (ns:PersonAlias(s.p) or ns:PersonFirst(s.p)) .. ")") or (ns:PersonAlias(s.p) or ns:PersonFirst(s.p))
      local nowL = math.max(s.pts[#s.pts].l, tonumber(s.c.level) or 0)
      local mark = s.alt and "- -" or "—"
      if s.hidden then lg.t:SetText(ns.Colorize(mark .. " " .. name .. "  " .. nowL, C.dim))
      else lg.t:SetText(ns.Colorize(mark .. " " .. name .. "  " .. nowL, hx)) end
      if lg.t.SetStrikethrough then pcall(lg.t.SetStrikethrough, lg.t, s.hidden) end
      local w = math.ceil(lg.t:GetStringWidth()) + 4
      lg:SetWidth(w)
      if lx > 0 and lx + w > rowW then lx, lrow = 0, lrow + 1 end
      lg:ClearAllPoints()
      lg:SetPoint("BOTTOMLEFT", graphPage, "BOTTOMLEFT", lx, 38 - lrow * 18)
      lx = lx + w + 18
      lg.key = s.key
      lg:Show()
      s.legend = lg
    end
    if #shown == 0 then
      graphEmpty:SetText(#all > 0 and "Everyone is hidden: click a name below" or (played and "Fills in as you level (with time played)" or "Fills in as you level"))
      graphEmpty:Show()
      for i = 1, 7 do gridLines[i]:Hide() gridLabels[i]:Hide() end
      xStart:SetText("") xEnd:SetText("")
      return
    end
    graphEmpty:Hide()
    G.speed = speed
    if speed then return G.DrawSpeed(shown) end
    local xMin, xMax = nil, nil
    for _, s in ipairs(shown) do
      s.nowL = math.max(s.pts[#s.pts].l, tonumber(s.c.level) or 0)
      for _, h in ipairs(s.pts) do
        if not xMin or h.x < xMin then xMin = h.x end
      end
      -- the line goes on to now (date) or to the hours played now
      local endX = played and math.max(s.pts[#s.pts].x, tonumber(s.c.played) or 0) or ns.Now()
      s.endX = endX
      if not xMax or endX > xMax then xMax = endX end
      local pts = {}
      for _, h in ipairs(s.pts) do pts[#pts + 1] = h end
      pts[#pts + 1] = { x = endX, l = s.nowL, t = ns.Now() }
      s.draw = pts
    end
    if played then xMin = 0 end
    if xMax - xMin < 3600 then xMin = xMax - 3600 end
    -- (1.4.82) zoom: the part of the time you're looking at; the levels fit what's in it
    local span = xMax - xMin
    G.view = G.view or { 0, 1 }
    local vMin, vMax = xMin + G.view[1] * span, xMin + G.view[2] * span
    local zoomed = G.view[1] > 0.0001 or G.view[2] < 0.9999
    zoomBtn:SetShown(zoomed)
    local lMin, lMax = 60, 1
    for _, s in ipairs(shown) do
      for _, h in ipairs(s.draw) do
        if h.x >= vMin and h.x <= vMax then
          if h.l < lMin then lMin = h.l end
          if h.l > lMax then lMax = h.l end
        end
      end
      for _, edge in ipairs({ vMin, vMax }) do
        local l = levelAt(s, edge)
        if l then
          if l < lMin then lMin = l end
          if l > lMax then lMax = l end
        end
      end
    end
    if lMax < lMin then lMin, lMax = 1, 60 end
    local lStep = 10
    if zoomed then
      lStep = math.max(1, ns.MarketAxis and ns.MarketAxis.NiceStep(math.max(1, lMax - lMin), 5) or 5)
      lMin = math.max(1, math.floor(lMin / lStep) * lStep)
      lMax = math.min(60, math.ceil(lMax / lStep) * lStep)
    else
      lMin = math.max(1, math.floor((lMin - 1) / 10) * 10)
      lMax = math.min(60, math.ceil(lMax / 10) * 10)
    end
    if lMax <= lMin then lMax = lMin + lStep end
    local W, H = plot:GetWidth(), plot:GetHeight()
    if W <= 0 then W = 380 end
    if H <= 0 then H = 280 end
    if played then
      -- round hours along the bottom
      xStart:SetText("") xEnd:SetText("")
      local step = (ns.MarketAxis and ns.MarketAxis.NiceStep((vMax - vMin) / 3600, 6) or 10) * 3600
      local i = 0
      for v = math.ceil(vMin / step) * step, vMax, step do
        i = i + 1
        if i > #xTicks then break end
        local t = xTicks[i]
        t:ClearAllPoints()
        t:SetPoint("TOP", plot, "BOTTOMLEFT", (v - vMin) / (vMax - vMin) * W, -6)
        t:SetText(hoursText(v))
        t:Show()
      end
    else
      local fmt = (vMax - vMin) < 3 * 86400 and "%d.%m %H:%M" or "%d.%m"
      xStart:SetText(date(fmt, vMin))
      xEnd:SetText(G.view[2] >= 0.9999 and "now" or date(fmt, vMax))
    end
    G.xMin, G.xMax, G.lMin, G.lMax, G.W, G.H, G.played = vMin, vMax, lMin, lMax, W, H, played
    G.fullMin, G.fullMax = xMin, xMax
    -- rutenett for hvert 10. level (zoomed: rounder steps that fit)
    local gi = 0
    for lv = lMin, lMax, lStep do
      gi = gi + 1
      if gi <= 7 then
        local y = (lv - lMin) / (lMax - lMin) * H
        gridLines[gi]:ClearAllPoints()
        gridLines[gi]:SetPoint("BOTTOMLEFT", plot, "BOTTOMLEFT", 0, y)
        gridLines[gi]:SetPoint("BOTTOMRIGHT", plot, "BOTTOMRIGHT", 0, y)
        gridLines[gi]:Show()
        gridLabels[gi]:ClearAllPoints()
        gridLabels[gi]:SetPoint("RIGHT", plot, "BOTTOMLEFT", -8, y)
        gridLabels[gi]:SetText(lv)
        gridLabels[gi]:Show()
      end
    end
    for i = gi + 1, 7 do gridLines[i]:Hide() gridLabels[i]:Hide() end
    local function X(x) return (x - vMin) / (vMax - vMin) * W end
    local function Y(l) return (l - lMin) / (lMax - lMin) * H end
    for si, s in ipairs(shown) do
      local pts = s.draw
      local n = 0
      for i = 1, #pts - 1 do
        local a, bpt = pts[i], pts[i + 1]
        local ax, ay, bx, by = X(a.x), Y(a.l), X(bpt.x), Y(bpt.l)
        if bpt.x < vMin or a.x > vMax then
          -- outside the zoomed part: nothing to draw
        elseif s.alt then
          -- dashed: 6 px on, 4 px off along the segment
          local len = math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
          local d = 0
          while d < len do
            local e = math.min(len, d + 6)
            n = n + 1
            local ln = getLine(si, n)
            ln:SetStartPoint("BOTTOMLEFT", plot, ax + (bx - ax) * d / len, ay + (by - ay) * d / len)
            ln:SetEndPoint("BOTTOMLEFT", plot, ax + (bx - ax) * e / len, ay + (by - ay) * e / len)
            ln:Show()
            d = d + 10
          end
        else
          n = n + 1
          local ln = getLine(si, n)
          ln:SetStartPoint("BOTTOMLEFT", plot, ax, ay)
          ln:SetEndPoint("BOTTOMLEFT", plot, bx, by)
          ln:Show()
        end
      end
      -- a dot where the line ends (today's level)
      local d = getDot(si)
      d:ClearAllPoints()
      d:SetSize(7, 7)
      d:SetPoint("CENTER", plot, "BOTTOMLEFT", X(s.endX), Y(s.nowL))
      d:SetShown(s.endX >= vMin and s.endX <= vMax)
      s.dot = d
    end
    G.series = shown
    paintHighlight()
  end

  -- (1.6.8) Speed: hours each level took, from time played. A level-up from L to L+n spread over the
  -- n levels; smoothed over 3 levels (a /played that jumped, an AFK level); a ring on the slowest.
  function G.LevelHours(pts)
    local raw = {}
    for i = 1, #pts - 1 do
      local a, b = pts[i], pts[i + 1]
      local dl = math.floor(b.l) - math.floor(a.l)
      if dl > 0 and b.x > a.x then
        for L = math.floor(a.l), math.floor(b.l) - 1 do raw[L] = (b.x - a.x) / dl / 3600 end
      end
    end
    return raw, G.Smooth(raw)
  end
  function G.Smooth(raw)
    local sm = {}
    for L, _ in pairs(raw) do
      local sum, n = 0, 0
      for k = L - 1, L + 1 do if raw[k] then sum, n = sum + raw[k], n + 1 end end
      sm[L] = sum / n
    end
    return sm
  end
  local function median(t)
    if #t == 0 then return nil end
    table.sort(t)
    local m = math.floor((#t + 1) / 2)
    return #t % 2 == 1 and t[m] or (t[m] + t[m + 1]) / 2
  end
  -- (1.6.8) levels that can't be right are left out: a gap in someone's history (Chillan not running,
  -- a /played that didn't update) shows as one level taking 30+ hours, or several taking minutes.
  -- Judged against the gang's time for that level (3+ people), else against the person's own pace.
  function G.DropOdd(list)
    local byL = {}
    for _, s in ipairs(list) do for L, h in pairs(s.raw) do byL[L] = byL[L] or {} table.insert(byL[L], h) end end
    local gang = {}
    for L, t in pairs(byL) do if #t >= 3 then gang[L] = median(t) end end
    local dropped = 0
    for _, s in ipairs(list) do
      local own = {}
      for _, h in pairs(s.raw) do own[#own + 1] = h end
      local mine = median(own) or 0
      for L, h in pairs(s.raw) do
        local ref = gang[L] or mine
        if h < 0.05 or (ref > 0 and (h > ref * 3 or h < ref / 4)) then s.raw[L] = nil dropped = dropped + 1 end
      end
      s.sm = G.Smooth(s.raw)
    end
    return dropped
  end
  function G.DrawSpeed(shown)
    local lvMin, lvMax, hMax = nil, nil, 0
    for _, s in ipairs(shown) do s.raw, s.sm = G.LevelHours(s.pts) end
    G.dropped = G.DropOdd(shown)
    hint:SetText(G.dropped > 0 and (G.dropped .. (G.dropped == 1 and " level" or " levels") .. " that can't be right left out (gaps in someone's history) · wheel to zoom") or G.HINT)
    for _, s in ipairs(shown) do
      local d = {}
      for L, h in pairs(s.sm) do d[#d + 1] = { x = L, l = h } end
      table.sort(d, function(a, b) return a.x < b.x end)
      s.draw = d
      s.nowL = math.max(s.pts[#s.pts].l, tonumber(s.c.level) or 0)
      for _, h in ipairs(d) do
        if not lvMin or h.x < lvMin then lvMin = h.x end
        if not lvMax or h.x > lvMax then lvMax = h.x end
      end
    end
    if not lvMin then
      graphEmpty:SetText("Fills in as you level (with time played)")
      graphEmpty:Show()
      for i = 1, 7 do gridLines[i]:Hide() gridLabels[i]:Hide() end
      xStart:SetText("") xEnd:SetText("")
      G.series = {}
      return
    end
    if lvMax - lvMin < 2 then lvMin = lvMax - 2 end
    local span = lvMax - lvMin
    G.view = G.view or { 0, 1 }
    local vMin, vMax = lvMin + G.view[1] * span, lvMin + G.view[2] * span
    zoomBtn:SetShown(G.view[1] > 0.0001 or G.view[2] < 0.9999)
    for _, s in ipairs(shown) do
      for _, h in ipairs(s.draw) do if h.x >= vMin - 1 and h.x <= vMax + 1 and h.l > hMax then hMax = h.l end end
    end
    local step = ns.MarketAxis and ns.MarketAxis.NiceStep(math.max(0.5, hMax), 5) or 2
    if step <= 0 then step = 1 end
    hMax = math.max(step, math.ceil(hMax / step) * step)
    local W, H = plot:GetWidth(), plot:GetHeight()
    if W <= 0 then W = 380 end
    if H <= 0 then H = 280 end
    G.xMin, G.xMax, G.lMin, G.lMax, G.W, G.H, G.played = vMin, vMax, 0, hMax, W, H, false
    local gi = 0
    for v = 0, hMax + 0.001, step do
      gi = gi + 1
      if gi <= 7 then
        local y = v / hMax * H
        gridLines[gi]:ClearAllPoints()
        gridLines[gi]:SetPoint("BOTTOMLEFT", plot, "BOTTOMLEFT", 0, y)
        gridLines[gi]:SetPoint("BOTTOMRIGHT", plot, "BOTTOMRIGHT", 0, y)
        gridLines[gi]:Show()
        gridLabels[gi]:ClearAllPoints()
        gridLabels[gi]:SetPoint("RIGHT", plot, "BOTTOMLEFT", -8, y)
        gridLabels[gi]:SetText((v == math.floor(v) and tostring(v) or string.format("%.1f", v)) .. " h")
        gridLabels[gi]:Show()
      end
    end
    for i = gi + 1, 7 do gridLines[i]:Hide() gridLabels[i]:Hide() end
    xStart:SetText("") xEnd:SetText("")
    local lstep = ns.MarketAxis and ns.MarketAxis.NiceStep(math.max(1, vMax - vMin), 7) or 5
    lstep = math.max(1, math.floor(lstep))
    local i = 0
    for v = math.ceil(vMin / lstep) * lstep, vMax, lstep do
      i = i + 1
      if i > #xTicks then break end
      local t = xTicks[i]
      t:ClearAllPoints()
      t:SetPoint("TOP", plot, "BOTTOMLEFT", (v - vMin) / (vMax - vMin) * W, -6)
      t:SetText("lvl " .. v)
      t:Show()
    end
    local function X(x) return (x - vMin) / (vMax - vMin) * W end
    local function Y(h) return h / hMax * H end
    for si, s in ipairs(shown) do
      local n = 0
      local pts = s.draw
      for k = 1, #pts - 1 do
        local a, b = pts[k], pts[k + 1]
        -- a gap in the data (levels with no time played) isn't bridged
        if b.x - a.x == 1 and not (b.x < vMin or a.x > vMax) then
          n = n + 1
          local ln = getLine(si, n)
          ln:SetStartPoint("BOTTOMLEFT", plot, X(a.x), Y(a.l))
          ln:SetEndPoint("BOTTOMLEFT", plot, X(b.x), Y(b.l))
          ln:Show()
        end
      end
      -- the ring on their slowest level
      local slow, sh
      for L, h in pairs(s.raw) do if not sh or h > sh then slow, sh = L, h end end
      local d = getDot(si)
      d:ClearAllPoints()
      if slow and s.sm[slow] then
        d:SetSize(9, 9)
        d:SetPoint("CENTER", plot, "BOTTOMLEFT", X(slow), Y(s.sm[slow]))
        d:SetShown(slow >= vMin and slow <= vMax)
      else d:Hide() end
      s.dot, s.slow = d, slow
    end
    G.series = shown
    paintHighlight()
  end
  -- the time each shown series reached level L (its first point at or past it)
  local function reachedAt(s, L)
    for _, h in ipairs(s.pts) do if h.l >= L then return h.x end end
  end

  G.plot, G.guide = plot, guide
  tab.chart = { legend = legend, G = G, ticks = xTicks, draw = function() drawGraph() end, empty = graphEmpty }

  -- level of a series at x (straight line between dings, like the drawing)
  levelAt = function(s, x)
    local pts = s.draw
    if not pts or x < pts[1].x then return nil end
    for i = 1, #pts - 1 do
      local a, b = pts[i], pts[i + 1]
      if x <= b.x then
        if b.x == a.x then return b.l end
        return a.l + (b.l - a.l) * (x - a.x) / (b.x - a.x)
      end
    end
    return pts[#pts].l
  end

  -- hover: the line nearest the cursor lights up, the rest fade, and a tooltip says who and when
  plot:EnableMouse(true)
  -- (1.4.82) zoom: the wheel zooms in and out where the mouse is; drag sideways to move
  local function cursorX(self)
    local cx = GetCursorPosition()
    return cx / self:GetEffectiveScale() - (self:GetLeft() or 0)
  end
  function G.Zoom(f, delta)
    G.view = G.view or { 0, 1 }
    local a, b = G.view[1], G.view[2]
    local span = b - a
    local ns2 = math.max(0.02, math.min(1, span * (delta > 0 and 0.75 or 1 / 0.75)))
    local c = a + f * span
    a = c - f * ns2
    if a < 0 then a = 0 end
    if a + ns2 > 1 then a = 1 - ns2 end
    G.view = { a, a + ns2 }
    drawGraph()
  end
  function G.Pan(a0, b0, dxFrac)
    local span = b0 - a0
    local a = math.max(0, math.min(1 - span, a0 - dxFrac * span))
    G.view = { a, a + span }
    drawGraph()
  end
  plot:EnableMouseWheel(true)
  plot:SetScript("OnMouseWheel", function(self, delta)
    if not G.W or #G.series == 0 then return end
    G.Zoom(math.max(0, math.min(1, cursorX(self) / G.W)), delta)
  end)
  plot:SetScript("OnMouseDown", function(self, btn)
    if btn == "LeftButton" and G.view and (G.view[2] - G.view[1]) < 0.999 then
      G.drag = { x = cursorX(self), a = G.view[1], b = G.view[2], moved = 0 }
    end
  end)
  plot:SetScript("OnMouseUp", function() G.drag = nil end)
  plot:SetScript("OnUpdate", function(self)
    if G.drag then
      if not IsMouseButtonDown or not IsMouseButtonDown("LeftButton") then G.drag = nil
      else
        local dx = cursorX(self) - G.drag.x
        if math.abs(dx - G.drag.moved) >= 2 and G.W then
          G.drag.moved = dx
          G.Pan(G.drag.a, G.drag.b, dx / G.W)
        end
        return
      end
    end
    if not self:IsMouseOver() or #G.series == 0 or not G.W then
      if G.highlight or guide:IsShown() then G.highlight = nil paintHighlight() hoverDot:Hide() guide:Hide() GameTooltip:Hide() end
      return
    end
    local scale = self:GetEffectiveScale()
    local cx, cy = GetCursorPosition()
    local mx = cx / scale - self:GetLeft()
    local my = cy / scale - self:GetBottom()
    local function off()
      if G.highlight then G.highlight = nil paintHighlight() end
      hoverDot:Hide() guide:Hide() GameTooltip:Hide()
    end
    local function nameOf(s) return (ns:PersonAlias(s.p) or ns:PersonFirst(s.p)) end
    local function rgbHex(s) return string.format("%02X%02X%02X", math.floor(s.r * 255), math.floor(s.g * 255), math.floor(s.b * 255)) end
    local function X(x) return (x - G.xMin) / (G.xMax - G.xMin) * G.W end
    local function Y(l) return (l - G.lMin) / (G.lMax - G.lMin) * G.H end
    -- (1.6.8) Speed: snap to the nearest level; everyone at that level, fastest first
    if G.speed then
      local L = math.floor(G.xMin + (mx / G.W) * (G.xMax - G.xMin) + 0.5)
      local best, bestD
      local rows = {}
      for si, s in ipairs(G.series) do
        local h = s.sm and s.sm[L]
        if h then
          rows[#rows + 1] = { s = s, h = h }
          local d = math.abs(Y(h) - my)
          if not bestD or d < bestD then best, bestD = si, d end
        end
      end
      if not best then off() return end
      if best ~= G.highlight then G.highlight = best paintHighlight() end
      local s = G.series[best]
      guide:ClearAllPoints()
      guide:SetPoint("TOP", self, "BOTTOMLEFT", X(L), G.H)
      guide:SetPoint("BOTTOM", self, "BOTTOMLEFT", X(L), 0)
      guide:Show()
      hoverDot:ClearAllPoints()
      hoverDot:SetPoint("CENTER", self, "BOTTOMLEFT", X(L), Y(s.sm[L]))
      hoverDot:SetVertexColor(s.r, s.g, s.b, 1)
      hoverDot:Show()
      table.sort(rows, function(a, b) return a.h < b.h end)
      GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
      GameTooltip:AddLine("Level " .. L .. " → " .. (L + 1), 1, 1, 1)
      for k, r in ipairs(rows) do
        local mine = r.s == s
        GameTooltip:AddDoubleLine(ns.Colorize(k .. ". " .. nameOf(r.s), rgbHex(r.s)) .. (r.s.slow == L and "  |cff9CA4AD(slowest)|r" or ""),
          string.format("%.1f h", r.h), 1, 1, 1, mine and 1 or 0.8, mine and 1 or 0.8, mine and 1 or 0.8)
      end
      GameTooltip:AddLine("smoothed over 3 levels", 0.52, 0.55, 0.57)
      GameTooltip:Show()
      return
    end
    -- (1.6.8) the nearest level-up dot (the flat line at 60 is easy to hit), else the line under the cursor
    local x = G.xMin + (mx / G.W) * (G.xMax - G.xMin)
    local best, bestD, bestL, bestX
    for si, s in ipairs(G.series) do
      for _, h in ipairs(s.pts) do
        if h.x >= G.xMin and h.x <= G.xMax then
          local dx, dy = X(h.x) - mx, Y(h.l) - my
          local d = math.sqrt(dx * dx + dy * dy)
          if d <= 28 and (not bestD or d < bestD) then best, bestD, bestL, bestX = si, d, h.l, h.x end
        end
      end
    end
    local snapped = best ~= nil
    if not snapped then
      for si, s in ipairs(G.series) do
        local l = levelAt(s, x)
        if l then
          local d = math.abs(Y(l) - my)
          if not bestD or d < bestD then best, bestD, bestL, bestX = si, d, l, x end
        end
      end
      if not best or bestD > 24 then off() return end
    end
    if best ~= G.highlight then G.highlight = best paintHighlight() end
    local s = G.series[best]
    hoverDot:ClearAllPoints()
    hoverDot:SetPoint("CENTER", self, "BOTTOMLEFT", X(bestX), Y(bestL))
    hoverDot:SetVertexColor(s.r, s.g, s.b, 1)
    hoverDot:Show()
    if snapped then
      guide:ClearAllPoints()
      guide:SetPoint("TOP", self, "BOTTOMLEFT", X(bestX), G.H)
      guide:SetPoint("BOTTOM", self, "BOTTOMLEFT", X(bestX), 0)
      guide:Show()
    else guide:Hide() end
    local L = math.floor(bestL)
    GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
    GameTooltip:AddLine(nameOf(s) .. (s.c.name and ("  (" .. s.c.name .. ")") or ""), s.r, s.g, s.b)
    if G.played then
      GameTooltip:AddLine("Level " .. L .. " after " .. hoursText(bestX) .. " played", 0.85, 0.87, 0.9)
    else
      GameTooltip:AddLine("Level " .. L .. " on " .. date("%d.%m %H:%M", math.floor(bestX)), 0.85, 0.87, 0.9)
    end
    -- everyone's time to that level, fastest (or first) first
    if snapped then
      local rows = {}
      for _, o in ipairs(G.series) do
        local at = reachedAt(o, L)
        if at then rows[#rows + 1] = { s = o, at = at } end
      end
      table.sort(rows, function(a, b) return a.at < b.at end)
      if #rows > 1 then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(G.played and ("Everyone to " .. L) or ("First to " .. L), 0.6, 0.63, 0.66)
        for k, r in ipairs(rows) do
          local mine = r.s == s
          GameTooltip:AddDoubleLine(ns.Colorize(k .. ". " .. nameOf(r.s), rgbHex(r.s)),
            G.played and hoursText(r.at) or date("%d.%m", math.floor(r.at)), 1, 1, 1, mine and 1 or 0.8, mine and 1 or 0.8, mine and 1 or 0.8)
        end
      end
    else
      GameTooltip:AddLine("Now level " .. (s.nowL or s.pts[#s.pts].l), 0.6, 0.63, 0.66)
    end
    GameTooltip:Show()
  end)

  -------------------------------------------------------------------------
  -- 3) Tabell (sorterbar, uke/totalt)
  -------------------------------------------------------------------------
  local tablePage = newPage("table")
  local COLS = {
    { key = "rank", label = "#", w = 24 },
    { key = "name", label = "Player", w = 0 },
    { key = "level", label = "Lvl", w = 34, tip = "Highest character level" },
    { key = "quests", label = "Quests", w = 48, tip = "Quests completed" },
    { key = "gold", label = "Gold", w = 50, tip = "Gold earned (looted, quest rewards, sales)" },
    { key = "kills", label = "PvP", w = 34, tip = "PvP kills (honorable kills)" },
    { key = "deaths", label = "Died", w = 34, tip = "Deaths" },
    { key = "points", label = "Pts", w = 40, tip = "Achievement points from the Trophies tab:\nBronze 5 · Silver 10 · Gold 25 · Legendary 50\n(always all-time, not just this week)" },
  }
  -- (1.4.65) your own numbers as tiles with coloured tops (the canvas), above the table
  local OV_TOP = 0
  local ovPage = newPage("overview")
  local ovTiles = {}
  local tileDefs = {
    { "Online", "played", C.accent, function(v) return ns.Duration(v) end },
    { "Levels", "levels", "6FA8F2", function(v) return (v > 0 and "+" or "") .. v end },
    { "Gold", "gold earned", C.amber, function(v) return ns.Money(math.floor(v / 10000) * 10000) end },
    { "Deaths", "deaths", C.red, function(v) return tostring(v) end },
  }
  for i, d in ipairs(tileDefs) do
    local t = UI.Panel(ovPage, C.panel or C.card, C.border or C.line)
    t:SetHeight(58)
    t.acc = UI.Track(t:CreateTexture(nil, "ARTWORK"))
    t.acc:SetColorTexture(hex(d[3]))
    t.acc:SetPoint("TOPLEFT", 4, 0) t.acc:SetPoint("BOTTOMRIGHT", t, "TOPRIGHT", -4, -2)
    t.v = UI.Text(t, 18, "bold", C.text)
    t.v:SetPoint("TOPLEFT", 12, -11)
    t.k = UI.Text(t, 11, nil, C.muted)
    t.k:SetPoint("TOPLEFT", 12, -35)
    ovTiles[i] = t
  end
  local function placeTiles(w)
    local tw = math.floor(((w and w > 100 and w or 600) - 30) / 4)
    for i, t in ipairs(ovTiles) do
      t:ClearAllPoints()
      t:SetPoint("TOPLEFT", (i - 1) * (tw + 10), 0)
      t:SetWidth(tw)
    end
  end
  ovPage:HookScript("OnSizeChanged", function(self, w) placeTiles(w) end)
  -- (1.4.70) the whole gang's week, like the chart and the top list beside it (the tiles showed only
  -- your own numbers, so they never matched the list). Each person once, alts and installs merged.
  local function paintTiles()
    placeTiles(ovPage:GetWidth())
    local people = ns:SortedPeople()   -- the same people as the top list
    for i, d in ipairs(tileDefs) do
      local v = 0
      for _, p in ipairs(people) do v = v + (ns:WeekStat(p, d[1]) or 0) end
      ovTiles[i].v:SetText(d[4](v))
      ovTiles[i].k:SetText("gang · " .. d[2] .. " this week")
    end
  end

  -- (1.4.66) Overview as on the canvas: the tiles, the week by day, the top list, this week's titles
  local METRICS = {
    { "Online", "Online", "online time", function(v) return ns.Duration(v) end },
    { "Levels", "Levels", "levels", function(v) return tostring(v) end },
    { "Gold", "Gold", "gold earned", function(v) return ns.Money(math.floor(v / 10000) * 10000) end },
    { "Kills", "Kills", "PvP kills", function(v) return tostring(v) end },
  }
  local metric = 1
  local chartP = UI.Section(ovPage, "Online time · this week")
  chartP:SetPoint("TOPLEFT", 0, -70)
  chartP:SetPoint("BOTTOMRIGHT", ovPage, "BOTTOMRIGHT", -330, 64)
  local topP = UI.Section(ovPage, "Top this week")
  topP:SetPoint("TOPLEFT", chartP, "TOPRIGHT", 12, 0)
  topP:SetPoint("BOTTOMRIGHT", ovPage, "BOTTOMRIGHT", 0, 64)
  local titlesP = UI.Section(ovPage, "Titles this week")
  titlesP:SetPoint("BOTTOMLEFT", 0, 0)
  titlesP:SetPoint("BOTTOMRIGHT", 0, 0)
  titlesP:FitBody(20)
  local mseg = UI.Seg(chartP, { "Online", "Levels", "Gold", "Kills" }, function() return metric end, function(i) metric = i tab:Refresh() end, 22)
  mseg:SetPoint("RIGHT", chartP, "TOPRIGHT", -8, -(1 + chartP.stripH / 2))
  local bars = {}
  for i = 1, 7 do
    local b = {}
    b.bar = UI.Panel(chartP.body, C.border, nil, 3)
    b.day = UI.Text(chartP.body, 10, nil, C.dim)
    b.day:SetJustifyH("CENTER")
    b.val = UI.Text(chartP.body, 10, nil, C.muted)
    b.val:SetJustifyH("CENTER")
    bars[i] = b
  end
  local chartEmpty = UI.Text(chartP.body, 11, nil, C.dim)
  chartEmpty:SetPoint("TOP", 0, -2)
  local DAYS = { "Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun" }
  local function drawChart()
    local m = METRICS[metric]
    chartP:SetTitle(m[3] .. " · this week")
    local series = ns.St and ns.St.DaySeries and ns.St:DaySeries(m[1]) or {}
    local w, h = chartP.body:GetWidth(), chartP.body:GetHeight()
    if not w or w < 50 then w = 400 end
    if not h or h < 50 then h = 150 end
    local maxV, known = 0, 0
    for _, d in ipairs(series) do if d.known then known = known + 1 maxV = math.max(maxV, d.value) end end
    local slot = w / 7
    local bw = math.min(26, math.floor(slot * 0.5))
    local plotH = math.min(180, h - 18 - 40)   -- (1.4.68) room above the tallest bar; never a wall of bar
    local today = (tonumber(date("%w")) + 6) % 7 + 1
    for i, b in ipairs(bars) do
      local d = series[i] or {}
      local bh = (d.known and maxV > 0) and math.max(2, math.floor(plotH * d.value / maxV)) or 2
      local x = math.floor((i - 0.5) * slot - bw / 2)
      b.bar:ClearAllPoints()
      b.bar:SetPoint("BOTTOMLEFT", x, 18)
      b.bar:SetSize(bw, bh)
      b.bar:SetColors(i == today and C.accent or C.border, nil)
      b.bar:SetAlpha(d.future and 0.35 or 1)
      b.day:ClearAllPoints()
      b.day:SetPoint("BOTTOM", chartP.body, "BOTTOMLEFT", math.floor((i - 0.5) * slot), 2)
      b.day:SetText(DAYS[i])
      b.val:ClearAllPoints()
      b.val:SetPoint("BOTTOM", b.bar, "TOP", 0, 3)
      b.val:SetText((d.known and d.value > 0) and m[4](d.value) or "")
    end
    chartEmpty:SetText(known <= 1 and "Day by day from today on – the bars fill in as the week goes" or "")
  end
  local topRows = {}
  for i = 1, 10 do
    local r = {}
    r.n = UI.Text(topP.body, 12, "bold", C.dim)
    r.name = UI.Text(topP.body, 12, "semi", C.text)
    r.v = UI.Text(topP.body, 12, nil, C.text)
    r.v:SetJustifyH("RIGHT")
    r.track = UI.Panel(topP.body, C.active, nil, 3)
    r.fill = UI.Panel(r.track, C.accent, nil, 3)
    r.fill:SetPoint("TOPLEFT") r.fill:SetPoint("BOTTOMLEFT")
    topRows[i] = r
  end
  local function drawTop()
    local m = METRICS[metric]
    topP:SetTitle("Top this week · " .. m[2])
    local list = {}
    for _, p in ipairs(ns:SortedPeople()) do
      local v = ns:WeekStat(p, m[1]) or 0
      if v > 0 then list[#list + 1] = { p = p, v = v } end
    end
    table.sort(list, function(a, b) return a.v > b.v end)
    topP.right:SetText(list[1] and ("Crown: " .. m[4](list[1].v)) or "")
    local w = topP.body:GetWidth()
    if not w or w < 50 then w = 280 end
    local fit = math.max(3, math.floor(((topP.body:GetHeight() or 130) + 12) / 26))
    for i, r in ipairs(topRows) do
      local e = i <= fit and list[i]
      local y = -(i - 1) * 26
      r.n:ClearAllPoints() r.n:SetPoint("TOPLEFT", 0, y)
      r.name:ClearAllPoints() r.name:SetPoint("TOPLEFT", 16, y)
      r.v:ClearAllPoints() r.v:SetPoint("TOPRIGHT", 0, y)
      r.track:ClearAllPoints()
      r.track:SetPoint("LEFT", topP.body, "TOPLEFT", 100, y - 7)
      r.track:SetSize(math.max(20, w - 100 - 64), 6)
      if e then
        local c = ns:PersonChar(e.p) or {}
        r.n:SetText(i) r.n:SetTextColor(hex(i == 1 and C.accent or C.dim))
        r.name:SetText(ns.Colorize(ns:PersonFirst(e.p) or c.name or "?", ns.ClassHex(c.class)))
        r.v:SetText(m[4](e.v))
        r.fill:SetWidth(math.max(3, (w - 164) * e.v / list[1].v))
        r.fill:SetColors(i == 1 and C.accent or C.btnLine or C.activeLine, nil)
        for _, x in ipairs({ r.n, r.name, r.v, r.track }) do x:Show() end
      else
        for _, x in ipairs({ r.n, r.name, r.v, r.track }) do x:Hide() end
      end
    end
  end
  local pills = {}
  local function drawTitles()
    for _, pl in ipairs(pills) do pl:Hide() end
    local cur = ns.Titles and ns.Titles:Current() or {}
    local x, n = 0, 0
    local w = titlesP.body:GetWidth() or 600
    for _, def in ipairs(ns.Titles and ns.Titles.DEFS or {}) do
      local h = cur[def.key]
      local pid = h and h.pid
      if not pid and ns.db.titlesWeek == ns.WeekKey() then pid = (ns.db.titles or {})[def.key] end
      local p = type(pid) == "string" and ns.db.people[pid]
      if p then
        n = n + 1
        local pl = pills[n] or UI.Pill(titlesP.body)
        pills[n] = pl
        pl:Set((ns:PersonFirst(p) or "?") .. " · " .. def.name, def.color)
        -- (1.4.70) hover: what the title means and the number behind it
        pl:EnableMouse(true)
        pl.def, pl.holder = def, h
        if not pl.hooked then
          pl.hooked = true
          pl:SetScript("OnEnter", function(self)
            local d = self.def
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(d.name, hex(d.color))
            GameTooltip:AddLine((d.desc or ""):gsub("^%l", string.upper), 0.85, 0.85, 0.9, true)
            local hv = self.holder
            if hv and hv.value and ns.Titles.Format then
              GameTooltip:AddLine(" ")
              GameTooltip:AddDoubleLine(ns:PersonFirst(ns.db.people[hv.pid]) or "?", ns.Titles:Format(d, hv.value), 1, 1, 1, 1, 1, 1)
            end
            GameTooltip:Show()
          end)
          pl:SetScript("OnLeave", function() GameTooltip:Hide() end)
        end
        if x + pl:GetWidth() > w then break end
        pl:ClearAllPoints()
        pl:SetPoint("LEFT", titlesP.body, "LEFT", x, 0)
        pl:Show()
        x = x + pl:GetWidth() + 8
      end
    end
    titlesP.right:SetText(n == 0 and "nobody holds one yet" or "")
  end
  function tab:DrawOverview()
    paintTiles() drawChart() drawTop() drawTitles() mseg:Refresh()
  end
  ovPage:HookScript("OnSizeChanged", function() if page == "overview" then C_Timer.After(0, function() tab:DrawOverview() end) end end)
  local seg = UI.Panel(tablePage, C.input, C.inputLine, true)
  seg:SetSize(170, 28)
  seg:SetPoint("TOPRIGHT", 0, -OV_TOP)
  local segBtns = {}
  local function paintSeg()
    for k, b in pairs(segBtns) do
      local on = k == mode
      b.panel:SetColors(on and C.activeHover or nil, nil)
      UI.Track(b.label):SetTextColor(hex(on and C.text or C.muted))
      b.style = { fill = on and C.activeHover or nil, text = on and C.text or C.muted, hover = C.cardHover }
    end
  end
  for i, def in ipairs({ { "week", "This week" }, { "total", "Total" } }) do
    local b = UI.Button(seg, 82, 22, def[2], "nav", function() mode = def[1] paintSeg() tab:Refresh() end)
    b:SetPoint("LEFT", 3 + (i - 1) * 83, 0)
    segBtns[def[1]] = b
  end
  paintSeg()
  local sortHint = UI.Text(tablePage, 11, nil, C.dim)
  sortHint:SetPoint("LEFT", 0, 0)
  sortHint:SetPoint("TOP", seg, "TOP", 0, -8)
  sortHint:SetText("Click a column to sort")

  local function layoutCols(parent, cells)
    local rightX = -10
    for i = #COLS, 3, -1 do
      local col = COLS[i]
      cells[col.key]:ClearAllPoints()
      cells[col.key]:SetPoint("RIGHT", parent, "RIGHT", rightX, 0)
      cells[col.key]:SetWidth(col.w)
      cells[col.key]:SetJustifyH("RIGHT")
      rightX = rightX - col.w - 6
    end
    cells.rank:ClearAllPoints()
    cells.rank:SetPoint("LEFT", parent, "LEFT", 10, 0)
    cells.rank:SetWidth(COLS[1].w)
    cells.name:ClearAllPoints()
    cells.name:SetPoint("LEFT", parent, "LEFT", 40, 0)
    cells.name:SetPoint("RIGHT", parent, "RIGHT", rightX, 0)
  end
  local header = CreateFrame("Frame", nil, tablePage)
  header:SetPoint("TOPLEFT", 0, -38 - OV_TOP)
  header:SetPoint("TOPRIGHT", -6, -38 - OV_TOP)
  header:SetHeight(16)
  local headerTexts = {}
  for _, col in ipairs(COLS) do
    local t = UI.Text(header, 10, "semi", C.dim)
    t:SetText(col.label:upper())
    headerTexts[col.key] = t
    if col.key ~= "rank" and col.key ~= "name" then
      local hit = CreateFrame("Button", nil, header)
      hit:SetAllPoints(t)
      hit:SetScript("OnClick", function() sortKey = col.key tab:Refresh() end)
      hit:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(col.tip or col.label)
        GameTooltip:AddLine("Click to sort", 0.6, 0.63, 0.66)
        GameTooltip:Show()
      end)
      hit:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
  end
  layoutCols(header, headerTexts)

  local function value(p, key)
    if key == "level" then return ns:PersonMaxLevel(p) end
    if key == "points" then return ns.Ach:Points(p.pid) end
    local map = { quests = "Quests", gold = "Gold", kills = "Kills", deaths = "Deaths" }
    local k = map[key]
    if not k then return 0 end
    return mode == "week" and ns:WeekStat(p, k) or ns:TotalStat(p, k)
  end

  local function createRow(list)
    local row = CreateFrame("Button", nil, list)
    row.panel = UI.Panel(row, C.card, C.line, false)
    row.panel:SetAllPoints()
    row.panel:SetFrameLevel(row:GetFrameLevel())
    row.cells = {}
    row.cells.rank = UI.Text(row, 13, "bold", C.dim)
    row.cells.name = UI.Text(row, 13, "semi", C.text)
    for _, k in ipairs({ "level", "quests", "gold", "kills", "deaths", "points" }) do row.cells[k] = UI.Text(row, 12, nil, C.text2) end
    layoutCols(row, row.cells)
    -- race to 60: thin level bar under the name
    row.cells.name:ClearAllPoints()
    row.cells.name:SetPoint("TOPLEFT", row, "TOPLEFT", 40, -5)
    row.cells.name:SetPoint("RIGHT", row.cells.level, "LEFT", -8, 0)
    row.track = row:CreateTexture(nil, "ARTWORK")
    row.track:SetTexture(ns.TEX .. "RoundedSmall")
    UI.Track(row.track):SetVertexColor(hex(C.active))
    row.track:SetHeight(4)
    row.track:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 40, 7)
    row.track:SetWidth(120)
    row.bar = row:CreateTexture(nil, "OVERLAY")
    row.bar:SetTexture(ns.TEX .. "RoundedSmall")
    row.bar:SetHeight(4)
    row.bar:SetPoint("LEFT", row.track, "LEFT")
    row:SetScript("OnEnter", function(self)
      self.panel:SetColors(C.cardHover, C.line)
      if self.item then ns.Overlays:ShowProfile(self, self.item.pid) end
    end)
    row:SetScript("OnLeave", function(self) self.panel:SetColors(C.card, C.line) ns.Overlays:HideProfile() end)
    return row
  end
  local function updateRow(row, p, idx)
    local c = ns:PersonChar(p) or {}
    row.cells.rank:SetText(idx)
    UI.Track(row.cells.rank):SetTextColor(hex(medal[idx] or C.dim))
    row.cells.name:SetText(ns:ShortWho(p))   -- alias in class colour (full name on hover)
    row.cells.level:SetText(ns:PersonMaxLevel(p))
    row.cells.quests:SetText(math.floor(value(p, "quests")))
    row.cells.gold:SetText(math.floor(value(p, "gold") / 10000) .. "g")
    row.cells.kills:SetText(math.floor(value(p, "kills")))
    row.cells.deaths:SetText(math.floor(value(p, "deaths")))
    row.cells.points:SetText(ns.Ach:Points(p.pid))
    local lvl = ns:PersonMaxLevel(p) or 1
    local s3 = ns:PersonS3(p)
    local frac = (s3 and s3.xpMax and s3.xpMax > 0) and ((s3.xp or 0) / s3.xpMax) or 0
    row.bar:SetWidth(math.max(2, 120 * math.min(1, (lvl - 1 + frac) / 59)))
    UI.Track(row.bar):SetVertexColor(hex(ns.ClassHex(c.class)))
  end
  local tableList = UI.List(tablePage, 36, 5, createRow, updateRow)
  tableList:SetPoint("TOPLEFT", 0, -58 - OV_TOP)
  tableList:SetPoint("BOTTOMRIGHT", 6, 0)

  -------------------------------------------------------------------------
  -- 5) Titler denne uka
  -------------------------------------------------------------------------
  local titlesPage = newPage("titles")
  local function createTitle(list)
    local row = CreateFrame("Button", nil, list)
    row.panel = UI.Panel(row, C.card, C.line, false)
    row.panel:SetAllPoints()
    row.panel:SetFrameLevel(row:GetFrameLevel())
    row.tile = UI.Panel(row, C.active, nil, false)
    row.tile:SetSize(30, 30)
    row.tile:SetPoint("LEFT", 8, 0)
    row.icon = UI.Icon(row.tile, "Crown", 16, C.gold)
    row.icon:SetPoint("CENTER")
    row.name = UI.Text(row, 13, "semi", C.text)
    row.name:SetPoint("TOPLEFT", 48, -7)
    row.name:SetPoint("RIGHT", -230, 0)
    row.desc = UI.Text(row, 11, nil, C.muted)
    row.desc:SetPoint("BOTTOMLEFT", 48, 7)
    row.desc:SetPoint("RIGHT", -230, 0)
    row.who = UI.Text(row, 13, "semi", C.text)
    row.who:SetPoint("TOPRIGHT", -12, -7)
    row.who:SetJustifyH("RIGHT")
    row.who:SetWidth(216)
    row.val = UI.Text(row, 11, nil, C.muted)
    row.val:SetPoint("BOTTOMRIGHT", -12, 7)
    row.val:SetJustifyH("RIGHT")
    row.val:SetWidth(216)
    row:SetScript("OnEnter", function(self)
      self.panel:SetColors(C.cardHover, C.line)
      if self.item then ns.Titles:Tooltip(self, self.item.def.key) end
    end)
    row:SetScript("OnLeave", function(self) self.panel:SetColors(C.card, C.line) GameTooltip:Hide() end)
    return row
  end
  local function updateTitle(row, e)
    local def = e.def
    row.icon:SetTexture(ns.TEX .. "Icon" .. def.icon)
    UI.Track(row.icon):SetVertexColor(hex(def.color))
    row.name:SetText(def.name)
    UI.Track(row.name):SetTextColor(hex(e.holder and C.gold or C.dim))
    row.desc:SetText(def.desc)
    if e.holder then
      local p = ns:GetPerson(e.holder.pid) or {}
      row.who:SetText(ns:ShortWho(p))
      local lead = e.holder.value - (e.holder.second or 0)
      row.val:SetText(ns.Titles:Format(def, e.holder.value) .. (lead > 0 and e.holder.second and e.holder.second > 0 and (" · leads by " .. ns.Titles:Format(def, lead)) or ""))
      row:SetAlpha(1)
    else
      row.who:SetText(ns.Colorize("ledig", C.dim))
      row.val:SetText("")
      row:SetAlpha(0.6)
    end
  end
  local titleList = UI.List(titlesPage, 44, 6, createTitle, updateTitle)
  titleList:SetAllPoints()

  -------------------------------------------------------------------------
  -- 4) Morsomme fakta
  -------------------------------------------------------------------------
  -------------------------------------------------------------------------
  -- History: milestones, dungeon records and fun facts (switch at the top)
  -------------------------------------------------------------------------
  -------------------------------------------------------------------------
  -- Legend book: one chapter per week
  -------------------------------------------------------------------------
  local legendPage = newPage("legend")
  local book = UI.Panel(legendPage, C.card, C.line, false)
  book:SetAllPoints()
  local lgPrev = UI.Button(book, 30, 26, "‹", "ghost", function() tab:LegendStep(-1) end)
  lgPrev:SetPoint("TOPRIGHT", -46, -12)
  local lgNext = UI.Button(book, 30, 26, "›", "ghost", function() tab:LegendStep(1) end)
  lgNext:SetPoint("TOPRIGHT", -12, -12)
  local lgKicker = UI.Text(book, 10, "semi", C.accent)
  lgKicker:SetPoint("TOPLEFT", 18, -16)
  local lgTitle = UI.Text(book, 20, "bold", C.text)
  lgTitle:SetPoint("TOPLEFT", lgKicker, "BOTTOMLEFT", 0, -4)
  local lgRange = UI.Text(book, 12, nil, C.dim)
  lgRange:SetPoint("BOTTOMLEFT", lgTitle, "BOTTOMRIGHT", 10, 2)
  -- the story scrolls inside the page (mouse wheel) when a week has a lot going on
  local lgScroll = CreateFrame("ScrollFrame", nil, book)
  lgScroll:SetPoint("TOPLEFT", 18, -66)
  lgScroll:SetPoint("BOTTOMRIGHT", book, "BOTTOMRIGHT", -230, 14)
  local lgContent = CreateFrame("Frame", nil, lgScroll)
  lgContent:SetSize(300, 100)
  lgScroll:SetScrollChild(lgContent)
  lgScroll:EnableMouseWheel(true)
  lgScroll:SetScript("OnMouseWheel", function(self, d)
    local max = math.max(0, lgContent:GetHeight() - self:GetHeight())
    self:SetVerticalScroll(math.max(0, math.min(max, self:GetVerticalScroll() - d * 40)))
  end)
  lgScroll:SetScript("OnSizeChanged", function(self, w) lgContent:SetWidth(w) end)
  local lgStory = UI.Text(lgContent, 13, nil, C.text2)
  lgStory:SetPoint("TOPLEFT", 0, 0)
  lgStory:SetPoint("RIGHT", 0, 0)
  lgStory:SetWordWrap(true)
  lgStory:SetJustifyV("TOP")
  lgStory:SetSpacing(6)
  local lgFacts = UI.Panel(book, C.window, C.line, false)
  lgFacts:SetPoint("TOPRIGHT", -14, -54)
  lgFacts:SetPoint("BOTTOMRIGHT", -14, 14)
  lgFacts:SetWidth(200)
  local lgFactsHead = UI.Text(lgFacts, 10, "semi", C.muted)
  lgFactsHead:SetPoint("TOPLEFT", 12, -12)
  lgFactsHead:SetText("THE WEEK IN NUMBERS")
  local lgFactsText = UI.Text(lgFacts, 11, nil, C.text2)
  lgFactsText:SetPoint("TOPLEFT", 12, -32)
  lgFactsText:SetPoint("RIGHT", -10, 0)
  lgFactsText:SetWordWrap(true)
  lgFactsText:SetJustifyV("TOP")
  lgFactsText:SetSpacing(4)
  local lgIdx

  local function drawLegend()
    local weeks = ns.Legend:Weeks()
    if #weeks == 0 then
      lgKicker:SetText("THE LEGEND BOOK")
      lgTitle:SetText("No chapters yet")
      lgRange:SetText("")
      lgContent:SetHeight(120)
      lgStory:SetText("Each week gets a chapter based on gang activity: level-ups, deaths, loot, dungeons and firsts. The first chapter appears after some play time.")
      lgFactsText:SetText("")
      lgPrev:SetAlpha(0.3) lgNext:SetAlpha(0.3)
      return
    end
    lgIdx = math.max(1, math.min(#weeks, lgIdx or #weeks))
    local ch = ns.Legend:Chapter(weeks[lgIdx])
    lgKicker:SetText("CHAPTER " .. lgIdx .. (ch.current and "  ·  BEING WRITTEN" or ""))
    lgTitle:SetText(ch.title)
    lgRange:SetText(ch.range)
    lgStory:SetText(table.concat(ch.story, "\n\n"))
    lgContent:SetHeight((lgStory:GetStringHeight() or 100) + 10)
    lgScroll:SetVerticalScroll(0)
    local lines = {}
    for _, f in ipairs(ch.facts) do lines[#lines + 1] = ns.Colorize(f[1], C.muted) .. "\n" .. f[2] end
    lgFactsText:SetText(#lines > 0 and table.concat(lines, "\n\n") or ns.Colorize("No numbers yet.", C.dim))
    lgPrev:SetAlpha(lgIdx > 1 and 1 or 0.3)
    lgNext:SetAlpha(lgIdx < #weeks and 1 or 0.3)
  end

  function tab:LegendStep(d)
    local n = #ns.Legend:Weeks()
    if n == 0 then return end
    lgIdx = math.max(1, math.min(n, (lgIdx or n) + d))
    drawLegend()
  end

  local historyPage = newPage("history")
  local hseg = UI.Panel(historyPage, C.input, C.inputLine, true)
  hseg:SetSize(4 * 96 + 6, 28)
  hseg:SetPoint("TOPLEFT", 0, 0)
  local hsegBtns, histFrames = {}, {}
  local function paintHist()
    for k, b in pairs(hsegBtns) do
      local on = k == histMode
      b.panel:SetColors(on and C.activeHover or nil, nil)
      UI.Track(b.label):SetTextColor(hex(on and C.text or C.muted))
      b.style = { fill = on and C.activeHover or nil, text = on and C.text or C.muted, hover = C.cardHover }
    end
    for k, f in pairs(histFrames) do f:SetShown(k == histMode) end
  end
  for i, def in ipairs({ { "feed", "Feed" }, { "milestones", "Milestones" }, { "dungeons", "Dungeons" }, { "facts", "Fun facts" } }) do
    local b = UI.Button(hseg, 94, 22, def[2], "nav", function() histMode = def[1] paintHist() tab:Refresh() end)
    b:SetPoint("LEFT", 3 + (i - 1) * 96, 0)
    hsegBtns[def[1]] = b
  end
  local function histFrame(key)
    local f = CreateFrame("Frame", nil, historyPage)
    f:SetPoint("TOPLEFT", 0, -38)
    f:SetPoint("BOTTOMRIGHT", 0, 0)
    histFrames[key] = f
    return f
  end

  -- milestones (the gang's chronicle)
  local msFrame = histFrame("milestones")
  local function createMs(list)
    local row = CreateFrame("Button", nil, list)
    row.panel = UI.Panel(row, C.card, C.line, false)
    row.panel:SetAllPoints()
    row.panel:SetFrameLevel(row:GetFrameLevel())
    row.date = UI.Text(row, 11, "semi", C.dim)
    row.date:SetPoint("LEFT", 12, 0)
    row.date:SetWidth(40)
    row.tile = UI.Panel(row, C.active, nil, false)
    row.tile:SetSize(26, 26)
    row.tile:SetPoint("LEFT", 54, 0)
    row.icon = UI.Icon(row.tile, "Star", 14, C.gold)
    row.icon:SetPoint("CENTER")
    row.text = UI.Text(row, 12, nil, C.text)
    row.text:SetPoint("LEFT", row.tile, "RIGHT", 10, 0)
    row.text:SetPoint("RIGHT", -10, 0)
    row:SetScript("OnEnter", function(self)
      self.panel:SetColors(C.cardHover, C.line)
      -- (1.4.68) an unlocked trophy: what it is; anything else: the person's card
      local ach = self.item and self.item.key and tostring(self.item.key):match("^ACH:([^:]+):")
      if ach and ns.Ach and ns.Ach.byId[ach] then UI.AchTooltip(self, ach)
      elseif self.item and self.item.pid then ns.Overlays:ShowProfile(self, self.item.pid) end
    end)
    row:SetScript("OnLeave", function(self) self.panel:SetColors(self.rest, nil) ns.Overlays:HideProfile() GameTooltip:Hide() end)
    return row
  end
  local function updateMs(row, e, idx)
    row.item = e
    -- (1.4.68) striped rows, not a box per line
    row.rest = (idx or 1) % 2 == 0 and (C.rowAlt or C.window) or nil
    row.panel:SetColors(row.rest, nil)
    row.date:SetText(e.t and date("%d.%m", e.t) or "")
    row.icon:SetTexture(ns.TEX .. "Icon" .. (e.icon or "Star"))
    UI.Track(row.icon):SetVertexColor(hex(e.color or C.gold))
    local p = ns:GetPerson(e.pid) or {}
    row.text:SetText(ns:ShortWho(p, e.char) .. " " .. ns.Colorize(e.text, C.text2))
  end
  local msList = UI.List(msFrame, 36, 0, createMs, updateMs)
  msList:SetAllPoints()
  msList.emptyText = "The chronicle fills itself: first to level 10, first mount, first epic, first through a dungeon and gold achievements."

  -- dungeon records
  local dgFrame = histFrame("dungeons")
  local function createRec(l)
    local row = CreateFrame("Button", nil, l)
    row.panel = UI.Panel(row, C.card, C.line, false)
    row.panel:SetAllPoints()
    row.panel:SetFrameLevel(row:GetFrameLevel())
    row.icon = UI.Icon(row, "Shield", 15, "8FB8E8")
    row.icon:SetPoint("LEFT", 12, 0)
    row.name = UI.Text(row, 13, "semi", C.text)
    row.name:SetPoint("TOPLEFT", 36, -8)
    row.name:SetPoint("RIGHT", -90, 0)
    row.time = UI.Text(row, 14, "bold", C.text)
    row.time:SetPoint("RIGHT", -12, 0)
    row.time:SetJustifyH("RIGHT")
    row.who = UI.Text(row, 11, nil, C.muted)
    row.who:SetPoint("BOTTOMLEFT", 36, 8)
    row.who:SetPoint("RIGHT", -90, 0)
    return row
  end
  local function updateRec(row, r)
    row.name:SetText(r.name)
    row.time:SetText(ns.Duration(r.dur))
    local names = {}
    for _, p in ipairs(ns.Extras:RunMembers(r.item)) do names[#names + 1] = ns:ShortWho(p) end
    if #names == 0 then names[1] = ns:ShortWho(ns:GetPerson(r.item.pid) or {}, r.item.char) end
    row.who:SetText(table.concat(names, ns.Colorize(", ", C.dim)) .. ns.Colorize("  ·  " .. date("%d.%m", r.item.t), C.dim))
  end
  local dgList = UI.List(dgFrame, 44, 5, createRec, updateRec)
  dgList:SetAllPoints()
  dgList.emptyText = "No finished dungeons yet. Runs are logged automatically (time, deaths and bosses) – the fastest run per dungeon shows here."

  -- the gang feed (moved here from the Chat tab): every ding, drop, death and kill, newest at the bottom
  local feedPage = histFrame("feed")
  local feedBox = UI.Panel(feedPage, C.card, C.line, false)
  feedBox:SetAllPoints()
  local feedMsgs = UI.MessageFrame(feedBox, 12)
  feedMsgs:SetPoint("TOPLEFT", 14, -12)
  feedMsgs:SetPoint("BOTTOMRIGHT", -14, 12)
  feedMsgs:SetSpacing(6)
  local function drawFeed()
    feedMsgs:Clear()
    local feed = ns.db.feed or {}
    for i = math.max(1, #feed - 80), #feed do feedMsgs:AddMessage(ns.FeedLine(feed[i], true)) end
    if #feed == 0 then feedMsgs:AddMessage(ns.Colorize("Dings, drops, deaths and kills show up here.", C.dim)) end
  end

  local factsPage = histFrame("facts")
  local factsBox = UI.Panel(factsPage, C.card, C.line, false)
  factsBox:SetAllPoints()
  local facts = UI.MessageFrame(factsBox, 13)
  facts:SetPoint("TOPLEFT", 14, -12)
  facts:SetPoint("BOTTOMRIGHT", -14, 12)
  facts:SetSpacing(10)
  facts:SetInsertMode("TOP")

  local function nameOf(p)
    local c = ns:PersonChar(p) or {}
    return ns:PersonLabel(p)
  end
  local function fact(icon, color, label, text)
    facts:AddMessage(UI.InlineIcon(icon, color, 14) .. "  " .. ns.Colorize(label, C.dim) .. "   " .. text)
  end

  local function drawFacts()
    facts:Clear()
    local people = ns:SortedPeople()
    local lines = {}
    -- Raskeste ding
    local best
    for _, p in ipairs(people) do
      for _, c in pairs(p.chars) do
        local hst = c.hist or {}
        for i = 2, #hst do
          local dt = hst[i].t - hst[i - 1].t
          if hst[i].l == hst[i - 1].l + 1 and dt > 0 and (not best or dt < best.dt) then
            best = { p = p, dt = dt, l = hst[i].l }
          end
        end
      end
    end
    local function maxBy(fn)
      local bp, bv = nil, 0
      for _, p in ipairs(people) do
        local v = fn(p) or 0
        if v > bv then bp, bv = p, v end
      end
      return bp, bv
    end
    local entries = {}
    if best then entries[#entries + 1] = { "Up", C.green, "Fastest ding", nameOf(best.p) .. " to level " .. best.l .. " in " .. ns.Duration(best.dt) } end
    local lp, lv = maxBy(function(p) return (p.stats or {}).tLongest end)
    if lp then entries[#entries + 1] = { "Clock", C.accent, "Longest session", nameOf(lp) .. " – " .. ns.Duration(lv) } end
    local pp, pv = maxBy(function(p) return ns:PersonPlayed(p) end)
    if pp then entries[#entries + 1] = { "Clock", C.purple, "Most /played", nameOf(pp) .. " – " .. ns.Duration(pv) } end
    -- Farligste sone (flest dødsfall i feeden)
    local zones = {}
    for _, it in ipairs(ns.db.feed) do
      if it.kind == "DEAD" and it.a then
        local z = tostring(it.a):match(",%s*(.+)$") or tostring(it.a)
        zones[z] = (zones[z] or 0) + 1
      end
    end
    local bz, bzv = nil, 0
    for z, v in pairs(zones) do if v > bzv then bz, bzv = z, v end end
    if bz then entries[#entries + 1] = { "Skull", C.red, "Deadliest zone", bz .. " – " .. bzv .. " deaths" } end
    local dp, dv = maxBy(function(p) return ns:TotalStat(p, "Deaths") end)
    if dp then entries[#entries + 1] = { "Skull", C.dim, "Most deaths", nameOf(dp) .. " – " .. math.floor(dv) } end
    local gp, gv = maxBy(function(p) return ns:TotalStat(p, "Gold") end)
    if gp then entries[#entries + 1] = { "Star", C.gold, "Most gold earned", nameOf(gp) .. " – " .. ns.Money(gv) } end
    local qp, qv = maxBy(function(p) return ns:TotalStat(p, "Quests") end)
    if qp then entries[#entries + 1] = { "Check", C.green, "Most quests", nameOf(qp) .. " – " .. math.floor(qv) } end
    local kp, kv = maxBy(function(p) return ns:TotalStat(p, "Kills") end)
    if kp then entries[#entries + 1] = { "Target", C.red, "Most PvP kills", nameOf(kp) .. " – " .. math.floor(kv) } end
    -- Mest gratulert
    local grats = {}
    for _, it in ipairs(ns.db.feed) do
      if it.reacts then grats[it.pid] = (grats[it.pid] or 0) + #it.reacts end
    end
    local gpid, gcount = nil, 0
    for pid, v in pairs(grats) do if v > gcount then gpid, gcount = pid, v end end
    if gpid then entries[#entries + 1] = { "Star", C.purple, "Most congratulated", nameOf(ns:GetPerson(gpid) or {}) .. " – " .. gcount .. " reactions" } end
    -- Mest pratsom
    local talk = {}
    for _, it in ipairs(ns.db.chat) do talk[it.pid] = (talk[it.pid] or 0) + 1 end
    local tpid, tcount = nil, 0
    for pid, v in pairs(talk) do if v > tcount then tpid, tcount = pid, v end end
    if tpid then entries[#entries + 1] = { "Chat", C.accent, "Most talkative", nameOf(ns:GetPerson(tpid) or {}) .. " – " .. tcount .. " messages" } end

    if #entries == 0 then
      facts:AddMessage(ns.Colorize("No facts yet – play a bit and they show up here.", C.dim))
      return
    end
    for i = #entries, 1, -1 do fact(entries[i][1], entries[i][2], entries[i][3], entries[i][4]) end
  end

  -------------------------------------------------------------------------
  -- Høyre kolonne: utfordring, skammens tavle, først i gjengen
  -------------------------------------------------------------------------
  local right = CreateFrame("Frame", nil, tab)
  right:SetPoint("TOPRIGHT", -16, -14)
  right:SetPoint("BOTTOMRIGHT", -16, 14)
  right:SetWidth(RIGHT_W)
  tab.rightCol = right

  -- (1.4.68) the Kit title strip on the side cards (as every other panel): a 27 px band and its line
  local function stripify(cd)
    cd.stripTop = UI.Panel(cd, C.strip or C.cardHover, nil, 5)
    cd.stripTop:SetPoint("TOPLEFT", 1, -1) cd.stripTop:SetPoint("TOPRIGHT", -1, -1)
    cd.stripTop:SetHeight(6)
    cd.stripTop:SetFrameLevel(cd:GetFrameLevel())
    local band = UI.Track(cd:CreateTexture(nil, "BORDER", nil, 1))
    band:SetColorTexture(hex(C.strip or C.cardHover))
    band:SetPoint("TOPLEFT", 1, -6) band:SetPoint("BOTTOMRIGHT", cd, "TOPRIGHT", -1, -24)
    local ln = UI.Track(cd:CreateTexture(nil, "ARTWORK"))
    ln:SetColorTexture(hex(C.border or C.activeLine))
    ln:SetPoint("TOPLEFT", 1, -24) ln:SetPoint("BOTTOMRIGHT", cd, "TOPRIGHT", -1, -25)
  end
  local function card(height, titleText)
    local cd = UI.Panel(right, C.panel or C.card, C.border or C.line)
    cd:SetHeight(height)
    stripify(cd)
    cd.title = UI.Text(cd, 10, "bold", C.text2)
    cd.title:SetPoint("TOPLEFT", 12, -8)
    cd.title:SetText(titleText:upper())
    return cd
  end

  -------------------------------------------------------------------------
  -- Bar rows: "name ......... value" with an optional thin bar under it.
  -- Used by the wall of shame and the spotlight cards so data gets the
  -- card's height instead of being squeezed (and cut) into one text line.
  -------------------------------------------------------------------------
  local ROW_H, BAR_ROW_H = 16, 24
  local function getRow(cd, k)
    cd.rows = cd.rows or {}
    local r = cd.rows[k]
    if r then return r end
    r = {}
    r.value = UI.Text(cd, 11, nil, C.text2)
    r.value:SetJustifyH("RIGHT")
    r.label = UI.Text(cd, 12, nil, C.text)
    r.bg = cd:CreateTexture(nil, "ARTWORK")
    UI.Track(r.bg):SetColorTexture(hex(C.input))
    r.fill = cd:CreateTexture(nil, "ARTWORK", nil, 1)
    cd.rows[k] = r
    return r
  end
  local function hideRows(cd, from)
    for k = from or 1, #(cd.rows or {}) do
      local r = cd.rows[k]
      r.label:Hide() r.value:Hide() r.bg:Hide() r.fill:Hide()
    end
  end
  -- rows = { { label =, value =, frac = 0..1 (nil: no bar), color = hex }, ... }
  -- draws from y (px below the card top) and only the rows that fit in room; returns the new y
  local function drawRows(cd, rows, y, room)
    local w = (cd:GetWidth() or 0) - 24
    if w < 60 then w = RIGHT_W - 24 end
    local shown = 0
    for k, spec in ipairs(rows or {}) do
      local h = spec.frac and BAR_ROW_H or ROW_H
      if h > room then break end
      local r = getRow(cd, k)
      r.value:ClearAllPoints()
      r.value:SetPoint("TOPRIGHT", -12, -y)
      r.value:SetText(spec.value or "")
      r.label:ClearAllPoints()
      r.label:SetPoint("TOPLEFT", 12, -y)
      r.label:SetPoint("RIGHT", r.value, "LEFT", -6, 0)
      r.label:SetText(spec.label or "")
      r.label:Show() r.value:Show()
      if spec.frac then
        local f = math.max(0, math.min(1, spec.frac))
        r.bg:ClearAllPoints()
        r.bg:SetPoint("TOPLEFT", 12, -(y + 15))
        r.bg:SetPoint("TOPRIGHT", -12, -(y + 15))
        r.bg:SetHeight(4)
        r.fill:ClearAllPoints()
        r.fill:SetPoint("TOPLEFT", r.bg, "TOPLEFT")
        r.fill:SetHeight(4)
        r.fill:SetWidth(math.max(1, w * f))
        UI.Track(r.fill):SetColorTexture(hex(spec.color or C.accent))
        r.bg:Show()
        r.fill:SetShown(f > 0)
      else
        r.bg:Hide() r.fill:Hide()
      end
      y, room, shown = y + h, room - h, k
    end
    hideRows(cd, shown + 1)
    return y
  end
  local function commas(n)
    local s = tostring(math.floor(n or 0))
    local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    return (out:gsub("^,", ""))
  end
  local function goldOnly(copper) return commas(math.floor((copper or 0) / 10000)) .. "g" end
  local function zoneShort(z) return (tostring(z or "?"):match("^([^,]+)")) or "?" end
  local function classHexOf(p) local c = ns:PersonChar(p) or {} return ns.ClassHex(c.class) end

  local ch = card(92, "Weekly challenge")
  ch:SetPoint("TOPLEFT") ch:SetPoint("TOPRIGHT")
  ch.main = UI.Text(ch, 14, "semi", C.text)
  ch.main:SetPoint("TOPLEFT", 12, -30)
  ch.sub = UI.Text(ch, 12, nil, C.text2)
  ch.sub:SetPoint("TOPLEFT", 12, -50)
  ch.sub:SetPoint("RIGHT", -10, 0)
  ch.last = UI.Text(ch, 11, nil, C.muted)
  ch.last:SetPoint("TOPLEFT", 12, -70)
  ch.last:SetPoint("RIGHT", -10, 0)

  -- the weekly challenge now rotates with the spotlight cards; wall of shame sits on top
  ch:Hide()
  -- Wall of shame: the two worst this week as bars, gang total top right, details on hover
  local shame = card(30 + 2 * BAR_ROW_H + 8, "Wall of shame (week)")
  shame:SetPoint("TOPLEFT") shame:SetPoint("TOPRIGHT")
  shame.total = UI.Text(shame, 10, nil, C.dim)
  shame.total:SetPoint("TOPRIGHT", -12, -8)
  shame.total:SetJustifyH("RIGHT")
  shame.empty = UI.Text(shame, 13, "semi", C.text2)
  shame.empty:SetPoint("TOPLEFT", 12, -32)
  local shameBtn = CreateFrame("Button", nil, shame)
  shameBtn:SetAllPoints()
  shameBtn:SetScript("OnEnter", function()
    shame:SetColors(C.cardHover, C.line)
    local list = shame.list or {}
    if #list == 0 then return end
    GameTooltip:SetOwner(shame, "ANCHOR_LEFT")
    GameTooltip:AddLine("Wall of shame – this week")
    for k = 1, math.min(5, #list) do
      local e = list[k]
      GameTooltip:AddDoubleLine(k .. ". " .. ns:ShortWho(e.p), math.floor(e.v) .. " deaths", 1, 1, 1, 0.8, 0.8, 0.8)
    end
    local w = list[1].p
    if w.deathZone then GameTooltip:AddLine("Last death: " .. w.deathZone .. ", " .. ns.Ago(w.deathAt), 0.6, 0.6, 0.6) end
    GameTooltip:Show()
  end)
  shameBtn:SetScript("OnLeave", function() shame:SetColors(C.card, C.line) GameTooltip:Hide() end)

  -------------------------------------------------------------------------
  -- Two rotating "spotlight" cards under the challenge and the wall of shame:
  -- a new fun fact every 20 s (hover pauses, click shows the next one)
  -------------------------------------------------------------------------
  local spots = {}
  local spotHolder = CreateFrame("Frame", nil, right)
  spotHolder:SetPoint("TOPLEFT", shame, "BOTTOMLEFT", 0, -8)
  spotHolder:SetPoint("BOTTOMRIGHT", right, "BOTTOMRIGHT")
  for i = 1, 3 do
    local cd = UI.Panel(spotHolder, C.panel or C.card, C.border or C.line)
    stripify(cd)
    local btn = CreateFrame("Button", nil, cd)
    btn:SetAllPoints()
    cd.title = UI.Text(cd, 10, "bold", C.text2)
    cd.title:SetPoint("TOPLEFT", 12, -8)
    cd.page = UI.Text(cd, 10, nil, C.dim)
    cd.page:SetPoint("TOPRIGHT", -10, -8)
    cd.page:SetJustifyH("RIGHT")
    cd.title:SetPoint("RIGHT", cd.page, "LEFT", -6, 0)   -- (1.1.7) the title stops before "3 of 11"
    cd.big = UI.Text(cd, 15, "semi", C.text)
    cd.big:SetPoint("TOPLEFT", 12, -33)
    cd.big:SetPoint("RIGHT", -10, 0)
    cd.big:SetWordWrap(false)
    cd.sub = UI.Text(cd, 11, nil, C.text2)
    cd.sub:SetPoint("TOPLEFT", cd.big, "BOTTOMLEFT", 0, -6)
    cd.sub:SetPoint("RIGHT", -10, 0)
    cd.sub:SetWordWrap(false)
    cd.sub:SetJustifyV("TOP")
    cd.sub:SetSpacing(4)
    btn:SetScript("OnEnter", function()
      cd.hover = true
      cd:SetColors(C.cardHover, C.line)
      local f = cd.fact
      if f and f.item then
        GameTooltip:SetOwner(cd, "ANCHOR_LEFT")
        GameTooltip:SetHyperlink("item:" .. f.item)
        GameTooltip:Show()
      end
    end)
    btn:SetScript("OnLeave", function() cd.hover = false cd:SetColors(C.card, C.line) GameTooltip:Hide() end)
    btn:SetScript("OnClick", function() tab:NextSpot(i) end)
    spots[i] = cd
  end
  spotHolder:SetScript("OnSizeChanged", function(self, w, h)
    local each = (h - 16) / 3
    for i, cd in ipairs(spots) do
      cd:ClearAllPoints()
      cd:SetPoint("TOPLEFT", 0, -(i - 1) * (each + 8))
      cd:SetSize(w, each)
    end
  end)

  function tab:Refresh()
    local people = ns:SortedPeople()
    if page == "race" then
      table.sort(people, function(a, b)
        local la, lb = ns:PersonMaxLevel(a), ns:PersonMaxLevel(b)
        if la ~= lb then return la > lb end
        return ns:PersonPlayed(a) < ns:PersonPlayed(b)
      end)
      raceList:SetData(people)
    elseif page == "graph" then
      drawGraph()
    elseif page == "overview" then
      tab:DrawOverview()
    elseif page == "table" then
      table.sort(people, function(a, b)
        local va, vb = value(a, sortKey), value(b, sortKey)
        if va ~= vb then return va > vb end
        return ns:PersonMaxLevel(a) > ns:PersonMaxLevel(b)
      end)
      tableList:SetData(people)
      for key, t in pairs(headerTexts) do UI.Track(t):SetTextColor(hex(key == sortKey and C.accent or C.dim)) end
    elseif page == "history" then
      paintHist()
      if histMode == "feed" then drawFeed()
      elseif histMode == "milestones" then msList:SetData(ns.Extras:Chronicle())
      elseif histMode == "dungeons" then dgList:SetData(ns.Extras:DungeonRecords())
      else drawFacts() end
    elseif page == "legend" then
      drawLegend()
    elseif page == "titles" then
      local cur = ns.Titles:Current()
      local data = {}
      for _, def in ipairs(ns.Titles.DEFS) do data[#data + 1] = { def = def, holder = cur[def.key] } end
      titleList:SetData(data)
    end

    -- Utfordring
    local chal, leader, v = ns.Data:CurrentLeader()
    ch.main:SetText(chal.label)
    local wday = tonumber(date("%w"))
    local daysLeft = (8 - wday) % 7
    if daysLeft == 0 then daysLeft = 7 end
    if leader then
      local lc = ns:PersonChar(leader) or {}
      ch.sub:SetText("Leader: " .. ns:ShortWho(leader) .. " – " .. chal.fmt(v))
    else
      ch.sub:SetText("No points yet")
    end
    local pch, pbest, pv = ns.Data:LastWeekWinner()
    if pbest then
      ch.last:SetText(daysLeft .. " d left · last week: " .. ns:PersonFirst(pbest) .. " (" .. pch.fmt(pv) .. ")")
    else
      ch.last:SetText(daysLeft .. " d left")
    end

    -- Flest dødsfall denne uka
    local dlist, dtotal = {}, 0
    for _, p in ipairs(people) do
      local d = ns:WeekStat(p, "Deaths")
      if d > 0 then dlist[#dlist + 1] = { p = p, v = d } dtotal = dtotal + d end
    end
    table.sort(dlist, function(a, b) if a.v ~= b.v then return a.v > b.v end return (a.p.pid or "") < (b.p.pid or "") end)
    shame.list = dlist
    if #dlist > 0 then
      local rows = {}
      for k = 1, math.min(2, #dlist) do
        local e = dlist[k]
        rows[k] = { label = ns:ShortWho(e.p), value = math.floor(e.v) .. (k == 1 and " deaths" or ""),
          frac = e.v / dlist[1].v, color = k == 1 and C.red or C.dim }
      end
      shame.total:SetText(math.floor(dtotal) .. " TOTAL")
      shame.empty:Hide()
      drawRows(shame, rows, 30, 2 * BAR_ROW_H)
    else
      shame.total:SetText("")
      shame.empty:SetText("0 deaths – impressive")
      shame.empty:Show()
      hideRows(shame)
    end

    tab:BuildSpots()
    tab:ShowSpots()
  end

  -------------------------------------------------------------------------
  -- spotlight facts (each returns nil when there's nothing to show yet)
  -------------------------------------------------------------------------
  local WEEK = 7 * 86400
  local function shortNum(n)
    n = n or 0
    if n >= 1e6 then return string.format("%.1fM", n / 1e6) end
    if n >= 1e4 then return string.format("%dk", math.floor(n / 1000)) end
    return tostring(math.floor(n))
  end
  local function recent(p) return (ns.Now() - (p.lastSeen or 0)) < 14 * 86400 or p == ns.db.people[ns.pid] end
  local function people() local out = {} for _, p in ipairs(ns:SortedPeople()) do if recent(p) then out[#out + 1] = p end end return out end

  -- level + progress into that level as a class-coloured bar
  local function lvlRow(x)
    return { label = ns:ShortWho(x.p), value = x.lvl .. " · " .. math.floor(x.frac * 100) .. "%", frac = x.frac, color = classHexOf(x.p) }
  end

  local FACTS = {
    -- weekly challenge
    function()
      local chal, leader, v = ns.Data:CurrentLeader()
      local wday = tonumber(date("%w"))
      local daysLeft = (8 - wday) % 7
      if daysLeft == 0 then daysLeft = 7 end
      local pch, pbest, pv = ns.Data:LastWeekWinner()
      local foot = daysLeft .. " d left" .. (pbest and (" · last week: " .. ns:PersonFirst(pbest)) or "")
      local rank = {}
      for _, p in ipairs(ns:SortedPeople()) do
        local x = ns:WeekStat(p, chal.key)
        if x > 0 then rank[#rank + 1] = { p = p, v = x } end
      end
      table.sort(rank, function(a, b) if a.v ~= b.v then return a.v > b.v end return (a.p.pid or "") < (b.p.pid or "") end)
      if #rank == 0 then
        return { title = "Weekly challenge", big = chal.label, sub = "No points yet\n" .. foot }
      end
      local rows = {}
      for k = 1, math.min(3, #rank) do
        rows[k] = { label = k .. ". " .. ns:ShortWho(rank[k].p), value = chal.fmt(rank[k].v) }
      end
      return { title = "Challenge · " .. chal.label, rows = rows, foot = foot }
    end,
    -- First in the gang: the newest firsts on top (paint() cuts the list to what fits in the card)
    function()
      local all = {}
      for key, f in pairs(ns.db.firsts or {}) do
        local label
        local lv = key:match("^L(%d+)$")
        if lv then label = "Level " .. lv
        elseif key == "MOUNT" then label = "Mount"
        elseif key == "EPIC" then label = "Epic"
        elseif key:sub(1, 3) == "DG:" then label = key:sub(4) end
        if label and f.t then all[#all + 1] = { label = label, f = f } end
      end
      if #all == 0 then return nil end
      table.sort(all, function(a, b) return a.f.t > b.f.t end)
      local rows = {}
      for k = 1, math.min(4, #all) do
        local e = all[k]
        local p = ns:GetPerson(e.f.pid) or {}
        rows[k] = { label = ns:ShortWho(p, e.f.char), value = ns.Colorize(e.label, C.gold) }
      end
      return { title = "First in the gang · " .. #all, rows = rows }
    end,
    -- Level race: the two highest levels in the gang
    function()
      local list = {}
      for _, p in ipairs(people()) do
        local s3 = ns:PersonS3(p) or {}
        local lvl = ns:PersonMaxLevel(p)
        local frac = (s3.xp and s3.xpMax and s3.xpMax > 0) and (s3.xp / s3.xpMax) or 0
        -- (1.1.7) the race is for the ones still levelling: level 60 is the finish line
        if lvl and lvl > 0 and lvl < 60 then list[#list + 1] = { p = p, v = lvl + frac, lvl = lvl, frac = frac } end
      end
      table.sort(list, function(a, b) if a.v ~= b.v then return a.v > b.v end return (a.p.pid or "") < (b.p.pid or "") end)
      if #list < 2 then return nil end
      local a, b = list[1], list[2]
      local d = a.v - b.v
      return { title = "Level race", rows = { lvlRow(a), lvlRow(b) },
        foot = d >= 1 and string.format("%.1f levels ahead", d) or ("Only " .. math.max(1, math.floor(d * 100 + 0.5)) .. " % of a level ahead") }
    end,
    -- Neck and neck: the two closest in level further down the list (only when it is not the top two)
    function()
      local list = {}
      for _, p in ipairs(people()) do
        local s3 = ns:PersonS3(p) or {}
        local lvl = ns:PersonMaxLevel(p)
        local frac = (s3.xp and s3.xpMax and s3.xpMax > 0) and (s3.xp / s3.xpMax) or 0
        if lvl and lvl > 0 and lvl < 60 then list[#list + 1] = { p = p, v = lvl + frac, lvl = lvl, frac = frac } end
      end
      table.sort(list, function(a, b) if a.v ~= b.v then return a.v > b.v end return (a.p.pid or "") < (b.p.pid or "") end)
      local best
      for i = 2, #list - 1 do
        local d = list[i].v - list[i + 1].v
        if d < 1 and (not best or d < best.d) then best = { a = list[i], b = list[i + 1], d = d } end
      end
      if not best then return nil end
      return { title = "Neck and neck", rows = { lvlRow(best.a), lvlRow(best.b) },
        foot = "Only " .. math.max(1, math.floor(best.d * 100 + 0.5)) .. " % of a level apart" }
    end,
    -- Next ding: who levels next at their current pace
    function()
      local list = {}
      for _, p in ipairs(people()) do
        local s3 = ns:PersonS3(p) or {}
        if ns:IsOnline(p) and s3.sessXP and s3.sessSec and s3.sessSec > 600 and s3.sessXP > 0 and s3.xp and s3.xpMax and s3.xpMax > 0 then
          local xph = s3.sessXP / s3.sessSec * 3600
          list[#list + 1] = { p = p, eta = (s3.xpMax - s3.xp) / xph * 3600, xph = xph, frac = s3.xp / s3.xpMax }
        end
      end
      if #list == 0 then return nil end
      table.sort(list, function(a, b) return a.eta < b.eta end)
      local rows = {}
      for k = 1, math.min(2, #list) do
        local e = list[k]
        rows[k] = { label = ns:ShortWho(e.p) .. ns.Colorize("  " .. ns:PersonMaxLevel(e.p) + 1, C.dim),
          value = "~" .. ns.Duration(e.eta), frac = e.frac, color = classHexOf(e.p) }
      end
      return { title = "Next ding", rows = rows, foot = shortNum(list[1].xph) .. " XP/h this session" }
    end,
    -- Loot of the week
    function()
      local best
      for _, it in ipairs(ns.db.feed or {}) do
        if it.kind == "LOOT" and (ns.Now() - (it.t or 0)) < WEEK then
          local q = tonumber(it.b) or 0
          if not best or q > best.q or (q == best.q and it.t > best.it.t) then best = { it = it, q = q } end
        end
      end
      if not best then return nil end
      local id = tonumber(best.it.a)
      local name = id and ((C_Item and C_Item.GetItemInfo and C_Item.GetItemInfo(id)) or (GetItemInfo and GetItemInfo(id)))
      local hexq = (ns.QUALITY_HEX and ns.QUALITY_HEX[best.q]) or C.text
      local p = ns:GetPerson(best.it.pid) or {}
      return { title = "Loot of the week", item = id,
        rows = { { label = ns.Colorize("[" .. (name or "item") .. "]", hexq), value = "" },
                 { label = ns:ShortWho(p), value = ns.Ago(best.it.t) } } }
    end,
    -- Deadliest zone this week
    function()
      local zones, who = {}, {}
      for _, it in ipairs(ns.db.feed or {}) do
        if it.kind == "DEAD" and it.a and it.a ~= "" and (ns.Now() - (it.t or 0)) < WEEK then
          zones[it.a] = (zones[it.a] or 0) + 1
          who[it.a] = who[it.a] or {}
          who[it.a][it.pid] = (who[it.a][it.pid] or 0) + 1
        end
      end
      local list = {}
      for k, v in pairs(zones) do list[#list + 1] = { z = k, n = v } end
      if #list == 0 then return nil end
      table.sort(list, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.z < b.z end)
      local rows = {}
      for k = 1, math.min(2, #list) do
        local e = list[k]
        rows[k] = { label = zoneShort(e.z), value = e.n .. (k == 1 and " deaths" or ""), frac = e.n / list[1].n, color = k == 1 and C.red or C.dim }
      end
      local wp, wn = nil, 0
      for pid, v in pairs(who[list[1].z]) do if v > wn then wp, wn = pid, v end end
      return { title = "Deadliest zones (week)", rows = rows,
        foot = wp and ("Worst there: " .. ns:PersonFirst(ns:GetPerson(wp) or {}) .. " (" .. wn .. ")") or nil }
    end,
    -- Cunt List: the newest name on it
    function()
      -- most gang deaths in the last 7 days (the "Died to" list)
      if not ns.DiedTo then return nil end
      local e, n = ns.DiedTo:WeekTop()
      if not e or (n or 0) == 0 then return nil end
      return { title = "Enemy of the week",
        rows = { { label = ns.Colorize(e.name, C.red), value = n .. (n == 1 and " kill " or " kills ") .. ns.DiedTo:OnWho(e) } },
        note = "Killed " .. ns.DiedTo:Victims(e, 3) .. ((e.revenge or 0) > 0 and (" · revenge taken " .. e.revenge .. "×") or "") }
    end,
    -- Hot streak: most days in a row
    function()
      local list = {}
      for _, p in ipairs(people()) do
        local s3 = ns:PersonS3(p) or {}
        if (s3.streak or 0) >= 2 then list[#list + 1] = { p = p, v = s3.streak } end
      end
      if #list == 0 then return nil end
      table.sort(list, function(a, b) return a.v > b.v end)
      local rows = {}
      for k = 1, math.min(2, #list) do
        rows[k] = { label = ns:ShortWho(list[k].p), value = list[k].v .. " days", frac = list[k].v / list[1].v, color = k == 1 and C.amber or C.dim }
      end
      return { title = "Hot streak · days in a row", rows = rows }
    end,
    -- The gang this week, all together
    function()
      local xp, q, gold, lv = 0, 0, 0, 0
      for _, p in ipairs(people()) do
        local s3 = ns:PersonS3(p) or {}
        if p == ns.db.people[ns.pid] or s3.wk == ns.WeekKey() then xp = xp + (s3.wXP or 0) end
        q = q + ns:WeekStat(p, "Quests")
        gold = gold + ns:WeekStat(p, "Gold")
        lv = lv + ns:WeekStat(p, "Levels")
      end
      if xp == 0 and q == 0 then return nil end
      -- last week's quest total, so the bar shows how close we are to beating it
      local pwk, lq = ns.PrevWeekKey(), 0
      for _, p in ipairs(people()) do
        local s = p.stats or {}
        if s.prev and s.prev.wk == pwk then lq = lq + (s.prev.Quests or 0)
        elseif s.wk == pwk then lq = lq + (s.wQuests or 0) end
      end
      local rows = {}
      if lq > 0 then
        rows[1] = { label = "Quests", value = commas(q) .. " / " .. commas(lq) .. " last wk", frac = q / lq, color = q >= lq and C.green or C.accent }
      else
        rows[1] = { label = "Quests", value = commas(q) }
      end
      rows[2] = { label = shortNum(xp) .. " XP", value = goldOnly(gold) .. " · " .. math.floor(lv) .. " lvls" }
      return { title = "The gang this week", rows = rows }
    end,
    -- Dungeon records
    function()
      local recs = ns.Extras:DungeonRecords()
      if #recs == 0 then return nil end
      table.sort(recs, function(a, b) return (a.item.t or 0) > (b.item.t or 0) end)
      local function crew(it)
        local names = {}
        for _, p in ipairs(ns.Extras:RunMembers(it)) do names[#names + 1] = ns:PersonFirst(p) end
        if #names == 0 then names[1] = ns:PersonFirst(ns:GetPerson(it.pid) or {}) end
        return table.concat(names, ", ")
      end
      if #recs == 1 then
        local r = recs[1]
        return { title = "Dungeon record", rows = {
          { label = r.name, value = ns.Colorize(ns.Duration(r.dur), C.accent) },
          { label = ns.Colorize(crew(r.item), C.text2), value = ns.Ago(r.item.t) } } }
      end
      local rows = {}
      for i = 1, math.min(3, #recs) do
        rows[i] = { label = recs[i].name, value = ns.Colorize(ns.Duration(recs[i].dur), C.accent) }
      end
      return { title = "Dungeon records · " .. #recs, rows = rows, foot = "Newest: " .. crew(recs[1].item) }
    end,
  }

  local spotFacts, spotIdx = {}, { 1, 2, 3 }
  function tab:BuildSpots()
    spotFacts = {}
    for _, fn in ipairs(FACTS) do
      local ok, f = pcall(fn)
      if ok and f then spotFacts[#spotFacts + 1] = f end
    end
  end

  local function paint(i)
    local cd = spots[i]
    local n = #spotFacts
    if n == 0 then
      cd.title:SetText(i == 1 and "SPOTLIGHT" or "")
      cd.big:SetText(i == 1 and ns.Colorize("Play a bit – fun facts show up here", C.muted) or "")
      cd.sub:SetText("") cd.page:SetText("") cd.fact = nil hideRows(cd)
      return
    end
    local f = spotFacts[((spotIdx[i] - 1) % n) + 1]
    cd.fact = f
    cd.title:SetText((f.title or ""):upper())
    cd.big:SetText(f.big or "")
    cd.big:SetShown(f.big ~= nil)
    cd.page:SetText((((spotIdx[i] - 1) % n) + 1) .. " of " .. n)
    if f.rows then
      -- data card: bars/rows fill the height, footer only if there is room left
      local ch = cd:GetHeight() or 0
      if ch < 40 then ch = 106 end
      local y = f.big and 52 or 30
      y = drawRows(cd, f.rows, y, ch - y - 8)
      local left = ch - y - 8
      cd.sub:ClearAllPoints()
      if f.note and left >= 14 then
        -- free text (an enemy's note): wraps onto up to two lines instead of being cut on one
        local lines = math.min(2, math.floor(left / 14))
        cd.sub:SetWordWrap(true)
        cd.sub:SetSpacing(2)
        cd.sub:SetPoint("TOPLEFT", 12, -(y + 1))
        cd.sub:SetPoint("RIGHT", -12, 0)
        cd.sub:SetHeight(lines * 14)
        cd.sub:SetText(ns.Colorize(f.note, C.muted))
      else
        cd.sub:SetWordWrap(false)
        cd.sub:SetHeight(14)
        cd.sub:SetPoint("BOTTOMLEFT", 12, 9)
        cd.sub:SetPoint("RIGHT", -10, 0)
        cd.sub:SetText((f.foot and left >= 16) and ns.Colorize(f.foot, C.muted) or "")
      end
      return
    end
    hideRows(cd)
    cd.sub:SetWordWrap(false)
    cd.sub:SetSpacing(4)
    cd.sub:SetHeight(0)
    cd.sub:ClearAllPoints()
    if f.big then cd.sub:SetPoint("TOPLEFT", cd.big, "BOTTOMLEFT", 0, -6) else cd.sub:SetPoint("TOPLEFT", 12, -30) end
    cd.sub:SetPoint("RIGHT", -10, 0)
    -- one line per fact, never wrapped; cut to the lines that fit so nothing spills into the next card
    local sub = f.sub or ""
    local ch = cd:GetHeight() or 0
    if ch < 40 then ch = 106 end -- not laid out yet
    local room = ch - (f.big and 62 or 40)
    local maxLines = math.max(1, math.floor(room / 15))
    local lines = {}
    for line in (sub .. "\n"):gmatch("(.-)\n") do
      if #lines >= maxLines then break end
      lines[#lines + 1] = line
    end
    cd.sub:SetText(table.concat(lines, "\n"))
  end

  -- move card i forward until it shows a fact no other card shows
  local function unique(i)
    local n = #spotFacts
    if n < 2 then return end
    for _ = 1, n do
      local clash = false
      for j = 1, #spots do
        if j ~= i and ((spotIdx[i] - 1) % n) == ((spotIdx[j] - 1) % n) then clash = true end
      end
      if not clash or n < #spots then return end
      spotIdx[i] = spotIdx[i] + 1
    end
  end

  function tab:ShowSpots()
    for i = 1, #spots do unique(i) paint(i) end
  end

  function tab:NextSpot(i)
    if #spotFacts == 0 then return end
    spotIdx[i] = spotIdx[i] + 1
    unique(i)
    paint(i)
  end

  -- rotate every 20 s while the Stats tab is open (a card you're hovering waits)
  C_Timer.NewTicker(20, function()
    if not tab:IsVisible() then return end
    tab:BuildSpots()
    for i = 1, #spots do if not spots[i].hover then spotIdx[i] = spotIdx[i] + #spots end end
    tab:ShowSpots()
  end)

  function tab:SetPage(k, h)
    page = k
    if h then histMode = h end
    paintPages()
    self:Refresh()
  end

  paintPages()
end)
