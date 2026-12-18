-- Chillan · click a boss or rare face to target it and put a skull on it (1.6.14).
--
-- Each face gets an invisible secure button on top (the game only lets a click you make yourself
-- target something, through a secure button). Its macro:
--   /cleartarget  /targetexact <name>  /tm [exists] 8  /targetlasttarget [noexists]
-- so a boss or rare that isn't near you marks nothing and gives you your old target back.
-- Secure buttons can't be moved, shown or hidden in combat: they sit on UIParent (never on our own
-- frames, so those stay free to move in combat) and follow the faces every half second out of
-- combat. A rare whose nameplate is on screen pulses, so you know a click will reach it.
local ADDON, ns = ...
local UI, C = ns.UI, ns.UI.C
local BS = ns.BossStrip
local BT = {}
ns.BossTarget = BT

local ports = {}      -- every face frame BossStrip has made
local btns = {}       -- face -> its secure button
local near = {}       -- names with a nameplate on screen

function BT.Macro(name)
  return "/cleartarget\n/targetexact " .. name .. "\n/tm [exists] 8\n/targetlasttarget [noexists]"
end

function BT.Register(p)
  ports[#ports + 1] = p
  -- the pulse for a rare that's near
  p.glow = p:CreateTexture(nil, "BACKGROUND", nil, 0)
  p.glow:SetPoint("TOPLEFT", -5, 5)
  p.glow:SetPoint("BOTTOMRIGHT", 5, -5)
  p.glow:SetTexture(ns.TEX .. "PortraitRing")
  p.glow:SetVertexColor(0.70, 0.45, 1, 1)
  p.glow:SetBlendMode("ADD")
  p.glow:Hide()
end

local function button(p)
  local b = btns[p]
  if b then return b end
  b = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate")
  b:RegisterForClicks("AnyUp", "AnyDown")
  b:SetAttribute("type1", "macro")
  b:SetFrameStrata("HIGH")
  b.port = p
  b:SetScript("OnEnter", function(self)
    local q = self.port
    if q and q:IsVisible() and q.boss then
      BS:ShowCard(q, q.boss, nil)
      GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
      GameTooltip:AddLine("Click: target " .. q.boss.name .. " and mark it with a skull", 0.85, 0.87, 0.9)
      if not near[q.boss.name] then GameTooltip:AddLine("Only works when it's near you", 0.6, 0.63, 0.66) end
      GameTooltip:Show()
    end
  end)
  b:SetScript("OnLeave", function() BS:HideCard(true) GameTooltip:Hide() end)
  btns[p] = b
  return b
end

-- out of combat: every button where its face is, with its boss's name; hidden with its face
function BT.Sync()
  if InCombatLockdown() then return end
  local us = UIParent:GetEffectiveScale()
  for _, p in ipairs(ports) do
    local show = p:IsVisible() and p.boss and p.boss.name and p:GetLeft() ~= nil
    local b = btns[p]
    if show then
      b = button(p)
      local s = p:GetEffectiveScale() / us
      local l, bt, w, h = p:GetLeft() * s, p:GetBottom() * s, p:GetWidth() * s, p:GetHeight() * s
      if b.l ~= l or b.bt ~= bt or b.w ~= w then
        b:ClearAllPoints()
        b:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l, bt)
        b:SetSize(w, h)
        b.l, b.bt, b.w = l, bt, w
      end
      if b.name ~= p.boss.name then
        b:SetAttribute("macrotext1", BT.Macro(p.boss.name))
        b.name = p.boss.name
      end
      if not b:IsShown() then b:Show() end
    elseif b and b:IsShown() then
      b:Hide()
    end
  end
end

-- the pulse: a rare (not yet down) whose nameplate is showing
local phase = 0
function BT.Pulse(dt)
  phase = (phase + (dt or 0)) % 1.6
  local a = 0.25 + 0.35 * (0.5 + 0.5 * math.sin(phase / 1.6 * 2 * math.pi))
  for _, p in ipairs(ports) do
    local on = p:IsVisible() and p.boss and p.boss.rare and not p.boss.killed and near[p.boss.name]
    p.glow:SetShown(on and true or false)
    if on then p.glow:SetAlpha(a) end
  end
end
function BT.Near(name) return near[name] or false end
function BT.ButtonFor(p) return btns[p] end

local function plateName(unit)
  local ok, n = pcall(UnitName, unit)
  if ok and type(n) == "string" and not (ns.isSecret and ns.isSecret(n)) then return n end
end
ns:On("NAME_PLATE_UNIT_ADDED", function(unit)
  local n = plateName(unit)
  if n then near[n] = (near[n] or 0) + 1 end
end)
ns:On("NAME_PLATE_UNIT_REMOVED", function(unit)
  local n = plateName(unit)
  if n and near[n] then near[n] = near[n] - 1 if near[n] <= 0 then near[n] = nil end end
end)
ns:On("PLAYER_ENTERING_WORLD", function() for k in pairs(near) do near[k] = nil end end)
ns:On("PLAYER_REGEN_ENABLED", function() BT.Sync() end)

local acc = 0
local ticker = CreateFrame("Frame")
ticker:SetScript("OnUpdate", function(_, dt)
  BT.Pulse(dt)
  acc = acc + dt
  if acc >= 0.5 then acc = 0 BT.Sync() end
end)
