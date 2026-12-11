-- Chillan? – (1.5.9) raid mode: in a raid the window stays as it is in a dungeon (tiles, boss faces),
-- but nothing pops up: no cards, toasts, prompts, reactions or sounds. The gang chat folds to one line
-- with the newest message; click it to read and write, it folds again at the next pull. Everything is
-- still tracked and still goes to the gang; after the raid one quiet line in your chat.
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
-- (1.5.9 v2) the window stays as it is; only the gang chat folds to one line, until you open it
function RM.Folded() return RM.On() and not RM.peek end
RM.Slim = function() return false end   -- (dev1's slim bar is gone)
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
-- the gang chat, folded: "GANG CHAT  3 new  Eirik: who has the ony head?   open"
---------------------------------------------------------------------------
RM.newCount = 0
function RM:CreateLine()
  if self.line then return self.line end
  local f = CreateFrame("Button", "ChillanRaidChat", UIParent)
  self.line = f
  f:SetHeight(28)
  f:RegisterForClicks("LeftButtonUp")
  f.label = UI.Text(f, 10, "bold", C.text2 or C.text)
  f.label:SetPoint("LEFT", PAD + 2, 0)
  f.label:SetText("GANG CHAT")
  f.badge = UI.Text(f, 10, "bold", C.accent)
  f.badge:SetPoint("LEFT", f.label, "RIGHT", 8, 0)
  f.open = UI.Text(f, 10, nil, C.muted)
  f.open:SetPoint("RIGHT", -PAD - 2, 0)
  f.open:SetText("open")
  f.last = UI.Text(f, 11, nil, C.text)
  f.last:SetPoint("LEFT", f.badge, "RIGHT", 8, 0)
  f.last:SetPoint("RIGHT", f.open, "LEFT", -8, 0)
  f.last:SetJustifyH("LEFT")
  f.last:SetWordWrap(false)
  f.top = f:CreateTexture(nil, "ARTWORK")
  f.top:SetHeight(1)
  f.top:SetPoint("TOPLEFT", 8, 0)
  f.top:SetPoint("TOPRIGHT", -8, 0)
  UI.Track(f.top):SetColorTexture(hex(C.line))
  f:SetScript("OnClick", function() RM:Peek(true) end)
  f:SetScript("OnEnter", function(self)
    self.open:SetTextColor(hex(C.text))
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("Gang chat", 1, 1, 1)
    GameTooltip:AddLine("Folded while you raid. Click to read and write; it folds again at the next pull.", 0.75, 0.78, 0.82, true)
    GameTooltip:Show()
  end)
  f:SetScript("OnLeave", function(self) self.open:SetTextColor(hex(C.muted)) GameTooltip:Hide() end)
  f:Hide()
  self:SetLast(nil)
  return f
end

function RM:SetLast(text)
  local f = self.line
  if not f then return end
  if text then self.lastText = text end
  f.badge:SetText(self.newCount > 0 and (self.newCount .. " new") or "")
  f.last:ClearAllPoints()
  f.last:SetPoint("LEFT", self.newCount > 0 and f.badge or f.label, "RIGHT", 8, 0)
  f.last:SetPoint("RIGHT", f.open, "LEFT", -8, 0)
  f.last:SetText(self.lastText or ns.Colorize("the gang is quiet", C.muted))
end

-- called by the window's layout: hang the folded chat under the last card; returns it (or nil)
function RM:Line(anchor, tilesOn)
  local show = RM.Folded() and tilesOn and ns.db and ns.db.settings.eventFeed ~= false and ns.codeHash ~= nil
  local f = self:CreateLine()
  if not show or not anchor then f:Hide() return nil end
  f:ClearAllPoints()
  f:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, 0)
  f:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, 0)
  f:SetFrameLevel((ns.Overlays.minibar and ns.Overlays.minibar:GetFrameLevel() or 1) + 5)
  f:Show()
  self:SetLast(nil)
  return f
end

-- a new gang message while folded: count it and show it
local function stripStamp(t)
  t = tostring(t or "")
  return (t:gsub("^|c%x%x%x%x%x%x%x%x%d%d:%d%d|r%s+", ""))
end
function RM.OnFeed(kind, e)
  if kind == "sep" or not RM.Folded() or not e or e == RM.lastE then return end
  RM.lastE = e
  RM.newCount = RM.newCount + 1
  RM:SetLast(stripStamp(e and e.text))
end

-- show or hide things for the current state
function RM:Apply()
  local O = ns.Overlays
  local folded = RM.Folded()
  if not folded then RM.newCount = 0 end
  if (RM.wasFolded or false) ~= folded then
    RM.wasFolded = folded
    if ns.EventWindow and ns.EventWindow.Apply then pcall(ns.EventWindow.Apply, ns.EventWindow) end
    if O and O.UpdateGroup then pcall(O.UpdateGroup, O) end
    if ns.NowCard and ns.NowCard.Update then pcall(ns.NowCard.Update, ns.NowCard) end
    if ns.Tiles and ns.Tiles.Layout then pcall(ns.Tiles.Layout, ns.Tiles) end
  end
end

-- open the chat for a look (click on the folded line); folds back at the next pull or on leaving
function RM:Peek(on)
  RM.peek = on and true or false
  RM:Apply()
end

function RM:SetMode(s)
  if s ~= "on" and s ~= "off" then s = "auto" end
  ns.db.settings.raidMode = s
  RM.peek = false
  RM:Apply()
  if ns.NowCard and ns.NowCard.Update then pcall(ns.NowCard.Update, ns.NowCard) end
  if ns.Tiles and ns.Tiles.Layout then pcall(ns.Tiles.Layout, ns.Tiles) end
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
-- the next pull folds the chat again
local function pull()
  if RM.peek and RM.On() then RM:Peek(false) end
end
ns:On("PLAYER_REGEN_DISABLED", pull)
ns:On("ENCOUNTER_START", pull)
-- the feed: count what comes in while the chat is folded
C_Timer.After(0, function()
  if ns.EventWindow and ns.EventWindow.Add then hooksecurefunc(ns.EventWindow, "Add", function(self, kind)
    local e = self.entries and self.entries[#self.entries]
    pcall(RM.OnFeed, kind, e)
  end) end
end)
