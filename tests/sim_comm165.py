# 1.6.5: message flow – chat on its own prefix, whispers unthrottled outside instances, the game's
# 10 + 1/s per prefix inside, one PARTY message for gang members in your group, chat kept through
# throttling, Battle.net through a lockdown, catching up after a boss fight
exec(open("sim_v09.py").read().split("# reaksjon-linje")[0])
L, G, ns = A
fails = []
def check(label, ok):
    print(("ok  " if ok else "FAIL") + " " + label)
    if not ok: fails.append(label)
L.execute('IsShiftKeyDown = IsShiftKeyDown or function() return false end')
run(4)
L.execute('''
C = ADDON_NS.Comm
-- six friends online: three on 1.6.5 (fast), three older
local now = ADDON_NS.Now()
for i = 1, 6 do
  local pid = "f" .. i
  local p = ADDON_NS:GetPerson(pid, true)
  p.version = (i <= 3) and "1.6.5" or "1.6.4"
  p.main = "Friend" .. i .. "-Realm"
  ADDON_NS.db.roster["Friend" .. i .. "-Realm"] = { pid = pid, heard = now, whisper = now }
end
for p = 1, 3 do for i = #C._queue[p], 1, -1 do table.remove(C._queue[p], i) end end
function DRAIN(n, step) for k = 1, n do GT = GT + (step or 0.1) C._pickAndSend() end end
function COUNT(pred) local n = 0 for _, o in ipairs(OUTBOX) do if pred(o) then n = n + 1 end end return n end
''')
# 1) chat outside an instance: all six whispers go at once, fast prefix only to 1.6.5+
L.execute('OUTBOX = {} IN_INSTANCE = false C:Broadcast(C:Build("CH", "id1", ADDON_NS.pid, "Me", 0, "hei"), 1) DRAIN(8)')
fast = L.eval('COUNT(function(o) return o[1] == "ChillanC" and o[3] == "WHISPER" end)')
slow = L.eval('COUNT(function(o) return o[1] == "Chillan" and o[3] == "WHISPER" and o[2]:find("~CH~") end)')
check("chat to every friend within a second outside (fast %s, old %s)" % (fast, slow), fast == 3 and slow >= 3)
# 2) status traffic can't hold chat up: 30 status messages queued, then a chat line
L.execute('OUTBOX = {} for i = 1, 30 do C._enqueue({ msg = C:Build("XX", i), chatType = "WHISPER", target = "Friend1-Realm" }, 2) end C:Broadcast(C:Build("CH", "id2", ADDON_NS.pid, "Me", 0, "yo"), 1) DRAIN(8)')
check("chat goes first even behind 30 status messages", L.eval('COUNT(function(o) return o[2]:find("~CH~") end)') >= 6)
# 3) inside an instance: the game's 10 + 1/s per prefix; status uses the normal prefix, chat its own
L.execute('for p = 1, 3 do for i = #C._queue[p], 1, -1 do table.remove(C._queue[p], i) end end for k in pairs(C._buckets) do C._buckets[k] = nil end')
L.execute('OUTBOX = {} IN_INSTANCE = true for i = 1, 30 do C._enqueue({ msg = C:Build("XX", i), chatType = "WHISPER", target = "Friend" .. (i % 6 + 1) .. "-Realm" }, 2) end DRAIN(40)')
check("inside: the normal prefix stops at its 10 (+ refill) (%s)" % L.eval('#OUTBOX'), 10 <= L.eval('#OUTBOX') <= 15)
L.execute('OUTBOX = {} C:Broadcast(C:Build("CH", "id3", ADDON_NS.pid, "Me", 0, "inside"), 1) DRAIN(10)')
check("inside: chat still goes on its own allowance (%s fast)" % L.eval('COUNT(function(o) return o[1] == "ChillanC" end)'), L.eval('COUNT(function(o) return o[1] == "ChillanC" end)') == 3)
L.execute('IN_INSTANCE = false')
# 4) the group: friends 1-3 in your party get one PARTY message
L.execute('''
for p = 1, 3 do for i = #C._queue[p], 1, -1 do table.remove(C._queue[p], i) end end
IsInGroup = function() return true end IsInRaid = function() return false end GetNumGroupMembers = function() return 4 end
local names = { party1 = "Friend1", party2 = "Friend2", party3 = "Friend3" }
local un = UnitName UnitName = function(u) if names[u] then return names[u] end return un(u) end
OUTBOX = {} C:Broadcast(C:Build("CH", "id4", ADDON_NS.pid, "Me", 0, "group"), 1) DRAIN(8)
''')
party = L.eval('COUNT(function(o) return o[3] == "PARTY" end)')
wh = L.eval('COUNT(function(o) return o[3] == "WHISPER" and o[4]:find("^Friend") end)')
pre = L.eval('(function() for _, o in ipairs(OUTBOX) do if o[3] == "PARTY" then return o[1] end end end)()')
check("group: one PARTY message for the three in it, whispers for the other three (%s party, %s whisper)" % (party, wh), party == 1 and wh == 3)
check("the party message on the fast prefix (all three are 1.6.5)", pre == "ChillanC")
# a group message coming in counts as direct, not as the gang channel
L.execute('local r = ADDON_NS.db.roster["Friend2-Realm"] r.chan = nil FIRE("CHAT_MSG_ADDON", "ChillanC", C:Build("CH", "id5", "f2", "Friend2-Realm", 0, "from party"), "PARTY", "Friend2-Realm")')
check("a party message is read (chat added)", L.eval('(function() for _, c in ipairs(ADDON_NS.db.chat) do if c.id == "id5" then return true end end end)()') is True)
check("and doesn't count as the gang channel", L.eval('ADDON_NS.db.roster["Friend2-Realm"].chan') is None and L.eval('ADDON_NS.db.roster["Friend2-Realm"].party') is not None)
L.execute('IsInGroup = function() return false end')
# 5) chat isn't thrown away when throttled: it keeps trying
L.execute('''
for p = 1, 3 do for i = #C._queue[p], 1, -1 do table.remove(C._queue[p], i) end end
local send = C_ChatInfo.SendAddonMessage
THROTTLE = 8
C_ChatInfo.SendAddonMessage = function(...) if THROTTLE > 0 then THROTTLE = THROTTLE - 1 return 3 end return send(...) end
C_ChatInfo.SendAddonMessageLogged = C_ChatInfo.SendAddonMessage
OUTBOX = {} C._enqueue({ msg = C:Build("CH", "id6", ADDON_NS.pid, "Me", 0, "persist"), chatType = "WHISPER", target = "Friend4-Realm" }, 1)
DRAIN(400)
C_ChatInfo.SendAddonMessage = send C_ChatInfo.SendAddonMessageLogged = send
''')
check("chat throttled 8 times still gets through", L.eval('COUNT(function(o) return o[2]:find("id6") end)') == 1)
# 6) a boss fight: whispers wait, Battle.net tries; afterwards a catch-up is asked when something came in unreadable
L.execute('''
for p = 1, 3 do for i = #C._queue[p], 1, -1 do table.remove(C._queue[p], i) end end
ADDON_NS.db.roster["bn:77"] = { pid = "f1", heard = ADDON_NS.Now(), bn = true }
ADDON_NS:GetPerson("f1").heard = ADDON_NS.Now()
LOCK = true C_ChatInfo.InChatMessagingLockdown = function() return LOCK end
OUTBOX = {}
C._enqueue({ msg = C:Build("CH", "id7", ADDON_NS.pid, "Me", 0, "fight"), chatType = "WHISPER", target = "Friend5-Realm" }, 1)
C._enqueue({ msg = C:Build("CH", "id7", ADDON_NS.pid, "Me", 0, "fight"), chatType = "WHISPER", target = "bn:77" }, 1)
DRAIN(10)
''')
check("in a boss fight: the whisper waits, Battle.net goes", L.eval('COUNT(function(o) return o[3] == "WHISPER" end)') == 0 and L.eval('COUNT(function(o) return o[3] == "BN" end)') == 1)
L.execute('FIRE("CHAT_MSG_ADDON", SECRET_VALUE or setmetatable({}, { __secret = true }), "x", "WHISPER", "Friend3-Realm")')
print("  secret counted:", L.eval('C.stats.secret'))
L.execute('ADDON_NS.isSecret = ADDON_NS.isSecret') 
L.execute('C.lastMissed = ADDON_NS.Now() C.missedAt = ADDON_NS.Now()')
L.execute('LOCK = false for k = 1, 5 do GT = GT + 0.1 C._pickAndSend() end')
check("after the fight: the whisper goes", L.eval('COUNT(function(o) return o[3] == "WHISPER" and o[2]:find("id7") end)') == 1)
L.execute('CQSENT = 0 local st = C.SendTo C.SendTo = function(self, to, msg, ...) if msg:find("~CQ~") then CQSENT = CQSENT + 1 end return st(self, to, msg, ...) end')
run(4)
check("and a catch-up is asked (%s)" % L.eval('C.stats.catchUps'), (L.eval('C.stats.catchUps') or 0) >= 1 and L.eval('CQSENT') >= 1)
# 7) the catch-up answer: chat and feed since then
L.execute('OUTBOX = {} table.insert(ADDON_NS.db.chat, { id = "old", pid = "f1", char = "x", t = ADDON_NS.Now() - 5000, text = "old" }) table.insert(ADDON_NS.db.chat, { id = "new", pid = "f1", char = "x", t = ADDON_NS.Now() - 20, text = "new" })')
L.execute('C.handlers["CQ"]({ "f2", "60" }, "Friend2-Realm") DRAIN(20)')
check("a catch-up sends what's newer, not the old", L.eval('COUNT(function(o) return o[2]:find("~new~") end)') == 1 and L.eval('COUNT(function(o) return o[2]:find("~old~") end)') == 0)
print("FAILS:", fails) if fails else print("OK comm165")
assert not fails
