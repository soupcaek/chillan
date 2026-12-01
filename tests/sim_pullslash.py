# 1.4.86: /pull on its own (unless another addon has it); the game's ready check starts the gang's
exec(open("sim_v09.py").read().split("# reaksjon-linje")[0])
LA, GA, nsA = A
run(3)
fails = []
def check(label, ok):
    print(("ok  " if ok else "FAIL") + " " + label)
    if not ok: fails.append(label)
LA.execute('FIRE("PLAYER_LOGIN")')
check("/pull is Chillan's", LA.eval('SLASH_CHILLANPULL1') == "/pull" and LA.eval('type(SlashCmdList.CHILLANPULL)') == "function")
LA.execute('ADDON_NS.Extras.readyId = nil ADDON_NS.codeHash = ADDON_NS.codeHash or "x" FIRE("READY_CHECK", UnitName("player"), 30)')
check("my ready check starts the gang's", LA.eval('ADDON_NS.Extras.readyId') is not None)
errs = list(GA.ERRORS.values()) if hasattr(GA, "ERRORS") else []
check("no errors " + str(errs[:2]), not errs)
print("FAILS:", fails) if fails else print("OK pull slash")
assert not fails
