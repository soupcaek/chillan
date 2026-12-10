-- Chillan? – boss lists for dungeons and raids (1.4.0): "3 / 8 bosses", the hover list with the
-- bosses you've killed struck through, the boss track in the Now card and the run card.
-- Where the list comes from, best first:
--  1) the list below (classic names + the new Forever dungeons, from the launch client data)
--  2) the game's own encounter journal, for instances the list doesn't have
--  3) bosses the gang has killed in that instance before (learned from boss kills, shared in the feed)
-- "A|B" means the same boss under two names (the client and the guides don't always agree).
-- "?Name" is a boss the guides list but that may be optional: it only counts once it's killed.
local ADDON, ns = ...
local B = {}
ns.Bosses = B

local LIST = {
  -- classic dungeons
  ["ragefire chasm"] = { "Oggleflint", "Taragaman the Hungerer", "Jergosh the Invoker", "Bazzalan" },
  ["wailing caverns"] = { "Lady Anacondra", "Lord Cobrahn", "Kresh", "Lord Pythas", "Skum", "Lord Serpentis", "Verdan the Everliving", "Mutanus the Devourer" },
  ["deadmines"] = { "Rhahk'Zor", "Sneed", "Gilnid", "Mr. Smite", "Captain Greenskin", "Edwin VanCleef", "Cookie" },
  ["shadowfang keep"] = { "Rethilgore", "Razorclaw the Butcher", "Baron Silverlaine", "Commander Springvale", "Odo the Blindwatcher", "Fenrus the Devourer", "Wolf Master Nandos", "Archmage Arugal" },
  ["blackfathom deeps"] = { "Ghamoo-ra", "Lady Sarevess", "Gelihast", "Lorgus Jett", "Baron Aquanis", "Twilight Lord Kelris", "Old Serra'kis", "Aku'mai" },
  ["stockade"] = { "Targorr the Dread", "Kam Deepfury", "Hamhock", "Dextren Ward", "Bazil Thredd" },
  ["gnomeregan"] = { "Grubbis", "Viscous Fallout", "Electrocutioner 6000", "Crowd Pummeler 9-60", "Mekgineer Thermaplugg" },
  ["razorfen kraul"] = { "Roogug", "Aggem Thorncurse", "Death Speaker Jargba", "Overlord Ramtusk", "Agathelos the Raging", "Charlga Razorflank" },
  ["scarlet monastery"] = { wings = {
    { name = "Graveyard", list = { "Interrogator Vishas", "Bloodmage Thalnos" } },
    { name = "Library", list = { "Houndmaster Loksey", "Arcanist Doan" } },
    { name = "Armory", list = { "Herod" } },
    { name = "Cathedral", list = { "High Inquisitor Fairbanks", "Scarlet Commander Mograine", "High Inquisitor Whitemane" } },
  } },
  ["razorfen downs"] = { "Tuten'kash", "Mordresh Fire Eye", "Glutton", "Ragglesnout", "Amnennar the Coldbringer" },
  ["uldaman"] = { "Revelosh", "The Lost Dwarves", "Ironaya", "Obsidian Sentinel", "Ancient Stone Keeper", "Galgann Firehammer", "Grimlok", "Archaedas" },
  ["zul'farrak"] = { "Antu'sul", "Theka the Martyr", "Witch Doctor Zum'rah", "Nekrum Gutchewer", "Shadowpriest Sezz'ziz", "Sergeant Bly", "Hydromancer Velratha", "?Gahz'rilla", "Chief Ukorz Sandscalp" },
  ["maraudon"] = { "Noxxion", "Razorlash", "Lord Vyletongue", "Celebras the Cursed", "Landslide", "Tinkerer Gizlock", "Rotgrip", "Princess Theradras" },
  ["sunken temple"] = { "Atal'alarion", "Dreamscythe", "Weaver", "Avatar of Hakkar", "Jammal'an the Prophet", "Ogom the Wretched", "Morphaz", "Hazzas", "Shade of Eranikus" },
  ["blackrock depths"] = { "High Interrogator Gerstahn", "Lord Roccor", "Houndmaster Grebmar", "Ring of Law", "Pyromancer Loregrain", "Lord Incendius", "Warder Stilgiss", "Fineous Darkvire", "Bael'Gar", "General Angerforge", "Golem Lord Argelmach", "Hurley Blackbreath", "Phalanx", "Ribbly Screwspigot", "Plugger Spazzring", "Ambassador Flamelash", "The Seven", "Magmus", "Emperor Dagran Thaurissan" },
  ["blackrock spire"] = { wings = {
    { name = "Lower", list = { "Highlord Omokk", "Shadow Hunter Vosh'gajin", "War Master Voone", "Mother Smolderweb", "Urok Doomhowl", "Quartermaster Zigris", "Halycon", "Gizrul the Slavener", "Overlord Wyrmthalak" } },
    { name = "Upper", list = { "Pyroguard Emberseer", "Solakar Flamewreath", "Warchief Rend Blackhand", "The Beast", "General Drakkisath" } },
  } },
  ["dire maul"] = { wings = {
    { name = "East", list = { "Zevrim Thornhoof", "Hydrospawn", "Lethtendris", "Alzzin the Wildshaper" } },
    { name = "West", list = { "Tendris Warpwood", "Illyanna Ravenoak", "Magister Kalendris", "Immol'thar", "Prince Tortheldrin" } },
    { name = "North", list = { "Guard Mol'dar", "Stomper Kreeg", "Guard Fengus", "Guard Slip'kik", "Captain Kromcrush", "King Gordok" } },
  } },
  ["stratholme"] = { wings = {
    { name = "Main Gate", list = { "Timmy the Cruel", "Malor the Zealous", "Cannon Master Willey", "Archivist Galford", "Balnazzar" } },
    { name = "Service Gate", list = { "Baroness Anastari", "Nerub'enkan", "Maleki the Pallid", "Magistrate Barthilas", "Ramstein the Gorger", "Baron Rivendare" } },
  } },
  ["scholomance"] = { "Kirtonos the Herald", "Jandice Barov", "Rattlegore", "Marduk Blackpool", "Vectus", "Ras Frostwhisper", "Instructor Malicia", "Doctor Theolen Krastinov", "Lorekeeper Polkelt", "The Ravenian", "Lord Alexei Barov", "Lady Illucia Barov", "Darkmaster Gandling" },
  -- new in WoW Forever
  ["hall of thanes"] = { "Faldrim Anvilmar", "Infurnus|Magmatus", "Plunder", "Durgen Dirgehammer" },
  ["ruins of lordaeron"] = { "Witherfang|Broodling", "The Abandoned", "The Baron", "Rath'mael", "Lordaeron Captain", "Viktor the Vile", "Bjork" },
  ["excavation site"] = { "Saltspine", "Shadetooth", "Highland Horror", "Relic Guardian" },
  ["city of dalaran"] = { "Arcane Anomaly", "Fel Ancient", "Mana Devourer", "Mana Elemental", "Unstable Sentinel", "Shade of the Archmage", "Lyn the Ignored", "Atrexis the Grave Knight", "Mana Wraith" },
  ["blackmaw hold"] = { "Impaan the Imprisoner", "Bonesnout the Unbroken", "Withermaw", "Unbound Spirit", "Elder Shaman Bloodmane",
    "Blackmaw Behemoth", "Varrox Bleakhoof", "?Moontouched Wanderer", "?Gortek the Apprentice", "?Tunnelweb Matriarch" },
  ["krol'dok stronghold"] = { "Slavecrusher Grox", "Twilight Commander Zarmork", "Handler Ashka", "Nar'Gurk", "Bossman Toof", "Overlord Mugg" },
  ["alcaz prison"] = { "Tidemistress Ca'zass", "Overseer Wrex", "The Questioner", "Katerina the Cleaner", "Blazeroar" },
  ["shaper's terrace"] = { "Cinder", "Titanosaur", "Snowtalon", "Tor'Rel and Izha'Rel", "Vitrix", "Direhorn Matriarch", "Thunderhoof", "Venomridge", "Bolt", "Nanaya" },
  ["drowned city"] = { "Zul'Alai", "Var'Taka", "Captain Dreadrise", "Deathless Marrow", "Primeval Elemental", "Min'loth the Serpent" },
  -- raids
  ["molten core"] = { "Lucifron", "Magmadar", "Gehennas", "Garr", "Shazzrah", "Baron Geddon", "Sulfuron Harbinger", "Golemagg the Incinerator", "Majordomo Executus", "Ragnaros" },
  ["onyxia's lair"] = { "Onyxia" },
  ["blackwing lair"] = { "Razorgore the Untamed", "Vaelastrasz the Corrupt", "Broodlord Lashlayer", "Firemaw", "Ebonroc", "Flamegor", "Chromaggus", "Nefarian" },
  ["zul'gurub"] = { "High Priestess Jeklik", "High Priest Venoxis", "High Priestess Mar'li", "Bloodlord Mandokir", "Edge of Madness", "High Priest Thekal", "Gahz'ranka", "High Priestess Arlokk", "Jin'do the Hexxer", "Hakkar" },
  ["ruins of ahn'qiraj"] = { "Kurinnaxx", "General Rajaxx", "Moam", "Buru the Gorger", "Ayamiss the Hunter", "Ossirian the Unscarred" },
  ["ahn'qiraj temple"] = { "The Prophet Skeram", "Silithid Royalty", "Battleguard Sartura", "Fankriss the Unyielding", "Viscidus", "Princess Huhuran", "Twin Emperors", "Ouro", "C'Thun" },
  ["naxxramas"] = { "Anub'Rekhan", "Grand Widow Faerlina", "Maexxna", "Noth the Plaguebringer", "Heigan the Unclean", "Loatheb", "Instructor Razuvious", "Gothik the Harvester", "The Four Horsemen", "Patchwerk", "Grobbulus", "Gluth", "Thaddius", "Sapphiron", "Kel'Thuzad" },
}
B.LIST = LIST

-- instance names as the game may write them → the key above
local ALIAS = {
  ["the deadmines"] = "deadmines", ["the stockade"] = "stockade", ["stormwind stockade"] = "stockade",
  ["the temple of atal'hakkar"] = "sunken temple", ["temple of atal'hakkar"] = "sunken temple",
  ["the hall of thanes"] = "hall of thanes", ["excavation site: wetlands"] = "excavation site",
  ["the drowned city"] = "drowned city", ["krol'dor stronghold"] = "krol'dok stronghold",
  ["alcaz island prison"] = "alcaz prison", ["the shaper's terrace"] = "shaper's terrace", ["shapers terrace"] = "shaper's terrace", ["dalaran"] = "city of dalaran",
  ["lower blackrock spire"] = "blackrock spire", ["upper blackrock spire"] = "blackrock spire",
  ["onyxia’s lair"] = "onyxia's lair", ["ahn'qiraj"] = "ahn'qiraj temple", ["temple of ahn'qiraj"] = "ahn'qiraj temple",
}

-- (1.4.12) the Forever journal data (BossData.lua): exact names, order, encounter IDs and rares for
-- every Forever dungeon and its new raids. It wins over the list above; the list stays for the
-- raids it doesn't have (Molten Core, Blackwing Lair, Zul'Gurub, Ahn'Qiraj, Naxxramas).
local DATA, BY_INST, BY_ENC = {}, {}, {}
local function bareKey(s)
  return (tostring(s or ""):lower():gsub("’", "'"):gsub("^the ", ""):gsub("[^%w]", ""))
end
for _, e in ipairs(ns.BOSS_DATA or {}) do
  local conv
  local function listOf(w)
    local out = {}
    for _, b in ipairs(w.bosses) do
      out[#out + 1] = (b.opt and "?" or "") .. b[1]
      for _, id in ipairs(b.enc or {}) do BY_ENC[id] = b[1] end
    end
    return out
  end
  if #e.wings == 1 then
    conv = listOf(e.wings[1])
  else
    conv = { wings = {} }
    for _, w in ipairs(e.wings) do conv.wings[#conv.wings + 1] = { name = w.name or "?", list = listOf(w) } end
  end
  conv.raid = e.raid
  DATA[bareKey(e.name)] = conv
  if e.inst then BY_INST[e.inst] = conv end
end
-- (1.4.76) what the journal lists but isn't one boss each:
--  · the Ring of Law: six possible arena bosses, one shows up → one entry ("Ring of Law", any of the six)
--  · chests (Secret Safe, Gordok Tribute) are optional; the Chest of the Seven stands for The Seven
local ARENA = { "Anub'shiah", "Eviscerator", "Gorosh the Dervish", "Grizzle", "Hedrum the Creeper", "Ok'thor the Breaker" }
local RING = "Ring of Law|" .. table.concat(ARENA, "|")
local function fixList(list)
  if type(list) ~= "table" then return end
  local out, ringAt = {}, nil
  for _, name in ipairs(list) do
    local bareName = tostring(name):gsub("^%?", "")
    local isArena = false
    for _, a in ipairs(ARENA) do if bareName == a then isArena = true end end
    if isArena then
      if not ringAt then out[#out + 1] = RING ringAt = #out end
    elseif bareName == "Chest of The Seven" or bareName == "Chest of the Seven" then
      out[#out + 1] = "The Seven|" .. bareName
    elseif bareName:find("Safe$") or bareName:find("Tribute$") or bareName:find("^Chest") then
      out[#out + 1] = "?" .. bareName
    else
      out[#out + 1] = name
    end
  end
  for i = #list, 1, -1 do list[i] = nil end
  for i, v in ipairs(out) do list[i] = v end
end
B.FixList = fixList
for _, conv in pairs(DATA) do
  if conv.wings then for _, w in ipairs(conv.wings) do fixList(w.list) end else fixList(conv) end
end
for _, conv in pairs(LIST) do
  if conv.wings then for _, w in ipairs(conv.wings) do fixList(w.list) end else fixList(conv) end
end

-- (1.4.76) dungeons where part runs are normal: the usual runs, picked by what's been killed.
-- A run with a list is a fixed run; full = the whole dungeon (what's left when no fixed run fits).
-- door = only shown as a choice at the door (it has no fixed list: "Emperor run" ends at the Emperor).
local ROUTES = {
  blackrockdepths = {
    { name = "Arena", list = { RING } },
    { name = "Arena · Anger · Golem", list = { RING, "General Angerforge", "Golem Lord Argelmach" } },
    -- (1.4.84) named after the run only when the kills are the Emperor and bosses on the way to him
    { name = "Emperor run", door = true, ends = "Emperor Dagran Thaurissan",
      list = { RING, "General Angerforge", "Golem Lord Argelmach", "Magmus", "?Princess Moira Bronzebeard", "Emperor Dagran Thaurissan" },
      needs = { "Emperor Dagran Thaurissan" } },
    { name = "Full run", full = true, open = "Open run" },
  },
  maraudon = {
    { name = "Purple", list = { "Tinkerer Gizlock", "Lord Vyletongue", "Celebras the Cursed" } },
    { name = "Orange", list = { "Noxxion", "Razorlash", "Celebras the Cursed" } },
    { name = "Inner · Princess", list = { "Landslide", "Rotgrip", "Princess Theradras" } },
    { name = "Full", full = true },
  },
}
B.ROUTES = ROUTES
-- (1.4.76) usual runs inside one side: a UBRS Rend run is Gyth and Rend (Emberseer for the door)
local SIDE_ROUTES = {
  blackrockspire = { Upper = {
    { name = "Rend run", list = { "Pyroguard Emberseer", "Gyth", "Warchief Rend Blackhand" }, needs = { "Gyth", "Warchief Rend Blackhand" } },
  } },
}
B.SIDE_ROUTES = SIDE_ROUTES
function B.RoutesFor(instance)
  local k = bareKey(instance)
  for key, r in pairs(ROUTES) do if k:sub(1, #key) == key then return r end end
end

-- the boss's name as the journal writes it, from the game's encounter ID
function B.EncounterName(id) return BY_ENC[tonumber(id) or -1] end
function B.Entry(instance, instID)
  if instID and BY_INST[instID] then return BY_INST[instID] end
  local k = bareKey(instance)
  if DATA[k] then return DATA[k] end
  -- "Scarlet Monastery - Library" and the like
  for key, conv in pairs(DATA) do if #key > 5 and k:sub(1, #key) == key then return conv end end
  return LIST[B.Key(instance)]
end

local function norm(s)
  s = tostring(s or ""):lower():gsub("’", "'"):gsub("^%s+", ""):gsub("%s+$", "")
  return s
end
function B.Key(instance)
  local k = norm(instance)
  if LIST[k] then return k end
  if ALIAS[k] then return ALIAS[k] end
  -- "Scarlet Monastery - Library", "Dire Maul (East)" and the like
  for key in pairs(LIST) do
    if k:sub(1, #key) == key then return key end
  end
  return k
end
-- (1.4.80) the side you stand in, before the first kill: the game calls LBRS and UBRS (and the SM and
-- Dire Maul wings) one instance, but the subzone under the minimap (or the wing's own map) tells them apart.
-- In a corridor with no subzone of its own the last side seen holds.
local SUBZONE_WING = {
  ["blackrock spire"] = {
    -- (1.4.91) Hordemar City is the first room inside: LBRS from the door, not from the first kill
    ["hordemar city"] = "Lower", ["the burning shrine"] = "Lower",
    ["tazz'alaor"] = "Lower", ["tazz'alor"] = "Lower", ["skitterweb tunnels"] = "Lower", ["the storehouse"] = "Lower",
    ["chamber of battle"] = "Lower", ["halycon's lair"] = "Lower", ["mok'doom"] = "Lower",
    ["blackrock stadium"] = "Upper", ["dragonspire hall"] = "Upper", ["hall of binding"] = "Upper", ["spire throne"] = "Upper",
    ["the furnace"] = "Upper", ["the molten span"] = "Upper", ["the rookery"] = "Upper", ["hall of blackhand"] = "Upper",
    ["the beast's lair"] = "Upper",
  },
  ["stratholme"] = {
    ["king's square"] = "Main Gate", ["market row"] = "Main Gate", ["crusaders' square"] = "Main Gate", ["festival lane"] = "Main Gate",
    ["the scarlet bastion"] = "Main Gate", ["the hall of lights"] = "Main Gate", ["the hoard"] = "Main Gate", ["the crimson throne"] = "Main Gate",
    ["elders' square"] = "Service Entrance", ["the gauntlet"] = "Service Entrance", ["slaughter square"] = "Service Entrance",
    ["the slaughter house"] = "Service Entrance",
  },
  ["scarlet monastery"] = {
    ["chamber of atonement"] = "Graveyard", ["forlorn cloister"] = "Graveyard", ["honor's tomb"] = "Graveyard",
    ["huntsman's cloister"] = "Library", ["gallery of treasures"] = "Library", ["athenaeum"] = "Library",
    ["training grounds"] = "Armory", ["footman's armory"] = "Armory", ["crusader's armory"] = "Armory", ["hall of champions"] = "Armory",
    ["chapel gardens"] = "Cathedral", ["crusader's chapel"] = "Cathedral",
  },
  ["dire maul"] = {
    ["warpwood quarter"] = "East", ["the shrine of eldretharr"] = "East", ["the hidden reach"] = "East", ["the conservatory"] = "East",
    ["capital gardens"] = "West", ["court of the highborne"] = "West", ["prison of immol'thar"] = "West",
    ["gordok commons"] = "North", ["the gordok commons"] = "North", ["halls of destruction"] = "North", ["gordok's seat"] = "North",
    ["the athenaeum"] = "West",
  },
}
local MAP_WING = {
  [302] = "Graveyard", [303] = "Library", [304] = "Armory", [305] = "Cathedral",
  [235] = "North", [236] = "West", [237] = "West", [238] = "West", [239] = "East", [240] = "East",
}
B.lastWing = {}
-- (1.4.91) the side from the trash you see (nameplates, your target) when the room doesn't say: these
-- mobs live on one side only. Shared trash (Scarshield in BRS) isn't listed.
local MOB_WING = {
  ["blackrock spire"] = { { "smolderthorn", "Lower" }, { "spirestone", "Lower" }, { "spire spider", "Lower" }, { "spire scorpid", "Lower" },
    { "blackhand", "Upper" }, { "rage talon", "Upper" }, { "chromatic", "Upper" }, { "bloodaxe", "Upper" }, { "rookery", "Upper" } },
  ["stratholme"] = { { "scarlet", "Main Gate" }, { "crimson", "Main Gate" },
    { "thuzadin", "Service Entrance" }, { "black guard", "Service Entrance" }, { "bile spewer", "Service Entrance" },
    { "venom belcher", "Service Entrance" }, { "crypt crawler", "Service Entrance" }, { "crypt beast", "Service Entrance" } },
  ["dire maul"] = { { "warpwood", "East" }, { "phase lasher", "East" }, { "wildspawn", "East" },
    { "highborne", "West" }, { "arcane aberration", "West" }, { "mana remnant", "West" }, { "eldreth", "West" }, { "petrified", "West" },
    { "gordok", "North" } },
}
-- where you are by default before anything says: LBRS (the door from the mountain leads there)
local DEFAULT_WING = { ["blackrock spire"] = "Lower" }
local function tableFor(t, instance)
  local k = bareKey((B.Split(instance)))
  for key, v in pairs(t) do local bk = bareKey(key) if k:sub(1, #bk) == bk then return v end end
end
function B.DefaultWing(instance, entry)
  local name = tableFor(DEFAULT_WING, instance)
  if not (name and entry and entry.wings) then return nil end
  for i, w in ipairs(entry.wings) do if w.name == name then return i end end
end
function B.WingFromMob(instance, mob)
  local list = tableFor(MOB_WING, instance)
  if not list or type(mob) ~= "string" then return nil end
  mob = norm(mob)
  for _, m in ipairs(list) do if mob:find(m[1], 1, true) then return m[2] end end
end
-- a mob seen: remembered as where you are (a room you stand in still wins)
function B.NoteMob(mob)
  local inst = B.curInstName
  if not inst then return end
  local w = B.WingFromMob(inst, mob)
  if not w then return end
  local id = B.curInstID or bareKey((B.Split(inst)))
  if B.lastWing.id ~= id or B.lastWing.name ~= w then
    B.lastWing = { id = id, name = w, how = "mob" }
    ns:Fire("PULSE")
  end
end
function B.WingHere(instance, entry)
  entry = entry or B.Entry(instance)
  if not (entry and entry.wings) then return nil end
  local k = bareKey((B.Split(instance)))
  local subs
  for key, t in pairs(SUBZONE_WING) do local bk = bareKey(key) if k:sub(1, #bk) == bk then subs = t end end
  local name
  local okM, mapID = pcall(function() return C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player") end)
  if okM and mapID then name = MAP_WING[mapID] end
  if not name then
    local sub = ns.S and ns.S(GetSubZoneText) or (GetSubZoneText and GetSubZoneText())
    if type(sub) == "string" and subs then name = subs[norm(sub)] end
  end
  local id = B.curInstID or k
  if name then B.lastWing = { id = id, name = name } end
  if not name and B.lastWing.id == id then name = B.lastWing.name end
  if not name then return nil end
  for i, w in ipairs(entry.wings) do if w.name == name then return i end end
end

-- (1.4.84) a side picked by hand at the door (where you stand still wins once the subzone says)
function B.PickWing(instance, name)
  local k = bareKey((B.Split(instance)))
  B.lastWing = { id = B.curInstID or k, name = name }
end

local function wingHint(instance)
  local k = norm(instance)
  local entry = B.Entry(instance)
  if not (entry and entry.wings) then return nil end
  for i, w in ipairs(entry.wings) do
    if k:find(w.name:lower(), 1, true) then return i end
  end
  if k:find("lower", 1, true) then return 1 end
  if k:find("upper", 1, true) then return 2 end
end

-- does a killed encounter name match a list entry ("A|B" = either name; small spelling slips ok)
local function bare(s) return (norm(s):gsub("^%?", ""):gsub("^the ", ""):gsub("[^%w]", "")) end
function B.Same(entry, name)
  local n = bare(name)
  if n == "" then return false end
  for alt in tostring(entry):gmatch("[^|]+") do
    local a = bare(alt)
    if a == n or (#a > 4 and #n > 4 and (a:find(n, 1, true) or n:find(a, 1, true))) then return true end
  end
  return false
end
-- (1.4.84) which side or wing a boss belongs to (1 = Lower, 2 = Upper …), nil when the dungeon has none
function B.WingOf(instance, name)
  local entry = B.Entry(instance)
  if not (entry and entry.wings) or type(name) ~= "string" then return nil end
  for i, w in ipairs(entry.wings) do
    for _, b in ipairs(w.list) do if B.Same(b, name) then return i end end
  end
end
local function show(entry) return (tostring(entry):gsub("^%?", ""):match("^[^|]+")) end
local function optional(entry) return tostring(entry):sub(1, 1) == "?" end

-- (1.4.88) a boss the game gives no encounter (Ogom in Sunken Temple, like the rares): its kill is
-- only seen through its nameplate going, its corpse or its loot
local noEnc
function B.NoEncounter(name)
  if not noEnc then
    noEnc = {}
    for _, d in ipairs(ns.BOSS_DATA or {}) do
      for _, w in ipairs(d.wings or {}) do
        for _, b in ipairs(w.bosses or {}) do
          if type(b[1]) == "string" and not (b.enc and #b.enc > 0) then noEnc[b[1]] = true end
        end
      end
    end
  end
  return noEnc[name] and true or false
end
-- (1.4.88) is this boss (or rare) one of this dungeon's?
function B:InDungeon(instance, name)
  local entry = B.Entry(instance)
  if not entry or type(name) ~= "string" then return false end
  local lists = {}
  if entry.wings then for _, w in ipairs(entry.wings) do lists[#lists + 1] = w.list end
  elseif entry.list then lists[1] = entry.list
  elseif entry[1] then lists[1] = entry end
  for _, l in ipairs(lists) do
    for _, b in ipairs(l or {}) do if B.Same(b, name) then return true end end
  end
  return false
end
-- (1.4.86) a rare (an optional boss in the dungeon's list): no encounter, so the kill is seen
-- other ways (its nameplate going, its corpse, its loot)
function B.IsRare(instance, name)
  local entry = B.Entry(instance)
  if not entry or type(name) ~= "string" then return false end
  local lists = {}
  if entry.wings then for _, w in ipairs(entry.wings) do lists[#lists + 1] = w.list end
  elseif entry.list then lists[1] = entry.list
  elseif entry[1] then lists[1] = entry end
  for _, l in ipairs(lists) do
    for _, b in ipairs(l or {}) do
      if optional(b) and B.Same(b, name) then return true end
    end
  end
  return false
end

-- the game's encounter journal, when it has the instance (cached per instance)
local ejCache = {}
local function fromJournal()
  if not (EJ_GetInstanceForMap and EJ_GetEncounterInfoByIndex and C_Map and C_Map.GetBestMapForUnit) then return nil end
  local okM, mapID = pcall(C_Map.GetBestMapForUnit, "player")
  if not okM or type(mapID) ~= "number" or ns.isSecret(mapID) then return nil end
  local okI, inst = pcall(EJ_GetInstanceForMap, mapID)
  if not okI or type(inst) ~= "number" or inst == 0 then return nil end
  if ejCache[inst] ~= nil then return ejCache[inst] or nil end
  local out = {}
  if EJ_SelectInstance then pcall(EJ_SelectInstance, inst) end
  for i = 1, 40 do
    local ok, name = pcall(EJ_GetEncounterInfoByIndex, i, inst)
    if not ok or type(name) ~= "string" or name == "" then break end
    out[#out + 1] = name
  end
  ejCache[inst] = #out > 0 and out or false
  return #out > 0 and out or nil
end

function B:Learned(instance)
  ns.db.bossLearn = ns.db.bossLearn or {}
  local k = B.Key(instance)
  ns.db.bossLearn[k] = ns.db.bossLearn[k] or {}
  return ns.db.bossLearn[k]
end

-- a boss the gang killed (from your own kill or a friend's BOSS line in the feed)
function B:Learn(instance, name)
  if type(instance) ~= "string" or type(name) ~= "string" or name == "" or instance == "" then return end
  local list = self:Learned(instance)
  for _, n in ipairs(list) do if B.Same(n, name) then return end end
  if #list < 40 then list[#list + 1] = name end
end

-- the bosses for this instance: { {name=, killed=bool, secs=}, ... }, plus the wing's name if any.
-- killed = { [name] = secs or true } from the run.
function B:For(instance, killed, here)
  killed = killed or {}
  -- (1.4.78) the instance you're in only decides for that dungeon's own name: another member's
  -- Alcaz Prison line isn't looked up in your LBRS
  local mine = here and B.curInstID and B.curInstName and bareKey((B.Split(instance))) == bareKey(B.curInstName)
  local entry = B.Entry(instance, mine and B.curInstID or nil)
  local base, wingName, doors
  -- the journal only for instances our list doesn't know (its names may be from a later version of the game)
  local ej = here and not entry and fromJournal()
  if ej then
    base = ej
  elseif entry and entry.wings then
    local wi = wingHint(instance)
    -- (1.4.80) where you stand decides in your own run (the feed's names still come from the kills)
    if not wi and mine then wi = B.WingHere(instance, entry) end
    if not wi then
      -- the wing whose bosses you've killed
      for i, w in ipairs(entry.wings) do
        for _, b in ipairs(w.list) do
          for k in pairs(killed) do if B.Same(b, k) then wi = i end end
        end
      end
    end
    -- (1.4.91) in your own run with nothing to go by yet: the side the door leads to (LBRS)
    if not wi and mine then wi = B.DefaultWing(instance, entry) end
    if wi then base, wingName = entry.wings[wi].list, entry.wings[wi].name end
    -- (1.4.76) a usual run inside the side (UBRS Rend run): named in the run's name, or what's been killed
    local srs
    if wingName then
      local k = bareKey(instance)
      for key, t in pairs(SIDE_ROUTES) do if k:sub(1, #key) == key then srs = t[wingName] end end
    end
    if srs then
      local pick
      for _, rt in ipairs(srs) do if tostring(instance):find(rt.name, 1, true) then pick = rt end end
      -- (1.4.84) by the kills only once the run is over (live you see the whole side)
      if not pick and not here then
        for _, rt in ipairs(srs) do
          local fits, point, any = true, false, false
          for kname in pairs(killed) do
            local inSide = false
            for _, b in ipairs(base) do if not optional(b) and B.Same(b, kname) then inSide = true end end
            if inSide then
              any = true
              local hit = false
              for _, b in ipairs(rt.list) do if B.Same(b, kname) then hit = true end end
              if not hit then fits = false end
              point = true
            end
          end
          -- every boss the run needs is down
          for _, nb in ipairs(rt.needs or rt.list) do
            local down = false
            for kname in pairs(killed) do if B.Same(nb, kname) then down = true end end
            if not down then point = false end
          end
          if any and fits and point and (not pick or #rt.list < #pick.list) then pick = rt end
        end
      end
      if pick then base, wingName = pick.list, wingName .. " · " .. pick.name end
    end
  elseif entry then
    base = entry
    -- (1.4.76) BRD and Maraudon: the run that fits what's been killed (checked again at every kill)
    local routes = B.RoutesFor(instance)
    if routes then
      local kills = {}
      for k in pairs(killed) do
        for _, b in ipairs(entry) do if not optional(b) and B.Same(b, k) then kills[#kills + 1] = k break end end
      end
      if #kills == 0 and not (here and B.openPick == instance) then
        base = nil   -- no list at the door: "? / ?" until the first kill
        doors = {}
        for _, rt in ipairs(routes) do
          doors[#doors + 1] = { name = rt.name, list = rt.list or (rt.ends and { rt.ends }) or entry, open = rt.ends and true or nil }
        end
      else
        -- (1.4.84) live: the whole dungeon. The run's name (Arena, Emperor run …) only after the run,
        -- when the kills are that run's bosses and nothing more, and the ones it needs are all down
        local pick
        for _, rt in ipairs(routes) do
          if rt.list and tostring(instance):find(" · " .. rt.name, 1, true) then pick = rt end
        end
        if not pick and not here then
          for _, rt in ipairs(routes) do
            if rt.list then
              local all = true
              for _, k in ipairs(kills) do
                local hit = false
                for _, b in ipairs(rt.list) do if B.Same(b, k) then hit = true end end
                if not hit then all = false end
              end
              for _, nb in ipairs(rt.needs or rt.list) do
                if not optional(nb) then
                  local down = false
                  for _, k in ipairs(kills) do if B.Same(nb, k) then down = true end end
                  if not down then all = false end
                end
              end
              if all and (not pick or #rt.list < #pick.list) then pick = rt end
            end
          end
        end
        if pick then base, wingName = pick.list, pick.name end
      end
    end
  end
  local out, used = {}, {}
  for _, b in ipairs(base or {}) do
    local hit
    for k, v in pairs(killed) do if not used[k] and B.Same(b, k) then hit = k used[k] = v end end
    -- (as = the name it died under: which arena boss the Ring of Law gave you)
    out[#out + 1] = { name = show(b), killed = hit ~= nil, secs = hit and type(killed[hit]) == "number" and killed[hit] or nil, opt = optional(b),
      as = (hit and hit ~= show(b)) and hit or nil, key = b }
  end
  -- bosses the list doesn't know: the gang has killed them here (or you just did)
  local function add(name, v)
    for _, o in ipairs(out) do if B.Same(o.name, name) then return end end
    out[#out + 1] = { name = name, killed = v ~= nil, secs = type(v) == "number" and v or nil }
  end
  for k, v in pairs(killed) do if not used[k] then add(k, v) end end
  if not base or entry == nil then
    for _, n in ipairs(self:Learned(instance)) do add(n, killed[n]) end
  end
  -- known: the list is complete (journal or our table), or we've seen this many before
  local known = base ~= nil
  -- the choices at the door: the sides (no kill yet) or the usual runs
  if not doors and entry and entry.wings and not wingName then
    doors = {}
    for _, w in ipairs(entry.wings) do doors[#doors + 1] = { name = w.name, list = w.list } end
  end
  return out, wingName, known, doors
end

-- (1.4.76) the name a finished run is posted under: "Stratholme · Service Entrance", "Blackrock Depths · Arena".
-- Records, firsts and the best time at the door are per side or per run that way.
function B:RunName(instance, killed)
  if type(instance) ~= "string" then return instance end
  if wingHint(instance) then return instance end
  local _, wing = self:For(instance, killed or {}, false)
  if wing and not instance:find(wing, 1, true) then return instance .. " · " .. wing end
  return instance
end

-- "3 / 8" for the box (or "3 / ?" when we don't know how many there are)
-- (1.4.88) n / total are the main bosses only; rares and optional bosses killed come back as extra
-- (shown as "7 / 12 (+1)")
function B:Count(instance, killed)
  local list, _, known = self:For(instance, killed, true)
  local n, total, extra = 0, 0, 0
  for _, b in ipairs(list) do
    if b.opt then
      if b.killed then extra = extra + 1 end
    else
      total = total + 1
      if b.killed then n = n + 1 end
    end
  end
  return n, (known or total > n) and total or nil, list, extra
end
-- "7 / 12 (+1)"
function B.CountText(n, total, extra)
  return n .. " / " .. (total or "?") .. ((extra or 0) > 0 and (" (+" .. extra .. ")") or "")
end

-- the next boss you haven't killed (by list order)
function B:Next(instance, killed)
  local list = self:For(instance, killed, true)
  for _, b in ipairs(list) do if not b.killed and not b.opt then return b.name end end
end

---------------------------------------------------------------------------
-- (1.4.15) gang records: the fastest kill of each boss and the fastest run of each dungeon, by anyone
-- in the gang. Built from the boss and run lines in the feed (yours and everyone's), kept for good.
---------------------------------------------------------------------------
-- (1.4.76) "Blackrock Spire · Upper" → "Blackrock Spire", "Upper"
function B.Split(name)
  name = tostring(name or "")
  local base, side = name:match("^(.-)%s+·%s+(.+)$")
  return base or name, side
end
-- boss records per dungeon (a boss is the same on every side); run records per side or run
local function recKey(instance) return bareKey((B.Split(instance))) end
local function runKey(instance) return bareKey(instance) end
-- (1.4.76) a whole run of its side or route? Only those can be a run record or "best" at the door.
-- A name without its side (Strat, BRS, BRD …) has no total, so it never counts.
function B:IsComplete(name, bosses)
  bosses = tonumber(bosses)
  if not bosses then return false end
  local _, total = self:Count(name, {})
  return total ~= nil and total > 0 and bosses >= total
end
function B:BossRecord(instance, boss)
  local t = ns.db.bossRec and ns.db.bossRec[recKey(instance)]
  if not t then return nil end
  for name, r in pairs(t) do if B.Same(name, boss) then return r end end
end
function B:RunRecord(instance)
  return ns.db.runRec and ns.db.runRec[runKey(instance)]
end
-- a kill: returns the old record's time if this beat it (nil if not, or if there was none)
function B:NoteKill(instance, boss, secs, pid, t)
  secs = tonumber(secs)
  if not secs or secs < 5 or type(boss) ~= "string" or boss == "" then return nil end
  ns.db.bossRec = ns.db.bossRec or {}
  local k = recKey(instance)
  ns.db.bossRec[k] = ns.db.bossRec[k] or {}
  local cur = self:BossRecord(instance, boss)
  if cur and secs >= cur.s then return nil end
  local name = boss
  if cur then for n, r in pairs(ns.db.bossRec[k]) do if r == cur then name = n end end end
  ns.db.bossRec[k][name] = { s = secs, pid = pid, t = t }
  return cur and cur.s or nil
end
function B:NoteRun(instance, dur, pid, t, bosses)
  dur = tonumber(dur)
  if not dur or dur < 120 then return nil end
  -- (1.4.76) only a whole run of its side or route: 2 bosses in 37m is no record over 7 in 42m
  if not self:IsComplete(instance, bosses) then return nil end
  ns.db.runRec = ns.db.runRec or {}
  local k = runKey(instance)
  local cur = ns.db.runRec[k]
  if cur and dur >= cur.s then return nil end
  ns.db.runRec[k] = { s = dur, pid = pid, t = t }
  return cur and cur.s or nil
end

-- (1.4.76) run records from before sides and whole runs counted: the ones for dungeons with sides or
-- usual runs can't be trusted (a part run could beat a whole one), so they go once
ns:On("PLAYER_LOGIN", function()
  if not ns.db or ns.db.runRec76 then return end
  ns.db.runRec76 = true
  for _, k in ipairs({ "blackrockspire", "stratholme", "diremaul", "scarletmonastery", "blackrockdepths", "maraudon" }) do
    if ns.db.runRec then ns.db.runRec[k] = nil end
  end
end)

-- (1.4.91) walking from room to room, and the trash you see: the dungeon box follows the side you're on
do
  local last
  local function check()
    local inst = B.curInstName
    if not inst then last = nil return end
    local entry = B.Entry(inst)
    if not (entry and entry.wings) then return end
    local wi = B.WingHere(inst, entry)
    if wi ~= last then last = wi ns:Fire("PULSE") end
  end
  for _, ev in ipairs({ "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA" }) do
    ns:On(ev, function() C_Timer.After(0.5, function() pcall(check) end) end)
  end
  local function seen(unit)
    if not B.curInstName then return end
    if UnitIsPlayer and ns.S(UnitIsPlayer, unit) then return end
    local nm = ns.S(UnitName, unit)
    if type(nm) == "string" and not ns.isSecret(nm) then pcall(B.NoteMob, nm) end
  end
  ns:On("NAME_PLATE_UNIT_ADDED", function(unit) seen(unit) end)
  ns:On("PLAYER_TARGET_CHANGED", function() seen("target") end)
end
