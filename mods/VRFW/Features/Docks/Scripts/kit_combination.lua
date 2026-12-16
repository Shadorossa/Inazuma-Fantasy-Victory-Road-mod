-- vrfw: order = 422
-- Kit combination (docs/framework/kit-combination.md): a team set whose players wear four kits of the player's choice,
-- one per look: the field players and the keepers, at home and away (each kit in its row of that side). The choice is
-- kept per team set in the save; the card look run time (crates/vrfw/game/scripts/src/scripts/native/card_look.rs)
-- dresses the match models, the menu models, the face icons and the substitution refresh of the players this script
-- lists in one native table. A preview (a picker) shows a combination, or none, for the team set in use without saving
-- it. The table is written at a choice, a preview, a roster signal and a match start: nothing is read per frame. Look
-- only: no gameplay data.
--
-- A kit design (docs/framework/kit-colours.md) is a combination with a name whose four kits have colours of the
-- player's choice. The slot keeps a list of them; a team set wears one by its id, so a team set wears one thing: its
-- own kit, a combination or a design.

KitCombination = KitCombination or {}

local LookPlayers = require "lib/team_loadout/look_players"

local info, warn = VRFW.logger("kit_combination")

-- the save document of the choices: { version, sets = { [team set] = { field_home, keeper_home, field_away,
-- keeper_away } or { design = id } }, designs = { { id, name, looks = { [look] = { kit, colours } } } }, last_design }
-- (kit uniform ids, 0 = the team's kit; colours: the text of VRFW's kit colours, "FFEF61=1E6FD9 mark=FFFFFF", each
-- section by its colour in the kit's palette, none = the kit's own). A design keeps the id of a kit whose mod is not
-- there now: the look then wears the team's kit, and the design is whole again when the mod is back.
local BLOB = "vrfw_kit_combination.json"
local FILE_VERSION = 2
-- The keeper kit choices this document replaces ({ version, sets = { [team set] = keeper kit } }, 2026-12-07): read
-- into the document of their slot (players in the team's kit, keepers in the chosen kit), then set aside. A Lua step:
-- the team's kit lives only in the game's memory, so a combination keeps 0 there.
local FORMER_BLOB = "vrfw_keeper_kit.json"

-- The four looks, in the order of the native table's look key (card_look.rs `combination_look`).
local LOOKS = { "field_home", "keeper_home", "field_away", "keeper_away" }

-- The native table the card look run time reads: { kind, id, look } of the team set's players
-- (lib/team_loadout/look_players) -> the kit of that look.
local TABLE = "KitCombination"

-- The most designs a slot keeps, and the most characters of a design's name.
local MAX_DESIGNS, MAX_NAME = 50, 24
-- options.toml [config.kit_combination] worn: false = the saved combinations and designs are kept but not worn
local WORN = VRFW.config("kit_combination.worn", true) ~= false

local ROSTER_SIGNAL = "script:signal:VRFW.team_roster"

local function set_key(set)
  return tostring(math.floor(set))
end

-- A kit uniform id given by a caller: a whole number from 0 (0 = the team's kit), else nil.
local function kit_of(value)
  if type(value) ~= "number" or value < 0 or value ~= math.floor(value) then return nil end
  return value
end

-- A combination given by a caller or read from the save (the four kits by look name or in LOOKS order): its saved
-- form, nil when a kit is not a kit or every kit is the team's.
local function combination_of(value)
  if type(value) ~= "table" then return nil end
  local c, any = {}, false
  for i, look in ipairs(LOOKS) do
    local given = value[look]
    if given == nil then given = value[i] end
    local kit = kit_of(given)
    if kit == nil then return nil end
    c[look] = kit
    any = any or kit ~= 0
  end
  return any and c or nil
end

local function combination_text(c)
  local words = {}
  for i, look in ipairs(LOOKS) do
    words[i] = string.format("0x%08X", c[look])
  end
  return table.concat(words, "/")
end

-- A design's colours text as the save keeps it: its "<section>=<colour>" words, the ones that are not one left out.
local function colours_of(value)
  local words = {}
  for word in string.gmatch(type(value) == "string" and value or "", "%S+") do
    local section, colour = string.match(word, "^(%w+)=(%x+)$")
    if section ~= nil and #colour == 6 and (section == "mark" or (#section == 6 and not string.find(section, "%X"))) then
      words[#words + 1] = word
    end
  end
  return table.concat(words, " ")
end

-- A design's name: its control characters taken out, cut to MAX_NAME characters (never inside one).
local function name_of(value)
  local name = string.gsub(type(value) == "string" and value or "", "%c", "")
  local kept, count = {}, 0
  for char in string.gmatch(name, "[%z\1-\127\194-\244][\128-\191]*") do
    count = count + 1
    if count > MAX_NAME then break end
    kept[count] = char
  end
  return (string.gsub(table.concat(kept), "^%s*(.-)%s*$", "%1"))
end

-- A design read from the save or given by a caller, in its saved form; nil when it is not one.
local function design_of(value)
  if type(value) ~= "table" or type(value.looks) ~= "table" or kit_of(value.id) == nil or value.id == 0 then return nil end
  local d = { id = value.id, name = name_of(value.name), looks = {} }
  for _, look in ipairs(LOOKS) do
    local l = value.looks[look]
    local kit = type(l) == "table" and kit_of(l.kit) or nil
    if kit == nil or kit == 0 then return nil end
    local colours = colours_of(l.colours)
    d.looks[look] = { kit = kit, colours = colours ~= "" and colours or nil }
  end
  return d
end

-- The design `id` of document `f` and its place in the list; nil when there is none.
local function find_design(f, id)
  for i, d in ipairs(f.designs) do
    if d.id == id then return d, i end
  end
  return nil
end

-- The former keeper kit choices of `slot` as combinations; nil when that slot has none.
local function former_sets(slot)
  local text, why = VRFW.save.doc.read_text(FORMER_BLOB, slot)
  if text == nil or text == "" then
    if why ~= nil then warn(string.format("slot %s: %s not read (%s): not converted", tostring(slot), FORMER_BLOB, tostring(why))) end
    return nil
  end
  local ok, f = pcall(VRFW.json.decode, text)
  if not ok or type(f) ~= "table" or type(f.sets) ~= "table" then
    warn(string.format("slot %s: %s is not a keeper kit document: not converted", tostring(slot), FORMER_BLOB))
    return nil
  end
  local sets = {}
  for key, kit in pairs(f.sets) do
    local c = combination_of({ 0, kit, 0, kit })
    if c ~= nil then sets[tostring(key)] = c end
  end
  return sets
end

local STORE
STORE = VRFW.save.doc.new(BLOB, {
  version = FILE_VERSION,
  aside = false,
  pretty = true,
  log = "kit combination",
  default = function(slot)
    local sets = slot ~= nil and former_sets(slot) or nil
    return { version = FILE_VERSION, sets = sets or {}, designs = {}, last_design = 0, from_former = sets ~= nil }
  end,
  -- version 1 had the combinations alone, in the same form
  migrate = function(f)
    if f.version ~= 1 then return nil, "unknown version " .. tostring(f.version) end
    f.version = FILE_VERSION
    return f
  end,
  decode = function(f)
    local designs, last = {}, kit_of(f.last_design) or 0
    for _, value in ipairs(type(f.designs) == "table" and f.designs or {}) do
      local d = design_of(value)
      if d ~= nil then
        designs[#designs + 1] = d
        last = math.max(last, d.id)
      else
        warn("a kit design of the save is not one: left out")
      end
    end
    f.designs, f.last_design = designs, last
    local sets = {}
    for key, value in pairs(type(f.sets) == "table" and f.sets or {}) do
      if type(value) == "table" and value.design ~= nil then
        sets[tostring(key)] = find_design(f, value.design) and { design = value.design } or nil
      else
        sets[tostring(key)] = combination_of(value)
      end
    end
    f.sets, f.version = sets, FILE_VERSION
    return f
  end,
  -- a slot's first read with a former keeper kit document: the converted choices are written, the former file set aside
  loaded = function(doc, slot, state)
    if state ~= "new" or doc.from_former ~= true then return end
    doc.from_former = nil
    local okl, locked = pcall(VRFW.slots.locked)
    if okl and locked == slot then return end
    local ok, where = STORE:put(doc, slot, true)
    if not ok then
      warn(string.format("slot %s: the keeper kit choices were not converted (%s)", tostring(slot), tostring(where)))
      return
    end
    local aside, note = VRFW.save.doc.set_aside(FORMER_BLOB, slot)
    info(string.format("slot %s: keeper kit choices converted to kit combinations -> %s; %s %s", tostring(slot),
      tostring(where), FORMER_BLOB, aside and ("set aside: " .. tostring(note)) or ("not set aside: " .. tostring(note))))
  end,
})

-- the entries last written to the table, as text (an unchanged list is not written again)
local published = nil
-- what a picker shows for a team set, not saved: { set, combination, looks } (combination nil = none; looks: the four
-- { kit, colours } of a design whose textures are made while it shows)
local preview = nil

-- The kits of design `d` by look: a kit that is not in the game now (its mod is off) is the team's, 0.
local function kits_of(d)
  local c = {}
  for _, look in ipairs(LOOKS) do
    local kit = d.looks[look].kit
    c[look] = VRFW.kits.exists(kit) and kit or 0
  end
  return c
end

-- The combination the players of team set `set` wear now: the preview's, else the saved one or its design's (none
-- while they are not worn, WORN); nil = none.
local function shown(set)
  if preview ~= nil and preview.set == set then return preview.combination end
  if not WORN then return nil end
  local f = STORE:get()
  local worn = type(f) == "table" and f.sets[set_key(set)] or nil
  if worn == nil or worn.design == nil then return worn end
  local d = find_design(f, worn.design)
  return d and combination_of(kits_of(d)) or nil
end

-- The design a picker shows (of any team set), else the one the team set in use, `set`, has on (none with a combination
-- or its own kit): its kits' textures are made in its colours, and the players wear them as soon as they are there (the
-- kits' own colours until then).
local function wear_colours(set)
  if preview ~= nil and (preview.set == set or preview.looks ~= nil) then
    VRFW.kit_colours.wear(preview.looks)
    return
  end
  local f = WORN and set >= 0 and STORE:get() or nil
  local worn = type(f) == "table" and f.sets[set_key(set)] or nil
  local d = worn ~= nil and worn.design ~= nil and find_design(f, worn.design) or nil
  if d == nil then
    VRFW.kit_colours.wear()
    return
  end
  local looks = {}
  for i, look in ipairs(LOOKS) do
    looks[i] = d.looks[look]
  end
  VRFW.kit_colours.wear(looks)
end

-- The players of the team set in use with its combination (none without one) into the native table.
local function publish(why)
  local set = LookPlayers.worn_set()
  wear_colours(set)
  local c = set >= 0 and shown(set) or nil
  local entries, words = {}, {}
  if c ~= nil then
    local keys, listed = LookPlayers.member_keys(set)
    if keys == nil then
      warn(string.format("%s: the members of team set %d are not readable (%s): no kit combination", why, set, tostring(listed)))
    else
      words = listed
      for _, key in ipairs(keys) do
        for i, look in ipairs(LOOKS) do
          if c[look] ~= 0 then entries[#entries + 1] = { { key[1], key[2], i }, c[look] } end
        end
      end
    end
  end
  local text = ""
  if #words > 0 then text = string.format("%s:%s:%s", set_key(set), combination_text(c), table.concat(words, ",")) end
  if why == "match start" then
    -- what the match dresses, said at every match (the line below only follows a change)
    local f = set >= 0 and STORE:get() or nil
    local worn = type(f) == "table" and f.sets[set_key(set)] or nil
    info(string.format("match start: team set %d (-1 = none in use), %s, kits %s, %d player(s) listed", set,
      (worn == nil or not WORN) and "its own kit" or worn.design ~= nil and ("design " .. tostring(worn.design)) or "a combination",
      c ~= nil and combination_text(c) or "-", #words))
  end
  if text == published then return end
  local ok, e = pcall(VRFW.native.table_replace, TABLE, nil, entries)
  if not ok then
    warn(string.format("%s: the kit combination players were not written (%s)", why, tostring(e)))
    return
  end
  published = text
  info(string.format("%s: %s", why, #words > 0
    and string.format("team set %d wears %s (%d player(s) listed)", set, combination_text(c), #words) or "no kit combination"))
end

-- The combination a caller gives as one table or as the four kits in LOOKS order (a menu script passes numbers).
local function given(combination, ...)
  if type(combination) == "number" then return { combination, ... } end
  return combination
end

--- CMND_VRFW_KIT_COMBINATION (team set[, combination]) -> true and the four kits field_home, keeper_home, field_away,
--- keeper_away (0 = the team's kit), false when the team set has none; with `combination` (the four kits, by name or in
--- that order, or as four arguments) it is saved first, `false` clears it (a design the team set wears too). A
--- combination that is not one is refused: false. A team set that wears a design has no combination: false.
function KitCombination.Choice(set, ...)
  if type(set) ~= "number" or set < 0 then return false end
  local combination = given(...)
  local f = STORE:get()
  if type(f) ~= "table" then return false end
  local key = set_key(set)
  if combination ~= nil then
    local want = nil
    if combination ~= false then
      want = combination_of(combination)
      if want == nil then
        warn(string.format("team set %s: not a kit combination: not saved", key))
        return false
      end
    end
    f.sets[key] = want
    local ok, where = STORE:put(f, nil, true)
    if ok then
      info(string.format("team set %s: kit combination %s -> %s", key, want and combination_text(want) or "none", tostring(where)))
    else
      warn(string.format("team set %s: kit combination not saved (%s)", key, tostring(where)))
    end
    publish("choice")
  end
  local c = f.sets[key]
  if c == nil or c.design ~= nil then return false end
  return true, c.field_home, c.keeper_home, c.field_away, c.keeper_away
end

--- CMND_VRFW_KIT_COMBINATION_PREVIEW (team set[, combination]) -> true when shown: the team set's players show
--- `combination` (a table or four arguments, as CMND_VRFW_KIT_COMBINATION) without saving it, `false` shows none (a
--- whole kit's preview); with no combination the preview ends and the saved combination shows again.
function KitCombination.Preview(set, ...)
  if type(set) ~= "number" or set < 0 then return false end
  local combination = given(...)
  if combination == nil then
    preview = nil
  elseif combination == false then
    preview = { set = set }
  else
    local c = combination_of(combination)
    if c == nil then return false end
    preview = { set = set, combination = c }
  end
  publish(combination == nil and "preview end" or "preview")
  return true
end

-- The four { kit, colours } of a design's kits and colour texts as a menu passes them (kit, colours, kit, colours...).
local function looks_of(...)
  local words, looks = { ... }, {}
  for i = 1, #LOOKS do
    looks[i] = { kit = words[2 * i - 1], colours = words[2 * i] }
  end
  return looks
end

--- CMND_VRFW_KIT_DESIGN_PREVIEW (team set, kit, colours, kit, colours, kit, colours, kit, colours) -> true: the textures
--- of these four kits in these colours are made, in the order home player, home keeper, away player, away keeper, and
--- nothing is saved. The menu feed "VRFW.kit_colours" (a count, then four kits; none when nothing is coloured) gives the
--- kit each look then wears, 0 for a kit that is not in the game now. CMND_VRFW_KIT_COMBINATION_PREVIEW ends it.
function KitCombination.PreviewDesign(set, ...)
  if type(set) ~= "number" or set < 0 then return false end
  local looks = looks_of(...)
  for _, look in ipairs(looks) do
    if kit_of(look.kit) == nil then return false end
    if not VRFW.kits.exists(look.kit) then look.kit, look.colours = 0, nil end
    look.colours = colours_of(look.colours)
  end
  preview = { set = set, looks = looks }
  publish("design preview")
  return true
end

--- CMND_VRFW_KIT_SECTIONS (kit, look) -> the sections a player can colour of the kit in look 1 to 4 (home player, home
--- keeper, away player, away keeper): { { id, name, colour } }, empty for a kit without a palette; nil while they are
--- read (the menu feed "VRFW.kit_sections" tells when they are there).
local refused_sections = {}
function KitCombination.Sections(kit, look)
  if kit_of(kit) == nil or LOOKS[look] == nil then
    local key = tostring(kit) .. "/" .. tostring(look)
    if not refused_sections[key] then
      refused_sections[key] = true
      warn(string.format("sections of kit %s, look %s: not a kit id and a look 1-4: none", tostring(kit), tostring(look)))
    end
    return {}
  end
  return VRFW.kit_colours.sections(kit, look)
end

-- Writes the document after a change of the designs (`what`, for the log) and dresses the players again; true when kept.
local function keep_designs(f, what)
  local ok, where = STORE:put(f, nil, true)
  if ok then
    info(string.format("kit design %s -> %s", what, tostring(where)))
  else
    warn(string.format("kit design %s: not saved (%s)", what, tostring(where)))
  end
  publish("design")
  return ok == true
end

--- CMND_VRFW_KIT_DESIGNS ([team set]) -> the slot's kit designs in the order they were made, each { id, name, kits =
--- { the four kits }, colours = { their four colour texts, "" = the kit's own }, missing = true when a kit's mod is off },
--- and the id of the design the team set wears (0 = none).
function KitCombination.Designs(set)
  local f = STORE:get()
  local list, worn = {}, 0
  if type(f) ~= "table" then return list, worn end
  for i, d in ipairs(f.designs) do
    local row = { id = d.id, name = d.name, kits = {}, colours = {}, missing = false }
    for k, look in ipairs(LOOKS) do
      row.kits[k], row.colours[k] = d.looks[look].kit, d.looks[look].colours or ""
      row.missing = row.missing or not VRFW.kits.exists(row.kits[k])
    end
    list[i] = row
  end
  local of_set = type(set) == "number" and f.sets[set_key(set)] or nil
  return list, of_set ~= nil and of_set.design or 0
end

--- CMND_VRFW_KIT_DESIGN_SAVE (id, name, kit, colours, kit, colours, kit, colours, kit, colours) -> the design's id, 0
--- when it was not saved. id 0 = a new design. The kits with their colour texts come in the order home player, home
--- keeper, away player, away keeper.
function KitCombination.SaveDesign(id, name, ...)
  local f, given_looks = STORE:get(), looks_of(...)
  if type(f) ~= "table" then return 0 end
  local looks = {}
  for i, look in ipairs(LOOKS) do
    looks[look] = given_looks[i]
  end
  local old, at = find_design(f, id)
  local want = design_of({ id = old and id or f.last_design + 1, name = name, looks = looks })
  if want == nil or (old == nil and (id ~= 0 or #f.designs >= MAX_DESIGNS)) then
    warn(string.format("kit design %s: not a design, or the slot has %d already: not saved", tostring(id), MAX_DESIGNS))
    return 0
  end
  f.designs[at or #f.designs + 1] = want
  f.last_design = math.max(f.last_design, want.id)
  return keep_designs(f, string.format("%d «%s» saved", want.id, want.name)) and want.id or 0
end

--- CMND_VRFW_KIT_DESIGN_NAME (id, name) -> true when design `id` has the new name.
function KitCombination.NameDesign(id, name)
  local f = STORE:get()
  local d = type(f) == "table" and find_design(f, id) or nil
  local text = name_of(name)
  if d == nil or text == "" then return false end
  d.name = text
  return keep_designs(f, string.format("%d named «%s»", id, text))
end

--- CMND_VRFW_KIT_DESIGN_DELETE (id) -> true when design `id` is gone; the team sets that wore it wear their own kit.
function KitCombination.DeleteDesign(id)
  local f = STORE:get()
  if type(f) ~= "table" then return false end
  local d, at = find_design(f, id)
  if d == nil then return false end
  table.remove(f.designs, at)
  for key, worn in pairs(f.sets) do
    if worn.design == id then f.sets[key] = nil end
  end
  return keep_designs(f, string.format("%d «%s» deleted", id, d.name))
end

--- CMND_VRFW_KIT_DESIGN_WEAR (team set, id) -> true when the team set wears design `id` (in place of its combination).
function KitCombination.WearDesign(set, id)
  local f = STORE:get()
  if type(set) ~= "number" or set < 0 or type(f) ~= "table" or find_design(f, id) == nil then return false end
  f.sets[set_key(set)] = { design = id }
  return keep_designs(f, string.format("%d worn by team set %s", id, set_key(set)))
end

--- The design team set `set` wears, for a team file (mod.toml [exports] functions; docs/framework/share-files.md «Team
--- files»): { name, looks = { [look] = { kit, colours } } } (colours nil = the kit's own); nil when it wears none.
function KitCombination.WornDesign(set)
  local f = STORE:get()
  local worn = type(set) == "number" and type(f) == "table" and f.sets[set_key(set)] or nil
  local d = worn ~= nil and worn.design ~= nil and find_design(f, worn.design) or nil
  if d == nil then return nil end
  return { name = d.name, looks = d.looks }
end

-- True when designs `a` and `b` have the same kits in the same colours.
local function same_looks(a, b)
  for _, look in ipairs(LOOKS) do
    local x, y = a.looks[look], b.looks[look]
    if x.kit ~= y.kit or x.colours ~= y.colours then return false end
  end
  return true
end

--- A team file's design put on team set `set` (its import; mod.toml [exports] functions): `design` as
--- KitCombination.WornDesign answers it, its kits as this game's ids. The slot's design with the same kits and colours
--- is worn when there is one, else the design is added. true; false, why and what the player is told: "missing" (a kit
--- of the design is not in this game), "full" (the slot has MAX_DESIGNS designs) or nil (nothing for him).
function KitCombination.WearFileDesign(set, design)
  local f = STORE:get()
  if type(set) ~= "number" or set < 0 or type(f) ~= "table" then return false, "no team set or no save document" end
  local want = design_of({ id = f.last_design + 1, name = type(design) == "table" and design.name,
    looks = type(design) == "table" and design.looks })
  if want == nil then return false, "not a design, or one of its kits is not in this game", "missing" end
  local worn = nil
  for _, d in ipairs(f.designs) do
    if same_looks(d, want) then
      worn = d
      break
    end
  end
  if worn == nil then
    if #f.designs >= MAX_DESIGNS then return false, string.format("the slot has %d designs already", MAX_DESIGNS), "full" end
    f.designs[#f.designs + 1] = want
    f.last_design = want.id
    worn = want
  end
  f.sets[set_key(set)] = { design = worn.id }
  if not keep_designs(f, string.format("%d «%s» worn by team set %s from a team file", worn.id, worn.name, set_key(set))) then
    return false, "the save document was not written"
  end
  return true
end

VRFW.on(ROSTER_SIGNAL, function()
  publish("roster")
end)

-- A slot load only forgets the last list and the preview: the team loadout script (order 980, after this one) publishes
-- the new slot's worn team set at its own slot load and sends the roster signal, which writes the list.
VRFW.on("save:slot_load", function()
  published, preview = nil, nil
end)

VRFW.on("match:start_request", function()
  preview = nil
  publish("match start")
end)
