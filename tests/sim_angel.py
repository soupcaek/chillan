# 1.5.5: a priest's angel (Spirit of Redemption) is one death; a paladin's Divine Intervention is none
exec(open("sim_v09.py").read().split("# reaksjon-linje")[0])
L, G, ns = A
fails = []
def check(label, ok):
    print(("ok  " if ok else "FAIL") + " " + label)
    if not ok: fails.append(label)
def deads(): return len([it for it in ns.db.feed.values() if it.kind == "DEAD" and it.pid == ns.pid])
run(3)
n0 = deads()
G.FIRE("PLAYER_DEAD"); run(16)           # the angel starts …
G.FIRE("PLAYER_DEAD"); run(6)            # … and ends 15 s later
check("angel: one death post, not two (%d)" % (deads() - n0), deads() - n0 == 1)
run(40)
n1 = deads()
G.FIRE("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 19752); run(1)
G.FIRE("PLAYER_DEAD"); run(6)
check("Divine Intervention: no death post (%d)" % (deads() - n1), deads() - n1 == 0)
run(40)
G.FIRE("PLAYER_DEAD"); run(6)
check("a real death later still posts", deads() - n1 == 1)
errs = list(G.ERRORS.values()) if hasattr(G, "ERRORS") else []
check("no errors " + str(errs[:2]), not errs)
print("FAILS:", fails) if fails else print("OK angel")
assert not fails
