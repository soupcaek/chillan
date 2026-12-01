# 1.4.85: the loot roll bar: one piece per player (gaps between), Needs first, deeper colours (/chill need)
exec(open("sim_v09.py").read().split("# reaksjon-linje")[0])
LA, GA, nsA = A; LB, GB, nsB = B
run(3)
fails = []
def check(label, ok):
    print(("ok  " if ok else "FAIL") + " " + label)
    if not ok: fails.append(label)
LA.execute('ADDON_NS.LootRolls:Test()')
run(6)
LA.execute('ADDON_NS.LootRolls:Refresh()')
segs = LA.eval('''(function()
  local R = ADDON_NS.LootRolls
  for _, b in pairs(R.frame and R.frame.blocks or {}) do
    if b.drop and b.drop.test and b:IsShown() then
      local o = {}
      for _, t in ipairs(b.seg) do if t:IsShown() then o[#o+1] = tostring(t._w) end end
      return #b.drop.players .. "|" .. table.concat(o, ",")
    end
  end
  return "none"
end)()''')
print("  segs", segs)
n, ws = segs.split("|") if "|" in segs else (0, "")
check("one piece per player (" + segs + ")", ws != "" and len(ws.split(",")) == int(n))
errs = list(GA.ERRORS.values()) if hasattr(GA, "ERRORS") else []
check("no errors " + str(errs[:2]), not errs)
print("FAILS:", fails) if fails else print("OK roll bar")
assert not fails
