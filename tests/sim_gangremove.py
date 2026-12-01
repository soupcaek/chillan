# 1.4.82: the gang admin removes a player; they have to type the code again; nodes gathered
exec(open("sim.py").read().split("A = client(")[0])
A = client("Grimtusk", "WARRIOR", "Orc", 60, "Barrens")
B = client("Kenny Bolt", "ROGUE", "Undead", 60, "Barrens")
S = client("Simon", "MAGE", "Undead", 60, "Barrens")
cl = [A, B, S]
full = {id(A): "Grimtusk-ClassicBetaPvP", id(B): "Kenny Bolt-ClassicBetaPvP", id(S): "Simon-ClassicBetaPvP"}
online = {id(A): True, id(B): True, id(S): True}
def route():
    outs = [(c, list(c[1].OUTBOX.values())) for c in cl]
    for c in cl: c[1].OUTBOX = c[0].table_from([])
    for src, out in outs:
        if not online[id(src)]: continue
        for m in out:
            for dst in cl:
                if dst is src or not online[id(dst)]: continue
                if m[3] == "WHISPER" and m[4] != full[id(dst)]: continue
                dst[1].FIRE("CHAT_MSG_ADDON", m[1], m[2], m[3], full[id(src)], m[4])
def run(sec):
    for i in range(int(sec / 2)):
        for c in cl: c[1].ADVANCE(2)
        route()
for c in cl: c[2].SetCode(c[2], "CHILL-TEST")
run(20)
def errors(c, label):
    errs = list(c[1].ERRORS.values())
    if errs: print("ERRORS", label, errs)
fails = []
def check(label, ok):
    print(("ok  " if ok else "FAIL") + " " + label)
    if not ok: fails.append(label)
pidA, pidB, pidS = A[2].pid, B[2].pid, S[2].pid
check("everyone knows Simon", A[2].db.people[pidS] is not None and B[2].db.people[pidS] is not None)
A[2].Ideas.ClaimAdmin(A[2].Ideas); run(6)
check("B knows A is admin", B[2].Ideas.Admin(B[2].Ideas) == pidA)
# Kenny (not admin) can't remove
B[2].Gang.Remove(B[2].Gang, pidS); run(6)
check("not admin: nothing happens", A[2].db.people[pidS] is not None and S[2].db.code == "CHILL-TEST")
# Simon offline, the admin removes him
online[id(S)] = False
A[2].Gang.Remove(A[2].Gang, pidS); run(6)
check("A: Simon gone from the list", A[2].db.people[pidS] is None)
check("B: Simon gone from the list", B[2].db.people[pidS] is None)
check("old lines still find him", A[2].GetPerson(A[2], pidS) is not None)
# Simon logs on with the old code: his messages are dropped, he's told and loses the code
online[id(S)] = True
S[2].Data.Hello(S[2].Data); run(30)
check("Simon told: code forgotten (" + str(S[2].db.code) + ")", S[2].db.code is None)
check("B still without Simon", B[2].db.people[pidS] is None)
# he types the code again: back for everyone
S[2].SetCode(S[2], "CHILL-TEST"); run(20)
check("A: Simon back", A[2].db.people[pidS] is not None)
check("B: Simon back", B[2].db.people[pidS] is not None)
check("removal lifted", not A[2].Gang.IsRemoved(A[2].Gang, pidS))
# nodes gathered: two Mining casts count as two nodes
L = A[0]
L.execute("""
local P = ADDON_NS.Pulse
P.Mode = function() return "world" end
P.IsGatherSpell = function() return true end
GetNumLootItems = function() return 1 end
SRC = "GameObject-0-1-2-3-4-1001"
GetLootSourceInfo = function() return SRC, 1 end
function MINE(src) SRC = src FIRE("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 2575) FIRE("LOOT_OPENED") end
-- one vein looted three times, then another vein
MINE("GameObject-0-1-2-3-4-1001") MINE("GameObject-0-1-2-3-4-1001") MINE("GameObject-0-1-2-3-4-1001")
MINE("GameObject-0-1-2-3-4-2002")
""")
check("vein looted 3 times + another = 2 nodes (" + str(L.eval("ADDON_NS.Pulse.sess.gather.nodes")) + ")", L.eval("ADDON_NS.Pulse.sess.gather.nodes") == 2)
# without a source id: loots close in time and place are one node
A[1].ADVANCE(30)
L.execute("""GetLootSourceInfo = function() return nil end
ADDON_NS.Pulse.sess.gather = nil
FIRE("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 2575) FIRE("LOOT_OPENED")
FIRE("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 2575) FIRE("LOOT_OPENED")""")
check("no source: 2 loots in a row = 1 node", L.eval("ADDON_NS.Pulse.sess.gather and ADDON_NS.Pulse.sess.gather.nodes") == 1)
# the same non-node id on every loot (what the game seems to send): three veins half a minute apart = 3
L.execute("""GetLootSourceInfo = function() return "Item-0-0-0-123", 1 end
ADDON_NS.Pulse.sess.gather = nil""")
for _ in range(3):
    A[1].ADVANCE(30)
    L.execute('FIRE("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 2575) FIRE("LOOT_OPENED")')
check("same odd id, 3 veins = 3 nodes (" + str(L.eval("ADDON_NS.Pulse.sess.gather.nodes")) + ")", L.eval("ADDON_NS.Pulse.sess.gather.nodes") == 3)
# loot window first, then the cast
A[1].ADVANCE(30)
L.execute('ADDON_NS.Pulse.sess.gather = nil GetLootSourceInfo = function() return "GameObject-0-1-2-3-4-7777", 1 end FIRE("LOOT_OPENED") FIRE("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 2575)')
check("loot before the cast still counts", L.eval("ADDON_NS.Pulse.sess.gather and ADDON_NS.Pulse.sess.gather.nodes") == 1)
# (1.4.84) fast loot: no loot window at all, only the loot line -> each vein still counts
L.execute('ADDON_NS.Pulse.sess.gather = nil')
for _ in range(3):
    A[1].ADVANCE(30)
    L.execute('FIRE("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 2575) ADDON_NS.Pulse.NodeFromLootLine()')
check("fast loot, 3 veins = 3 nodes (" + str(L.eval("ADDON_NS.Pulse.sess.gather and ADDON_NS.Pulse.sess.gather.nodes")) + ")", L.eval("ADDON_NS.Pulse.sess.gather and ADDON_NS.Pulse.sess.gather.nodes") == 3)
# LOOT_READY counts too, and only once per loot (LOOT_OPENED after it adds nothing)
A[1].ADVANCE(30)
L.execute('ADDON_NS.Pulse.sess.gather = nil GetLootSourceInfo = function() return "GameObject-0-1-2-3-4-8888", 1 end FIRE("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 2575) FIRE("LOOT_READY") FIRE("LOOT_OPENED") ADDON_NS.Pulse.NodeFromLootLine()')
check("LOOT_READY + LOOT_OPENED + line = 1 node", L.eval("ADDON_NS.Pulse.sess.gather.nodes") == 1)
# a cast that never looted is forgotten: a mob looted later is not a node
A[1].ADVANCE(30)
L.execute('ADDON_NS.Pulse.sess.gather = nil FIRE("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 2575)')
A[1].ADVANCE(14)
L.execute('GetLootSourceInfo = function() return "Creature-0-1-2-3-4-99", 1 end FIRE("LOOT_READY") ADDON_NS.Pulse.NodeFromLootLine()')
check("stale cast + mob loot = 0 nodes", L.eval("ADDON_NS.Pulse.sess.gather == nil or (ADDON_NS.Pulse.sess.gather.nodes or 0) == 0"))
for c, l in ((A, "A"), (B, "B"), (S, "S")): errors(c, l)
print("FAILS:", fails) if fails else print("OK gang remove")
assert not fails
