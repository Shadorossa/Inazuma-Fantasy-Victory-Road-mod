-- vrfw: order = 422
-- Kit combination (docs/framework/kit-combination.md): a team set whose players wear four kits of the player's choice,
-- one per look: the field players and the keepers, at home and away (each kit in its row of that side). The choice is
-- kept per team in the save (its stable key, lib/team_loadout/team_key); the card look run time
-- (crates/vrfw/game/scripts/src/scripts/native/card_look.rs) dresses the match models, the menu models, the face icons and the substitution refresh of the players this script
-- lists in one native table. A preview (a picker) shows a combination, or none, for the team set in use without saving
-- it. The table is written at a choice, a preview, a roster signal and a match start: nothing is read per frame. Look
-- only: no gameplay data.
--
-- A kit design (docs/framework/kit-colours.md) is a combination with a name whose four kits have colours of the
-- player's choice. The slot keeps a list of them; a team set wears one by its id, so a team set wears one thing: its
-- own kit, a combination or a design.

KitCombination = KitCombination or {}

local LookPlayers = require "lib/team_loadout/look_players"
local TeamKey = require "lib/team_loadout/team_key"

local info, warn = VRFW.logger("kit_combination")

-- the save document of the choices: { version, sets = { [team key] = { field_home, keeper_home, field_away,
-- keeper_away } or { design = id } }, designs = { { id, name, looks = { [look] = { kit, colours } } } }, last_design }
-- (kit uniform ids, 0 = the team's kit; colours: the text of VRFW's kit colours, "FFEF61=1E6FD9 mark=FFFFFF", each
-- section by its colour in the kit's palette, none = the kit's own). A design keeps the id of a kit whose mod is not
-- there now: the look then wears the team's kit, and the design is whole again when the mod is back.
local BLOB = "vrfw_kit_combination.json"
local FILE_VERSION = 3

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

-- The choices of the save (`sets` of document `f`, its designs read already), what is not one left out.
local function choices_of(f)
  local out = {}
  for key, value in pairs(type(f.sets) == "table" and f.sets or {}) do
    if type(value) == "table" and value.design ~= nil then
      out[tostring(key)] = find_design(f, value.design) and { design = value.design } or nil
    else
      out[tostring(key)] = combination_of(value)
    end
  end
  return out
end

-- Written with the game's save, as the teams and their keys are: a key of a team that was never saved is given again.
local STORE
STORE = VRFW.save.doc.new(BLOB, {
  version = FILE_VERSION,
  stage = true,
  aside = false,
  pretty = true,
  log = "kit combination",
  default = function()
    return { version = FILE_VERSION, sets = {}, designs = {}, last_design = 0 }
  end,
  -- Versions 1 (the combinations alone) and 2 kept the choices per team set, which does not say whose they were: they are
  -- dropped (owner 2026-12-23) and the teams wear their own kit; the designs stay.
  migrate = function(f, slot)
    if f.version ~= 1 and f.version ~= 2 then return nil, "unknown version " .. tostring(f.version) end
    local dropped = 0
    for _ in pairs(type(f.sets) == "table" and f.sets or {}) do dropped = dropped + 1 end
    info(string.format("slot %s: version %d: %d kit choice(s) kept per team set dropped, the designs stay", tostring(slot),
      f.version, dropped))
    f.sets, f.version = {}, FILE_VERSION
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
    f.sets, f.version = choices_of(f), FILE_VERSION
    return f
  end,
})

-- The slot's document, the key of the team in team set `set` and that team's choice (nil = its own kit). No key and why
-- while the team is not readable; no document when the slot has none.
local function choice_of(set)
  local f = STORE:get()
  if type(f) ~= "table" then return nil, nil, "no save document" end
  local key, why = TeamKey.of(set)
  if key == nil then return f, nil, why end
  return f, key, f.sets[key]
end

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

-- The four { kit, colours } (LOOKS order) of design `d` whose textures are made: a look whose kit is not in the game
-- now has neither, so the other three keep their colours.
local function looks_worn(d)
  local kits, looks = kits_of(d), {}
  for i, look in ipairs(LOOKS) do
    local kit = kits[look]
    looks[i] = { kit = kit, colours = kit ~= 0 and d.looks[look].colours or nil }
  end
  return looks
end

-- The combination the players of team set `set` wear now: the preview's, else the choice `worn` of its team (document
-- `f`) or its design's; nil = none.
local function shown(set, f, worn)
  if preview ~= nil and preview.set == set then return preview.combination end
  if worn == nil or worn.design == nil then return worn end
  local d = find_design(f, worn.design)
  return d and combination_of(kits_of(d)) or nil
end

-- The design a picker shows (of any team set), else the one the choice `worn` of the team set in use, `set`, names in
-- document `f` (none with a combination or its own kit): its kits' textures are made in its colours, and the players wear
-- them as soon as they are there (the kits' own colours until then).
local function wear_colours(set, f, worn)
  if preview ~= nil and (preview.set == set or preview.looks ~= nil) then
    VRFW.kit_colours.wear(preview.looks)
    return
  end
  local d = worn ~= nil and worn.design ~= nil and find_design(f, worn.design) or nil
  VRFW.kit_colours.wear(d ~= nil and looks_worn(d) or nil)
end

-- The choice of the team in team set `set` as its players wear it, with its document: none while the choices are not
-- worn (WORN), without a team set and while its team is not readable (said as `why`).
local function worn_by(set, why)
  if not WORN or set < 0 then return nil, nil end
  local f, key, worn = choice_of(set)
  if key == nil then
    info(string.format("%s: the team of team set %d is not known yet (%s): its own kit", why, set, tostring(worn)))
    return nil, nil
  end
  return f, worn
end

-- The players of the team set in use with its combination (none without one) into the native table.
local function publish(why)
  local set = LookPlayers.worn_set()
  local f, worn = worn_by(set, why)
  wear_colours(set, f, worn)
  local c = set >= 0 and shown(set, f, worn) or nil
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
  if #words > 0 then text = string.format("%d:%s:%s", set, combination_text(c), table.concat(words, ",")) end
  if why == "match start" then
    -- what the match dresses, said at every match (the line below only follows a change)
    info(string.format("match start: team set %d (-1 = none in use), %s, kits %s, %d player(s) listed", set,
      worn == nil and "its own kit" or worn.design ~= nil and ("design " .. tostring(worn.design)) or "a combination",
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
  local f, key, why = choice_of(set)
  if key == nil then
    if combination ~= nil then warn(string.format("team set %d: no team to keep a kit combination for (%s)", set, tostring(why))) end
    return false
  end
  if combination ~= nil then
    local want = nil
    if combination ~= false then
      want = combination_of(combination)
      if want == nil then
        warn(string.format("%s: not a kit combination: not saved", key))
        return false
      end
    end
    f.sets[key] = want
    local ok, where = STORE:put(f)
    if ok then
      info(string.format("%s: kit combination %s -> %s", key, want and combination_text(want) or "none", tostring(where)))
    else
      warn(string.format("%s: kit combination not saved (%s)", key, tostring(where)))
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

-- Writes the document after a change (`what`, for the log) and dresses the players again; true when kept.
local function keep(f, what)
  local ok, where = STORE:put(f)
  if ok then
    info(string.format("%s -> %s", what, tostring(where)))
  else
    warn(string.format("%s: not saved (%s)", what, tostring(where)))
  end
  publish("saved")
  return ok == true
end

--- CMND_VRFW_KIT_DESIGNS ([team set]) -> the slot's kit designs in the order they were made, each { id, name, kits =
--- { the four kits }, colours = { their four colour texts, "" = the kit's own }, missing = true when a kit's mod is off },
--- and the id of the design the team set wears (0 = none).
function KitCombination.Designs(set)
  local f, of_team = STORE:get(), nil
  if type(set) == "number" then
    local _, key, worn = choice_of(set)
    of_team = key ~= nil and worn or nil
  end
  local list = {}
  if type(f) ~= "table" then return list, 0 end
  for i, d in ipairs(f.designs) do
    local row = { id = d.id, name = d.name, kits = {}, colours = {}, missing = false }
    for k, look in ipairs(LOOKS) do
      row.kits[k], row.colours[k] = d.looks[look].kit, d.looks[look].colours or ""
      row.missing = row.missing or not VRFW.kits.exists(row.kits[k])
    end
    list[i] = row
  end
  return list, of_team ~= nil and of_team.design or 0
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
  return keep(f, string.format("kit design %d «%s» saved", want.id, want.name)) and want.id or 0
end

--- CMND_VRFW_KIT_DESIGN_NAME (id, name) -> true when design `id` has the new name.
function KitCombination.NameDesign(id, name)
  local f = STORE:get()
  local d = type(f) == "table" and find_design(f, id) or nil
  local text = name_of(name)
  if d == nil or text == "" then return false end
  d.name = text
  return keep(f, string.format("kit design %d named «%s»", id, text))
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
  return keep(f, string.format("kit design %d «%s» deleted", id, d.name))
end

--- CMND_VRFW_KIT_DESIGN_WEAR (team set, id) -> true when the team set wears design `id` (in place of its combination).
function KitCombination.WearDesign(set, id)
  if type(set) ~= "number" or set < 0 then return false end
  local f, key = choice_of(set)
  if key == nil or find_design(f, id) == nil then return false end
  f.sets[key] = { design = id }
  return keep(f, string.format("kit design %d worn by %s", id, key))
end

-- The slot's document when `key` names a team; nil when it does not or the slot has none.
local function document_for(key)
  if type(key) ~= "string" or key == "" then return nil end
  local f = STORE:get()
  return type(f) == "table" and f or nil
end

--- What team `key` (its stable key) wears in place of its kit, for a team file (mod.toml [exports] functions;
--- docs/framework/share-files.md «Team files»): { design = { name, looks = { [look] = { kit, colours } } } } (colours nil
--- = the kit's own) or { combination = { [look] = kit } } (0 = the team's kit); nil when it wears its own kit.
function KitCombination.TeamChoice(key)
  local f = document_for(key)
  local worn = f ~= nil and f.sets[key] or nil
  if worn == nil then return nil end
  if worn.design == nil then return { combination = worn } end
  local d = find_design(f, worn.design)
  return d ~= nil and { design = { name = d.name, looks = d.looks } } or nil
end

--- Team `to` wears what team `from` wears, both by their stable keys: the copy of a team (mod.toml [exports] functions).
--- True when it was kept.
function KitCombination.CopyTeam(from, to)
  local f = document_for(from)
  if f == nil or type(to) ~= "string" or to == "" then return false end
  if f.sets[from] == nil and f.sets[to] == nil then return true end
  f.sets[to] = f.sets[from]
  return keep(f, string.format("kit choice of %s given to its copy %s", from, to))
end

--- Team `key` is gone (mod.toml [exports] functions): its choice leaves the save, a design it wore stays in the list.
function KitCombination.ForgetTeam(key)
  local f = document_for(key)
  if f == nil or f.sets[key] == nil then return false end
  f.sets[key] = nil
  return keep(f, string.format("kit choice of %s, which is gone, dropped", key))
end

-- True when designs `a` and `b` have the same kits in the same colours.
local function same_looks(a, b)
  for _, look in ipairs(LOOKS) do
    local x, y = a.looks[look], b.looks[look]
    if x.kit ~= y.kit or x.colours ~= y.colours then return false end
  end
  return true
end

-- The slot's design with the kits and colours of `design` (a team file's), added when there is none: its choice; nil,
-- why and what the player is told.
local function file_design(f, design)
  local want = design_of({ id = f.last_design + 1, name = type(design) == "table" and design.name,
    looks = type(design) == "table" and design.looks })
  if want == nil then return nil, "not a design, or one of its kits is not in this game", "missing" end
  for _, d in ipairs(f.designs) do
    if same_looks(d, want) then return { design = d.id } end
  end
  if #f.designs >= MAX_DESIGNS then return nil, string.format("the slot has %d designs already", MAX_DESIGNS), "full" end
  f.designs[#f.designs + 1] = want
  f.last_design = want.id
  return { design = want.id }
end

--- A team file's kit choice put on team `key` (its import; mod.toml [exports] functions): `choice` as
--- KitCombination.TeamChoice answers it, its kits as this game's ids (nil: a kit this game does not have). A design is the
--- slot's one with the same kits and colours, else it is added. true; false, why and what the player is told: "missing" (a
--- kit is not in this game), "full" (the slot has MAX_DESIGNS designs) or nil (nothing for him).
function KitCombination.WearFileChoice(key, choice)
  local f = document_for(key)
  if f == nil or type(choice) ~= "table" then return false, "no team, no save document or no kit choice" end
  local worn, why, told = nil, nil, nil
  if choice.design ~= nil then
    worn, why, told = file_design(f, choice.design)
  else
    worn = combination_of(choice.combination)
    if worn == nil then why, told = "not a combination, or one of its kits is not in this game", "missing" end
  end
  if worn == nil then return false, why, told end
  f.sets[key] = worn
  if not keep(f, string.format("%s wears the kit choice of its team file", key)) then
    return false, "the save document was not written"
  end
  return true
end

VRFW.on(ROSTER_SIGNAL, function()
  publish("roster")
end)

-- A slot load only forgets the last list and the preview: the team loadout script (order 980, after this one) publishes
-- the new slot's worn team set at its own slot load and sends the roster signal, which writes the list. A team is known
-- once the save is applied: the list is written again then.
VRFW.on("save:slot_load", function()
  published, preview = nil, nil
end)

VRFW.on("save:loaded:post", function()
  publish("save applied")
  return nil
end)

VRFW.on("match:start_request", function()
  preview = nil
  publish("match start")
end)
