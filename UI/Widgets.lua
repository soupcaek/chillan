-- Chillan? – building blocks for the modern look
local ADDON, ns = ...
local UI = {}
ns.UI = UI
local C = ns.C
local hex = ns.hex

---------------------------------------------------------------------------
-- Live themes (1.1.5): every texture and text drawn through these helpers remembers the colour it was
-- given, so a theme change can swap old theme colours for new ones without a /reload
---------------------------------------------------------------------------
local themed = setmetatable({}, { __mode = "k" })
local themedButtons = setmetatable({}, { __mode = "k" })
local function wrap(o, method, field)
  local orig = o[method]
  if not orig then return end
  o[method] = function(self, r, g, b, a, ...)
    if type(r) == "number" then self[field] = { r, g, b, a } end
    return orig(self, r, g, b, a, ...)
  end
end
function UI.Track(o)
  if not o or themed[o] then return o end
  themed[o] = true
  wrap(o, "SetColorTexture", "_ct")
  wrap(o, "SetVertexColor", "_vc")
  wrap(o, "SetTextColor", "_tc")
  return o
end

local SLICE_MODE = (Enum and Enum.UITextureSliceMode and Enum.UITextureSliceMode.Stretched) or 0

function UI.Rounded(tex, small)
  local file = small and "RoundedSmall" or "Rounded"
  local m = small and 6 or 12
  tex:SetTexture(ns.TEX .. file)
  if tex.SetTextureSliceMargins then
    tex:SetTextureSliceMargins(m, m, m, m)
    if tex.SetTextureSliceMode then tex:SetTextureSliceMode(SLICE_MODE) end
  end
end

local function roundedBorder(tex, small)
  local file = small and "RoundedSmallBorder" or "RoundedBorder"
  local m = small and 6 or 12
  tex:SetTexture(ns.TEX .. file)
  if tex.SetTextureSliceMargins then
    tex:SetTextureSliceMargins(m, m, m, m)
    if tex.SetTextureSliceMode then tex:SetTextureSliceMode(SLICE_MODE) end
  end
end

-- Panel med avrundede hjørner, fyllfarge og kantlinje
-- Overlays (popups, toasts, event window, tiles, minibar) share one opacity setting
UI.overlayPanels = {}
function UI.OverlayAlpha() return (ns.db and ns.db.settings.overlayAlpha) or 0.95 end
function UI.OverlayPanel(parent, fill, line, small)
  local p = UI.Panel(parent, fill, line, small, UI.OverlayAlpha())
  p.ofill, p.oline = fill, line
  table.insert(UI.overlayPanels, p)
  return p
end
function UI.ApplyOverlayAlpha()
  local a = UI.OverlayAlpha()
  for _, p in ipairs(UI.overlayPanels) do p:SetColors(p.ofill, p.oline, a) end
end

-- Simple horizontal slider: UI.Slider(parent, width, min, max, step, get, set, fmt)
function UI.Slider(parent, w, minV, maxV, step, get, set, fmt)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(w, 34)
  f.label = UI.Text(f, 12, nil, C.text2)
  f.label:SetPoint("TOPLEFT")
  f.value = UI.Text(f, 12, "semi", C.text)
  f.value:SetPoint("TOPRIGHT")
  local s = CreateFrame("Slider", nil, f)
  s:SetPoint("BOTTOMLEFT", 0, 4)
  s:SetPoint("BOTTOMRIGHT", 0, 4)
  s:SetHeight(14)
  s:SetOrientation("HORIZONTAL")
  s:SetMinMaxValues(minV, maxV)
  s:SetValueStep(step)
  if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
  local track = s:CreateTexture(nil, "BACKGROUND")
  track:SetTexture(ns.TEX .. "RoundedSmall")
  track:SetPoint("LEFT")
  track:SetPoint("RIGHT")
  track:SetHeight(4)
  UI.Track(track):SetVertexColor(hex(C.activeLine))
  s:SetThumbTexture(ns.TEX .. "Circle")
  local thumb = s:GetThumbTexture()
  if thumb then thumb:SetSize(14, 14) UI.Track(thumb):SetVertexColor(hex(C.accent)) end
  s:EnableMouseWheel(true)
  s:SetScript("OnMouseWheel", function(self, d) self:SetValue(self:GetValue() + d * step) end)
  s:SetScript("OnValueChanged", function(_, v)
    v = math.floor(v / step + 0.5) * step
    f.value:SetText(fmt and fmt(v) or tostring(v))
    if not f.loading then set(v) end
  end)
  function f:Refresh()
    self.loading = true
    s:SetValue(get())
    self.value:SetText(fmt and fmt(get()) or tostring(get()))
    self.loading = false
  end
  f.slider = s
  return f
end

-- (1.4.66) crisp boxes: the old 9-slice texture landed on half pixels and its corners went missing.
-- A box is now drawn from pieces that each map onto whole screen pixels: three solid fill bands,
-- four corner pieces (one texel per pixel), four 1-px edge lines and four 1-px corner rings.
UI.boxes = setmetatable({}, { __mode = "k" })
local WHITE = "Interface\\Buttons\\WHITE8x8"
local function snapTex(t)
  if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) end
  if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
  return t
end
-- one screen pixel in this frame's units
function UI.Px(f)
  local s = (f and f.GetEffectiveScale and f:GetEffectiveScale()) or UIParent:GetEffectiveScale()
  if PixelUtil and PixelUtil.GetNearestPixelSize then return PixelUtil.GetNearestPixelSize(1, s, 1) end
  return 1
end
-- round a length to whole screen pixels
function UI.Snap(f, v)
  local p = UI.Px(f)
  return math.floor(v / p + 0.5) * p
end
-- a set of textures that acts like one (Show/Hide/SetVertexColor), so old code using f.bg / f.border works
local function texGroup(list)
  local g = { list = list }
  function g:SetVertexColor(r, gg, b, a) for _, t in ipairs(self.list) do t:SetVertexColor(r, gg, b, a) end end
  function g:Show() for _, t in ipairs(self.list) do t:Show() end self.shown = true end
  function g:Hide() for _, t in ipairs(self.list) do t:Hide() end self.shown = false end
  function g:SetShown(v) if v then self:Show() else self:Hide() end end
  function g:IsShown() return self.shown end
  function g:SetAlpha(a) for _, t in ipairs(self.list) do t:SetAlpha(a) end end
  function g:SetDrawLayer(layer, sub) for _, t in ipairs(self.list) do t:SetDrawLayer(layer, sub) end end
  function g:SetAllPoints() end
  return g
end
local CORNER_TC = {   -- texcoords that turn the top-left piece into each corner (content is r x r of 16)
  TOPLEFT = function(u) return 0, u, 0, u end,
  TOPRIGHT = function(u) return u, 0, 0, u end,
  BOTTOMLEFT = function(u) return 0, u, u, 0 end,
  BOTTOMRIGHT = function(u) return u, 0, u, 0 end,
}
local function layoutBox(f)
  local p = UI.Px(f)
  local r = f.radius
  local R = r * p
  local fp, bp = f.fillParts, f.lineParts
  for i, pt in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
    for _, t in ipairs({ fp.c[i], bp.c[i] }) do
      t:ClearAllPoints()
      t:SetPoint(pt, f, pt, 0, 0)
      t:SetSize(R, R)
    end
  end
  -- fill: top band, middle, bottom band (no overlaps, so see-through fills stay even)
  fp.top:ClearAllPoints()
  fp.top:SetPoint("TOPLEFT", f, "TOPLEFT", R, 0)
  fp.top:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", -R, -R)
  fp.mid:ClearAllPoints()
  fp.mid:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -R)
  fp.mid:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, R)
  fp.bot:ClearAllPoints()
  fp.bot:SetPoint("TOPLEFT", f, "BOTTOMLEFT", R, R)
  fp.bot:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -R, 0)
  -- edges: exactly one screen pixel
  bp.t:ClearAllPoints() bp.t:SetPoint("TOPLEFT", f, "TOPLEFT", R, 0) bp.t:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", -R, -p)
  bp.b:ClearAllPoints() bp.b:SetPoint("TOPLEFT", f, "BOTTOMLEFT", R, p) bp.b:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -R, 0)
  bp.l:ClearAllPoints() bp.l:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -R) bp.l:SetPoint("BOTTOMRIGHT", f, "BOTTOMLEFT", p, R)
  bp.r:ClearAllPoints() bp.r:SetPoint("TOPLEFT", f, "TOPRIGHT", -p, -R) bp.r:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, R)
end
-- move a frame so its top-left corner sits on a whole screen pixel (half pixels blur every line in it)
function UI.SnapFrame(f)
  local l, t = f:GetLeft(), f:GetTop()
  if not l or not t then return end
  local p = UI.Px(f)
  local nl, nt = math.floor(l / p + 0.5) * p, math.floor(t / p + 0.5) * p
  if math.abs(nl - l) < 0.001 and math.abs(nt - t) < 0.001 then return end
  local point, rel, relPoint, x, y = f:GetPoint(1)
  if not point then return end
  f:SetPoint(point, rel, relPoint, (x or 0) + (nl - l), (y or 0) + (nt - t))
end
function UI.RelayoutBoxes() for f in pairs(UI.boxes) do layoutBox(f) end end
-- the screen-pixel size changes with the UI scale or a window's own scale: redo the edges then
do
  local ev = CreateFrame("Frame")
  ev:RegisterEvent("PLAYER_ENTERING_WORLD")
  ev:RegisterEvent("UI_SCALE_CHANGED")
  ev:RegisterEvent("DISPLAY_SIZE_CHANGED")
  ev:SetScript("OnEvent", function() if C_Timer then C_Timer.After(0.1, UI.RelayoutBoxes) else UI.RelayoutBoxes() end end)
end

-- UI.Panel(parent, fill, line, small, alpha): small = radius 4 (buttons, inputs), else radius 6 (panels).
-- A number in `small` sets the radius directly (9 = an 18-px pill).
function UI.Panel(parent, fill, line, small, alpha)
  local f = CreateFrame("Frame", nil, parent)
  f.radius = type(small) == "number" and small or (small and 4 or 6)
  local file = ns.TEX .. "Corner" .. f.radius
  local u = f.radius / 16
  local function piece(layer, tex)
    local t = UI.Track(snapTex(f:CreateTexture(nil, layer)))
    t:SetTexture(tex)
    return t
  end
  local fp, bp = { c = {} }, { c = {} }
  local fl, bl = {}, {}
  for i, pt in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
    fp.c[i] = piece("BACKGROUND", file .. "F") fp.c[i]:SetTexCoord(CORNER_TC[pt](u))
    bp.c[i] = piece("BORDER", file .. "R") bp.c[i]:SetTexCoord(CORNER_TC[pt](u))
    fl[#fl + 1], bl[#bl + 1] = fp.c[i], bp.c[i]
  end
  for _, k in ipairs({ "top", "mid", "bot" }) do fp[k] = piece("BACKGROUND", WHITE) fl[#fl + 1] = fp[k] end
  for _, k in ipairs({ "t", "b", "l", "r" }) do bp[k] = piece("BORDER", WHITE) bl[#bl + 1] = bp[k] end
  f.fillParts, f.lineParts = fp, bp
  f.bg, f.border = texGroup(fl), texGroup(bl)
  UI.boxes[f] = true
  layoutBox(f)
  function f:SetColors(fillHex, lineHex, a)
    if fillHex then
      local r, g, b = hex(fillHex)
      self.bg:SetVertexColor(r, g, b, a or 1)
      self.bg:Show()
    else
      self.bg:Hide()
    end
    if lineHex then
      -- (1.4.64) cards drawn with the faint line get the panel border (the Market's crisper edges)
      if C.border and lineHex == C.line then lineHex = C.border end
      local r, g, b = hex(lineHex)
      self.border:SetVertexColor(r, g, b, 1)
      self.border:Show()
    else
      self.border:Hide()
    end
  end
  f:SetColors(fill, line, alpha)
  return f
end

function UI.SolidLine(parent, h)
  local t = UI.Track(parent:CreateTexture(nil, "ARTWORK"))
  UI.Track(t):SetColorTexture(hex(h or C.line))
  return t
end

function UI.Text(parent, size, weight, color, layer)
  local fs = UI.Track(parent:CreateFontString(nil, type(layer) == "string" and layer or "OVERLAY"))
  local font = ns.FONT
  if weight == "semi" then font = ns.FONT_SEMI elseif weight == "bold" then font = ns.FONT_BOLD end
  if not fs:SetFont(font, size or 13, "") then
    fs:SetFontObject(GameFontNormal)
  end
  UI.Track(fs):SetTextColor(hex(color or C.text))
  fs:SetJustifyH("LEFT")
  fs:SetWordWrap(false)
  fs:SetShadowOffset(0, 0)
  return fs
end

function UI.Icon(parent, name, size, color)
  local t = UI.Track(parent:CreateTexture(nil, "ARTWORK"))
  t:SetTexture(ns.TEX .. "Icon" .. name)
  t:SetSize(size or 16, size or 16)
  UI.Track(t):SetVertexColor(hex(color or C.text))
  return t
end

---------------------------------------------------------------------------
-- Flyttbare elementer: dra med venstre museknapp, posisjonen huskes
---------------------------------------------------------------------------
UI.movables = {}

local function savePos(frame, key)
  local point, _, rel, x, y = frame:GetPoint(1)
  ns.db.settings.pos = ns.db.settings.pos or {}
  ns.db.settings.pos[key] = { point = point, rel = rel, x = x, y = y }
end

function UI.RestorePos(frame)
  if frame.noMove then return end   -- docked frames are placed by their owner
  local key = frame.posKey
  local pos = ns.db.settings.pos and ns.db.settings.pos[key]
  frame:ClearAllPoints()
  if pos and pos.point then
    local ok = pcall(frame.SetPoint, frame, pos.point, UIParent, pos.rel or pos.point, pos.x or 0, pos.y or 0)
    if not ok then frame:ClearAllPoints() frame.defaultPos(frame) end
  else
    frame.defaultPos(frame)
  end
end

-- Låst? (Innstillinger → Lås posisjoner, eller /chill lås)
function UI.IsLocked() return ns.db and ns.db.settings.locked end

-- target = rammen som faktisk flyttes (f.eks. et anker for en stabel med varsler)
-- popups (toasts, ding/react box, ready check, level recap …) share one size setting, so smaller
-- screens (1080p) can shrink them. The event window has its own size.
UI.popupFrames = {}
local NOT_POPUP = { eventwin = true, briefing = true }
function UI.PopupScale() return (ns.db and ns.db.settings and ns.db.settings.popupScale) or 1 end
function UI.ApplyPopupScale()
  local sc = UI.PopupScale()
  for f in pairs(UI.popupFrames) do pcall(f.SetScale, f, sc) end
  UI.RelayoutBoxes()
end

function UI.Movable(frame, key, defaultPos, target)
  if not NOT_POPUP[key] then
    UI.popupFrames[frame] = true
    pcall(frame.SetScale, frame, UI.PopupScale())
  end
  target = target or frame
  target.posKey = key
  target.defaultPos = defaultPos
  target:SetMovable(true)
  target:SetClampedToScreen(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:HookScript("OnDragStart", function()
    if UI.IsLocked() or target.noMove then return end
    target.isMoving = true
    target:StartMoving()
  end)
  frame:HookScript("OnDragStop", function()
    if not target.isMoving then return end
    target.isMoving = nil
    target:StopMovingOrSizing()
    UI.SnapFrame(target)
    savePos(target, key)
    if target.OnMoved then target:OnMoved() end
  end)
  UI.movables[key] = target
  UI.RestorePos(target)
  UI.RelayoutBoxes()
end

---------------------------------------------------------------------------
-- Edit mode (1.0): every Chillan piece on screen as a stand-in you drag, plus one size for all of them.
-- Stand-ins move instead of the real frames, so popups that hide themselves don't have to be shown.
---------------------------------------------------------------------------
local EDIT_NAMES = {
  minibar = "Minibar + tiles", eventwin = "Event window", toasts = "Notifications", ding = "Big moments (ding, trophies)",
  summary = "Session summary", ready = "Ready check", briefing = "Since you last played",
  flighttimer = "Flight timer", layerhop = "Layer hop", deathtest = "Death test",
}
local edit = { on = false, stands = {} }
UI.editing = false

local function saveTarget(key, target, stand)
  local point, _, rel, x, y = stand:GetPoint(1)
  if key == "minibar" then
    ns.db.settings.minibarPos = { point = point, x = x, y = y }
    target:ClearAllPoints()
    target:SetPoint(point, UIParent, point, x, y)
  else
    ns.db.settings.pos = ns.db.settings.pos or {}
    ns.db.settings.pos[key] = { point = point, rel = rel, x = x, y = y }
    UI.RestorePos(target)
  end
  if target.OnMoved then pcall(target.OnMoved, target) end
end

local function standFor(key, target)
  local st = edit.stands[key]
  if not st then
    st = CreateFrame("Frame", nil, UIParent)
    st:SetFrameStrata("FULLSCREEN_DIALOG")
    st:SetMovable(true)
    st:SetClampedToScreen(true)
    st:EnableMouse(true)
    st:RegisterForDrag("LeftButton")
    st.bg = st:CreateTexture(nil, "BACKGROUND")
    st.bg:SetAllPoints()
    st.bg:SetColorTexture(0.09, 0.10, 0.11, 0.82)
    st.edges = {}
    for i, pt in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
      local e = st:CreateTexture(nil, "BORDER")
      UI.Track(e):SetColorTexture(hex(C.accent))
      e:SetPoint(pt[1]) e:SetPoint(pt[2])
      if i <= 2 then e:SetHeight(2) else e:SetWidth(2) end
      st.edges[i] = e
    end
    st.label = UI.Text(st, 12, "semi", C.text)
    st.label:SetPoint("CENTER")
    st.label:SetJustifyH("CENTER")
    st:SetScript("OnDragStart", function(self) self:StartMoving() end)
    st:SetScript("OnDragStop", function(self)
      self:StopMovingOrSizing()
      saveTarget(key, target, self)
    end)
    edit.stands[key] = st
  end
  local sc = target:GetScale() or 1
  st:SetScale(sc)
  st:SetSize(math.max(80, target:GetWidth() or 100), math.max(28, target:GetHeight() or 40))
  st:ClearAllPoints()
  local point, _, rel, x, y = target:GetPoint(1)
  if point then st:SetPoint(point, UIParent, rel or point, x or 0, y or 0) else st:SetPoint("CENTER") end
  st.label:SetText(EDIT_NAMES[key] or key)
  st:Show()
  return st
end

local function editBar()
  if edit.bar then return edit.bar end
  local b = CreateFrame("Frame", "ChillanEditBar", UIParent)
  b:SetSize(460, 52)
  b:SetPoint("TOP", UIParent, "TOP", 0, -12)
  b:SetFrameStrata("FULLSCREEN_DIALOG")
  b:SetFrameLevel(50)
  b:EnableMouse(true)
  b.panel = UI.Panel(b, C.window, C.activeLine, false, 0.97)
  b.panel:SetAllPoints()
  b.panel:SetFrameLevel(b:GetFrameLevel())
  local t = UI.Text(b, 13, "semi", C.text)
  t:SetPoint("LEFT", 14, 0)
  t:SetText("Move Chillan")
  local function preset(label, scale, x)
    local btn = UI.Button(b, 62, 30, label, "ghost", function()
      ns.db.settings.popupScale = scale
      UI.ApplyPopupScale()
      if ns.Window and ns.Window.ApplyScale then ns.Window:ApplyScale() end
      UI.EditMode(true)
      ns.Print("Size: " .. math.floor(scale * 100 + 0.5) .. " % (window and popups).")
    end)
    btn:SetPoint("LEFT", x, 0)
    btn.tooltip = "Window and popups at " .. math.floor(scale * 100 + 0.5) .. " %"
    return btn
  end
  preset("1080p", 0.8, 120)
  preset("1440p", 1.0, 188)
  local reset = UI.Button(b, 70, 30, "Reset", "ghost", function()
    UI.ResetPositions()
    UI.EditMode(true)
  end)
  reset:SetPoint("LEFT", 262, 0)
  reset.tooltip = "Put every piece back where it started"
  local done = UI.Button(b, 90, 30, "Done", "primary", function() UI.EditMode(false) end)
  done:SetPoint("RIGHT", -12, 0)
  edit.bar = b
  return b
end

function UI.EditMode(on)
  if on == nil then on = not edit.on end
  if InCombatLockdown and InCombatLockdown() and on then ns.Print("Edit mode after combat.") return end
  edit.on = on
  UI.editing = on
  if on then
    if ns.Window and ns.Window.frame then ns.Window.frame:Hide() end
    editBar():Show()
    for key, target in pairs(UI.movables) do
      if not target.noMove and key ~= "deathtest" then pcall(standFor, key, target) end
    end
  else
    if edit.bar then edit.bar:Hide() end
    for _, st in pairs(edit.stands) do st:Hide() end
    ns.Print("Positions saved.")
  end
end

function UI.ResetPositions()
  ns.db.settings.pos = {}
  ns.db.settings.minibarPos = nil
  for _, f in pairs(UI.movables) do UI.RestorePos(f) end
end

---------------------------------------------------------------------------
-- Knapper
---------------------------------------------------------------------------
local STYLES = {}
-- Button styles follow the active theme (rebuilt when the theme is applied)
function UI.RebuildStyles()
  -- (1.4.64) every button has a real border (the Market look)
  STYLES.primary = { fill = C.accent, line = C.accentHover or C.accent, text = C.accentText, hover = C.accentHover or C.accent, weight = "semi" }
  STYLES.secondary = { fill = C.active, line = C.btnLine or C.activeLine, text = C.text, hover = C.activeHover or C.active, weight = "semi" }
  STYLES.ghost = { fill = nil, line = C.border or C.inputLine, text = C.muted, hover = C.card, weight = nil }
  STYLES.danger = { fill = "5A2A2D", line = "9A4A4E", text = "FFD0D1", hover = "6A3235", weight = "semi" }
  STYLES.nav = { fill = nil, line = nil, text = C.dim, hover = C.card, weight = nil }
  -- (1.4.59) the Market window's buttons: real borders, so they stand out from the panels
  STYLES.mkPri = STYLES.primary
  STYLES.mkSec = STYLES.secondary
  STYLES.mkRed = STYLES.danger
  STYLES.mkGhost = STYLES.ghost
  STYLES.mkOn = { fill = C.activeLine, line = C.btnLine or C.activeLine, text = C.text, hover = C.activeLine, weight = "semi" }
end
UI.RebuildStyles()

UI.STYLES = STYLES

function UI.Button(parent, w, h, label, style, onClick)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w or 80, h or 30)
  b.panel = UI.Panel(b, nil, nil, true)
  b.panel:SetAllPoints()
  b.panel:SetFrameLevel(b:GetFrameLevel())
  b.label = UI.Text(b, 12, nil, C.text)
  b.label:SetPoint("CENTER", 0, 0)
  b.label:SetText(label or "")
  themedButtons[b] = true
  function b:SetStyle(st)
    self._styleName = st
    self.style = STYLES[st] or STYLES.secondary
    local s = self.style
    self.panel:SetColors(s.fill, s.line)
    self.label:SetFont(s.weight == "semi" and ns.FONT_SEMI or ns.FONT, 12, "")
    UI.Track(self.label):SetTextColor(hex(s.text))
    if self.icon then UI.Track(self.icon):SetVertexColor(hex(s.text)) end
  end
  function b:SetLabel(t) self.label:SetText(t) end
  function b:SetIcon(name, size)
    if not self.icon then self.icon = UI.Track(self:CreateTexture(nil, "ARTWORK")) end
    self.icon:SetTexture(ns.TEX .. "Icon" .. name)
    self.icon:SetSize(size or 14, size or 14)
    UI.Track(self.icon):SetVertexColor(hex(self.style.text))
    if self.label:GetText() and self.label:GetText() ~= "" then
      self.icon:SetPoint("RIGHT", self.label, "LEFT", -6, 0)
      self.label:ClearAllPoints()
      self.label:SetPoint("CENTER", ((size or 14) + 6) / 2, 0)
    else
      self.icon:SetPoint("CENTER")
    end
  end
  b:SetStyle(style or "secondary")
  -- (dev5) a switched-off button looks switched off (it used to look the same and just ignore clicks)
  b:SetScript("OnDisable", function(self) self:SetAlpha(0.45) end)
  b:SetScript("OnEnable", function(self) self:SetAlpha(1) end)
  b:SetScript("OnEnter", function(self)
    if self.style.hover then self.panel:SetColors(self.style.hover, self.style.line) end
    if self.tooltip then
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      -- (dev5) long tooltips wrap instead of running across the screen
      GameTooltip:SetText(self.tooltip, 1, 1, 1, 1, true)
      GameTooltip:Show()
    end
  end)
  b:SetScript("OnLeave", function(self)
    self.panel:SetColors(self.style.fill, self.style.line)
    if self.tooltip then GameTooltip:Hide() end
  end)
  if onClick then b:SetScript("OnClick", onClick) end
  return b
end

function UI.IconButton(parent, size, icon, tooltip, onClick)
  local b = UI.Button(parent, size, size, "", "ghost", onClick)
  b:SetIcon(icon, math.floor(size * 0.5))
  UI.Track(b.icon):SetVertexColor(hex(C.accent))
  b.tooltip = tooltip
  local base = b.SetStyle
  function b:SetStyle(st) base(self, st) if self.icon then UI.Track(self.icon):SetVertexColor(hex(C.accent)) end end
  return b
end

-- Liten "pille" med farget tekst
function UI.Pill(parent)
  local p = UI.Panel(parent, nil, nil, true)
  p:SetHeight(20)
  p.text = UI.Text(p, 11, "semi", C.text)
  p.text:SetPoint("CENTER")
  function p:Set(label, colorHex)
    self.text:SetText(label)
    UI.Track(self.text):SetTextColor(hex(colorHex))
    local r, g, b = hex(colorHex)
    self.bg:SetVertexColor(r, g, b, 0.14)
    self.bg:Show()
    self.border:Hide()
    self:SetWidth(self.text:GetStringWidth() + 18)
  end
  return p
end

-- Rund avatar med forbokstav i klassefarge og statusprikk
function UI.Avatar(parent, size)
  local a = CreateFrame("Frame", nil, parent)
  a:SetSize(size, size)
  a.bg = a:CreateTexture(nil, "BACKGROUND")
  a.bg:SetAllPoints()
  a.bg:SetTexture(ns.TEX .. "Circle")
  UI.Track(a.bg):SetVertexColor(hex(C.active))
  a.letter = UI.Text(a, math.floor(size * 0.42), "bold", C.text)
  a.letter:SetPoint("CENTER", 0, 0)
  a.letter:SetJustifyH("CENTER")
  local ds = math.max(8, math.floor(size * 0.32))
  a.ring = a:CreateTexture(nil, "ARTWORK")
  a.ring:SetTexture(ns.TEX .. "Circle")
  a.ring:SetSize(ds + 4, ds + 4)
  a.ring:SetPoint("BOTTOMRIGHT", 2, -2)
  UI.Track(a.ring):SetVertexColor(hex(C.card))
  a.dot = a:CreateTexture(nil, "OVERLAY")
  a.dot:SetTexture(ns.TEX .. "Circle")
  a.dot:SetSize(ds, ds)
  a.dot:SetPoint("CENTER", a.ring, "CENTER")
  function a:Set(name, classFile, dotHex, ringHex)
    self.letter:SetText((name or "?"):sub(1, 1):upper())
    self.letter:SetTextColor(ns.ClassColor(classFile))
    if dotHex then
      UI.Track(self.dot):SetVertexColor(hex(dotHex))
      UI.Track(self.ring):SetVertexColor(hex(ringHex or C.card))
      self.dot:Show() self.ring:Show()
    else
      self.dot:Hide() self.ring:Hide()
    end
  end
  return a
end

---------------------------------------------------------------------------
-- Tekstfelt
---------------------------------------------------------------------------
function UI.EditBox(parent, w, h, placeholder, onEnter)
  local holder = UI.Panel(parent, C.field or C.input, C.border or C.inputLine, true)
  holder:SetSize(w or 160, h or 28)
  local e = CreateFrame("EditBox", nil, holder)
  e:SetPoint("TOPLEFT", 10, 0)
  e:SetPoint("BOTTOMRIGHT", -10, 0)
  e:SetFont(ns.FONT, 12, "")
  UI.Track(e):SetTextColor(hex(C.text))
  e:SetAutoFocus(false)
  e:SetMaxLetters(200)
  e.ph = UI.Text(holder, 12, nil, C.dim)
  e.ph:SetPoint("LEFT", 10, 0)
  e.ph:SetPoint("RIGHT", -10, 0)
  e.ph:SetText(placeholder or "")
  local function upd()
    if e:GetText() == "" and not e:HasFocus() then e.ph:Show() else e.ph:Hide() end
  end
  e:SetScript("OnEditFocusGained", function() holder:SetColors(C.field or C.input, C.accent) upd() end)
  e:SetScript("OnEditFocusLost", function() holder:SetColors(C.field or C.input, C.border or C.inputLine) upd() end)
  e:SetScript("OnTextChanged", upd)
  e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  e:SetScript("OnEnterPressed", function(self)
    if onEnter then onEnter(self) else self:ClearFocus() end
  end)
  holder:EnableMouse(true)
  holder:SetScript("OnMouseDown", function() e:SetFocus() end)
  holder.edit = e
  function holder:GetText() return e:GetText() end
  function holder:SetText(t) e:SetText(t or "") upd() end
  upd()
  return holder
end

---------------------------------------------------------------------------
-- Avkrysning
---------------------------------------------------------------------------
-- (1.4.64) an on/off switch: a rounded track in the accent colour when on, a knob that moves
-- (1.4.66) the switch as on the canvas: an 18-px pill and a 12-px knob drawn ABOVE the track
-- (the old knob sat under the track's frame, so only a coloured block showed)
function UI.Switch(parent)
  local s = CreateFrame("Frame", nil, parent)
  s:SetSize(34, 18)
  s.track = UI.Panel(s, C.active, C.btnLine or C.activeLine, 9)
  s.track:SetAllPoints()
  s.top = CreateFrame("Frame", nil, s)
  s.top:SetAllPoints()
  s.top:SetFrameLevel(s.track:GetFrameLevel() + 2)
  s.knob = UI.Track(s.top:CreateTexture(nil, "OVERLAY"))
  s.knob:SetTexture(ns.TEX .. "Dot12")
  s.knob:SetTexCoord(0, 0.75, 0, 0.75)
  if s.knob.SetSnapToPixelGrid then s.knob:SetSnapToPixelGrid(false) s.knob:SetTexelSnappingBias(0) end
  function s:Set(on)
    local p = UI.Px(self)
    self.knob:SetSize(12 * p, 12 * p)
    self.track:SetColors(on and C.accent or C.active, on and C.accent or (C.btnLine or C.activeLine))
    self.knob:ClearAllPoints()
    self.knob:SetPoint(on and "RIGHT" or "LEFT", on and -3 * p or 3 * p, 0)
    self.knob:SetVertexColor(hex(on and (C.accentText or C.window) or C.muted))
  end
  s:Set(false)
  return s
end

function UI.Check(parent, label, getter, setter)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(260, 26)
  b.box = UI.Switch(b)
  b.box:SetPoint("LEFT")
  b.mark = b.box.knob
  b.label = UI.Text(b, 13, nil, C.text2)
  b.label:SetPoint("LEFT", b.box, "RIGHT", 10, 0)
  -- (1.4.21) a label never runs out of its box: it ends with "…" (the tooltip has the full text)
  b.label:SetPoint("RIGHT", b, "RIGHT", 0, 0)
  b.label:SetJustifyH("LEFT")
  b.label:SetWordWrap(false)
  b.label:SetText(label)
  function b:Refresh() self.box:Set(getter() and true or false) end
  b:SetScript("OnClick", function(self)
    setter(not getter())
    self:Refresh()
  end)
  b:Refresh()
  return b
end

---------------------------------------------------------------------------
-- Virtuell liste med musehjul og tynn rullefelt-indikator
---------------------------------------------------------------------------
function UI.List(parent, rowHeight, gap, createRow, updateRow)
  local list = CreateFrame("Frame", nil, parent)
  list:SetClipsChildren(true)
  list.rows = {}
  list.data = {}
  list.offset = 0
  list.rowHeight = rowHeight
  list.gap = gap or 6
  list.thumb = list:CreateTexture(nil, "OVERLAY")
  UI.Track(list.thumb):SetColorTexture(hex(C.activeLine))
  list.thumb:SetWidth(3)
  list.empty = UI.Text(list, 12, nil, C.dim)
  list.empty:SetPoint("TOP", 0, -20)
  list.empty:SetJustifyH("CENTER")
  list.empty:SetWordWrap(true)
  list.empty:SetWidth(300)

  local function visibleCount()
    return math.max(1, math.ceil((list:GetHeight() or 0) / (rowHeight + list.gap)) + 1)
  end

  function list:Render()
    local n = visibleCount()
    local maxOffset = math.max(0, #self.data * (rowHeight + self.gap) - self.gap - self:GetHeight())
    if self.offset > maxOffset then self.offset = maxOffset end
    if self.offset < 0 then self.offset = 0 end
    local first = math.floor(self.offset / (rowHeight + self.gap)) + 1
    for i = 1, n do
      local row = self.rows[i]
      if not row then
        row = createRow(self)
        row:SetHeight(rowHeight)
        self.rows[i] = row
      end
      local idx = first + i - 1
      local item = self.data[idx]
      if item then
        row:ClearAllPoints()
        local y = (idx - 1) * (rowHeight + self.gap) - self.offset
        row:SetPoint("TOPLEFT", 0, -y)
        row:SetPoint("TOPRIGHT", -6, -y)
        row.item = item
        updateRow(row, item, idx)
        row:Show()
      else
        row:Hide()
      end
    end
    for i = n + 1, #self.rows do self.rows[i]:Hide() end
    local total = #self.data * (rowHeight + self.gap)
    local h = self:GetHeight()
    if total > h and h > 0 then
      local th = math.max(20, h * h / total)
      self.thumb:SetHeight(th)
      self.thumb:ClearAllPoints()
      self.thumb:SetPoint("TOPRIGHT", 0, -((h - th) * (self.offset / math.max(1, total - h))))
      self.thumb:Show()
    else
      self.thumb:Hide()
    end
    if #self.data == 0 and self.emptyText then
      self.empty:SetText(self.emptyText)
      self.empty:Show()
    else
      self.empty:Hide()
    end
  end

  function list:SetData(data)
    self.data = data or {}
    self:Render()
  end

  list:EnableMouseWheel(true)
  list:SetScript("OnMouseWheel", function(self, delta)
    self.offset = self.offset - delta * (rowHeight + self.gap)
    self:Render()
  end)
  list:SetScript("OnSizeChanged", function(self) self:Render() end)
  return list
end

---------------------------------------------------------------------------
-- Rullende meldingsfelt (chat og feed)
---------------------------------------------------------------------------
-- Tooltip for en Chillan?-achievement: navn, nivå, poeng og hva du må gjøre
function UI.AchTooltip(owner, id)
  local d = ns.Ach and ns.Ach.byId[id]
  if not d then return end
  local tier = ns.Ach.TIERS[d.tier] or ns.Ach.TIERS.B
  GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
  GameTooltip:AddLine(d.name, hex(tier.color))
  GameTooltip:AddLine(tier.name .. " · " .. tier.points .. " points", 0.6, 0.63, 0.66)
  GameTooltip:AddLine(d.desc or "", 1, 1, 1, true)
  if ns.Ach.Has and ns.Ach:Has(ns.pid, id) then
    GameTooltip:AddLine("You have this one", 0.37, 0.82, 0.55)
  end
  GameTooltip:Show()
end

-- Achievement-navn som kan holdes musa over i meldingsfeltene
function ns.AchLink(id, text, colorHex)
  return "|Hchillanach:" .. tostring(id) .. "|h" .. ns.Colorize(text, colorHex) .. "|h"
end

-- Kvalitetsfarger for items (2 = grønn, 3 = blå, 4 = episk, 5 = legendarisk)
ns.QUALITY_HEX = { [0] = "9D9D9D", [1] = "FFFFFF", [2] = "1EFF00", [3] = "0070DD", [4] = "A335EE", [5] = "FF8000" }

-- tooltips for the links in feed and chat lines (items, people, trophies, titles, reactions, emotes)
function UI.LinkEnter(self, link)
  if type(link) ~= "string" then return end
  if link:find("^item:") then
    GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
    pcall(GameTooltip.SetHyperlink, GameTooltip, link)
    GameTooltip:Show()
  elseif link:find("^chillantip:") then
    GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
    GameTooltip:AddLine(link:match("^chillantip:(.+)$"), 1, 1, 1)
    GameTooltip:Show()
  elseif link:find("^chillanemote:") then
    local word = link:match("^chillanemote:(.+)$")
    if word and ns.Emotes then
      GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
      local big = ns.Emotes:Icon(word, 40)
      if big then GameTooltip:AddLine(big, 1, 1, 1) end
      GameTooltip:AddLine(":" .. word .. ":", 1, 1, 1)
      GameTooltip:Show()
    end
  elseif link:find("^chillan:") then
    ns.PersonCard:Show(self, link:match("^chillan:(.+)$"), "cursor")
  elseif link:find("^chillanach:") then
    UI.AchTooltip(self, link:match("^chillanach:(.+)$"))
  elseif link:find("^chillantitle:") then
    ns.Titles:Tooltip(self, link:match("^chillantitle:(.+)$"))
  elseif link:find("^chillanrx:") then
    local id, idx = link:match("^chillanrx:([^:]+):(%d+)$")
    local item
    for i = #(ns.db.feed or {}), 1, -1 do if ns.db.feed[i].id == id then item = ns.db.feed[i] break end end
    if not item then return end
    GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
    GameTooltip:AddLine(ns.ReactionText(item, tonumber(idx)), hex(C.purple))
    for _, r in ipairs(item.reacts or {}) do
      if r.idx == tonumber(idx) then
        local p = ns:GetPerson(r.pid) or {}
        local c = (p.chars and p.chars[r.char]) or ns:PersonChar(p) or {}
        local cr, cg, cb = ns.ClassColor(c.class)
        GameTooltip:AddLine(ns:PersonAlias(p) or c.name or ns.ShortName(r.char or "?"), cr, cg, cb)
      end
    end
    GameTooltip:Show()
  end
end

function UI.MessageFrame(parent, size)
  local m = CreateFrame("ScrollingMessageFrame", nil, parent)
  m:SetFont(ns.FONT, size or 13, "")
  m:SetJustifyH("LEFT")
  m:SetFading(false)
  m:SetMaxLines(300)
  m:SetInsertMode("BOTTOM")
  m:SetSpacing(4)
  m:SetShadowOffset(0, 0)
  UI.Track(m):SetTextColor(hex(C.text2))
  m:EnableMouseWheel(true)
  m:SetScript("OnMouseWheel", function(self, delta)
    if delta > 0 then self:ScrollUp() self:ScrollUp() else self:ScrollDown() self:ScrollDown() end
  end)
  if m.SetHyperlinksEnabled then m:SetHyperlinksEnabled(true) end
  m:SetScript("OnHyperlinkEnter", function(self, link) UI.LinkEnter(self, link) end)
  m:SetScript("OnHyperlinkLeave", function() GameTooltip:Hide() ns.PersonCard:Hide() end)
  m:SetScript("OnHyperlinkClick", function(_, link, text, button)
    if type(link) == "string" and link:find("^item:") then ns.ItemLinkClick(link, text, button) return end
    ns.PersonCard:OnLinkClick(link)
  end)
  return m
end

function UI.InlineIcon(name, colorHex, size)
  local r, g, b = hex(colorHex or C.text)
  size = size or 14
  return string.format("|T%sIcon%s:%d:%d:0:0:64:64:0:64:0:64:%d:%d:%d|t", ns.TEX, name, size, size,
    math.floor(r * 255), math.floor(g * 255), math.floor(b * 255))
end

---------------------------------------------------------------------------
-- Enkel nedtrekksmeny
---------------------------------------------------------------------------
local menu
-- (1.6.4) a row can open a side menu: { text = "Feed: Everything", sub = { …items } } shows a ">" and
-- opens its choices to the side on hover (or click), like the game's own menus
local function buildMenu(m, items, w)
  for _, b in ipairs(m.buttons) do b:Hide() end
  m.measure = m.measure or UI.Text(m, 13, nil, C.text2)
  m.measure:Hide()
  w = w or 180
  for _, it in ipairs(items) do
    m.measure:SetText(it.text or "")
    w = math.max(w, math.ceil(m.measure:GetStringWidth() or 0) + (it.sub and 56 or 40))
  end
  for i, it in ipairs(items) do
    local b = m.buttons[i]
    if not b then
      b = UI.Button(m, w - 12, 28, "", "nav")
      b.label:ClearAllPoints()
      b.label:SetPoint("LEFT", 10, 0)
      b.arrow = UI.Text(b, 13, nil, C.dim)
      b.arrow:SetPoint("RIGHT", -10, 0)
      b:HookScript("OnEnter", function(self)
        if self.menuOwner and self.menuOwner.onRowEnter then self.menuOwner.onRowEnter(self) end
      end)
      b.menuOwner = m
      m.buttons[i] = b
    end
    b.item = it
    b:SetWidth(w - 12)
    b:SetLabel(it.text)
    UI.Track(b.label):SetTextColor(hex(it.color or C.text2))
    b.arrow:SetText(it.sub and ">" or "")
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", 6, -6 - (i - 1) * 30)
    b:Show()
  end
  m:SetSize(w, #items * 30 + 10)
end

function UI.Menu(anchor, items, below)
  local function closeAll()
    if menu then menu:Hide() menu.closer:Hide() end
    if menu and menu.sub then menu.sub:Hide() end
  end
  if not menu then
    menu = UI.Panel(UIParent, C.card, C.activeLine, false)
    menu:SetFrameStrata("FULLSCREEN_DIALOG")
    menu:EnableMouse(true)
    menu.buttons = {}
    menu:Hide()
    menu.closer = CreateFrame("Button", nil, UIParent)
    menu.closer:SetAllPoints(UIParent)
    menu.closer:SetFrameStrata("FULLSCREEN")
    menu.closer:Hide()
    menu.closer:SetScript("OnClick", function() closeAll() end)
    menu.sub = UI.Panel(UIParent, C.card, C.activeLine, false)
    menu.sub:SetFrameStrata("FULLSCREEN_DIALOG")
    menu.sub:SetFrameLevel(menu:GetFrameLevel() + 10)
    menu.sub:EnableMouse(true)
    menu.sub.buttons = {}
    menu.sub:Hide()
    menu:SetScript("OnHide", function() menu.sub:Hide() end)
  end
  local sub = menu.sub
  local function openSub(row)
    local it = row.item
    if not it or not it.sub then sub:Hide() return end
    local list = type(it.sub) == "function" and it.sub() or it.sub
    buildMenu(sub, list, 160)
    for _, b in ipairs(sub.buttons) do
      b:SetScript("OnClick", function(self)
        local x = self.item
        if x.sub then return end
        x.func()
        -- a choice that keeps the menu (keep = true) redraws its side menu, others close everything
        if x.keep then openSub(row) else closeAll() end
      end)
    end
    sub:ClearAllPoints()
    sub:SetPoint("TOPLEFT", row, "TOPRIGHT", 8, 6)
    sub:SetClampedToScreen(true)
    sub:Show()
  end
  menu.onRowEnter = function(row) openSub(row) end
  sub.onRowEnter = nil
  buildMenu(menu, items, 180)
  for _, b in ipairs(menu.buttons) do
    b:SetScript("OnClick", function(self)
      local it = self.item
      if it.sub then openSub(self) return end
      -- the item runs first, straight from the click (some game actions only work that way)
      it.func()
      closeAll()
    end)
  end
  sub:Hide()
  menu:ClearAllPoints()
  if below then
    menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4)
  else
    menu:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", 0, 4)
  end
  menu:SetClampedToScreen(true)
  menu.closer:Show()
  menu:Show()
end

---------------------------------------------------------------------------
-- Dialog med inntil tre felt
---------------------------------------------------------------------------
local dialog
function UI.Prompt(title, fields, onOk)
  if not dialog then
    dialog = UI.Panel(UIParent, C.window, C.activeLine, false)
    dialog:SetSize(360, 200)
    dialog:SetPoint("CENTER", 0, 80)
    dialog:SetFrameStrata("DIALOG")
    dialog:EnableMouse(true)
    dialog.title = UI.Text(dialog, 15, "semi", C.text)
    dialog.title:SetPoint("TOPLEFT", 18, -16)
    dialog.inputs = {}
    dialog.labels = {}
    for i = 1, 3 do
      local l = UI.Text(dialog, 12, nil, C.dim)
      dialog.labels[i] = l
      local e = UI.EditBox(dialog, 324, 32, "", function() dialog.ok:Click() end)
      dialog.inputs[i] = e
    end
    dialog.ok = UI.Button(dialog, 100, 32, "OK", "primary")
    dialog.cancel = UI.Button(dialog, 90, 32, "Cancel", "ghost", function() dialog:Hide() end)
  end
  dialog.title:SetText(title)
  local y = -48
  for i = 1, 3 do
    local fdef = fields[i]
    local l, e = dialog.labels[i], dialog.inputs[i]
    if fdef then
      l:SetText(fdef.label or "")
      l:ClearAllPoints()
      l:SetPoint("TOPLEFT", 18, y)
      e:ClearAllPoints()
      e:SetPoint("TOPLEFT", 18, y - 18)
      e:SetText(fdef.value or "")
      e.edit.ph:SetText(fdef.placeholder or "")
      l:Show() e:Show()
      y = y - 60
    else
      l:Hide() e:Hide()
    end
  end
  dialog:SetHeight(-y + 60)
  dialog.ok:ClearAllPoints()
  dialog.ok:SetPoint("BOTTOMRIGHT", -18, 16)
  dialog.cancel:ClearAllPoints()
  dialog.cancel:SetPoint("RIGHT", dialog.ok, "LEFT", -8, 0)
  dialog.ok:SetScript("OnClick", function()
    local vals = {}
    for i = 1, 3 do vals[i] = dialog.inputs[i]:GetText() end
    local keep = onOk(vals[1], vals[2], vals[3])
    if not keep then dialog:Hide() end
  end)
  dialog:Show()
  dialog.inputs[1].edit:SetFocus()
end

---------------------------------------------------------------------------
-- Item links: shift-click an item while a Chillan chat input is active puts the link there;
-- shift-click an item in Chillan chat links it on into normal WoW chat.
---------------------------------------------------------------------------
-- an item link in our chat/feed clicked: Ctrl = dressing room (wardrobe preview), Shift = link it
-- in chat, plain click = the item's tooltip – the same as in the normal chat window
function ns.ItemLinkClick(link, text, button)
  if type(link) ~= "string" then return end
  local id = link:match("^item:(%d+)")
  local full = id and ((C_Item and C_Item.GetItemInfo and select(2, C_Item.GetItemInfo(tonumber(id))))
    or (GetItemInfo and select(2, GetItemInfo(tonumber(id)))))
  if IsModifiedClick and IsModifiedClick("DRESSUP") then
    local fn = DressUpItemLink or DressUpLink
    if fn then pcall(fn, full or link) end
    return
  end
  if IsModifiedClick and IsModifiedClick("CHATLINK") then return ns.ShiftLinkItem(link) end
  if SetItemRef then pcall(SetItemRef, link, text or full or link, button or "LeftButton") end
end

function ns.ShiftLinkItem(link)
  if not IsModifiedClick or not IsModifiedClick("CHATLINK") then return end
  local id = link:match("^item:(%d+)")
  local full = id and ((C_Item and C_Item.GetItemInfo and select(2, C_Item.GetItemInfo(tonumber(id))))
    or (GetItemInfo and select(2, GetItemInfo(tonumber(id)))))
  if not full then return end
  if ns.activeChatBox and ns.activeChatBox:HasFocus() then
    ns.activeChatBox:Insert(full)
  elseif ChatEdit_InsertLink then
    ChatEdit_InsertLink(full)
  elseif ChatFrameUtil and ChatFrameUtil.InsertLink then
    ChatFrameUtil.InsertLink(full)
  end
end

local function insertIntoOurBox(link)
  local box = ns.activeChatBox
  if type(link) ~= "string" or not box or not box:HasFocus() then return end
  if not link:find("|Hitem:", 1, true) then return end
  box:Insert(link)
end
if ChatEdit_InsertLink then hooksecurefunc("ChatEdit_InsertLink", insertIntoOurBox) end
if ChatFrameUtil and ChatFrameUtil.InsertLink then hooksecurefunc(ChatFrameUtil, "InsertLink", insertIntoOurBox) end

---------------------------------------------------------------------------
-- @mentions: suggestion list above a chat input. Type "@" and a few letters;
-- Tab/Enter picks, arrows move, Esc closes, click works too.
---------------------------------------------------------------------------
local mlist
local function mentionCandidates(prefix)
  prefix = (prefix or ""):lower()
  local out, seen = {}, {}
  local function add(label, insert, sub, online, color)
    local key = insert:lower()
    if seen[key] then return end
    seen[key] = true
    out[#out + 1] = { label = label, insert = insert, sub = sub, online = online, color = color }
  end
  local function match(name)
    if not name or name == "" then return false end
    local l = name:lower()
    if l:sub(1, #prefix) == prefix then return true end
    for word in l:gmatch("%S+") do if word:sub(1, #prefix) == prefix then return true end end
    return false
  end
  if ("all"):sub(1, #prefix) == prefix then add("@all", "all", "everyone in the gang", true, C.gold) end
  local people = {}
  for pid, p in pairs(ns.db.people or {}) do
    if pid ~= ns.pid and p.main then people[#people + 1] = p end
  end
  table.sort(people, function(a, b)
    local ao, bo = ns:IsOnline(a), ns:IsOnline(b)
    if ao ~= bo then return ao end
    return (ns:PersonAlias(a) or ns:PersonName(a)) < (ns:PersonAlias(b) or ns:PersonName(b))
  end)
  for _, p in ipairs(people) do
    local alias = ns:PersonAlias(p)
    local main = ns:PersonChar(p) or {}
    local hit = match(alias)
    local chars = {}
    for _, c in pairs(p.chars or {}) do
      if c.name then chars[#chars + 1] = c.name if match(c.name) then hit = true end end
    end
    if hit then
      local r, g, b = ns.ClassColor(main.class)
      local col = string.format("%02X%02X%02X", math.floor(r * 255), math.floor(g * 255), math.floor(b * 255))
      local insert = alias or main.name or chars[1]
      local sub = alias and (main.name or "") or ""
      if #chars > 1 then sub = sub .. (sub ~= "" and " · " or "") .. (#chars - 1) .. " alt" .. (#chars > 2 and "s" or "") end
      add(insert, insert, sub, ns:IsOnline(p), col)
    end
    if #out >= 6 then break end
  end
  return out
end

local function ensureList()
  if mlist then return mlist end
  mlist = UI.Panel(UIParent, C.card, C.activeLine, true)
  mlist:SetFrameStrata("FULLSCREEN_DIALOG")
  mlist.rows = {}
  for i = 1, 6 do
    local b = CreateFrame("Button", nil, mlist)
    b:SetHeight(24)
    b:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 24)
    b:SetPoint("RIGHT", -4, 0)
    b.hl = b:CreateTexture(nil, "BACKGROUND")
    b.hl:SetAllPoints()
    b.hl:SetColorTexture(1, 1, 1, 0.07)
    b.dot = b:CreateTexture(nil, "OVERLAY")
    b.dot:SetTexture(ns.TEX .. "Circle")
    b.dot:SetSize(6, 6)
    b.dot:SetPoint("LEFT", 8, 0)
    b.name = UI.Text(b, 13, "semi", C.text)
    b.name:SetPoint("LEFT", b.dot, "RIGHT", 7, 0)
    b.sub = UI.Text(b, 11, nil, C.dim)
    b.sub:SetPoint("LEFT", b.name, "RIGHT", 8, 0)
    b.sub:SetPoint("RIGHT", -6, 0)
    b.sub:SetWordWrap(false)
    b:SetScript("OnEnter", function(self) mlist.sel = self.i mlist:Paint() end)
    b:SetScript("OnClick", function(self) mlist.sel = self.i mlist:Accept() end)
    b.i = i
    mlist.rows[i] = b
  end
  function mlist:Paint()
    for i, b in ipairs(self.rows) do b.hl:SetShown(i == self.sel and b:IsShown()) end
  end
  function mlist:Accept()
    local c = self.items and self.items[self.sel or 1]
    local e = self.edit
    if not c or not e then self:Hide() return end
    local text, cur = e:GetText(), e:GetCursorPosition()
    local before, after = text:sub(1, cur), text:sub(cur + 1)
    local s = self.tokenStart
    if s and s <= #before + 1 then
      before = before:sub(1, s - 1) .. (c.emote and c.insert or ("@" .. c.insert)) .. " "
      e:SetText(before .. after)
      e:SetCursorPosition(#before)
      if c.emote and ns.Emotes then ns.Emotes:Used(c.insert) end
    end
    self:Hide()
  end
  mlist:Hide()
  return mlist
end

local function refreshMentions(holder)
  local e = holder.edit
  if not e:HasFocus() then if mlist and mlist.edit == e then mlist:Hide() end return end
  local before = e:GetText():sub(1, e:GetCursorPosition())
  local tokenStart, prefix = before:match("()@([^@%s]*)$")
  -- also allow two-word character names ("@helse pr")
  if not prefix then tokenStart, prefix = before:match("()@(%S+ %S*)$") end
  local items
  if prefix then
    items = mentionCandidates(prefix)
  else
    -- :emote – suggestions from Twitch Emotes v2 (or Tab on a plain word, see AttachMentions)
    local s2, ep = before:match("()%:([%w_]+)$")
    if not ep and holder.tabWord then s2, ep = before:match("()([%w_]+)$") end
    holder.tabWord = nil
    if ep and #ep >= 2 and ns.Emotes and ns.Emotes:Available() then
      tokenStart = s2
      items = {}
      for _, n in ipairs(ns.Emotes:Search(ep, 6)) do
        items[#items + 1] = { label = (ns.Emotes:Icon(n, 18) or "") .. "  " .. n, insert = n, emote = true, color = C.text }
      end
    end
  end
  if not items then if mlist and mlist.edit == e then mlist:Hide() end return end
  local l = ensureList()
  if #items == 0 then l:Hide() return end
  l.edit, l.items, l.tokenStart = e, items, tokenStart
  l.sel = math.min(l.sel or 1, #items)
  local w = 200
  for i, b in ipairs(l.rows) do
    local it = items[i]
    if it then
      b.name:SetText(it.label)
      UI.Track(b.name):SetTextColor(hex(it.color or C.text))
      b.sub:SetText(it.sub or "")
      UI.Track(b.dot):SetVertexColor(hex(it.online and C.green or C.dim))
      b.dot:SetShown(not it.emote)
      b:Show()
      w = math.max(w, 30 + b.name:GetStringWidth() + 8 + math.min(160, b.sub:GetStringWidth() + 8))
    else
      b:Hide()
    end
  end
  l:SetSize(w, #items * 24 + 8)
  l:ClearAllPoints()
  l:SetPoint("BOTTOMLEFT", holder, "TOPLEFT", 0, 4)
  l:SetClampedToScreen(true)
  l:Show()
  l:Paint()
end

function UI.AttachMentions(holder)
  local e = holder.edit
  e:HookScript("OnEditFocusGained", function(self) ns.activeChatBox = self end)
  e:HookScript("OnEditFocusLost", function(self)
    if ns.activeChatBox == self then ns.activeChatBox = nil end
    C_Timer.After(0.15, function() if mlist and mlist.edit == self and not self:HasFocus() then mlist:Hide() end end)
  end)
  e:HookScript("OnTextChanged", function(_, user) if user ~= false then refreshMentions(holder) end end)
  e:HookScript("OnCursorChanged", function() if mlist and mlist:IsShown() and mlist.edit == e then refreshMentions(holder) end end)
  e:SetScript("OnTabPressed", function()
    if mlist and mlist:IsShown() and mlist.edit == e then mlist:Accept() return end
    -- Tab on a plain word: emote completion (like Twitch Emotes does in normal chat)
    holder.tabWord = true
    refreshMentions(holder)
    if mlist and mlist:IsShown() and mlist.edit == e and #mlist.items == 1 then mlist:Accept() end
  end)
  UI.AttachEmotePicker(holder)
  e:SetScript("OnArrowPressed", function(_, key)
    if not (mlist and mlist:IsShown() and mlist.edit == e) then return end
    local n = #mlist.items
    if key == "UP" then mlist.sel = ((mlist.sel or 1) - 2) % n + 1
    elseif key == "DOWN" then mlist.sel = (mlist.sel or 1) % n + 1 end
    mlist:Paint()
  end)
  local esc = e:GetScript("OnEscapePressed")
  e:SetScript("OnEscapePressed", function(self)
    if mlist and mlist:IsShown() and mlist.edit == self then mlist:Hide() return end
    if esc then esc(self) end
  end)
  local enter = e:GetScript("OnEnterPressed")
  e:SetScript("OnEnterPressed", function(self)
    if mlist and mlist:IsShown() and mlist.edit == self then mlist:Accept() return end
    if enter then enter(self) end
  end)
end

---------------------------------------------------------------------------
-- Emote picker: small button inside the chat input; favourites, recent and search.
-- Emotes come from Twitch Emotes v2 (Chillan ships no emote images itself).
---------------------------------------------------------------------------
local picker
local function ensurePicker()
  if picker then return picker end
  local P = UI.Panel(UIParent, C.card, C.activeLine, true)
  P:SetFrameStrata("FULLSCREEN_DIALOG")
  P:SetSize(8 * 36 + 20, 300)
  P:EnableMouse(true)
  P.search = UI.EditBox(P, 8 * 36, 28, "Search emotes …", function(self) self:ClearFocus() end)
  P.search:SetPoint("TOPLEFT", 10, -10)
  P.head = UI.Text(P, 10, "semi", C.dim)
  P.head:SetPoint("TOPLEFT", 12, -46)
  P.cells = {}
  for i = 1, 40 do
    local b = CreateFrame("Button", nil, P)
    b:SetSize(34, 34)
    local col, row = (i - 1) % 8, math.floor((i - 1) / 8)
    b:SetPoint("TOPLEFT", 10 + col * 36, -62 - row * 36)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.hl = b:CreateTexture(nil, "BACKGROUND")
    b.hl:SetAllPoints()
    b.hl:SetColorTexture(1, 1, 1, 0.08)
    b.hl:Hide()
    b.tex = b:CreateTexture(nil, "ARTWORK")
    b.tex:SetPoint("CENTER")
    b.star = b:CreateTexture(nil, "OVERLAY")
    b.star:SetTexture(ns.TEX .. "IconStar")
    b.star:SetSize(10, 10)
    b.star:SetPoint("TOPRIGHT", -1, -1)
    UI.Track(b.star):SetVertexColor(hex(C.gold))
    b:SetScript("OnEnter", function(self)
      self.hl:Show()
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:AddLine(self.word or "")
      GameTooltip:AddLine("Click: insert · Right-click: favourite", 0.6, 0.63, 0.66)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self) self.hl:Hide() GameTooltip:Hide() end)
    b:SetScript("OnClick", function(self, btn)
      if not self.word then return end
      if btn == "RightButton" then
        ns.Emotes:ToggleFav(self.word)
        P:Fill()
        return
      end
      local e = P.edit
      if e then
        local text, cur = e:GetText(), e:GetCursorPosition()
        local before, after = text:sub(1, cur), text:sub(cur + 1)
        local add = ((before ~= "" and not before:match("%s$")) and " " or "") .. self.word .. " "
        e:SetText(before .. add .. after)
        e:SetCursorPosition(#before + #add)
        e:SetFocus()
      end
      ns.Emotes:Used(self.word)
      P:Fill()
    end)
    P.cells[i] = b
  end
  -- (1.4.68) the 5th argument is a draw layer: "true" there made the picker fail to open
  P.empty = UI.Text(P, 12, nil, C.text2)
  P.empty:SetWordWrap(true)
  P.empty:SetPoint("TOPLEFT", 12, -66)
  P.empty:SetPoint("RIGHT", -12, 0)
  P.foot = UI.Text(P, 10, nil, C.dim)
  P.foot:SetPoint("BOTTOMLEFT", 12, 10)

  function P:Fill()
    local E = ns.Emotes
    local q = self.search:GetText() or ""
    local list, head = {}, ""
    if not E:Available() then
      self.empty:SetText("Install the addon Twitch Emotes v2 to use emotes in Chillan?. Without it, emote names just show as words.")
      self.empty:Show()
      for _, b in ipairs(self.cells) do b:Hide() end
      self.head:SetText("") self.foot:SetText("")
      return
    end
    self.empty:Hide()
    if q ~= "" then
      list = E:Search(q, 40) head = #list .. " MATCHES"
    else
      local seen = {}
      for _, w in ipairs(E:Favs()) do if not seen[w] then list[#list + 1] = w seen[w] = true end end
      for _, w in ipairs(ns.db.emoteRecent or {}) do if E:Info(w) and not seen[w] then list[#list + 1] = w seen[w] = true end end
      head = #list > 0 and "FAVOURITES & RECENT" or "POPULAR"
      for _, w in ipairs({ "KEKW", "OMEGALUL", "PogChamp", "Kappa", "LUL", "Sadge", "monkaS", "PepeHands", "catJAM", "EZ",
        "peepoClap", "HYPERS", "Pog", "PogU", "5Head", "Pepega", "LULW", "widepeepoHappy", "FeelsBadMan", "FeelsGoodMan" }) do
        if #list >= 40 then break end
        if E:Info(w) and not seen[w] then list[#list + 1] = w seen[w] = true end
      end
    end
    self.head:SetText(head)
    local favs = ns.db.emoteFav or {}
    for i, b in ipairs(self.cells) do
      local w = list[i]
      local info = w and E:Info(w)
      if info then
        b.word = w
        b.tex:SetTexture(info.path)
        local h = 28
        b.tex:SetSize(math.min(34, h * info.w / math.max(1, info.h)), h)
        b.star:SetShown(favs[w] and true or false)
        b:Show()
      else
        b.word = nil
        b:Hide()
      end
    end
    self.foot:SetText(E:Count() .. " emotes from Twitch Emotes v2")
  end
  P.search.edit:HookScript("OnTextChanged", function() P:Fill() end)
  P:SetScript("OnShow", function(self) self:Fill() end)
  P:Hide()
  picker = P
  return P
end

function UI.AttachEmotePicker(holder)
  local e = holder.edit
  e:SetPoint("BOTTOMRIGHT", -34, 0)
  local b = CreateFrame("Button", nil, holder)
  b:SetSize(26, 26)
  b:SetPoint("RIGHT", -5, 0)
  b.icon = b:CreateTexture(nil, "OVERLAY")
  b.icon:SetTexture(ns.TEX .. "IconStar")
  b.icon:SetSize(15, 15)
  b.icon:SetPoint("CENTER")
  UI.Track(b.icon):SetVertexColor(hex(C.muted))
  b:SetScript("OnEnter", function(self)
    UI.Track(self.icon):SetVertexColor(hex(C.accent))
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("Emotes")
    GameTooltip:AddLine("Or type :name / a name + Tab", 0.6, 0.63, 0.66)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function(self) UI.Track(self.icon):SetVertexColor(hex(C.muted)) GameTooltip:Hide() end)
  b:SetScript("OnClick", function()
    local P = ensurePicker()
    if P:IsShown() and P.edit == e then P:Hide() return end
    P.edit = e
    P:ClearAllPoints()
    P:SetPoint("BOTTOMRIGHT", holder, "TOPRIGHT", 0, 4)
    P:SetClampedToScreen(true)
    P:Show()
    P:Fill()
  end)
  holder.emoteBtn = b
end


-- switch theme (or accent) now: swap every remembered colour from the old theme for the new one,
-- then let everything that draws text with colour codes redraw itself
function UI.ApplyThemeLive()
  local old = {}
  for k, v in pairs(C) do if type(v) == "string" then old[k] = v:upper() end end
  ns:ApplyAccent()
  local map = {}
  for k, v in pairs(C) do
    if type(v) == "string" and old[k] and old[k] ~= v:upper() and not map[old[k]] then map[old[k]] = v end
  end
  if not next(map) then return end
  local function key(r, g, b)
    return string.format("%02X%02X%02X", math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
  end
  local function swap(o, field, method)
    local c = o[field]
    if not c then return end
    local nh = map[key(c[1], c[2], c[3])]
    if nh then
      local r, g, b = hex(nh)
      pcall(o[method], o, r, g, b, c[4])
    end
  end
  for o in pairs(themed) do
    swap(o, "_ct", "SetColorTexture")
    swap(o, "_vc", "SetVertexColor")
    swap(o, "_tc", "SetTextColor")
  end
  for b in pairs(themedButtons) do
    if b._styleName and b.SetStyle then
      b:SetStyle(b._styleName)
      if b.style and b.style.hover and b:IsMouseOver() then b.panel:SetColors(b.style.hover, b.style.line) end
    end
  end
  for _, p in ipairs(UI.overlayPanels or {}) do
    if p.ofill then p.ofill = map[p.ofill:upper()] or p.ofill end
    if p.oline then p.oline = map[p.oline:upper()] or p.oline end
  end
  UI.ApplyOverlayAlpha()
  -- redraw what is drawn with colour codes in the text
  ns.lastThemeMap = map
  ns:Fire("THEME", map)
  if ns.Window and ns.Window.frame and ns.Window.frame:IsShown() then pcall(ns.Window.Refresh, ns.Window) end
  if ns.Overlays and ns.Overlays.UpdateMinibar then pcall(ns.Overlays.UpdateMinibar, ns.Overlays) end
  if ns.EventWindow and ns.EventWindow.Redraw then pcall(ns.EventWindow.Redraw, ns.EventWindow) end
  if ns.NowCard and ns.NowCard.Update then pcall(ns.NowCard.Update, ns.NowCard) end
  if ns.Tiles and ns.Tiles.Layout then pcall(ns.Tiles.Layout, ns.Tiles) end
  ns:Fire("DATA")
end

-- (1.4.48) a small "i" after a heading: the explanation lives in its tooltip, not under the heading
---------------------------------------------------------------------------
-- (1.4.64) the Market look as shared pieces: a panel with a title strip, a choice bar, a row
---------------------------------------------------------------------------
-- a bordered panel with a title strip ("UP NEXT" … right text); content goes in p.body
function UI.Section(parent, title, accent, light)
  -- (1.4.66) the Kit panel: 6 px corners, a 28 px title strip (11 px bold capitals), body 8 px / 12 px in
  local p = UI.Panel(parent, C.panel or C.card, C.border or C.activeLine, 6, light and 0.72 or nil)
  local sh = light and 22 or 27        -- strip height inside the 1 px border (+ its 1 px line = 28)
  -- the strip: rounded at the top (5 px inside the 6 px border), square at the bottom
  p.stripTop = UI.Panel(p, C.strip or C.cardHover, nil, 5, light and 0.6 or nil)
  p.stripTop:SetPoint("TOPLEFT", 1, -1) p.stripTop:SetPoint("TOPRIGHT", -1, -1)
  p.stripTop:SetHeight(10)
  p.stripTop:SetFrameLevel(p:GetFrameLevel())
  p.strip = UI.Track(p:CreateTexture(nil, "BORDER", nil, 1))
  p.strip:SetColorTexture(hex(C.strip or C.cardHover))
  if light then p.strip:SetAlpha(0.6) end
  p.strip:SetPoint("TOPLEFT", 1, -6)
  p.strip:SetPoint("BOTTOMRIGHT", p, "TOPRIGHT", -1, -(1 + sh))
  -- the stripTop covers 1..11; the rect covers 6..1+sh, so the overlap 6..11 is drawn twice: keep the
  -- top piece short enough that only its rounded part shows
  p.stripTop:SetHeight(6)
  p.stripLine = UI.Track(p:CreateTexture(nil, "ARTWORK"))
  p.stripLine:SetColorTexture(hex(C.border or C.activeLine))
  p.stripLine:SetPoint("TOPLEFT", 1, -(1 + sh))
  p.stripLine:SetPoint("BOTTOMRIGHT", p, "TOPRIGHT", -1, -(2 + sh))
  if accent then
    p.acc = UI.Track(p:CreateTexture(nil, "OVERLAY"))
    p.acc:SetColorTexture(hex(accent == true and C.accent or accent))
    p.acc:SetPoint("TOPLEFT", 3, 0)
    p.acc:SetPoint("BOTTOMRIGHT", p, "TOPRIGHT", -3, -2)
  end
  p.title = UI.Text(p, light and 10 or 11, "bold", C.text2)
  p.title:SetPoint("LEFT", p, "TOPLEFT", 12, -(1 + sh / 2))
  p.title:SetText((title or ""):upper())
  p.right = UI.Text(p, 11, nil, C.dim)
  p.right:SetPoint("RIGHT", p, "TOPRIGHT", -12, -(1 + sh / 2))
  p.body = CreateFrame("Frame", nil, p)
  p.body:SetPoint("TOPLEFT", 12, -(2 + sh + 8))
  p.body:SetPoint("BOTTOMRIGHT", -12, 8)
  p.stripH = 2 + sh
  function p:SetTitle(t) self.title:SetText((t or ""):upper()) end
  -- the panel's height for a body this tall
  function p:FitBody(h) self:SetHeight(self.stripH + 8 + h + 8) end
  return p
end

-- (1.4.66) the Pulse cards: a light panel with a title strip drawn BEHIND a frame (a sibling one
-- level down, so the frame's own text stays on top), inset like the canvas (8 px sides, 8 px gap
-- above). It follows the frame's visibility. card:SetTitle(t), card.right for the strip's right side.
function UI.Backplate(f, title)
  local c = UI.Section(f:GetParent() or UIParent, title, nil, true)
  c:SetFrameStrata(f:GetFrameStrata())
  c:SetFrameLevel(math.max(0, f:GetFrameLevel() - 1))
  c:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -8)
  c:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -8, 0)
  c:EnableMouse(false)
  c:SetShown(f:IsShown())
  f:HookScript("OnShow", function() c:SetShown(not c.shouldShow or c.shouldShow()) end)
  f:HookScript("OnHide", function() c:Hide() end)
  -- y of the first line under the strip, in the frame's own coordinates
  c.top = -(8 + c.stripH + 8)
  return c
end

-- a choice bar: one of a few options, the chosen one filled
function UI.Seg(parent, opts, get, set, h)
  local f = CreateFrame("Frame", nil, parent)
  f:SetHeight(h or 28)
  local bg = UI.Panel(f, C.field or C.input, C.border or C.activeLine, true)
  bg:SetAllPoints()
  bg:SetFrameLevel(f:GetFrameLevel())
  f.btns = {}
  local x = 3
  for i, o in ipairs(opts) do
    local b = UI.Button(f, 0, (h or 28) - 6, type(o) == "table" and o[1] or o, "nav", function() set(i) f:Refresh() end)
    if type(o) == "table" then b.tooltip = o[2] end
    local w = math.max(36, math.ceil(b.label:GetStringWidth()) + 22)
    b:SetWidth(w)
    b:SetPoint("LEFT", x, 0)
    x = x + w
    f.btns[i] = b
  end
  f:SetWidth(x + 3)
  function f:Refresh() for i, b in ipairs(self.btns) do b:SetStyle(get() == i and "mkOn" or "nav") end end
  f:Refresh()
  return f
end

-- a settings row: label (with an ⓘ when there's more to say) on the left, a switch on the right,
-- a thin line under it
function UI.SwitchRow(parent, label, getter, setter, tip)
  local r = CreateFrame("Button", nil, parent)
  r:SetHeight(30)
  r.sw = UI.Switch(r)
  r.sw:SetPoint("RIGHT", 0, 0)
  r.label = UI.Text(r, 12, nil, C.text)
  r.label:SetPoint("LEFT", 0, 0)
  r.label:SetText(label)
  -- (1.4.68) a long label ends with "…" before the ⓘ and the switch, never under them
  r.label:SetPoint("RIGHT", r.sw, "LEFT", tip and -28 or -10, 0)
  r.label:SetJustifyH("LEFT")
  r.label:SetWordWrap(false)
  if tip then
    r.info = UI.InfoTip(r, r.label, label, tip)
    local function placeInfo()
      local sw, lw = math.ceil(r.label:GetStringWidth() or 0), r.label:GetWidth() or 0
      r.info:ClearAllPoints()
      r.info:SetPoint("LEFT", r.label, "LEFT", (lw > 1 and math.min(sw, lw) or sw) + 6, 0)
    end
    placeInfo()
    r:HookScript("OnSizeChanged", placeInfo)
  end
  r.line = UI.Track(r:CreateTexture(nil, "ARTWORK"))
  r.line:SetColorTexture(hex(C.line))
  r.line:SetHeight(1)
  r.line:SetPoint("BOTTOMLEFT") r.line:SetPoint("BOTTOMRIGHT")
  function r:Refresh() self.sw:Set(getter() and true or false) end
  r:SetScript("OnClick", function(self) setter(not getter()) self:Refresh() end)
  r:Refresh()
  return r
end

function UI.InfoTip(parent, anchor, title, text)
  local b = CreateFrame("Frame", nil, parent)
  b:SetSize(14, 14)
  -- right after the text, also when the font string is stretched wider than its text
  if anchor.GetStringWidth then b:SetPoint("LEFT", anchor, "LEFT", math.ceil(anchor:GetStringWidth()) + 6, 0)
  else b:SetPoint("LEFT", anchor, "RIGHT", 6, 0) end
  local bg = UI.Panel(b, nil, C.btnLine or C.activeLine, 7)
  bg:SetAllPoints()
  -- (1.4.59) on the background, not under it (it showed as an empty square)
  local i = UI.Text(bg, 9, "bold", C.muted)
  i:SetPoint("CENTER", 0, 0)
  i:SetText("i")
  b:EnableMouse(true)
  b:SetScript("OnEnter", function(self)
    i:SetTextColor(hex(C.text))
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(title, 1, 1, 1)
    GameTooltip:AddLine(text, 0.75, 0.77, 0.8, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() i:SetTextColor(hex(C.muted)) GameTooltip:Hide() end)
  return b
end
