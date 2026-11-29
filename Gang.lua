-- Chillan? – (1.4.82) removing a player from the gang. Only the gang admin (the one from /chill admin) can.
-- Everyone hides the removed player from the gang list, tables and Watching; old feed lines and records stay.
-- The removed player's own Chillan forgets the gang code, so they have to type it again to come back,
-- and typing it again lifts the removal for everyone.
local addonName, ns = ...
local G = {}
ns.Gang = G
local Comm = ns.Comm

local function admin() return ns.Ideas and ns.Ideas:Admin() end
function G:IsAdmin() return admin() ~= nil and admin() == ns.pid end
function G:IsRemoved(pid) return pid and ns.db.removed and ns.db.removed[pid] ~= nil end
local function num(v) return tonumber(v) end

local function refresh(pid)
  if ns.db.watch then
    for i = #ns.db.watch, 1, -1 do if ns.db.watch[i] == pid then table.remove(ns.db.watch, i) end end
    if ns.Watch and ns.Watch.Changed then pcall(ns.Watch.Changed, ns.Watch) end
  end
  if ns.Window and ns.Window.Refresh then pcall(ns.Window.Refresh, ns.Window) end
  if ns.EventWindow and ns.EventWindow.Redraw then pcall(ns.EventWindow.Redraw, ns.EventWindow) end
  ns:MarkDirty()
end

-- your own Chillan, told by the admin that you're out: forget the code and leave the channel
function G:Kicked(by)
  if not ns.db.code then return end
  local old = Comm.ChannelName and Comm:ChannelName()
  ns.db.wasRemoved = ns.Now()
  ns.db.code, ns.codeHash = nil, nil
  if old then Comm:LeaveChannel(old) end
  local p = by and ns:GetPerson(by)
  ns.Print("You were removed from the Chillan gang" .. (p and (" by " .. (ns:PersonAlias(p) or ns:PersonName(p))) or "")
    .. ". To come back, type the gang code again in Settings → Your gang.")
  if ns.Overlays and ns.Overlays.UpdateMinibar then pcall(ns.Overlays.UpdateMinibar, ns.Overlays) end
  ns:MarkDirty()
end

local function applyRemove(pid, by, t)
  if not pid or pid == "" then return end
  if pid == ns.pid then
    -- typed the code again after this removal: it no longer counts
    if (ns.db.codeAt or 0) > t then return end
    G:Kicked(by)
    return
  end
  ns.db.removed = ns.db.removed or {}
  ns.db.gone = ns.db.gone or {}
  local lifted = ns.db.lifted and ns.db.lifted[pid]
  if lifted and lifted >= t then return end
  local cur = ns.db.removed[pid]
  if cur and cur.t >= t then return end
  ns.db.removed[pid] = { t = t, by = by }
  if ns.db.people[pid] then
    ns.db.gone[pid] = ns.db.people[pid]
    ns.db.people[pid] = nil
  end
  refresh(pid)
end

local function applyLift(pid, t)
  if not pid or pid == "" then return end
  ns.db.lifted = ns.db.lifted or {}
  if (ns.db.lifted[pid] or 0) >= t then return end
  local cur = ns.db.removed and ns.db.removed[pid]
  if cur and cur.t > t then return end
  ns.db.lifted[pid] = t
  if cur then ns.db.removed[pid] = nil end
  if ns.db.gone and ns.db.gone[pid] then
    ns.db.people[pid] = ns.db.people[pid] or ns.db.gone[pid]
    ns.db.gone[pid] = nil
  end
  refresh(pid)
end
G.ApplyRemove, G.ApplyLift = applyRemove, applyLift

-- the characters we last heard this player on (to tell them directly)
local function charsOf(pid)
  local out, t = {}, ns.Now()
  for char, r in pairs(ns.db.roster or {}) do
    if r.pid == pid and r.heard and (t - r.heard) < 900 then out[#out + 1] = char end
  end
  return out
end

function G:Remove(pid)
  if not self:IsAdmin() then ns.Print("Only the gang admin can remove players.") return false end
  if not pid or pid == ns.pid then return false end
  local p = ns:GetPerson(pid)
  local t = ns.Now()
  local tell = charsOf(pid)
  applyRemove(pid, ns.pid, t)
  local msg = Comm:Build("GX", pid, ns.pid, 0)
  Comm:Broadcast(msg, 2)
  for _, char in ipairs(tell) do Comm:SendTo(char, msg, 2) end
  ns.Print("Removed " .. (p and (ns:PersonAlias(p) or ns:PersonName(p)) or "the player") .. " from the gang. They can come back by typing the gang code again.")
  return true
end

-- a removed player's messages are dropped (except coming back); they're told, at most every 10 minutes
G.toldAt = {}
function G:Drop(pid, msgType, sender)
  if not self:IsRemoved(pid) or msgType == "GJ" then return false end
  local r = ns.db.removed[pid]
  if (G.toldAt[pid] or 0) + 600 < ns.Now() then
    G.toldAt[pid] = ns.Now()
    Comm:SendTo(sender, Comm:Build("GX", pid, r.by or "", math.max(0, ns.Now() - r.t)), 3)
  end
  return true
end

Comm:Handle("GX", function(f)
  local pid, by, ago = f[1], f[2], num(f[3]) or 0
  -- only the admin removes; your own removal also counts when you don't know the admin yet
  if not by or by == "" then return end
  if by ~= admin() and not (pid == ns.pid and admin() == nil) then return end
  applyRemove(pid, by, ns.Now() - ago)
end)

Comm:Handle("GJ", function(f)
  applyLift(f[1], ns.Now() - (num(f[2]) or 0))
end)

-- a friend coming online gets the removals and comebacks
function G:SendAll(target)
  for pid, r in pairs(ns.db.removed or {}) do
    Comm:SendTo(target, Comm:Build("GX", pid, r.by or "", math.max(0, ns.Now() - r.t)), 3)
  end
  for pid, t in pairs(ns.db.lifted or {}) do
    if ns.Now() - t < 60 * 86400 then Comm:SendTo(target, Comm:Build("GJ", pid, math.max(0, ns.Now() - t)), 3) end
  end
end

-- typing the code again after a removal: tell the gang you're back
ns:Listen("CODE_CHANGED", function()
  if not ns.db.wasRemoved or not ns.db.code then return end
  ns.db.wasRemoved = nil
  C_Timer.After(5, function()
    Comm:Broadcast(Comm:Build("GJ", ns.pid, 0), 2)
    -- the hello before this was dropped while still removed: say hi again
    C_Timer.After(2, function() if ns.Data and ns.Data.Hello then ns.Data:Hello() end end)
  end)
end)
