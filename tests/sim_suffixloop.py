# 1.4.84: the name of a suffix item the game hasn't loaded yet: no endless loop (stack overflow)
exec(open("sim_v09.py").read().split("# reaksjon-linje")[0])
LA, GA, nsA = A; LB, GB, nsB = B
run(3)
fails = []
def check(label, ok):
    print(("ok  " if ok else "FAIL") + " " + label)
    if not ok: fails.append(label)
r = LA.eval('''(function()
  C_Item.GetItemInfo = function() return nil end
  C_Item.GetItemNameByID = function() return nil end
  local M = ADDON_NS.Market
  local k = M.Key(15211, 1019)
  ADDON_NS.db.marketNames = ADDON_NS.db.marketNames or {}
  ADDON_NS.db.marketNames[k] = nil
  local ok, err = pcall(M.NameOf, k)
  local ok2, err2 = pcall(M.LinkOf, k)
  return tostring(ok) .. "|" .. tostring(ok2) .. "|" .. tostring(err) .. tostring(err2)
end)()''')
print("  ", r)
check("no stack overflow", r.startswith("true|true"))
r = LA.eval('''(function()
  local M = ADDON_NS.Market
  local k = M.Key(15211, 1019)
  ADDON_NS.db.marketNames[k] = "Militant Shortsword of the Tiger"
  local link = M.LinkOf(k)
  return tostring(link)
end)()''')
check("a known name still makes a link: " + str(r), "Militant Shortsword of the Tiger" in str(r))
print("FAILS:", fails) if fails else print("OK suffix loop")
assert not fails
