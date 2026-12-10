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
check("the slim bar shows", L.eval(RM + '.frame and ' + RM + '.frame:IsShown()') is True)
check("the window is folded (bar hidden)", not L.eval('ADDON_NS.Overlays.minibar:IsShown()'))
check("no gang feed", not L.eval('ADDON_NS.EventWindow.frame and ADDON_NS.EventWindow.frame:IsShown()'))
r = L.eval('ADDON_NS.Extras:CurrentRun()')
print("  run:", r and r.name, r and r.raid)
txt = L.eval(RM + '.frame.stats:GetText() or ""')
print("  bar:", L.eval(RM + '.frame.name:GetText()'), "|", txt)
check("the bar says bosses and wipes", "wipes" in txt and "/" in txt)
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
# a click: the full window until the next pull
L.execute(RM + '.frame:GetScript("OnClick")(' + RM + '.frame)'); run(1)
check("click: the full window", L.eval('ADDON_NS.Overlays.minibar:IsShown()') and not L.eval(RM + '.frame:IsShown()'))
L.execute('FIRE("PLAYER_REGEN_DISABLED")'); run(1)
check("the pull folds it back", L.eval(RM + '.frame:IsShown()') and not L.eval('ADDON_NS.Overlays.minibar:IsShown()'))
# off: the normal window in a raid
L.execute(RM + ':SetMode("off")'); run(1)
check("off: normal window", L.eval('ADDON_NS.Overlays.minibar:IsShown()') and not L.eval(RM + '.frame:IsShown()'))
L.execute(RM + ':SetMode("auto")')
# leaving the raid: everything back
L.execute('IsInInstance = function() return false, "none" end'); G.FIRE("PLAYER_ENTERING_WORLD", False, True); run(4)
check("out of the raid: the window is back", L.eval('ADDON_NS.Overlays.minibar:IsShown()') and not L.eval(RM + '.frame:IsShown()'))
check("out of the raid: the feed is back", L.eval('ADDON_NS.EventWindow.frame:IsShown()') == (L.eval('ADDON_NS.db.settings.eventFeed') and True or False))
L.execute('ADDON_NS:Fire("TOAST", { kind = "info", title = "x", text = "y" })'); run(2)
check("toasts again outside", L.eval('TOASTED') >= 1)
errs = list(G.ERRORS.values()) if hasattr(G, "ERRORS") else []
check("no errors " + str(errs[:3]), not errs)
print("FAILS:", fails) if fails else print("OK raidmode")
assert not fails
