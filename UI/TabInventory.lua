-- Chillan? – (1.4.91) the Inventory tab: pick a character (yours, or a gang member who shares), Bags
-- or Bank, as the game's bag grid or as a list. Favourites (gold border, star) sit on top across all
-- your characters; the search looks across every character; filters narrow it down.
local ADDON, ns = ...
local UI, C, hex = ns.UI, ns.C, ns.hex

local PAD, SLOT, SGAP, PER_ROW, BAG_GAP = 16, 36, 5, 8, 36
local GOLD = "E0B04F"
local FILTERS = { "All", "Gear", "Trade goods", "Consumables", "Quest", "Junk" }

local function itemName(id)
  local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local ok, name, link, q = pcall(get, id)
  if ok and name then return name, q, link end
  if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
  return nil
end
local function qcol(q)
  local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or 1]
  return c and c.r and string.format("%02x%02x%02x", c.r * 255, c.g * 255, c.b * 255) or "FFFFFF"
end
local function icon(id)
  if C_Item and C_Item.GetItemIconByID then local ok, i = pcall(C_Item.GetItemIconByID, id) if ok and i then return i end end
  return 134400
end
local function classHex(cls)
  local c = cls and RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls]
  return c and c.colorStr and c.colorStr:sub(3) or C.text
end
local function ago(t) return t and ns.Ago and ns.Ago(t) or "never" end

ns:RegisterTab("inventory", "Inventory", "Board", function(tab)
  local INV = ns.Inventory
  local st = { key = nil, kind = 1, view = 1, filter = 1, q = "" }
  tab.st = st

  -- the top row: who · Bags/Bank · Grid/List · search · when
  local who = UI.Button(tab, 230, 28, "", "secondary", function(self) tab:PickMenu(self) end)
  who:SetPoint("TOPLEFT", PAD, -12)
  who.label:ClearAllPoints()
  who.label:SetPoint("LEFT", 10, 0)
  who.label:SetPoint("RIGHT", -10, 0)
  who.label:SetJustifyH("LEFT")
  who.label:SetWordWrap(false)
  local kindSeg = UI.Seg(tab, { "Bags", "Bank" }, function() return st.kind end, function(i) st.kind = i tab:Refresh() end)
  kindSeg:SetPoint("LEFT", who, "RIGHT", 10, 0)
  local viewSeg = UI.Seg(tab, { "Grid", "List" }, function() return st.view end, function(i) st.view = i tab:Refresh() end)
  viewSeg:SetPoint("LEFT", kindSeg, "RIGHT", 10, 0)
  local search = UI.EditBox(tab, 200, 28, "Search all characters", function(self) self:ClearFocus() end)
  search:SetPoint("LEFT", viewSeg, "RIGHT", 10, 0)
  search:SetPoint("RIGHT", tab, "RIGHT", -PAD - 130, 0)
  tab.search = search
  local when = UI.Text(tab, 11, nil, C.dim)
  when:SetPoint("RIGHT", tab, "TOPRIGHT", -PAD, -26)
  when:SetJustifyH("RIGHT")
  when:SetWidth(124)
  when:SetWordWrap(false)

  -- filters
  local chips = {}
  local x = PAD
  for i, name in ipairs(FILTERS) do
    local b = UI.Button(tab, 0, 24, name, "nav", function() st.filter = i tab:Refresh() end)
    b:SetWidth(math.ceil(b.label:GetStringWidth()) + 22)
    b:SetPoint("TOPLEFT", x, -50)
    x = x + b:GetWidth() + 6
    chips[i] = b
  end
  local used = UI.Text(tab, 11, nil, C.muted)
  used:SetPoint("RIGHT", tab, "TOPRIGHT", -PAD, -62)

  -- the scrolling area
  local scroll = CreateFrame("ScrollFrame", nil, tab)
  scroll:SetPoint("TOPLEFT", PAD, -84)
  scroll:SetPoint("BOTTOMRIGHT", -PAD, 30)
  local content = CreateFrame("Frame", nil, scroll)
  content:SetSize(600, 400)
  scroll:SetScrollChild(content)
  scroll:EnableMouseWheel(true)
  scroll:SetScript("OnMouseWheel", function(self, d)
    local max = math.max(0, content:GetHeight() - self:GetHeight())
    self:SetVerticalScroll(math.min(max, math.max(0, self:GetVerticalScroll() - d * 50)))
  end)
  local foot = UI.Text(tab, 11, nil, C.dim)
  foot:SetPoint("BOTTOMLEFT", PAD, 10)
  foot:SetText("Right-click an item to make it a favourite · shift-click to link it in chat")

  -- pools
  local function pool(make)
    local P = { list = {}, n = 0 }
    function P:Reset() for _, f in ipairs(self.list) do f:Hide() end self.n = 0 end
    function P:Get() self.n = self.n + 1 local f = self.list[self.n] if not f then f = make() self.list[self.n] = f end f:Show() return f end
    return P
  end
  local texts = pool(function()
    local t = UI.Text(content, 12, "bold", C.text)
    t:SetJustifyH("LEFT")
    return t
  end)
  local function onSlotEnter(self)
    if not self.e then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if self.e.l then pcall(GameTooltip.SetHyperlink, GameTooltip, self.e.l) else pcall(GameTooltip.SetItemByID, GameTooltip, self.e.i) end
    if self.where then GameTooltip:AddLine(self.where, 0.75, 0.78, 0.82, true) end
    GameTooltip:Show()
  end
  local function onSlotClick(self, button)
    local e = self.e
    if not e then return end
    if button == "RightButton" then
      UI.Menu(self, { { text = INV.IsFav(e.i) and "Remove from favourites" or "Make it a favourite", func = function() INV.ToggleFav(e.i) end } })
      return
    end
    if IsShiftKeyDown() and ChatEdit_InsertLink then
      local _, _, link = itemName(e.i)
      ChatEdit_InsertLink(e.l or link)
    end
  end
  local slots = pool(function()
    local b = CreateFrame("Button", nil, content)
    b:SetSize(SLOT, SLOT)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    b.bg:SetColorTexture(hex("18171F"))
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 2, -2) b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.edge = {}
    for i, s in ipairs({ { "TOPLEFT", "TOPRIGHT", nil, 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 1 }, { "TOPLEFT", "BOTTOMLEFT", 1, nil }, { "TOPRIGHT", "BOTTOMRIGHT", 1, nil } }) do
      local l = b:CreateTexture(nil, "OVERLAY")
      l:SetPoint(s[1]) l:SetPoint(s[2])
      if s[3] then l:SetWidth(s[3]) else l:SetHeight(s[4]) end
      b.edge[i] = l
    end
    b.count = UI.Text(b, 11, "bold", "FFFFFF", "OVERLAY")
    b.count:SetPoint("BOTTOMRIGHT", -2, 2)
    b.star = UI.Icon(b, "Star", 12, GOLD)
    b.star:SetPoint("TOPRIGHT", 3, 3)
    b:SetScript("OnEnter", onSlotEnter)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", onSlotClick)
    return b
  end)
  local function paintSlot(b, e, dim, size, where)
    b:SetSize(size or SLOT, size or SLOT)
    b.e, b.where = e, where
    local fav = e and INV.IsFav(e.i)
    local col = e and (fav and GOLD or qcol(e.q)) or "2A2838"
    for i, l in ipairs(b.edge) do
      l:SetColorTexture(hex(col))
      if i <= 2 then l:SetHeight(fav and 2 or 1) else l:SetWidth(fav and 2 or 1) end
    end
    b.icon:SetShown(e ~= nil)
    if e then b.icon:SetTexture(icon(e.i)) end
    b.count:SetText(e and e.c and tostring(e.c) or "")
    b.star:SetShown(fav and true or false)
    b:SetAlpha(dim and 0.25 or 1)
  end
  local rows = pool(function()
    local r = CreateFrame("Button", nil, content)
    r:SetHeight(26)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r.line = r:CreateTexture(nil, "BACKGROUND")
    r.line:SetPoint("TOPLEFT") r.line:SetPoint("TOPRIGHT") r.line:SetHeight(1)
    r.line:SetColorTexture(hex("26243A"))
    r.slot = slots:Get()
    r.slot:SetParent(r)
    r.slot:ClearAllPoints()
    r.slot:SetPoint("LEFT", 0, 0)
    r.name = UI.Text(r, 12, "semi", C.text)
    r.name:SetPoint("LEFT", 32, 0)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    r.value = UI.Text(r, 12, nil, GOLD)
    r.value:SetPoint("RIGHT", 0, 0) r.value:SetWidth(90) r.value:SetJustifyH("RIGHT")
    r.kind = UI.Text(r, 11, nil, C.muted)
    r.kind:SetPoint("RIGHT", r.value, "LEFT", -10, 0) r.kind:SetWidth(110) r.kind:SetJustifyH("LEFT")
    r.count = UI.Text(r, 12, nil, C.text)
    r.count:SetPoint("RIGHT", r.kind, "LEFT", -10, 0) r.count:SetWidth(60) r.count:SetJustifyH("RIGHT")
    r.name:SetPoint("RIGHT", r.count, "LEFT", -10, 0)
    return r
  end)
  -- rows hold a slot of their own (taken from the pool once); the grid's slots are the rest
  local gridSlots = pool(function() local b = slots:Get() return b end)

  local function passes(e)
    if st.filter == 1 then return true end
    return INV.Group(e) == FILTERS[st.filter]
  end

  -- the character picker
  function tab:PickMenu(anchor)
    local items = {}
    for _, ch in ipairs(INV.Characters()) do
      local label = "|cff" .. classHex(ch.class) .. ch.label .. "|r" .. (ch.you and "  |cff8B919Ayou|r" or "") .. (ch.own and "" or "  |cff8B919Ashared|r")
      items[#items + 1] = { text = label, func = function() st.key = ch.key tab:Refresh() end }
    end
    -- online gang members who haven't shared with you yet: ask
    for pid, p in pairs(ns.db.people or {}) do
      if pid ~= ns.pid and not (ns.db.invGang and ns.db.invGang[pid]) and ns:IsOnline(p) then
        local nm = ns:PersonAlias(p) or ns.ShortName(p.main or "") or "?"
        items[#items + 1] = { text = nm .. "  |cff8B919Aask to see|r", func = function()
          INV:Ask(pid, "bags") INV:Ask(pid, "bank")
          st.key = "g:" .. pid
          st.asked = ns.Now()
          tab:Refresh()
        end }
      end
    end
    UI.Menu(anchor, items, true)
  end

  local function bagsOf(r) return r and (st.kind == 1 and r.bags or r.bank) or nil end

  function tab:Refresh()
    texts:Reset() gridSlots:Reset() rows:Reset()
    kindSeg:Refresh() viewSeg:Refresh()
    for i, b in ipairs(chips) do b:SetStyle(st.filter == i and "mkOn" or "nav") end
    local chars = INV.Characters()
    if not st.key and chars[1] then st.key = chars[1].key end
    local r = INV.Get(st.key)
    local cur
    for _, ch in ipairs(chars) do if ch.key == st.key then cur = ch end end
    local pidAsked = st.key and st.key:match("^g:(.+)$")
    local label = cur and ("|cff" .. classHex(cur.class) .. cur.label .. "|r" .. (cur.level and ("  |cff8B919A" .. cur.level .. (cur.you and " · you" or "") .. "|r") or ""))
      or (pidAsked and (ns:PersonAlias(ns:GetPerson(pidAsked)) or "?") .. "  |cff8B919Aasked …|r") or "Pick a character"
    who.label:SetText(label)
    local at = r and (st.kind == 1 and r.at or r.bankAt)
    when:SetText(at and ((st.kind == 1 and "bags " or "bank ") .. ago(at)) or "")
    local W = math.max(400, math.floor(scroll:GetWidth() + 0.5))
    content:SetWidth(W)
    local y = 0
    local q = (search:GetText() or ""):lower()

    -- search across all characters
    if #q >= 2 then
      local hdr = texts:Get()
      hdr:SetPoint("TOPLEFT", 0, -y)
      local every = INV.Everywhere()
      local hits = {}
      for id, places in pairs(every) do
        local nm = itemName(id)
        if nm and nm:lower():find(q, 1, true) then hits[#hits + 1] = { id = id, name = nm, places = places } end
      end
      table.sort(hits, function(a, b) return a.name < b.name end)
      hdr:SetText(ns.Colorize(("\"" .. q .. "\" on all characters · " .. #hits .. (#hits == 1 and " item" or " items")):upper(), C.muted))
      y = y + 22
      for i = 1, math.min(#hits, 40) do
        local h = hits[i]
        local row = rows:Get()
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -y) row:SetPoint("RIGHT", content, "RIGHT", 0, 0)
        local _, qq = itemName(h.id)
        paintSlot(row.slot, { i = h.id, q = qq }, false, 22)
        row.name:SetText("|cff" .. qcol(qq) .. h.name .. "|r")
        local bits = {}
        for _, p in ipairs(h.places) do
          local w = {}
          if p.bags > 0 then w[#w + 1] = p.bags .. " in bags" end
          if p.bank > 0 then w[#w + 1] = p.bank .. " in bank" end
          bits[#bits + 1] = "|cff" .. classHex(p.class) .. p.label .. "|r " .. table.concat(w, ", ")
        end
        row.count:SetText("") row.kind:SetText("")
        row.value:SetWidth(W - 260)
        row.value:SetText("|cffC8C5D8" .. table.concat(bits, "   ") .. "|r")
        y = y + 28
      end
      if #hits == 0 then
        local t = texts:Get() t:SetPoint("TOPLEFT", 0, -y) t:SetText(ns.Colorize("Nothing by that name on your characters.", C.dim)) y = y + 22
      end
      y = y + 14
    end

    -- favourites across all characters
    local every
    local favs = {}
    for id in pairs(ns.db.invFav or {}) do favs[#favs + 1] = id end
    if #favs > 0 then
      every = every or INV.Everywhere()
      local hdr = texts:Get()
      hdr:SetPoint("TOPLEFT", 0, -y)
      hdr:SetText(ns.Colorize("FAVOURITES · ALL CHARACTERS", GOLD))
      y = y + 20
      local fx = 0
      table.sort(favs)
      for _, id in ipairs(favs) do
        local b = gridSlots:Get()
        b:SetParent(content)
        b:ClearAllPoints()
        if fx + SLOT > W then fx = 0 y = y + SLOT + SGAP end
        b:SetPoint("TOPLEFT", fx, -y)
        local _, qq = itemName(id)
        local total, bits = 0, {}
        for _, p in ipairs(every[id] or {}) do
          total = total + p.bags + p.bank
          bits[#bits + 1] = p.label .. ": " .. (p.bags + p.bank) .. (p.bank > 0 and (" (" .. p.bank .. " in bank)") or "")
        end
        paintSlot(b, { i = id, q = qq, c = total > 1 and total or nil }, total == 0, SLOT, #bits > 0 and table.concat(bits, "\n") or "None on your characters")
        fx = fx + SLOT + SGAP
      end
      y = y + SLOT + 18
    end

    local bags = bagsOf(r)
    local usedN, totalN = 0, 0
    for _, b in ipairs(bags or {}) do
      totalN = totalN + b.n
      for _ in pairs(b.s) do usedN = usedN + 1 end
    end
    used:SetText(bags and (usedN .. " of " .. totalN .. " slots used") or "")
    if not bags or #bags == 0 then
      local t = texts:Get()
      t:SetPoint("TOPLEFT", 0, -y)
      local msg
      if pidAsked and not r then msg = "Asked. If they share their bags (Settings › Market), they show up here in a moment."
      elseif st.kind == 2 then msg = "This character's bank hasn't been seen yet. Open the bank once on them."
      else msg = "Nothing seen yet for this character. Log in on them once." end
      t:SetText(ns.Colorize(msg, C.dim))
      y = y + 24
    elseif st.view == 1 then
      -- the grid: bags side by side, as many as fit
      local bagW = PER_ROW * SLOT + (PER_ROW - 1) * SGAP
      local cols = math.max(1, math.floor((W + BAG_GAP) / (bagW + BAG_GAP)))
      local rowH, col = 0, 0
      for _, b in ipairs(bags) do
        local bx = col * (bagW + BAG_GAP)
        local t = texts:Get()
        t:SetPoint("TOPLEFT", bx, -y)
        t:SetText(b.name .. ns.Colorize("  " .. b.n .. " slots", C.dim))
        local lines = math.ceil(b.n / PER_ROW)
        for s = 1, b.n do
          local sb = gridSlots:Get()
          sb:SetParent(content)
          sb:ClearAllPoints()
          local cx, cy = (s - 1) % PER_ROW, math.floor((s - 1) / PER_ROW)
          sb:SetPoint("TOPLEFT", bx + cx * (SLOT + SGAP), -(y + 20 + cy * (SLOT + SGAP)))
          local e = b.s[s]
          paintSlot(sb, e, e and not passes(e) or (not e and st.filter ~= 1))
        end
        rowH = math.max(rowH, 20 + lines * (SLOT + SGAP))
        col = col + 1
        if col >= cols then y = y + rowH + 14 rowH, col = 0, 0 end
      end
      if col > 0 then y = y + rowH + 14 end
    else
      -- the list: one row per item, by value
      local per = {}
      for _, b in ipairs(bags) do
        for _, e in pairs(b.s) do
          if passes(e) then
            local k = e.l or e.i
            per[k] = per[k] or { i = e.i, q = e.q, l = e.l, c = 0 }
            per[k].c = per[k].c + (e.c or 1)
          end
        end
      end
      local list = {}
      for _, x in pairs(per) do
        local m = ns.Market and ns.Market.Get and ns.Market:Get(x.i)
        x.v = m and m.v and m.v * x.c or 0
        list[#list + 1] = x
      end
      table.sort(list, function(a, b) if a.v ~= b.v then return a.v > b.v end return a.i < b.i end)
      local hd = texts:Get()
      hd:SetPoint("TOPLEFT", 32, -y)
      hd:SetText(ns.Colorize("ITEM", C.muted))
      y = y + 18
      for _, x in ipairs(list) do
        local row = rows:Get()
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -y) row:SetPoint("RIGHT", content, "RIGHT", 0, 0)
        paintSlot(row.slot, { i = x.i, q = x.q, l = x.l }, false, 22)
        local nm = itemName(x.i)
        row.name:SetText("|cff" .. qcol(x.q) .. (nm or ("item " .. x.i)) .. "|r")
        row.count:SetText(tostring(x.c))
        row.kind:SetText(INV.Group(x))
        row.value:SetWidth(90)
        row.value:SetText(x.v > 0 and ns.Money(x.v) or ns.Colorize("—", C.dim))
        y = y + 28
      end
    end
    content:SetHeight(y + 10)
  end

  search.edit:HookScript("OnTextChanged", function() if tab:IsVisible() then tab:Refresh() end end)
  tab:SetScript("OnSizeChanged", function() if tab:IsVisible() then tab:Refresh() end end)
  local soon = false
  local function later()
    if soon or not tab:IsVisible() then return end
    soon = true
    C_Timer.After(0.5, function() soon = false if tab:IsVisible() then tab:Refresh() end end)
  end
  ns:Listen("INVENTORY", later)
  local ev = CreateFrame("Frame")
  ev:RegisterEvent("GET_ITEM_INFO_RECEIVED")
  ev:SetScript("OnEvent", later)
end)
