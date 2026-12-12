-- Chillan? – funny death lines: who/what killed you, and a line to match (different every time).
-- The dying player picks the line and sends its number with the death, so everyone sees the same one.
local ADDON, ns = ...

local D = {}
ns.Deaths = D

-- {n} = name, {k} = killer, {z} = zone, {c} = class/race of an Alliance player
D.POOLS = {
  PLAYER = {
    "{n} got absolutely fucked by a {c} in {z}. Rude as hell.",
    "{n} got clapped by {k} in {z}. Fucking embarrassing.",
    "{n} met {k} in {z} and it went fucking terribly.",
    "A {c} just deleted {n} in {z}. Who the fuck let that happen?",
    "{n} got farmed like a goddamn herb node by {k}.",
    "{k} turned {n} into a fucking loading screen in {z}.",
    "{n} got farmed like a goddamn copper vein by {k} in {z}.",
    "{n} was sent to the graveyard by {k}. Fuck that guy in particular.",
    "{n} lost a fair fight to {k} in {z}. Just kidding, it was a fucking gank.",
    "{k} got a free honorable kill on {n}. Unacceptable bullshit.",
    "{n} got shit on by a {c} in {z}. Gang, assemble.",
    "{n} tried to 1v1 {k}. Bold. Stupid. Fucking dead.",
    "{n} got humbled by {k} in {z}. Bring friends next time, dumbass.",
    "{k} made {n} eat dirt in {z}. Add him to the shit list.",
    "{k} camped {n}'s ass in {z}. Somebody go hunt that fucker.",
    "{n} got mugged by a {c} in {z}. Fucking Alliance, man.",
    "{n} got one-shot by {k} and didn't even see the bastard coming.",
    "{n} is lying face down in {z} thanks to that prick {k}.",
    "{n} got two-shot by a {c}. Alliance scum, absolute bastard.",
    "{k} turned {n} into an honor point. Fucking rude.",
    "{n} was minding his own damn business in {z}. {k} wasn't.",
    "{n} got ganked by {k} while looting. Classic Alliance bullshit.",
    "{k} put {n} in the dirt in {z}. Shit list, top line.",
    "{n} lost to a {c}. A fucking {c}. Let that sink in.",
    "{k} jumped {n} at half health in {z}. Spineless little shit.",
    "{n} got stealth-fucked by {k} in {z}. Never saw it coming.",
    "{n} got deleted by {k}. The gang owes that bastard a corpse run.",
    "{k} made {n} his personal fucking piñata in {z}. Payback time, boys.",
    "{n} got sent home crying by {k} in {z}. Hell no.",
    "{k} slapped {n} so hard in {z} his goddamn hearthstone went on cooldown.",
    "{n} got clowned by a {c} named {k}. Gang, mount the fuck up.",
    "{k} absolutely dumpstered {n} in {z}. Get that bastard.",
    "{n} fought {k} with honor. {k} fought dirty. Guess who won. Fuck.",
    -- spicy
    "{n} got absolutely fucked by an Alliance {c} in {z}.",
    "{n} just got destroyed by {k}. Fucking embarrassing.",
    "{k} beat the shit out of {n} in {z}.",
    "{k} turned {n} into a corpse run and a shitty mood in {z}.",
    "Holy shit, {k} just deleted {n} in {z}.",
    "{n} got their ass handed to them by a {c} in {z}.",
    "{k} ({c}) made {n} his bitch in {z}. Revenge, anyone?",
    "{n} got popped by {k} in {z}. That Alliance prick is now KOS.",
    "Fuck the Alliance. {k} just killed {n} in {z}.",
    "{n} got shit on by a {c} in {z}. Who's coming?",
    "{n} vs {k}: a short, sad, fucking massacre.",
    "{n} got fucked up beyond recognition by {k} in {z}.",
    "Some {c} named {k} just ruined {n}'s whole damn evening.",
    "{k} bullied {n} to death in {z}. Hunt the fucker. Hunt his alts.",
    "{k} sent {n} to the graveyard in record time. Fucking hell.",
    -- (1.6.4) more
    "{n} got caught slipping in {z} by {k}. Fucking amateur hour.",
    "{k} two-buttoned {n} in {z}. Two fucking buttons.",
    "{n} got ganked by {k} and is now writing a strongly worded letter.",
    "{n} got sat down by a {c} in {z}. Sit, boy.",
    "{k} just made {n} a highlight on some Alliance asshole's stream.",
    "{n} picked a fight with {k} in {z}. Wrong fucking guy.",
    "A {c} called {k} sent {n} back to the spirit healer. Gang, remember that name.",
    "{n} got honor-farmed by {k}. Somebody fucking avenge him.",
    "{k} caught {n} with his pants down in {z}. Disgraceful shit.",
    "{n} died to a {c}. Sylvanas is disappointed. So are we.",
  },
  FALL = {
    "{n} jumped off a cliff in {z}. Gravity: 1, dumbass: 0.",
    "{n} thought he could make that jump. He fucking could not.",
    "{n} discovered fall damage the hard way. Splat, motherfucker.",
    "{n} took the express route down in {z}. Shit happens.",
    "{n} misjudged a ledge in {z} and became a pancake. Holy shit.",
    "{n} fell off a cliff like a fucking idiot.",
    "Who needs a flight master? {n} did. Now he's goddamn paste.",
    "{n} fell off some shit in {z} and died like an idiot. Iconic.",
    "{n} missed the jump. By a lot. Like, a fucking lot.",
    -- (1.6.4) more
    "{n} tried to parkour in {z}. The ground won by knockout.",
    "{n} jumped. {n} died. {n} is a fucking moron.",
    "{n} forgot he isn't a goddamn mage with slow fall.",
    "{n} took a shortcut in {z}. Straight to the fucking graveyard.",
  },
  DROWN = {
    "{n} forgot he needs air. Fucking genius.",
    "{n} drowned in {z}. The breath bar was RIGHT THERE, dumbass.",
    "{n} went fishing for loot and drowned like a goddamn rock.",
    "{n} sank to the bottom of {z}. Swimming is hard, apparently. Shit.",
    "{n} drowned like a fucking amateur.",
    "{n} tried to out-swim their own lungs. Lungs won, the dumbass.",
  },
  FIRE = {
    "{n} stood in the fire. Of course he stood in the fucking fire.",
    "{n} got roasted like a goddamn marshmallow in {z}.",
    "{n} burned to a crisp in {z}. Smells like bad decisions and shit.",
    "{n} stood in fire like a damn raid noob.",
    "{n} cooked themselves to death. Chef's fucking kiss.",
  },
  FATIGUE = {
    "{n} swam into the void and the void said fuck you.",
    "{n} died of fatigue. Where the hell was he even going?",
    "{n} found the edge of the map the hard way. Dumbass.",
  },
  MOB = {
    "{n} got absolutely fucked by {k} in {z}.",
    "{n} got bodied by {k}. A fucking {k}. In {z}.",
    "{k} made {n} its bitch in {z}.",
    "{n} got shit-stomped by {k} in {z}.",
    "{n} got fucking demolished by {k}. Not even close.",
    "{n} got farmed like a goddamn mining node by {k} in {z}.",
    "{k} absolutely dog-walked {n} in {z}. Fucking tragic.",
    "{n} pulled {k} and immediately regretted every fucking choice.",
    "{n} died to {k}. Uninstall, you absolute walnut. Fuck.",
    "{k} beat {n} like a rented goddamn mule in {z}.",
    "{n} got fucking flattened by {k}. Pancake mode.",
    "{n} got merked by {k} in {z}. Holy shit.",
    "{n} got cooked by {k}. Medium rare, extra fucking embarrassing.",
    "{k} handed {n} his own ass in {z}.",
    "{k} served {n} a full-course ass-kicking in {z}.",
    "{n} pulled {k} and two of its friends. Bold. Stupid. Dead as hell.",
    "{n} got their shit rocked by {k} in {z}.",
    "{k} gave {n} a one-way ticket to the spirit healer. No refunds, bitch.",
    "{k} sent {n} to the spirit healer with a goddamn bow on top.",
    "{n} died to {k}. A quest mob. A fucking quest mob.",
    "{k} made {n} regret logging in today. Damn.",
    "{n} got rag-dolled by {k} in {z}. Painful shit to watch.",
    "{k} ended {n}'s whole goddamn career in {z}.",
    "{n} lost a fistfight to {k}. Not even a close one, holy shit.",
    "{k} turned {n} into a lootable corpse in {z}. Respect the grind, bitch.",
    "{n} got smoked by {k} in {z}. Someone get this man some fucking bandages.",
    "{k} folded {n} like a cheap-ass lawn chair in {z}.",
    "{n} died to {k}. The gang has screenshots. You're fucked.",
    "{k} took {n}'s lunch money and his life in {z}. Cold as hell.",
    "{n} got embarrassed as shit by {k}. Ten levels of shame.",
    "{k} gave {n} a free ride to the graveyard. Hell of a service.",
    "{n} got curb-stomped by {k} in {z}. Brutal shit.",
    "{k} mopped the goddamn floor with {n} in {z}.",
    -- spicy
    "{n} got absolutely, catastrophically fucked by {k} in {z}.",
    "{n} got their shit kicked in by {k}.",
    "{k} just beat the hell out of {n} in {z}.",
    "{n} got bodied by a fucking {k}. In {z}.",
    "{n} lost to {k}. A fucking {k}.",
    "Holy shit, {n} got wrecked by {k}.",
    "{k} made {n} its little bitch in {z}.",
    "{n} got smacked the fuck out by {k}.",
    "{n} pulled {k} and immediately regretted every fucking decision.",
    "{k} did {n} dirty in {z}. Really fucking dirty.",
    "{n} died to {k}. Skill issue? Massive fucking skill issue.",
    "{n} got deleted by {k}. Unbelievable shit.",
    "{n} got dunked on by {k}. Spirit healer says hi, dumbass.",
    "{n} got stomped by {k} like a goddamn grape.",
    "{n} vs {k}: one-sided, brutal, fucking hilarious.",
    -- (1.6.4) more
    "{n} got merked by {k} in {z}. A fucking mob. With no brain.",
    "{k} just ended {n}'s whole career in {z}.",
    "{n} got speedrun to the graveyard by {k}.",
    "{n} thought {k} looked easy. {k} did not give a fuck.",
    "{k} sent {n} back to the spirit healer, no questions asked.",
    "{n} got folded like a lawn chair by {k} in {z}.",
    "{n} got washed by {k}. Somebody hand him a tissue.",
    "{k} put {n} in the dirt in {z}. Pathetic shit.",
    "{n} pulled {k}, then pulled his whole fucking family too.",
    "{n} got outplayed by {k}. An NPC. Outplayed.",
    "{k} did {n} dirty in {z}. Absolutely filthy.",
    "{n} died to {k}. The gang will never let this go.",
    "{n} lost to {k} in {z}. Uninstall, maybe?",
    "{k} clapped {n}'s cheeks in {z}. Respectfully.",
    "{n} forgot to press the buttons and {k} punished him for it.",
    "{n} got absolutely cooked by {k}. Medium rare.",
    "{k} turned {n} into a corpse run in {z}. Enjoy the walk.",
    "{n} got erased by {k} in {z}. Ctrl+Z doesn't work, buddy.",
    "{n} vs {k} in {z}: {k} wins, flawless victory.",
    "{n} died to {k}. Even the {k} feels bad about it.",
    "{k} handed {n} a free trip to the graveyard in {z}.",
    "{n} got put to sleep by {k}. Night night, idiot.",
    "{n} trusted his gear against {k}. Big fucking mistake.",
    "{n} got bonked by {k} in {z}. Bonk.",
    "{k} has claimed another victim in {z}: {n}. Dumbass.",
    "{n} died to {k} with full mana. Every single fucking point.",
  },
}

-- mob families, recognised by words in the name, each with its own lines
D.FAMILIES = {
  { key = "RAPTOR", words = { "raptor", "scytheclaw", "stalker" }, lines = {
    "Clever girl. {k} turned {n} into fucking lunch.",
    "{n} learned raptors hunt in packs. Learned it dead, the dumbass.",
    "{k} chewed {n} up and spat out his shitty armor.",
    "{n} got shredded by a fucking raptor in {z}.",
    "{n} got turned into raptor chow in {z}. Damn, that was ugly.",
  } },
  { key = "TURTLE", words = { "turtle", "snapjaw", "tortoise" }, lines = {
    "{n} got outrun by a goddamn turtle. Let that sink in.",
    "{k} slow-walked {n} straight to the graveyard. Shameful shit.",
    "{n} got absolutely fucked by a {k} in {z}.",
    "{n} was beaten by something that moves at 1 mph. Damn.",
  } },
  { key = "MURLOC", words = { "murloc", "mrgl", "tidehunter", "oracle", "fin" }, lines = {
    "MRGLGLGL. {n} got fucked up by fish-people in {z}.",
    "{n} got swarmed by murlocs. Of fucking course he did.",
    "{k} drowned {n} in pure murloc bullshit.",
    "{n} got jumped by a whole fucking murloc party in {z}.",
    "{n} lost to a fish with legs. Absolutely fucked.",
  } },
  { key = "WOLF", words = { "wolf", "worg", "coyote", "jackal", "hyena", "dog" }, lines = {
    "{n} got eaten by a fucking dog in {z}.",
    "{k} played fetch with {n}'s corpse. Good boy. Bad shit.",
    "{n} got mauled by {k}. Who's a good boy? Not that bastard.",
    "{n} got mauled to shit by a {k}.",
  } },
  { key = "SPIDER", words = { "spider", "widow", "recluse", "tarantula", "webwood" }, lines = {
    "{n} got wrapped up like a goddamn burrito by {k}.",
    "{k} turned {n} into spider snacks. Hell nah.",
    "{n} died to {k}. Burn the whole fucking forest.",
    "{n} got fucked by eight legs and a lot of venom.",
  } },
  { key = "GNOLL", words = { "gnoll", "riverpaw", "redridge", "mosshide", "rot hide" }, lines = {
    "{n} got bonked to death by a fucking hyena with a stick.",
    "{k} laughed while it killed {n}. Fucking gnolls, man.",
    "{n} lost to {k}. Even gnolls are farming you now, damn.",
    "A fucking gnoll, {n}. Really?",
  } },
  { key = "KOBOLD", words = { "kobold", "tunneler", "geomancer" }, lines = {
    "You no take candle! {k} took {n}'s life instead. Damn.",
    "{n} got fucked up by a rat with a candle on its head.",
    "{k} mined {n}'s skull in {z}. Shit.",
    "{n} got fucked up by a three-foot rat with a candle.",
  } },
  { key = "DEFIAS", words = { "defias", "bandit", "thug", "pillager", "rogue wizard", "highwayman", "brigand" }, lines = {
    "{n} got jumped by the goddamn Defias Brotherhood.",
    "{k} robbed {n} blind and then killed the bastard.",
    "{n} got shanked by a red bandana in {z}. Embarrassing as hell.",
    "{n} got robbed and fucking murdered by {k}.",
  } },
  { key = "TROLL", words = { "troll", "witchdoctor", "headhunter", "bloodscalp", "skullsplitter", "shadowhunter" }, lines = {
    "{k} hexed {n} straight into the dirt. Damn, mon.",
    "{n} got voodoo-fucked by {k} in {z}.",
    "{n} lost to a troll. A troll that isn't even Horde. Shit.",
    "{n} got fucked by a troll with a spear and a bad attitude.",
  } },
  { key = "UNDEAD", words = { "skeleton", "ghoul", "zombie", "ghost", "banshee", "wraith", "spirit", "lich", "risen", "rotting", "plague", "scourge" }, lines = {
    "{n} got killed by something that's already dead. Fucking hell.",
    "{k} rose from the grave just to ruin {n}'s goddamn day.",
    "{n} joined {k} in the afterlife. Same shit, worse loot.",
    "{n} got fucked by a walking pile of bones.",
  } },
  { key = "ELEMENTAL", words = { "elemental", "fury", "rager", "tempest", "earth", "fire", "water", "air", "storm" }, lines = {
    "{n} got blasted by angry fucking weather in {z}.",
    "{k} ate {n} alive. Nature is a bitch.",
    "{n} got blasted to shit by {k}.",
  } },
  { key = "BOAR", words = { "boar", "pig", "razorback", "bristleback", "quilboar" }, lines = {
    "{n} got gored by a goddamn pig in {z}.",
    "{k} turned {n} into pork. Wait, wrong way around. Fuck.",
    "{n} got fucked by a pig. Let that sink in.",
  } },
  { key = "BEAR", words = { "bear", "grizzly", "ursa", "furbolg" }, lines = {
    "{n} got bear-hugged to death by {k}. Hell of a cuddle.",
    "{k} turned {n} into a goddamn picnic basket.",
    "{n} got fucking demolished by a bear.",
  } },
  { key = "CAT", words = { "lion", "panther", "tiger", "puma", "lynx", "cat", "cougar", "shadowmaw", "prowler" }, lines = {
    "{n} got clawed to shit by {k}. Here, kitty kitty.",
    "{k} pounced on {n} like he was a fucking ball of yarn.",
    "{n} got clawed to fucking pieces by a big cat.",
  } },
  { key = "BIRD", words = { "vulture", "hawk", "eagle", "buzzard", "owl", "harpy", "screecher", "talon" }, lines = {
    "{n} got pecked to death by a goddamn bird. Unreal.",
    "{k} dropped {n} like a fresh load of bird shit.",
    "{n} got shit on and killed by a {k}. In that order.",
  } },
  { key = "CENTAUR", words = { "centaur", "kolkar", "gelkis", "magram" }, lines = {
    "{n} got trampled by half a horse and half an asshole.",
    "{k} ran {n} over in {z}. Hit and run, fucking classic.",
    "{n} got run the fuck over by a {k}.",
  } },
  { key = "OGRE", words = { "ogre", "mauler", "brute", "crushridge", "boulderfist" }, lines = {
    "{k} SMASH. {n} flat. Damn.",
    "{n} got clubbed into the dirt by a big dumb bastard.",
    "{n} got clubbed to shit by an ogre.",
  } },
  { key = "DRAGON", words = { "whelp", "drake", "dragon", "dragonkin", "wyrm" }, lines = {
    "{n} got toasted by a goddamn dragon. Respect, honestly.",
    "{k} breathed on {n}. Nothing left but ashes and shit gear.",
    "{n} got fucking incinerated by {k}.",
  } },
  { key = "CROC", words = { "crocolisk", "croc", "snapper", "alligator", "basilisk" }, lines = {
    "{n} got death-rolled by a fucking crocodile.",
    "{k} made {n} into a handbag. Goddamn.",
    "{n} got death-rolled the fuck out by {k}.",
  } },
  { key = "SCORPID", words = { "scorpid", "scorpion", "stinger" }, lines = {
    "{n} got stung to death by a big angry fucking bug.",
    "{k} poisoned {n} until he quit. Tail-whipped as hell.",
    "{n} got fucked by a stinger in {z}.",
  } },
  { key = "NAGA", words = { "naga", "siren", "myrmidon", "slitherblade" }, lines = {
    "{n} got slithered all over by {k}. Snake bitch.",
    "{k} dragged {n} under. Sea witch shit.",
    "{n} got fucked by a snake lady. Not the fun way.",
  } },
  { key = "DEMON", words = { "imp", "felhunter", "satyr", "voidwalker", "succubus", "felguard", "doomguard", "demon" }, lines = {
    "{n} got sent straight to hell by {k}. Literally.",
    "{k} ripped {n} a new one in {z}. Fel as fuck.",
    "{n} got fucked by a demon. Hell of a way to go.",
  } },
  { key = "HUMAN", words = { "guard", "soldier", "footman", "knight", "scarlet", "crusader", "marshal", "watchman" }, lines = {
    "{n} got bodied by some random-ass human in {z}.",
    "{k} beat {n} like he owed him gold. Damn.",
    "{n} got fucked by some fucking guard. Classic.",
  } },
}

local ENV = { Falling = "FALL", Drowning = "DROWN", Lava = "FIRE", Fire = "FIRE", Fatigue = "FATIGUE", Slime = "FIRE" }

---------------------------------------------------------------------------
-- who killed me? last damage taken, from the combat log
---------------------------------------------------------------------------
local last
local function onCombat()
  if not CombatLogGetCurrentEventInfo then return end
  local ok, _, sub, _, srcGUID, srcName, srcFlags, _, dstGUID, _, _, _, a12 = pcall(CombatLogGetCurrentEventInfo)
  if not ok or ns.isSecret(dstGUID) or ns.isSecret(sub) then return end
  if dstGUID ~= ns.S(UnitGUID, "player") then return end
  if sub == "ENVIRONMENTAL_DAMAGE" then
    local env = ns.isSecret(a12) and nil or a12
    last = { kind = "ENV", env = env, at = GetTime() }
  elseif type(sub) == "string" and (sub:find("_DAMAGE$") or sub == "SWING_DAMAGE") then
    if ns.isSecret(srcName) or ns.isSecret(srcGUID) or not srcName then return end
    last = { kind = "UNIT", name = srcName, guid = srcGUID, flags = srcFlags, at = GetTime() }
  end
end
-- Clients on the Midnight addon rules (12.x engine, incl. WoW Forever) refuse this event in every
-- context and flag the attempt as a blocked action, so only register where the old rules apply.
if not issecretvalue and not C_DamageMeter then
  pcall(function() ns:On("COMBAT_LOG_EVENT_UNFILTERED", onCombat) end)
end

local function isPlayer(l)
  if type(l.guid) == "string" and l.guid:find("^Player%-") then return true end
  local bit = bit or bit32
  if bit and type(l.flags) == "number" and COMBATLOG_OBJECT_TYPE_PLAYER then
    return bit.band(l.flags, COMBATLOG_OBJECT_TYPE_PLAYER) > 0
  end
  return false
end

-- returns { cat = "PLAYER"/"FALL"/.../"MOB"/family key, killer = name, extra = "Night Elf Rogue" } or nil
function D:Killer(given)
  local l = given or last
  -- (1.4.77) what's handed in (the death recap, the target) has no time: only the last combat-log hit can be too old
  if not l or (not given and GetTime() - (l.at or 0) > 8) then
    -- fallback: a hostile target that was attacking me
    local t = ns.S(UnitName, "target")
    if t and ns.S(UnitCanAttack, "player", "target") and ns.S(UnitIsUnit, "targettarget", "player") then
      l = { kind = "UNIT", name = t, guid = ns.S(UnitGUID, "target") }
    else
      return nil
    end
  end
  if l.kind == "ENV" then
    return { cat = ENV[l.env or ""] or "FALL" }
  end
  -- an Alliance hunter's/warlock's pet got the killing blow: that's a player kill
  if type(l.guid) == "string" and l.guid:find("^Pet%-") then
    return { cat = "PLAYER", killer = l.name .. " (pet)", extra = "someone's pet" }
  end
  if isPlayer(l) then
    local extra
    if GetPlayerInfoByGUID and l.guid then
      local ok, cls, _, race = pcall(GetPlayerInfoByGUID, l.guid)
      if ok and cls and not ns.isSecret(cls) then extra = ((race and not ns.isSecret(race)) and (race .. " ") or "") .. cls:lower() end
    end
    return { cat = "PLAYER", killer = l.name:match("^[^%-]+"), extra = extra or "player" }
  end
  local lower = l.name:lower()
  for _, fam in ipairs(self.FAMILIES) do
    for _, w in ipairs(fam.words) do
      if lower:find(w, 1, true) then return { cat = fam.key, killer = l.name } end
    end
  end
  return { cat = "MOB", killer = l.name }
end

function D:Pool(cat)
  if self.POOLS[cat] then return self.POOLS[cat] end
  for _, fam in ipairs(self.FAMILIES) do
    if fam.key == cat then
      -- family lines plus the general mob lines, so there's always variety
      if not fam.all then
        fam.all = {}
        for _, l in ipairs(fam.lines) do fam.all[#fam.all + 1] = l end
        for _, l in ipairs(self.POOLS.MOB) do fam.all[#fam.all + 1] = l end
      end
      return fam.all
    end
  end
  return nil
end

-- pick a line number, avoiding the last 10 used on this account
function D:Pick(cat)
  local pool = self:Pool(cat)
  if not pool then return nil end
  ns.db.deathRecent = ns.db.deathRecent or {}
  local recent = {}
  for _, r in ipairs(ns.db.deathRecent) do recent[r] = true end
  local idx
  for _ = 1, 12 do
    idx = math.random(#pool)
    -- family lines first more often
    if not recent[cat .. ":" .. idx] then break end
  end
  table.insert(ns.db.deathRecent, 1, cat .. ":" .. idx)
  while #ns.db.deathRecent > 10 do table.remove(ns.db.deathRecent) end
  return idx
end

-- the funny line for a DEAD feed item (nil if it has no killer info)
-- item.b = "CAT:idx", item.c = killer, item.d = extra (class/race)
function D:Line(item, nameText, baseHex)
  if type(item.b) ~= "string" then return nil end
  local cat, idx = item.b:match("^(%u+):(%d+)$")
  if not cat then return nil end
  local pool = self:Pool(cat)
  local line = pool and pool[tonumber(idx)]
  if not line then return nil end
  local C = ns.C
  -- after a coloured name, continue in the base colour (|r would reset to white)
  local back = baseHex and ("|cff" .. baseHex) or ""
  local k = "|cff" .. C.red .. (item.c ~= "" and item.c or "something") .. "|r" .. back
  nameText = nameText .. back
  local zone = item.a and item.a ~= "" and item.a or "the middle of nowhere"
  line = line:gsub("{n}", function() return nameText end)
  line = line:gsub("{k}", function() return k end)
  line = line:gsub("{z}", function() return zone end)
  local cx = item.d ~= "" and item.d or "player"
  line = ns.Article(line, cx)
  line = line:gsub("{c}", function() return cx end)
  -- (1.6.4) "3rd death today" and, when the same killer got him before, the score
  local ctx = self:Context(item, nameText)
  if ctx then line = line .. "|cff" .. C.dim .. "  " .. ctx .. "|r" .. back end
  if baseHex then line = "|cff" .. baseHex .. line .. "|r" end
  return line
end

local ORD = { "1st", "2nd", "3rd" }
local function ord(n) return ORD[n] or (n .. "th") end
local ctxCache = setmetatable({}, { __mode = "k" })
-- the deaths this person had today up to this one, and how often this killer got him (in the feed)
function D:Context(item, nameText)
  if not item or not item.pid or not item.t then return nil end
  local c = ctxCache[item]
  if not c then
    local day = date("%Y-%m-%d", item.t)
    local killer = item.c ~= "" and item.c or nil
    local today, byKiller = 0, 0
    for _, x in ipairs(ns.db and ns.db.feed or {}) do
      if x.kind == "DEAD" and x.pid == item.pid and x.t and x.t <= item.t then
        if date("%Y-%m-%d", x.t) == day then today = today + 1 end
        if killer and x.c == killer then byKiller = byKiller + 1 end
      end
    end
    c = { today = today, byKiller = byKiller, killer = killer }
    ctxCache[item] = c
  end
  local bits = {}
  if c.today >= 2 then bits[#bits + 1] = ord(c.today) .. " death today" end
  if c.killer and c.byKiller >= 2 then bits[#bits + 1] = c.killer .. " " .. c.byKiller .. " – 0 " .. tostring(nameText or "") end
  if #bits == 0 then return nil end
  return table.concat(bits, " · ")
end

function D:Kicker(item)
  local cat = type(item.b) == "string" and item.b:match("^(%u+):")
  if cat == "PLAYER" then return "KILLED BY THE ALLIANCE" end
  if cat == "FALL" then return "GRAVITY WINS" end
  if cat == "DROWN" then return "DROWNED" end
  if cat == "FIRE" then return "BURNED" end
  if cat == "FATIGUE" then return "EXHAUSTED" end
  return "DEAD!"
end

---------------------------------------------------------------------------
-- No combat log on WoW Forever, so: the game's own death recap, breath/fatigue
-- timers, a fall tracker and your target. D:Resolve picks the best of them.
---------------------------------------------------------------------------
local function sec(v) return ns.isSecret(v) end
local function show(v)
  if sec(v) then return "|cffF2777A<SECRET>|r" end
  if v == nil then return "nil" end
  return tostring(v)
end

-- breath / fatigue timers ("BREATH", "EXHAUSTION")
local mirror = {}
ns:On("MIRROR_TIMER_START", function(name)
  if type(name) == "string" and not sec(name) then mirror[name] = { on = true, at = GetTime() } end
end)
ns:On("MIRROR_TIMER_STOP", function(name)
  -- dying stops every timer, so only a timer that was actually running counts
  if type(name) == "string" and not sec(name) and mirror[name] and mirror[name].on then
    mirror[name] = { on = false, at = GetTime() }
  end
end)
local function mirrorHit(name)
  local m = mirror[name]
  if not m then return false end
  return m.on or (GetTime() - m.at < 1.5)
end

-- falling: when the last fall started/ended
local fall = { on = false }
C_Timer.NewTicker(0.2, function()
  local f = ns.S(IsFalling)
  if f and not fall.on then fall.on, fall.start = true, GetTime()
  elseif not f and fall.on then fall.on, fall.stop = false, GetTime() end
end)
local function fellToDeath()
  local now = GetTime()
  if fall.on then return now - (fall.start or now) > 1.2 end
  return fall.stop and fall.start and (now - fall.stop < 1.0) and (fall.stop - fall.start > 1.2) or false
end

-- your target, as a killer candidate
local function targetInfo()
  local name = ns.S(UnitName, "target")
  local info = {
    exists = ns.S(UnitExists, "target"),
    rawSecret = UnitName and sec((UnitName("target"))) or false,
    name = name,
    hostile = ns.S(UnitCanAttack, "player", "target"),
    onMe = ns.S(UnitIsUnit, "targettarget", "player"),
    guid = ns.S(UnitGUID, "target"),
    isPlayer = ns.S(UnitIsPlayer, "target"),
  }
  if name and info.hostile then info.l = { kind = "UNIT", name = name, guid = info.guid, at = GetTime() } end
  return info
end

-- the game's death recap; returns the killing-blow event (or nil) and a log of what came back
local function readRecap(log)
  if not (C_DeathRecap and C_DeathRecap.GetRecapEvents) then log[#log + 1] = "C_DeathRecap: not available" return end
  local okH, has = pcall(C_DeathRecap.HasRecapEvents)
  log[#log + 1] = "HasRecapEvents: " .. (okH and show(has) or ("error: " .. tostring(has)))
  local ok, events = pcall(C_DeathRecap.GetRecapEvents)
  if not ok then log[#log + 1] = "GetRecapEvents error: " .. tostring(events) return end
  if sec(events) then log[#log + 1] = "GetRecapEvents: the whole list is SECRET" return end
  if type(events) ~= "table" then log[#log + 1] = "GetRecapEvents: " .. show(events) return end
  log[#log + 1] = "GetRecapEvents: " .. #events .. " events"
  -- killing blow: the hit with overkill if there is one, else the newest (first on ties)
  local best, bestT
  for i, e in ipairs(events) do
    if type(e) == "table" and not sec(e) then
      local o = e.overkill
      if not best and not sec(o) and type(o) == "number" and o > 0 then best = i end
    end
  end
  if not best then
    for i, e in ipairs(events) do
      if type(e) == "table" and not sec(e) then
        local t = e.timestamp
        if not sec(t) and type(t) == "number" and (not bestT or t > bestT) then best, bestT = i, t end
      end
    end
  end
  best = best or 1
  for i, e in ipairs(events) do
    if i == best or i <= 3 then
      log[#log + 1] = "  event " .. i .. (i == best and " (killing blow)" or "") .. ":"
      if sec(e) then log[#log + 1] = "    <SECRET table>"
      elseif type(e) == "table" then
        local keys = {}
        for k in pairs(e) do keys[#keys + 1] = tostring(k) end
        table.sort(keys)
        for _, k in ipairs(keys) do log[#log + 1] = "    " .. k .. " = " .. show(e[k]) end
      end
    end
  end
  local e = events[best]
  if type(e) ~= "table" or sec(e) then return end
  local env = e.environmentalType
  if env and not sec(env) and env ~= "" then return { kind = "ENV", env = env } end
  -- environmental hit without a type: let the breath/fatigue/fall checks decide
  if e.event == "ENVIRONMENTAL_DAMAGE" and not sec(e.event) then return end
  local name = e.sourceName
  if name and not sec(name) and name ~= "" then
    local guid = (not sec(e.sourceGUID)) and e.sourceGUID or nil
    local flags = (not sec(e.sourceFlags)) and e.sourceFlags or nil
    return { kind = "UNIT", name = name, guid = guid, flags = flags, at = GetTime() }
  end
end

local function hasRecap()
  if not (C_DeathRecap and C_DeathRecap.HasRecapEvents) then return false end
  local ok, has = pcall(C_DeathRecap.HasRecapEvents)
  return ok and has == true
end

-- work out who/what killed me, then call cb(k). k = { cat, killer, extra, source } or nil
function D:Resolve(cb)
  local log = { "Chillan? death test  ·  v" .. tostring(ns.VERSION) .. "  ·  " .. date("%d.%m %H:%M:%S"),
    "Zone: " .. show(ns.S(GetRealZoneText)), "" }
  log[#log + 1] = "|cffC8D1DCGame rules|r"
  log[#log + 1] = "issecretvalue: " .. (issecretvalue and "yes (Midnight rules)" or "no")
  log[#log + 1] = "Combat log: " .. ((not issecretvalue and not C_DamageMeter) and "listening" or "off (blocked on this client)")
  log[#log + 1] = ""
  log[#log + 1] = "|cffC8D1DCAt the moment of death|r"
  local drown, tired, fell = mirrorHit("BREATH"), mirrorHit("EXHAUSTION"), fellToDeath()
  log[#log + 1] = "Breath timer: " .. show(mirror.BREATH and (mirror.BREATH.on and "running" or string.format("stopped %.1fs ago", GetTime() - mirror.BREATH.at)) or "never seen")
  log[#log + 1] = "Fatigue timer: " .. show(mirror.EXHAUSTION and (mirror.EXHAUSTION.on and "running" or string.format("stopped %.1fs ago", GetTime() - mirror.EXHAUSTION.at)) or "never seen")
  log[#log + 1] = "Falling: " .. (fall.on and string.format("still falling (%.1fs)", GetTime() - (fall.start or GetTime()))
    or (fall.stop and fall.start) and string.format("landed %.1fs ago after %.1fs", GetTime() - fall.stop, fall.stop - fall.start) or "no fall seen")
  local t0 = targetInfo()
  log[#log + 1] = "Target: exists=" .. show(t0.exists) .. "  name=" .. show(t0.name) .. (t0.rawSecret and " (name was secret)" or "")
    .. "  hostile=" .. show(t0.hostile) .. "  targeting me=" .. show(t0.onMe) .. "  player=" .. show(t0.isPlayer)
  local start, tries = GetTime(), 0
  local function finish()
    local t1 = targetInfo()
    log[#log + 1] = ""
    log[#log + 1] = string.format("|cffC8D1DCDeath recap|r  (waited %.1fs, %d checks)", GetTime() - start, tries)
    local r = readRecap(log)
    log[#log + 1] = ""
    log[#log + 1] = "|cffC8D1DCTarget after waiting|r: name=" .. show(t1.name) .. "  hostile=" .. show(t1.hostile) .. "  targeting me=" .. show(t1.onMe)
    -- pick: recap > breath/fatigue/fall > target (at death, then after waiting)
    local k, src
    if r then k, src = D:Killer(r), "death recap"
    elseif drown then k, src = { cat = "DROWN" }, "breath timer"
    elseif tired then k, src = { cat = "FATIGUE" }, "fatigue timer"
    elseif fell then k, src = { cat = "FALL" }, "fall tracker"
    elseif t0.l and t0.onMe then k, src = D:Killer(t0.l), "target (attacking me)"
    elseif t1.l and t1.onMe then k, src = D:Killer(t1.l), "target after waiting"
    elseif t0.l then k, src = D:Killer(t0.l), "target (hostile, not sure it was attacking me)"
    elseif last and GetTime() - last.at < 12 then k, src = D:Killer(), "combat log"
    end
    if k then k.source = src end
    log[#log + 1] = ""
    log[#log + 1] = "|cffC8D1DCResult|r"
    log[#log + 1] = k and ("Source: " .. src .. "   category: " .. tostring(k.cat) .. "   killer: " .. tostring(k.killer or "-") .. "   extra: " .. tostring(k.extra or "-"))
      or "Nothing found: plain death line"
    ns.db.deathDebug = log
    pcall(cb, k)
    if ns.db.deathTest then C_Timer.After(1, function() D:ShowTest() end) end
  end
  local function poll()
    tries = tries + 1
    if hasRecap() or GetTime() - start >= 3 then finish() else C_Timer.After(0.25, poll) end
  end
  C_Timer.After(0.1, poll)
end

---------------------------------------------------------------------------
-- /chill deathtest: popup with everything the probe saw at the last death
---------------------------------------------------------------------------
local testFrame
function D:ShowTest()
  local UI, C = ns.UI, ns.C
  if not testFrame then
    local f = CreateFrame("Frame", "ChillanDeathTest", UIParent)
    f:SetSize(620, 460)
    f:SetFrameStrata("DIALOG")
    f:EnableMouse(true)
    UI.Movable(f, "deathtest", function(fr) fr:SetPoint("CENTER", UIParent, "CENTER", 0, 60) end)
    f.panel = UI.OverlayPanel(f, C.window, C.activeLine, false)
    f.panel:SetAllPoints()
    f.panel:SetFrameLevel(f:GetFrameLevel())
    f.kicker = UI.Text(f, 11, "semi", C.accent)
    f.kicker:SetPoint("TOPLEFT", 20, -18)
    f.kicker:SetText("DEATH TEST")
    f.title = UI.Text(f, 16, "bold", C.text)
    f.title:SetPoint("TOPLEFT", f.kicker, "BOTTOMLEFT", 0, -4)
    f.hint = UI.Text(f, 11, nil, C.dim)
    f.hint:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -4)
    f.hint:SetText("Click the text, press Ctrl+A then Ctrl+C to copy it, and paste it to Claude.")
    local sf = CreateFrame("ScrollFrame", "ChillanDeathTestScroll", f, "UIPanelScrollFrameTemplate")
    sf:SetPoint("TOPLEFT", 20, -82)
    sf:SetPoint("BOTTOMRIGHT", -38, 66)
    local eb = CreateFrame("EditBox", nil, sf)
    eb:SetMultiLine(true)
    eb:SetAutoFocus(false)
    eb:SetFontObject(ChatFontNormal)
    eb:SetWidth(550)
    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    eb:SetScript("OnTextChanged", function(self, user) if user then self:SetText(f.raw or "") end end)
    sf:SetScrollChild(eb)
    f.eb = eb
    f.arm = UI.Button(f, 200, 32, "", "ghost", function()
      ns.db.deathTest = not ns.db.deathTest
      D:ShowTest()
    end)
    f.arm:SetPoint("BOTTOMLEFT", 20, 20)
    f.close = UI.Button(f, 120, 32, "Close", "primary", function() f:Hide() end)
    f.close:SetPoint("BOTTOMRIGHT", -20, 20)
    testFrame = f
  end
  local f = testFrame
  local log = ns.db.deathDebug
  if log then
    f.title:SetText("What Chillan saw at your last death")
    f.raw = table.concat(log, "\n")
  else
    f.title:SetText("No death recorded yet")
    f.raw = "Die once (sorry) and this window opens by itself with the report.\n\n"
      .. "issecretvalue: " .. (issecretvalue and "yes (Midnight rules)" or "no") .. "\n"
      .. "C_DeathRecap: " .. ((C_DeathRecap and C_DeathRecap.GetRecapEvents) and "available" or "not available")
  end
  f.eb:SetText(f.raw)
  f.arm:SetLabel(ns.db.deathTest and "Auto-open after death: ON" or "Auto-open after death: OFF")
  f:Show()
end
