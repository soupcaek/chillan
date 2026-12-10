-- Chillan? – (1.5.9) raid mode: in a raid the whole Chillan window folds to one slim bar (the raid,
-- bosses down, run time and wipes, the boss portraits under it). No cards, no toasts, no prompts, no
-- reactions, no sounds. Everything is still tracked and still goes to the gang; after the raid one
-- quiet line in your chat. Click the bar for the full window until the next pull.
-- /chill raid: auto (in raid instances) · on (everywhere) · off.
local ADDON, ns = ...
local UI, C, hex = ns.UI, ns.C, ns.hex

local RM = {}
ns.RaidMode = RM
RM.peek = false

local PAD = 10

function RM.InRaid()
  local inI, kind = IsInInstance()
  return inI and kind == "raid" or false
end

function RM.Setting()
  local s = ns.db and ns.db.settings and ns.db.settings.raidMode
  if s ~= "on" and s ~= "off" then s = "auto" end
  return s
end

-- raid mode is on: everything stays quiet
function RM.On()
  local s = RM.Setting()
  if s == "off" then return false end
  if s == "on" then return true end
  return RM.InRaid()
end
-- the window is folded to the slim bar (raid mode, not opened with a click)
function RM.Slim() return RM.On() and not RM.peek end
-- for the popups: a card, toast, prompt or sound stays away
function ns.RaidQuiet()
  local ok, on = pcall(RM.On)
  return ok and on or false
end

local function mmss(s)
  s = math.max(0, math.floor(tonumber(s) or 0))
  if s >= 3600 then return string.format("%d:%02d:%02d", s / 3600, (s % 3600) / 60, s % 60) end
  return string.format("%d:%02d", s / 60, s % 60)
end
RM.mmss = mmss

---------------------------------------------------------------------------
-- the slim bar
---------------------------------------------------------------------------
function RM:Create()
  if self.frame then return self.frame end
  local f = CreateFrame("Button", "ChillanRaidBar", UIParent)
  self.frame = f
  f:SetFrameStrata("MEDIUM")
  f:SetSize(340, 64)
  f:RegisterForClicks("LeftButtonUp")
  f:RegisterForDrag("LeftButton")
  f.panel = UI.OverlayPanel(f, C.window, C.inputLine, false)
  f.panel:SetAllPoints()
  f.panel:SetFrameLevel(f:GetFrameLevel())
  f.logo = UI.Text(f, 12, "bold", C.text)
  f.logo:SetPoint("TOPLEFT", PAD, -9)
  f.logo:SetText(ns.Logo())
  f.sep = UI.Text(f, 12, nil, C.dim)
  f.sep:SetPoint("LEFT", f.logo, "RIGHT", 6, 0)
  f.sep:SetText("|")
  f.name = UI.Text(f, 12, "semi", C.text)
  f.name:SetPoint("LEFT", f.sep, "RIGHT", 6, 0)
  f.name:SetWordWrap(false)
  f.stats = UI.Text(f, 12, "semi", C.text)
  f.stats:SetPoint("TOPRIGHT", -PAD, -9)
  f.stats:SetJustifyH("RIGHT")
  f.name:SetPoint("RIGHT", f.stats, "LEFT", -8, 0)
  f.nextT = UI.Text(f, 10, nil, C.muted)
  f.nextT:SetJustifyH("RIGHT")
  ns.BossStrip.Build(f)
  -- moving it moves the window's own place (the bar sits where the window's top is)
  f:SetScript("OnDragStart", function()
    if UI.IsLocked() then return end
    local m = ns.Overlays.minibar
    if not m then return end
    f.moving = true
    m:StartMoving()
  end)
  f:SetScript("OnDragStop", function()
    if not f.moving then return end
    f.moving = nil
    local m = ns.Overlays.minibar
    m:StopMovingOrSizing()
    local point, _, _, x, y = m:GetPoint(1)
    ns.db.settings.minibarPos = { point = point, x = x, y = y }
  end)
  f:SetScript("OnClick", function() RM:Peek(true) end)
  f:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
    GameTooltip:AddLine("Chillan? raid mode", 1, 1, 1)
    GameTooltip:AddLine("Quiet: no cards, toasts, prompts or sounds while you raid. Everything is still tracked.", 0.75, 0.78, 0.82, true)
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Click: the full window (folds back at the next pull)", 0.52, 0.55, 0.57)
    GameTooltip:AddLine("/chill raid: auto · on · off", 0.52, 0.55, 0.57)
    GameTooltip:Show()
  end)
  f:SetScript("OnLeave", function() GameTooltip:Hide() end)
  f.tick = 0
  f:SetScript("OnUpdate", function(self, el)
    self.tick = self.tick + el
    if self.tick < 1 then return end
    self.tick = 0
    RM:Update()
  end)
  f:Hide()
  return f
end

-- what the bar shows: { name, n, total, secs, wipes, port = {…}, next }
function RM.Data()
  local r = ns.Extras and ns.Extras.CurrentRun and ns.Extras:CurrentRun()
  local name = r and r.name
  if not name then
    local ok, iname = pcall(GetInstanceInfo)
    name = ok and iname or "Raid"
  end
  local d = { name = name, wipes = r and r.wipes or 0, port = {} }
  if r then
    local okC, n, total = pcall(ns.Bosses.Count, ns.Bosses, r.name, r.killed)
    if okC then d.n, d.total = n, total end
    local from = ns.Extras.RunFrom and ns.Extras.RunFrom(r)
    d.secs = from and (ns.Now() - from) or nil
    local okL, list = pcall(ns.Bosses.For, ns.Bosses, r.name, r.killed, true)
    if okL and type(list) == "table" then
      for _, b in ipairs(list) do
        if not b.opt then
          local e = { name = b.name, killed = b.killed, secs = b.secs }
          if not b.killed and not d.next then d.next = b.name end
          d.port[#d.port + 1] = e
        end
      end
    end
  end
  return d
end

function RM:Update()
  local f = self.frame
  if not f or not f:IsShown() then return end
  local d = RM.Data()
  f.name:SetText(d.name or "")
  local dot = ns.Colorize("  ·  ", C.dim)
  local prog = (d.n or 0) .. " / " .. (d.total or "?")
  f.stats:SetText(prog .. dot .. (d.secs and mmss(d.secs) or "–") .. dot
    .. ns.Colorize("wipes ", C.muted) .. (d.wipes or 0))
  -- the portraits again only when the bosses changed (they're hovered, so not every second)
  local sig = {}
  for _, b in ipairs(d.port) do sig[#sig + 1] = b.name .. (b.killed and "+" or "") end
  sig = table.concat(sig, "|") .. "@" .. math.floor(f:GetWidth())
  if sig ~= f.sig then
    f.sig = sig
    f.portData = d.port
    local okP, y = pcall(ns.BossStrip.Place, f, -24, PAD)
    if not okP or type(y) ~= "number" then y = -24 end
    if #d.port == 0 then y = -30 end
    -- the next boss on the right of the portraits, when there's room in their row
    f.nextT:ClearAllPoints()
    local slot = 39
    local width = f:GetWidth() - 2 * PAD
    local perRow = math.max(1, math.floor((width + 5) / slot))
    local used = (#d.port <= perRow) and #d.port * slot or width
    if d.next and #d.port > 0 and width - used >= 90 then
      f.nextT:SetPoint("RIGHT", f, "TOPRIGHT", -PAD, -24 - 6 - 17)
      f.nextT:SetText("next " .. ns.Colorize(d.next, "E0B04F"))
      f.nextT:Show()
    else
      f.nextT:Hide()
    end
    f:SetHeight(math.max(30, -y + 6))
  end
end

-- show or hide the slim bar and fold or unfold the window
function RM:Apply()
  local slim = RM.Slim() and ns.db and ns.db.settings.minibar and ns.db.code and true or false
  local f = self:Create()
  local O = ns.Overlays
  local m = O and O.minibar
  if slim and m then
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", m, "TOPLEFT", 0, 0)
    local w = (O.BaseWidth and O:BaseWidth()) or 340
    f:SetWidth(math.max(260, math.min(700, w)))
    f.sig = nil
    f:Show()
    self:Update()
  else
    f:Hide()
  end
  if (RM.wasSlim or false) ~= slim then
    RM.wasSlim = slim
    if O and O.UpdateMinibar then pcall(O.UpdateMinibar, O) end
    if ns.Tiles and ns.Tiles.Layout then pcall(ns.Tiles.Layout, ns.Tiles) end
    if ns.EventWindow and ns.EventWindow.Apply then pcall(ns.EventWindow.Apply, ns.EventWindow) end
    if O and O.UpdateGroup then pcall(O.UpdateGroup, O) end
    if ns.NowCard and ns.NowCard.Relayout then pcall(ns.NowCard.Relayout, ns.NowCard) end
  end
end

-- the full window for a look (click on the bar); folds back at the next pull or on leaving
function RM:Peek(on)
  RM.peek = on and true or false
  RM:Apply()
end

function RM:SetMode(s)
  if s ~= "on" and s ~= "off" then s = "auto" end
  ns.db.settings.raidMode = s
  RM.peek = false
  RM:Apply()
end

---------------------------------------------------------------------------
-- after the raid: one quiet line in your chat (instead of the card and the recap prompt)
---------------------------------------------------------------------------
function RM.EndLine(sum)
  if type(sum) ~= "table" then return nil end
  local parts = { (sum.name or "Raid") .. " done in " .. mmss(sum.dur) }
  parts[#parts + 1] = (sum.bosses or 0) .. "/" .. (sum.total or "?")
  parts[#parts + 1] = "wipes: " .. (sum.wipes or 0)
  parts[#parts + 1] = "deaths: " .. (sum.deaths or 0)
  if sum.record then parts[#parts + 1] = "gang record!" end
  return table.concat(parts, " · ")
end
-- a raid's run card goes to this line while raid mode isn't switched off
function RM.TakesCard(sum)
  return type(sum) == "table" and sum.raid and RM.Setting() ~= "off" or false
end
ns:Listen("RUN_CARD", function(sum)
  if not RM.TakesCard(sum) then return end
  local line = RM.EndLine(sum)
  if line and DEFAULT_CHAT_FRAME then
    DEFAULT_CHAT_FRAME:AddMessage("|cffE0B04F[Chillan?]|r |cffE0B04F" .. line .. "|r")
  end
end)

---------------------------------------------------------------------------
local function refresh()
  if not ns.db then return end
  -- out of a raid, a look at the full window is over
  if not RM.InRaid() and RM.Setting() == "auto" then RM.peek = false end
  RM:Apply()
end
ns:On("PLAYER_ENTERING_WORLD", function() C_Timer.After(0.6, refresh) end)
ns:On("ZONE_CHANGED_NEW_AREA", function() C_Timer.After(0.6, refresh) end)
-- the next pull folds a look back to the bar
local function pull()
  if RM.peek and RM.On() then RM:Peek(false) end
end
ns:On("PLAYER_REGEN_DISABLED", pull)
ns:On("ENCOUNTER_START", pull)
ns:Listen("BOSS_DOWN", function() C_Timer.After(1, function() if RM.frame and RM.frame:IsShown() then RM.frame.sig = nil RM:Update() end end) end)
-- a boss's face just learned (or anything new): draw the portraits again
ns:Listen("BOSS_LOOK", function() if RM.frame and RM.frame:IsShown() then RM.frame.sig = nil RM:Update() end end)
ns:Listen("PULSE", function() if RM.frame and RM.frame:IsShown() then RM.frame.sig = nil end end)
