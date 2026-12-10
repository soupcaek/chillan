-- Chillan? – (1.4.84) boss portraits: the game's own creature portrait for each boss, by its
-- creature ID. The creature → look (display ID) pairs are public game facts; bosses not in the list are
-- looked up once in the game (a hidden model) and remembered. No portrait: initials in a circle.
local addonName, ns = ...
local BP = {}
ns.BossPortraits = BP

-- creature ID → display ID
local LOOK = {
  [639]=2029, [642]=1269, [643]=7125, [644]=14403, [645]=1305, [646]=2026, [647]=7113, [1663]=2149,
  [1666]=825, [1696]=517, [1716]=1621, [1717]=3250, [1720]=2142, [1763]=7124, [1853]=11070,
  [2748]=5988, [3586]=556, [3653]=5126, [3654]=4088, [3669]=4213, [3670]=4214, [3671]=4313,
  [3673]=4215, [3674]=4203, [3864]=1951, [3872]=3224, [3886]=524, [3887]=3222, [3914]=524,
  [3927]=11179, [3974]=2040, [3975]=2041, [3976]=2042, [3977]=2043, [3983]=2044, [4274]=2352,
  [4275]=2353, [4278]=3223, [4279]=522, [4420]=4652, [4421]=4642, [4422]=2450, [4424]=6097,
  [4425]=4735, [4428]=4644, [4542]=2605, [4543]=11396, [4627]=1131, [4829]=2837, [4830]=1816,
  [4831]=4979, [4832]=4939, [4842]=6102, [4854]=11165, [4887]=5027, [5709]=7806, [5710]=6708,
  [5711]=6709, [5712]=6699, [5713]=6698, [5714]=6700, [5715]=6702, [5716]=6701, [5717]=6707,
  [5719]=7975, [5720]=6375, [5721]=7553, [5722]=9584, [5775]=4256, [5912]=1267, [6168]=6110,
  [6228]=6669, [6229]=6774, [6235]=6915, [6243]=1773, [6487]=5266, [6488]=5230, [6489]=5231,
  [6490]=5534, [6906]=5710, [6910]=5945, [7023]=5285, [7079]=5497, [7206]=10798, [7228]=6089,
  [7267]=6439, [7271]=6434, [7272]=6696, [7273]=7271, [7275]=6441, [7291]=6059, [7354]=11382,
  [7355]=7845, [7356]=6124, [7357]=8055, [7358]=7971, [7361]=144378, [7604]=6433, [7795]=6685,
  [7796]=6690, [7797]=6687, [7800]=6980, [8127]=7353, [8443]=8053, [8567]=7864, [8580]=7873,
  [8923]=8270, [8929]=8705, [8983]=8759, [9016]=12162, [9017]=1204, [9018]=8761, [9019]=8807,
  [9024]=8762, [9025]=5781, [9027]=8760, [9028]=7873, [9029]=523, [9030]=11538, [9031]=3004,
  [9032]=8271, [9033]=8756, [9039]=8687, [9041]=9089, [9056]=8704, [9156]=8329, [9196]=11565,
  [9217]=11578, [9218]=11576, [9219]=11574, [9236]=9732, [9237]=9733, [9319]=9212, [9499]=8652,
  [9502]=8177, [9537]=8658, [9543]=8667, [9568]=8711, [9596]=9668, [9718]=11809, [9736]=9738,
  [9816]=2172, [9938]=12162, [10080]=9291, [10081]=9292, [10082]=9293, [10220]=9567, [10263]=5047,
  [10264]=9581, [10268]=9564, [10339]=9806, [10363]=10115, [10376]=9755, [10393]=2606, [10429]=9778,
  [10430]=10193, [10432]=2606, [10433]=10248, [10435]=10433, [10436]=10698, [10437]=9793,
  [10438]=10546, [10439]=12818, [10440]=10729, [10502]=11835, [10503]=11073, [10504]=11072,
  [10505]=11069, [10506]=143673, [10507]=10433, [10508]=7919, [10509]=9686, [10516]=10771,
  [10558]=10482, [10584]=11583, [10596]=9929, [10808]=571, [10809]=7856, [10811]=10544,
  [10813]=10691, [10899]=10222, [10901]=11492, [10997]=10674, [11032]=10458, [11058]=10475,
  [11143]=10669, [11261]=10901, [11467]=11250, [11486]=11256, [11487]=14384, [11488]=11270,
  [11489]=14383, [11490]=11335, [11492]=14416, [11496]=14173, [11501]=11583, [11517]=11611,
  [11518]=11429, [11519]=2007, [11520]=7970, [11622]=12073, [12201]=12292, [12203]=12293,
  [12225]=12350, [12236]=12334, [12237]=9014, [12258]=12389, [12876]=110, [12902]=12822,
  [13280]=5489, [13282]=11172, [13596]=13589, [13601]=7125, [14321]=11561, [14322]=11545,
  [14323]=11561, [14324]=11537, [14325]=11564, [14326]=11561, [14327]=14378, [14354]=7552,
  [14506]=14556, [14516]=14591, [16042]=14308, [16059]=15981, [16080]=15997, [16097]=16000,
  [16101]=16018, [16102]=16003, [16118]=16020, [245999]=129891, [246003]=129894, [246008]=129895,
  [246016]=129900, [246017]=129954, [246020]=130061, [246931]=130220, [247032]=130235,
  [247126]=145787, [247195]=140708, [247198]=130427, [247206]=130432, [247207]=130436,
  [247209]=130440, [247231]=131644, [247234]=130447, [247412]=130499, [250034]=2424, [250483]=144189,
  [250631]=138667, [250657]=144175, [250660]=144188, [253201]=142989, [253218]=143040, [255391]=7914,
  [255702]=6374, [255997]=4973, [256035]=139455, [256097]=144170, [256236]=140092, [257016]=2317,
  [258905]=144475, [258924]=144487, [258964]=141215, [258966]=141217, [258968]=141218,
  [258972]=141219, [259256]=144671, [259281]=141443, [260042]=142144, [260274]=142322,
  [260322]=144209, [260325]=144210, [260326]=144224, [260468]=142457, [260808]=9010, [261306]=142826,
  [261311]=142840, [261319]=142837, [261809]=143832, [261811]=143039, [261812]=144514,
  [261813]=144511, [261974]=143035, [261993]=143129, [262081]=143063, [262127]=144515,
  [262297]=143122, [262716]=17273, [264172]=144022, [264177]=144023, [264773]=14424, [268423]=145448,
  [269104]=12235, [269111]=145808, [269151]=6829, [270885]=142245, [270887]=129945, [272561]=147098,
}

local function bare(s) return (tostring(s or ""):lower():gsub("’", "'"):gsub("^the ", ""):gsub("[^%w]", "")) end
local byName
local function npcFor(name)
  if not byName then
    byName = {}
    for id, nm in pairs(ns.BOSS_NPC or {}) do
      local k = bare(nm)
      if not byName[k] or LOOK[id] then byName[k] = id end
    end
  end
  for alt in tostring(name or ""):gsub("^%?", ""):gmatch("[^|]+") do
    local id = byName[bare(alt)]
    if id then return id end
  end
end
BP.NpcFor = npcFor

function BP.Look(name)
  local id = npcFor(name)
  -- (1.5.9) a boss seen on screen: its look, by name (raid bosses with no creature ID in the list)
  if not id or not LOOK[id] then
    local byN = ns.db and ns.db.bossLookName
    for alt in tostring(name or ""):gsub("^%?", ""):gmatch("[^|]+") do
      local l = byN and byN[bare(alt)]
      if l then return l, id end
    end
  end
  if not id then return nil end
  if LOOK[id] then return LOOK[id], id end
  local learned = ns.db and ns.db.bossLook and ns.db.bossLook[id]
  return learned, id
end

-- the look of a creature the list doesn't have: one at a time, on a hidden model
local queue, queued, cur, model = {}, {}, nil, nil
local runner = CreateFrame("Frame")
runner:Hide()
runner:SetScript("OnUpdate", function(self, el)
  if not cur then
    local id = table.remove(queue, 1)
    if not id then self:Hide() return end
    if not model then
      model = CreateFrame("PlayerModel", nil, UIParent)
      model:SetSize(1, 1)
      model:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", -10, -10)
      model:SetAlpha(0)
    end
    local okP, prev = pcall(model.GetDisplayInfo, model)
    cur = { id = id, t = 0, prev = okP and prev or nil }
    if not pcall(model.SetCreature, model, id) then cur.fail = true end
    return
  end
  cur.t = cur.t + el
  local ok, look = pcall(model.GetDisplayInfo, model)
  if not cur.fail and cur.t >= 0.1 and ok and type(look) == "number" and look > 0 and look ~= cur.prev then
    ns.db.bossLook = ns.db.bossLook or {}
    ns.db.bossLook[cur.id] = look
    cur = nil
    ns:Fire("PULSE")
  elseif cur.fail or cur.t > 3 then
    cur = nil
  end
end)
local function lookUp(id)
  if not id or queued[id] then return end
  queued[id] = true
  queue[#queue + 1] = id
  runner:Show()
end

-- put the boss's face on a texture (round). Returns false when there's none yet (show initials).
function BP.Set(tex, name)
  if not tex then return false end
  local look, id = BP.Look(name)
  if look and SetPortraitTextureFromCreatureDisplayID then
    -- (the texture is cut round with a mask: the game refuses tex coords on it, so none are set)
    local ok = pcall(SetPortraitTextureFromCreatureDisplayID, tex, look)
    if ok then return true end
  end
  if id and not look then lookUp(id) end
  return false
end

-- "Warchief Rend Blackhand" → "RB"
function BP.Initials(name)
  local n = tostring(name or "?"):gsub("^%?", ""):match("^[^|]+") or "?"
  n = n:gsub(",.*$", ""):gsub("^Warchief ", ""):gsub("^General ", ""):gsub("^Lord ", ""):gsub("^Lady ", ""):gsub("^High ", ""):gsub("^The ", "")
  local out = ""
  for w in n:gmatch("[%a']+") do
    out = out .. w:sub(1, 1):upper()
    if #out == 2 then break end
  end
  return out ~= "" and out or "?"
end

-- (1.5.9) a boss you target, mouse over or see the nameplate of: its look straight from the unit
-- (the hidden-model lookup by creature ID doesn't always get one, and raid bosses often have no ID here)
local unitModel
local function bossNames()
  local r = ns.Extras and ns.Extras.CurrentRun and ns.Extras:CurrentRun()
  if not (r and r.name and ns.Bosses and ns.Bosses.For) then return nil end
  local ok, list = pcall(ns.Bosses.For, ns.Bosses, r.name, r.killed, true)
  if not ok or type(list) ~= "table" then return nil end
  local out = {}
  for _, b in ipairs(list) do
    for alt in tostring(b.name or ""):gsub("^%?", ""):gmatch("[^|]+") do out[bare(alt)] = true end
  end
  return out
end
function BP.LearnUnit(unit)
  if not (ns.db and unit and UnitExists(unit)) or UnitIsPlayer(unit) then return end
  local nm = UnitName(unit)
  if type(nm) ~= "string" or (issecretvalue and issecretvalue(nm)) then return end
  local k = bare(nm)
  ns.db.bossLookName = ns.db.bossLookName or {}
  if ns.db.bossLookName[k] then return end
  local names = bossNames()
  if not (names and names[k]) then return end
  if not unitModel then
    unitModel = CreateFrame("PlayerModel", nil, UIParent)
    unitModel:SetSize(1, 1)
    unitModel:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 0, 0)
    unitModel:SetAlpha(0)
  end
  if not pcall(unitModel.SetUnit, unitModel, unit) then return end
  local tries = 0
  local function read()
    tries = tries + 1
    local ok, look = pcall(unitModel.GetDisplayInfo, unitModel)
    if ok and type(look) == "number" and look > 0 then
      ns.db.bossLookName[k] = look
      ns:Fire("PULSE")
      ns:Fire("BOSS_LOOK", nm)
    elseif tries < 10 then
      C_Timer.After(0.2, read)
    end
  end
  C_Timer.After(0.1, read)
end
ns:On("PLAYER_TARGET_CHANGED", function() pcall(BP.LearnUnit, "target") end)
ns:On("UPDATE_MOUSEOVER_UNIT", function() pcall(BP.LearnUnit, "mouseover") end)
ns:On("NAME_PLATE_UNIT_ADDED", function(u) pcall(BP.LearnUnit, u) end)
