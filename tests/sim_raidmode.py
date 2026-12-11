# 1.5.9: raid mode – in a raid the window folds to one slim bar, no popups or sounds, and the raid's
# end is one quiet chat line
exec(open("sim_v09.py").read().split("# reaksjon-linje")[0])
L, G, ns = A
fails = []
def check(label, ok):
    print(("ok  " if ok else "FAIL") + " " + label)
    if not ok: fails.append(label)
L.execute('IsShiftKeyDown = IsShiftKeyDown or function() return false end')
L.execute('IsInInstance = function() return true, "raid" end; GetInstanceInfo = function() return "Onyxia\'s Lair", "raid", 9, "", 40, 0, false, 249 end')
G.FIRE("PLAYER_ENTERING_WORLD", False, True); run(4)
RM = 'ADDON_NS.RaidMode'
check("raid mode is on in a raid", L.eval(RM + '.On()') is True)
check("the window stays (bar shown)", L.eval('ADDON_NS.Overlays.minibar:IsShown()'))
check("raid tiles: bosses, time, wipes, deaths", list(L.eval('ADDON_NS.Tiles:List()').values()) == ["bossesx", "runtime", "wipes", "rdeaths"])
check("the gang feed is folded", not L.eval('ADDON_NS.EventWindow.frame and ADDON_NS.EventWindow.frame:IsShown()'))
check("the folded chat line shows", L.eval(RM + '.line and ' + RM + '.line:IsShown()'))
L.execute('ADDON_NS.EventWindow:Add("chat", "Eirik: who has the ony head?", time(), nil, "x")'); run(1)
lt = L.eval(RM + '.line.last:GetText()') or ""; bt = L.eval(RM + '.line.badge:GetText()') or ""
print("  line:", bt, "|", lt)
check("the newest message and how many new", "ony head" in lt and bt == "1 new")
L.execute(RM + '.line:GetScript("OnClick")(' + RM + '.line)'); run(1)
check("click: the chat opens", L.eval('ADDON_NS.EventWindow.frame:IsShown()') and not L.eval(RM + '.line:IsShown()'))
L.execute('FIRE("PLAYER_REGEN_DISABLED")'); run(1)
check("the pull folds it again", L.eval(RM + '.line:IsShown()') and not L.eval('ADDON_NS.EventWindow.frame:IsShown()'))
# the deaths tile: just the number, the list on hover
L.execute('local r = ADDON_NS.Extras:CurrentRun() r.deaths = 11 r.deathsBy = { ["Helse"] = 3, ["Adee"] = 2, ["Kenny"] = 6 }')
v, sub = L.eval('ADDON_NS.Tiles.byKey.rdeaths.get()')
check("deaths tile: 11 deaths (%s %s)" % (v, sub), v == "11" and sub == "deaths")
L.execute('TIPL = {} local o = GameTooltip.AddDoubleLine GameTooltip.AddDoubleLine = function(self, a, b, ...) TIPL[#TIPL+1] = a .. "=" .. b end ADDON_NS.Tiles.byKey.rdeaths.hover(UIParent)')
tl = list(L.eval('TIPL').values())
check("hover: who died most, a list (%s)" % tl, tl[:3] == ["Kenny=6", "Helse=3", "Adee=2"])
# the boss's face: learned from the unit when you target it
L.execute('''
UnitExists = function(u) return u == "target" end
UnitIsPlayer = function() return false end
local oldName = UnitName
UnitName = function(u) if u == "target" then return "Onyxia" end return oldName(u) end
local cf = CreateFrame
CreateFrame = function(kind, ...) local f = cf(kind, ...) if kind == "PlayerModel" then f.SetUnit = function() end f.GetDisplayInfo = function() return 8570 end end return f end
FIRE("PLAYER_TARGET_CHANGED")'''); run(2)
check("Onyxia's look learned from the target (%s)" % L.eval('ADDON_NS.db.bossLookName and ADDON_NS.db.bossLookName.onyxia'), L.eval('ADDON_NS.db.bossLookName and ADDON_NS.db.bossLookName.onyxia') == 8570)
check("and the portrait uses it", L.eval("(select(1, ADDON_NS.BossPortraits.Look(\"Onyxia\")))") == 8570)
L.execute('UnitExists = function() return false end')
# popups stay away
L.execute('TOASTED = 0 local o = ADDON_NS.Overlays.Toast ADDON_NS.Overlays.Toast = function(...) TOASTED = TOASTED + 1 return o(...) end')
L.execute('ns_fire = ADDON_NS.Fire ADDON_NS:Fire("TOAST", { kind = "info", title = "x", text = "y" })'); run(2)
check("no toast in raid mode", L.eval('TOASTED') == 0)
L.execute('SOUNDS = 0 PlaySoundFile = function() SOUNDS = SOUNDS + 1 return true end PlaySound = function() SOUNDS = SOUNDS + 1 end ADDON_NS.db.settings.sounds = true ADDON_NS.Sound("notify")')
check("no sound in raid mode", L.eval('SOUNDS') == 0)
# the end line
L.execute('ADDON_NS:Fire("RUN_CARD", { name = "Molten Core", raid = true, dur = 6730, bosses = 10, total = 10, wipes = 2, deaths = 31 })'); run(3)
msgs = L.eval('table.concat(DEFAULT_CHAT_FRAME._msgs or {}, "\\n")') or ""
check("one quiet line after the raid", "Molten Core done in 1:52:10 · 10/10 · wipes: 2 · deaths: 31" in msgs)
check("no recap prompt for a raid", not L.eval('ADDON_NS.Recap and ADDON_NS.Recap.pill and ADDON_NS.Recap.pill:IsShown()'))
# off: the normal window in a raid
L.execute(RM + ':SetMode("off")'); run(1)
check("off: the feed as usual", L.eval('ADDON_NS.EventWindow.frame:IsShown()') and not L.eval(RM + '.line:IsShown()'))
L.execute(RM + ':SetMode("auto")')
# leaving the raid: everything back
L.execute('IsInInstance = function() return false, "none" end'); G.FIRE("PLAYER_ENTERING_WORLD", False, True); run(4)
check("out of the raid: no folded line", not L.eval(RM + '.line:IsShown()'))
check("out of the raid: the feed is back", L.eval('ADDON_NS.EventWindow.frame:IsShown()') == (L.eval('ADDON_NS.db.settings.eventFeed') and True or False))
L.execute('ADDON_NS:Fire("TOAST", { kind = "info", title = "x", text = "y" })'); run(2)
check("toasts again outside", L.eval('TOASTED') >= 1)
errs = list(G.ERRORS.values()) if hasattr(G, "ERRORS") else []
check("no errors " + str(errs[:3]), not errs)
print("FAILS:", fails) if fails else print("OK raidmode")
assert not fails
