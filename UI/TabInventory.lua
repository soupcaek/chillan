-- Chillan? – (1.4.91) the Inventory tab: pick a character (yours, or a gang member who shares), Bags
-- or Bank, as the game's bag grid or as a list. Favourites (gold border, star) sit on top across all
-- your characters; the search looks across every character; filters narrow it down.
local ADDON, ns = ...
local UI, C, hex = ns.UI, ns.C, ns.hex

local PAD, SLOT, SGAP, PER_ROW, BAG_GAP = 16, 36, 5, 8, 36
local GOLD = "E0B04F"
local GEAR_W, GS = 340, 34          -- (1.4.91) the character view's width and its slot size
local GREEN, RED = "5FCB8A", "E06B6B"
local LEFT_COL = { 1, 2, 3, 15, 5, 4, 19, 9 }
local RIGHT_COL = { 10, 6, 7, 8, 11, 12, 13, 14 }
local WEAPONS = { 16, 17, 18 }
local CLASS_ICON = { WARRIOR = "Warrior", MAGE = "Mage", ROGUE = "Rogue", DRUID = "Druid", HUNTER = "Hunter",
  SHAMAN = "Shaman", PRIEST = "Priest", WARLOCK = "Warlock", PALADIN = "Paladin" }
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
  local st = { person = "me", key = nil, kind = 1, view = 1, filter = 1, q = "" }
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

  -- (1.5.1) the picked person's characters, one chip each (greyed when there's nothing to see)
  local charHead = UI.Text(tab, 10, "bold", C.muted)
  charHead:SetPoint("LEFT", tab, "TOPLEFT", PAD, -62)
  charHead:SetText("CHARACTERS")
  local charChips = {}
  tab.charChips = charChips
  local function charChip(i)
    local b = charChips[i]
    if not b then
      b = UI.Button(tab, 0, 24, "", "nav", function(self, button)
        if button == "RightButton" then
          -- (1.5.1) a deleted alt can be removed (logging in on it brings it back)
          if self.you then return end
          UI.Menu(self, { { text = "Remove " .. (self.name or "this character") .. " (deleted character)", func = function()
            INV.Remove(self.key)
            if st.key == self.key then st.key = nil end
            tab:Refresh()
          end } })
          return
        end
        st.key = self.key tab:AskIfNeeded() tab:Refresh()
      end)
      b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
      charChips[i] = b
    end
    return b
  end

  -- filters (for the bags, above them)
  local chips = {}
  local x = PAD + GEAR_W + 12
  for i, name in ipairs(FILTERS) do
    local b = UI.Button(tab, 0, 24, name, "nav", function() st.filter = i tab:Refresh() end)
    b:SetWidth(math.ceil(b.label:GetStringWidth()) + 22)
    b:SetPoint("TOPLEFT", x, -84)
    x = x + b:GetWidth() + 6
    chips[i] = b
  end
  local used = UI.Text(tab, 11, nil, C.muted)
  used:SetPoint("RIGHT", tab, "TOPRIGHT", -PAD, -96)

  -- the scrolling area
  local scroll = CreateFrame("ScrollFrame", nil, tab)
  scroll:SetPoint("TOPLEFT", PAD + GEAR_W + 12, -118)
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

  ---------------------------------------------------------------------------
  -- (1.4.91) the character view: the gear panel left of the bags
  ---------------------------------------------------------------------------
  local G = ns.Gear
  local gp = UI.Section(tab, "Gear")
  gp:SetPoint("TOPLEFT", PAD, -84)
  gp:SetPoint("BOTTOMLEFT", PAD, 30)
  gp:SetWidth(GEAR_W)
  tab.gear = gp
  local BW = GEAR_W - 24
  -- (1.4.91) the panel scrolls when the window is too short for it (6 px margins keep the "!" marks unclipped)
  local gsf = CreateFrame("ScrollFrame", nil, gp)
  gsf:SetPoint("TOPLEFT", gp.body, "TOPLEFT", -6, 4)
  gsf:SetPoint("BOTTOMRIGHT", gp.body, "BOTTOMRIGHT", 6, -4)
  local inner = CreateFrame("Frame", nil, gsf)
  inner:SetSize(BW + 12, 600)
  gsf:SetScrollChild(inner)
  local body = CreateFrame("Frame", nil, inner)
  body:SetPoint("TOPLEFT", 6, -6)
  body:SetSize(BW, 590)
  gsf:EnableMouseWheel(true)
  gsf:SetScript("OnMouseWheel", function(self, d)
    local max = math.max(0, inner:GetHeight() - self:GetHeight())
    self:SetVerticalScroll(math.min(max, math.max(0, self:GetVerticalScroll() - d * 40)))
  end)
  tab.gearScroll, tab.gearInner = gsf, inner
  local function gearSlot(mirror)
    local b = CreateFrame("Button", nil, body)
    b:SetSize(GS, GS)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    b.bg:SetColorTexture(hex("18171F"))
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 2, -2) b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.edge = {}
    for i, sp in ipairs({ { "TOPLEFT", "TOPRIGHT", nil, 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 1 }, { "TOPLEFT", "BOTTOMLEFT", 1, nil }, { "TOPRIGHT", "BOTTOMRIGHT", 1, nil } }) do
      local l = b:CreateTexture(nil, "OVERLAY")
      l:SetPoint(sp[1]) l:SetPoint(sp[2])
      if sp[3] then l:SetWidth(sp[3]) else l:SetHeight(sp[4]) end
      b.edge[i] = l
    end
    -- the "!" for a missing enchant, at the slot's lower outer corner
    b.warn = CreateFrame("Frame", nil, b)
    b.warn:SetSize(14, 14)
    b.warn:SetPoint("CENTER", b, mirror and "BOTTOMRIGHT" or "BOTTOMLEFT", mirror and -1 or 1, 1)
    b.warn:SetFrameLevel(b:GetFrameLevel() + 3)
    b.warn.dot = b.warn:CreateTexture(nil, "ARTWORK")
    b.warn.dot:SetAllPoints()
    b.warn.dot:SetTexture(ns.TEX .. "Circle")
    b.warn.dot:SetVertexColor(hex(GOLD))
    b.warn.t = UI.Text(b.warn, 10, "bold", "141319", "OVERLAY")
    b.warn.t:SetPoint("CENTER", 0, 0)
    b.warn.t:SetText("!")
    b.lvl = UI.Text(body, 12, "bold", C.text)
    b.arrow = UI.Icon(body, "Up", 10, GREEN)
    if mirror then
      b.lvl:SetPoint("BOTTOMRIGHT", b, "LEFT", -6, 0)
      b.lvl:SetJustifyH("RIGHT")
      b.arrow:SetPoint("TOPRIGHT", b, "LEFT", -6, -2)
    else
      b.lvl:SetPoint("BOTTOMLEFT", b, "RIGHT", 6, 0)
      b.lvl:SetJustifyH("LEFT")
      b.arrow:SetPoint("TOPLEFT", b, "RIGHT", 6, -2)
    end
    b:SetScript("OnEnter", function(self)
      if not self.str then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      pcall(GameTooltip.SetHyperlink, GameTooltip, self.str)
      if self.missing then GameTooltip:AddLine("No enchant", 0.88, 0.69, 0.31) end
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", function(self)
      if self.str and IsShiftKeyDown() and ChatEdit_InsertLink then
        local _, link = G.Link(self.c)
        if link then ChatEdit_InsertLink(link) end
      end
    end)
    return b
  end
  local gslots = {}
  for i, slot in ipairs(LEFT_COL) do
    local b = gearSlot(false)
    b:SetPoint("TOPLEFT", 0, -(i - 1) * (GS + 8))
    gslots[slot] = b
  end
  for i, slot in ipairs(RIGHT_COL) do
    local b = gearSlot(true)
    b:SetPoint("TOPRIGHT", body, "TOPLEFT", BW, -(i - 1) * (GS + 8))
    gslots[slot] = b
  end
  local colH = 8 * GS + 7 * 8
  local WSTEP = GS + 30
  local wx = math.floor((BW - 3 * WSTEP + 24) / 2)
  for i, slot in ipairs(WEAPONS) do
    local b = gearSlot(false)
    b:SetPoint("TOPLEFT", wx + (i - 1) * WSTEP, -(colH + 10))
    gslots[slot] = b
  end
  tab.gslots = gslots

  -- the middle: your model, or the class crest
  local mid = CreateFrame("Frame", nil, body)
  mid:SetPoint("TOP", body, "TOPLEFT", BW / 2, 0)
  mid:SetSize(BW - 2 * (GS + 30), colH)
  local model = CreateFrame("PlayerModel", nil, mid)
  model:SetPoint("TOP", 0, 0)
  model:SetSize(BW - 2 * (GS + 30), 250)
  tab.model = model
  local crest = CreateFrame("Frame", nil, mid)
  crest:SetSize(78, 78)
  crest:SetPoint("TOP", 0, -14)
  crest.base = crest:CreateTexture(nil, "BACKGROUND", nil, 1)
  crest.base:SetPoint("TOPLEFT", 1, -1) crest.base:SetPoint("BOTTOMRIGHT", -1, 1)
  crest.base:SetTexture(ns.TEX .. "PortraitMask")
  crest.base:SetVertexColor(hex("211F2B"))
  crest.face = crest:CreateTexture(nil, "ARTWORK")
  crest.face:SetPoint("TOPLEFT", 4, -4) crest.face:SetPoint("BOTTOMRIGHT", -4, 4)
  if crest.face.SetMask then pcall(crest.face.SetMask, crest.face, ns.TEX .. "PortraitMask") end
  crest.ring = crest:CreateTexture(nil, "OVERLAY", nil, 1)
  crest.ring:SetAllPoints()
  crest.ring:SetTexture(ns.TEX .. "PortraitRing")
  tab.crest = crest
  local gName = UI.Text(mid, 13, "bold", C.text)
  local gSub = UI.Text(mid, 10, nil, C.muted)
  local gAvg = UI.Text(mid, 17, "bold", C.text)
  local gAvgL = UI.Text(mid, 10, nil, C.muted)
  local gVs = UI.Text(mid, 10, nil, C.muted)
  local gNote = UI.Text(mid, 11, nil, C.dim)
  for _, t in ipairs({ gName, gSub, gAvg, gAvgL, gVs, gNote }) do t:SetJustifyH("CENTER") t:SetWidth(mid:GetWidth()) t:SetWordWrap(false) end
  gNote:SetWordWrap(true)
  gAvgL:SetText("average item level")
  tab.gAvg, tab.gVs, tab.gName = gAvg, gVs, gName

  -- below the weapons: sets, then the summary line
  local setY = colH + 10 + GS + 14
  local sline = body:CreateTexture(nil, "ARTWORK")
  sline:SetColorTexture(hex("26243A"))
  sline:SetPoint("TOPLEFT", 0, -setY) sline:SetPoint("TOPRIGHT", body, "TOPLEFT", BW, -setY)
  sline:SetHeight(1)
  local setHead = UI.Text(body, 10, "bold", C.muted)
  setHead:SetPoint("TOPLEFT", 0, -(setY + 10))
  setHead:SetText("SETS")
  local setRows = {}
  for i = 1, 3 do
    local r = {}
    r.name = UI.Text(body, 12, "semi", C.text)
    r.name:SetPoint("TOPLEFT", 0, -(setY + 26 + (i - 1) * 36))
    r.name:SetWidth(BW - 60) r.name:SetJustifyH("LEFT") r.name:SetWordWrap(false)
    r.count = UI.Text(body, 12, "bold", C.text)
    r.count:SetPoint("TOPRIGHT", body, "TOPLEFT", BW, -(setY + 26 + (i - 1) * 36))
    r.count:SetJustifyH("RIGHT")
    r.bonus = UI.Text(body, 11, nil, GREEN)
    r.bonus:SetPoint("TOPLEFT", 0, -(setY + 42 + (i - 1) * 36))
    r.bonus:SetWidth(BW) r.bonus:SetJustifyH("LEFT") r.bonus:SetWordWrap(false)
    setRows[i] = r
  end
  local summary = UI.Text(body, 11, nil, C.muted)
  summary:SetWidth(BW) summary:SetJustifyH("LEFT") summary:SetWordWrap(false)
  tab.gSummary, tab.setRows = summary, setRows

  local function slotInfo(c)
    local str = G.ItemString(c)
    if not str then return nil end
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local ok, _, link, q = pcall(get, str)
    local id = tonumber(c:match("^(%d+)"))
    return str, (ok and q) or nil, id
  end
  -- the average: a two-hander counts for both hands (like the game's own number)
  local function avgOf(gear)
    if not gear then return nil end
    local sum, n = 0, 0
    for _, sl in ipairs(G.SLOTS) do
      local lv = G.Level(gear[sl[1]])
      if lv then
        sum, n = sum + lv, n + 1
        if sl[1] == 16 and not gear[17] then
          local id = tonumber(gear[16]:match("^(%d+)"))
          local ok, _, _, _, loc = pcall(C_Item.GetItemInfoInstant, id)
          if ok and loc == "INVTYPE_2HWEAPON" then sum, n = sum + lv, n + 1 end
        end
      end
    end
    return n > 0 and sum / n or nil
  end
  tab.AvgOf = avgOf

  function tab:PaintGear(cur)
    local gear, gearAt, knowsEnch = INV.GearOf(st.key)
    local you = cur and cur.you
    local mine = G:Mine()
    local level = cur and cur.level
    local missing, better, worse = 0, 0, 0
    for slot, b in pairs(gslots) do
      local c = gear and gear[slot]
      local str, q, id = slotInfo(c)
      b.c, b.str = c, str
      local col = c and qcol(q) or "2A2838"
      for _, l in ipairs(b.edge) do l:SetColorTexture(hex(col)) end
      b.icon:SetShown(c ~= nil)
      if id then b.icon:SetTexture(icon(id)) end
      local lv = c and G.Level(c)
      b.lvl:SetText(lv and tostring(lv) or "")
      b.lvl:SetTextColor(hex(c and qcol(q) or C.text))
      local dir
      if not you and lv and slot ~= 4 and slot ~= 19 then
        local m = G.Level(mine[slot])
        if m and lv > m then dir = 1 elseif m and lv < m then dir = -1 elseif not mine[slot] then dir = 1 end
      end
      b.arrow:SetShown(dir ~= nil)
      if dir then
        b.arrow:SetVertexColor(hex(dir > 0 and GREEN or RED))
        if b.arrow.SetRotation then b.arrow:SetRotation(dir > 0 and 0 or math.pi) end
        if dir > 0 then better = better + 1 else worse = worse + 1 end
      end
      b.missing = knowsEnch and c and G.Enchantable(slot, c, level) and not G.Enchant(c) or false
      b.warn:SetShown(b.missing and true or false)
      if b.missing then missing = missing + 1 end
    end
    -- the middle
    model:SetShown(you and true or false)
    crest:SetShown(not you)
    if you then
      pcall(model.SetUnit, model, "player")
      gName:SetPoint("TOP", 0, -250)
    else
      local nm = cur and cur.class and CLASS_ICON[cur.class]
      crest.face:SetTexture(nm and ("Interface\\Icons\\ClassIcon_" .. nm) or 134400)
      crest.ring:SetVertexColor(hex(cur and classHex(cur.class) or "6A6788"))
      gName:SetPoint("TOP", 0, -102)
    end
    gSub:SetPoint("TOP", gName, "BOTTOM", 0, -3)
    gAvg:SetPoint("TOP", gSub, "BOTTOM", 0, you and -4 or -12)
    gAvgL:SetPoint("TOP", gAvg, "BOTTOM", 0, -1)
    gVs:SetPoint("TOP", gAvgL, "BOTTOM", 0, -2)
    gNote:SetPoint("TOP", gVs, "BOTTOM", 0, -10)
    gName:SetText(cur and ("|cff" .. classHex(cur.class) .. cur.label .. "|r") or "")
    local cls = cur and cur.class and (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[cur.class] or cur.class:lower()) or ""
    local when = you and "wearing now" or (gearAt and ("gear " .. ago(gearAt))) or "no gear seen"
    gSub:SetText(((level and (level .. " ") or "") .. cls:lower() .. " · " .. when):gsub("^ · ", ""))
    local avg = avgOf(gear)
    gAvg:SetText(avg and string.format("%.1f", avg) or "–")
    gAvgL:SetShown(avg ~= nil)
    local myAvg = avgOf(mine)
    if not you and avg and myAvg then
      local d = avg - myAvg
      local dc = d > 0.05 and GREEN or d < -0.05 and RED or C.muted
      gVs:SetText(string.format("|cff%s%s%.1f|r vs your %.1f", dc, d >= 0 and "+" or "", d, myAvg))
    else
      gVs:SetText("")
    end
    if not gear or next(gear) == nil then
      gNote:SetText(cur and cur.own and ("Log in on " .. cur.label .. " once to see the gear.") or "No gear shared yet.")
    else
      gNote:SetText("")
    end
    gp.right:SetText(you and "live" or "")
    -- sets
    local sets = gear and G.Sets(gear) or {}
    for i, r in ipairs(setRows) do
      local x = sets[i]
      r.name:SetShown(x ~= nil) r.count:SetShown(x ~= nil) r.bonus:SetShown(x ~= nil)
      if x then
        r.name:SetText("|cffA66BFF" .. x.name .. "|r")
        r.count:SetText(x.worn .. " / " .. (x.total or "?"))
        local bits = {}
        if x.active and x.active > 0 then bits[#bits + 1] = "(" .. x.active .. ") bonus active" end
        if x.nextAt then bits[#bits + 1] = "(" .. x.nextAt .. ") at " .. (x.nextAt - x.worn) .. " more" end
        r.bonus:SetText(#bits > 0 and table.concat(bits, " · ") or "no bonus yet")
        r.bonus:SetTextColor(hex(x.active and x.active > 0 and GREEN or C.muted))
      end
    end
    setHead:SetText(#sets > 0 and "SETS" or "SETS · NONE WORN")
    local shown = math.min(#sets, #setRows)
    local sumY = setY + 26 + shown * 36 + (shown > 0 and 6 or 0)
    summary:ClearAllPoints()
    summary:SetPoint("TOPLEFT", 0, -sumY)
    body:SetHeight(sumY + 18)
    inner:SetHeight(sumY + 18 + 12)
    -- the summary line
    local bits = {}
    if knowsEnch then
      bits[#bits + 1] = missing > 0 and ("|cff" .. GOLD .. "!|r " .. missing .. (missing == 1 and " missing enchant" or " missing enchants")) or "All enchants on"
    end
    if not you and gear and next(gear) then
      bits[#bits + 1] = "|cff" .. GREEN .. better .. " better|r  |cff" .. RED .. worse .. " worse|r than yours"
    end
    summary:SetText(table.concat(bits, "    "))
    tab.gearState = { missing = missing, better = better, worse = worse, avg = avg, sets = #sets, you = you and true or false }
  end

  -- a gang member's bags that aren't shared: greyed, with a note on top
  local veil = CreateFrame("Frame", nil, tab)
  veil:SetPoint("TOPLEFT", scroll, "TOPLEFT")
  veil:SetPoint("BOTTOMRIGHT", scroll, "BOTTOMRIGHT")
  veil:SetFrameLevel(scroll:GetFrameLevel() + 20)
  veil.t = UI.Text(veil, 15, "bold", C.text)
  veil.t:SetPoint("CENTER", 0, 10)
  veil.s = UI.Text(veil, 12, nil, C.muted)
  veil.s:SetPoint("TOP", veil.t, "BOTTOM", 0, -6)
  veil:Hide()
  tab.veil = veil

  local function passes(e)
    if st.filter == 1 then return true end
    return INV.Group(e) == FILTERS[st.filter]
  end

  -- the character picker
  -- (1.5.1) a gang member: ask for the list of their characters, then the picked one's bags, bank and gear
  -- (each at most once a minute)
  local askedAt = {}
  local function askOnce(k, fn)
    if askedAt[k] and ns.Now() - askedAt[k] < 60 then return false end
    askedAt[k] = ns.Now()
    fn()
    return true
  end
  function tab:AskIfNeeded()
    if st.person == "me" then return end
    local pid = st.person
    local p = ns:GetPerson(pid)
    if not (p and ns:IsOnline(p)) then return end
    askOnce("i:" .. pid, function() INV:Ask(pid, "index") end)
    local _, _, full = INV.Resolve(st.key)
    if full then
      if askOnce("c:" .. pid .. ":" .. full, function()
        INV:Ask(pid, "bags", full) INV:Ask(pid, "bank", full) INV:Ask(pid, "gear", full)
      end) then st.asked = ns.Now() end
    end
  end
  tab.askedAt = askedAt
  function tab:PickPerson(pid)
    st.person, st.key = pid, nil
    tab:Refresh()
    tab:AskIfNeeded()
  end
  function tab:PickMenu(anchor)
    local items = {}
    for _, pe in ipairs(INV.People()) do
      local note = pe.you and "" or (pe.shares and "  |cff8B919Ashares bags|r" or "  |cff8B919Agear only|r")
      items[#items + 1] = { text = (pe.you and "You" or pe.label) .. note, func = function() tab:PickPerson(pe.pid) end }
    end
    local n = INV.HiddenCount(st.person)
    if n > 0 then
      items[#items + 1] = { text = "|cff8B919ABring back " .. n .. (n == 1 and " removed character" or " removed characters") .. "|r", func = function() INV.Unhide(st.person) tab:Refresh() end }
    end
    UI.Menu(anchor, items, true)
  end

  local function bagsOf(r) return r and (st.kind == 1 and r.bags or r.bank) or nil end

  function tab:Refresh()
    texts:Reset() gridSlots:Reset() rows:Reset()
    kindSeg:Refresh() viewSeg:Refresh()
    for i, b in ipairs(chips) do b:SetStyle(st.filter == i and "mkOn" or "nav") end
    -- the person and their characters
    local person
    for _, pe in ipairs(INV.People()) do if pe.pid == st.person then person = pe end end
    if not person then st.person, st.key = "me", nil person = INV.People()[1] end
    local chars = INV.CharsOf(st.person)
    local cur
    for _, ch in ipairs(chars) do if ch.key == st.key then cur = ch end end
    if not cur then
      for _, ch in ipairs(chars) do if ch.has then cur = ch break end end
      cur = cur or chars[1]
      st.key = cur and cur.key
    end
    local r = INV.Get(st.key)
    local pidAsked = st.person ~= "me" and st.person or nil
    -- the chips
    local cx = PAD + 84
    for i, ch in ipairs(chars) do
      local b = charChip(i)
      b.key, b.name, b.you = ch.key, ch.label, ch.you
      local txt = ch.label .. (ch.level and ("  " .. ch.level) or "")
      b.label:SetText(ch.has and ("|cff" .. classHex(ch.class) .. ch.label .. "|r" .. (ch.level and ("  |cff8B919A" .. ch.level .. "|r") or "")) or ns.Colorize(txt, C.dim))
      b:SetWidth(math.ceil(b.label:GetStringWidth()) + 22)
      b:ClearAllPoints()
      b:SetPoint("LEFT", tab, "TOPLEFT", cx, -62)
      b:SetStyle(ch.key == st.key and "mkOn" or "nav")
      b:Show()
      b.tooltip = (ch.has and "" or (ch.own and "Log in on this character once to see it.\n" or "Nothing shared for this character yet.\n"))
        .. (ch.you and "" or "Right-click to remove a deleted character.")
      if b.tooltip == "" then b.tooltip = nil end
      cx = cx + b:GetWidth() + 6
    end
    for i = #chars + 1, #charChips do charChips[i]:Hide() end
    local label = person.you and "You" or person.label
    label = label .. (person.you and "" or (person.online and "  |cff5FCB8Aonline|r" or "  |cff8B919Aoffline|r"))
    who.label:SetText(label)
    tab:PaintGear(cur)
    veil:Hide()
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
    local gp0 = pidAsked and ns:GetPerson(pidAsked)
    local oldVer = gp0 and gp0.version and not gp0.version:find("dev", 1, true) and ns.NewerVersion("1.5.0", gp0.version)
    local g0 = pidAsked and INV.GangRec(pidAsked)
    local shares = g0 and next(g0.chars) ~= nil
    if pidAsked and not r and (not shares or oldVer) then
      -- they don't share their bags (or can't yet): the outline of four bags, greyed, and a note
      local bagW = PER_ROW * SLOT + (PER_ROW - 1) * SGAP
      local cols = math.max(1, math.min(2, math.floor((W + BAG_GAP) / (bagW + BAG_GAP))))
      for bi = 1, 4 do
        local bx, by = ((bi - 1) % cols) * (bagW + BAG_GAP), y + math.floor((bi - 1) / cols) * (20 + 2 * (SLOT + SGAP) + 14)
        for sl = 1, 16 do
          local sb = gridSlots:Get()
          sb:SetParent(content)
          sb:ClearAllPoints()
          sb:SetPoint("TOPLEFT", bx + ((sl - 1) % PER_ROW) * (SLOT + SGAP), -(by + 20 + math.floor((sl - 1) / PER_ROW) * (SLOT + SGAP)))
          paintSlot(sb, nil, true)
        end
      end
      y = y + math.ceil(4 / cols) * (20 + 2 * (SLOT + SGAP) + 14)
      local nm = person.label or "They"
      local asked = st.asked and ns.Now() - st.asked < 15
      if oldVer then
        veil.t:SetText(nm .. " is on " .. gp0.version)
        veil.s:SetText("Bags need 1.5.0 or newer, and a full WoW restart after updating (/reload isn't enough)")
      elseif g0 and g0.offAt and ns.Now() - g0.offAt < 600 then
        veil.t:SetText(nm .. "'s sharing is off")
        veil.s:SetText("Their PC answered: \"Share my bags and bank with the gang\" is off in their Settings")
      else
        veil.t:SetText(nm .. " doesn't share bags")
        veil.s:SetText(asked and "Asked them. If they share, their bags show up in a moment."
          or "They can turn it on in Settings · their gear shows either way")
      end
      veil:Show()
    elseif pidAsked and not (r and bagsOf(r)) then
      local t = texts:Get()
      t:SetPoint("TOPLEFT", 0, -y)
      local online = gp0 and ns:IsOnline(gp0)
      local nm = cur and cur.label or "this character"
      local msg
      if online and st.asked and ns.Now() - st.asked < 20 then msg = "Fetching " .. nm .. "'s " .. (st.kind == 2 and "bank" or "bags") .. " …"
      elseif st.kind == 2 and r and r.bags then msg = nm .. "'s bank hasn't been seen on their PC yet."
      elseif online then msg = "Nothing from " .. nm .. " yet. Their PC only knows characters they've logged in on since updating."
      else msg = "Not fetched yet. " .. nm .. "'s bags come over when " .. (person.label or "they") .. " is online." end
      t:SetText(ns.Colorize(msg, C.dim))
      y = y + 24
    elseif not bags or #bags == 0 then
      local t = texts:Get()
      t:SetPoint("TOPLEFT", 0, -y)
      local msg
      if st.kind == 2 then msg = "This character's bank hasn't been seen yet. Open the bank once on them."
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
  ns:On("PLAYER_EQUIPMENT_CHANGED", later)
  local ev = CreateFrame("Frame")
  ev:RegisterEvent("GET_ITEM_INFO_RECEIVED")
  tab:HookScript("OnHide", function() veil:Hide() end)
  ev:SetScript("OnEvent", later)
end)
