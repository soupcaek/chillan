# 1.4.83: after channels swap, Chillan's addon messages still go to its own channel (never General)
exec(open("sim.py").read().split("A = client(")[0])
A = client("Grimtusk", "WARRIOR", "Orc", 60, "Barrens")
L, G, ns = A
L.execute('ADDON_NS:SetCode("CHILL-TEST")')
for _ in range(5): G.ADVANCE(2)
fails = []
def check(label, ok):
    print(("ok  " if ok else "FAIL") + " " + label)
    if not ok: fails.append(label)
L.execute('''
local C = ADDON_NS.Comm
GANG = C:ChannelName()
-- the gang channel now sits at 5; General took its old number (1)
GetChannelName = function(n) if n == GANG then return 5, GANG end if n == 1 then return 1, "General - Eastern Plaguelands" end return 0 end
C.chanId = 1
C.chanOkAt = time()
SENTTO = {}
C_ChatInfo.SendAddonMessage = function(p, m, t, target) SENTTO[#SENTTO+1] = t .. ":" .. tostring(target) return 0 end
C:Broadcast(C:Build("ZZ", "x"), 1)
''')
for _ in range(5): G.ADVANCE(2)
sent = L.eval('table.concat(SENTTO, ",")')
print("  sent to:", sent)
check("nothing sent to channel 1 (General)", "CHANNEL:1" not in str(sent).split(","))
check("sent to the gang channel (5)", "CHANNEL:5" in str(sent))
check("stored number fixed", L.eval('ADDON_NS.Comm.chanId') == 5)
print("FAILS:", fails) if fails else print("OK chanswap")
assert not fails
