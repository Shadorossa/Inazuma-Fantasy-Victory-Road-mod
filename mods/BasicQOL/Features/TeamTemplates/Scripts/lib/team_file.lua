-- Team files: the team shown on the team dock written to, and read from, a shared team file (VRFW.share, kind "team").
local B = VRFW.bytes
local S = require "lib/template_store"
local Header = require "lib/file_header"
local Files = VRFW.share

BasicQOL = BasicQOL or {}
BasicQOL.TeamFile = BasicQOL.TeamFile or {}
local TeamFile = BasicQOL.TeamFile
local Templates = BasicQOL.TeamTemplates

local info = VRFW.logger("team file")

local band, bor, lshift, rshift = bit32.band, bit32.bor, bit32.lshift, bit32.rshift
local int = VRFW.value.integer
local u32 = VRFW.ids.unsigned

local FILE_KIND = "team"
-- options.toml [config.team_file]: the longest team name a file keeps (the folder and extension are the team kind's).
local NAME_MAX = VRFW.config("team_file.name_max", 64, 16, 128)
local FIELD = VRFW.game.fields({
  name = "TeamInfo.Name", aura_slots = "TeamInfo.AuraSlots", coach = "TeamInfo.Coach", formation = "TeamInfo.Formation",
  kit = "TeamInfo.Uniform", kit_item = "TeamInfo.UniformItem", emblem = "TeamInfo.Emblem",
  captain_character = "TeamInfo.CaptainCharacter", captain_handle = "TeamInfo.CaptainHandle", tactics = "TeamInfo.Tactics",
  tactic_items = "TeamInfo.TacticItems", number = "TeamSetMember.Number",
})
local AURA_SLOT_COUNT = 4
local TACTIC_COUNT = 4
-- The team body's format: 2 adds each member's full information (card progress, partners, passives, Spirit / Mix ...)
-- through [[VRFW.Share.MemberInfo]] and its id / card references; a body without `version` is format 1.
local BODY_VERSION = 2
-- The member record word that holds the shirt number (low 16 bits) and the position (the next byte).
local NUMBER_WORD = FIELD.number / 4


-- The 1-based word index of byte `offset` of team `team` in the words of one team set.
local function word_at(team, offset)
  return S.wi(0, team * S.TEAM_SIZE + offset)
end

local function team_name(words, team)
  local first = word_at(team, FIELD.name)
  return B.before_zero(B.text_of_words(words, first, first + S.NAME_LEN / 4 - 1))
end

-- A team name without control characters, at most NAME_MAX bytes (cut at a character border).
local function clean_name(text)
  if type(text) ~= "string" then return "" end
  text = text:gsub("%c", "")
  local length = math.min(#text, NAME_MAX)
  while length > 0 and length < #text and band(text:byte(length + 1), 0xC0) == 0x80 do length = length - 1 end
  return text:sub(1, length)
end

-- The chara_param id and get order of a live character handle; nil when it has no record.
local function identity(handle)
  local ok, record = pcall(VRFW.character.record, handle)
  if ok and type(record) == "table" then return u32(record.param or 0), record.get_order or 0 end
  return nil
end


-- True when `handle` is a shadow record (a card's second appearance in a team, VRFW memory only): a file never carries
-- one (docs/framework/shadow-records.md §3.1); its place is written empty.
local function is_shadow(handle)
  return VRFW.shadows ~= nil and VRFW.shadows.is_shadow(handle) == true
end

-- The team `team` of the set `words` as a file table; nil when it has no member and no name.
local function team_to_file(needed, words, team, loadouts, member_of)
  local out = { index = team, member = {} }
  local slot_of_handle = {}
  for slot = 0, S.MEMBERS - 1 do
    local at = S.wi(0, S.member_off(team, slot))
    local handle = words[at]
    if handle ~= 0 and not is_shadow(handle) then
      local param, order = identity(handle)
      if param then
        local detail = words[at + NUMBER_WORD]
        local chara = Files.reference(needed, "chara", "characters", param)
        -- the internal name, shown when the save has no such player
        chara.name = Header.character_name(param)
        out.member[#out.member + 1] = {
          slot = slot, chara = chara, order = order, number = band(detail, 0xFFFF), position = band(rshift(detail, 16), 0xFF),
          -- what the player carries in this team (VRFW.team_loadout fields)
          loadout = loadouts[handle],
          -- how the player plays and what he has reached ([[VRFW.Share.MemberInfo]]): the card's progress, moves, partners,
          -- passives, Spirit / Mix, look ...; an import writes back only what a provider's `apply` takes (the look)
          info = Files.member_info(FILE_KIND, handle, { needed = needed, member_of = member_of }),
        }
        slot_of_handle[handle] = slot
      end
    end
  end
  -- Every slot keeps its position, filled or not, so the import rebuilds the formation slot by slot.
  out.positions = {}
  for slot = 0, S.MEMBERS - 1 do
    out.positions[slot + 1] = band(rshift(words[S.wi(0, S.member_off(team, slot)) + NUMBER_WORD], 16), 0xFF)
  end
  local name = clean_name(team_name(words, team))
  if #out.member == 0 and name == "" then return nil end
  out.name = name
  local function field(offset) return words[word_at(team, offset)] end
  if field(FIELD.coach) ~= 0 then out.coach = Files.reference(needed, "chara", "characters", field(FIELD.coach)) end
  if field(FIELD.formation) ~= 0 then out.formation = Files.reference(needed, "formation", "formations", field(FIELD.formation)) end
  if field(FIELD.kit) ~= 0 then out.kit = Files.reference(needed, "kit", "kits", field(FIELD.kit)) end
  if field(FIELD.emblem) ~= 0 then out.emblem = Files.reference(needed, "emblem", "emblems", field(FIELD.emblem)) end
  out.captain = slot_of_handle[field(FIELD.captain_handle)]
  local tactics = {}
  for k = 0, TACTIC_COUNT - 1 do
    local id = field(FIELD.tactics + k * 4)
    if id ~= 0 then
      local entry = Files.reference(needed, "tactic", "tactics", id)
      entry.slot = k + 1
      tactics[#tactics + 1] = entry
    end
  end
  if #tactics > 0 then out.tactics = tactics end
  local auras = {}
  for k = 0, AURA_SLOT_COUNT - 1 do
    local member_slot, skill = slot_of_handle[field(FIELD.aura_slots + k * 8)], field(FIELD.aura_slots + k * 8 + 4)
    if member_slot and skill ~= 0 then
      local entry = Files.reference(needed, "move", "auras", skill)
      entry.slot, entry.member = k + 1, member_slot
      auras[#auras + 1] = entry
    end
  end
  if #auras > 0 then out.auras = auras end
  -- an empty table would be written as `[]`
  if #out.member == 0 then out.member = nil end
  return out
end

-- The per-team records of a packed text (VRFW.team_loadout.pack): { [charaStHdl] = { [field key] = value } }.
local function unpack_loadouts(text)
  local out = {}
  if type(text) ~= "string" then return out end
  for entry in text:gmatch("[^\30]+") do
    local h, record = entry:match("^(%x+)\31(.*)$")
    local handle = h and tonumber(h, 16)
    if handle then
      local fields = {}
      for line in record:gmatch("[^\n]+") do
        local key, value = line:match("^([^=]+)=(.*)$")
        if key then fields[key] = value end
      end
      if next(fields) ~= nil then out[handle] = fields end
    end
  end
  return out
end

-- The file form of every member of the set `words` by card id ({ team = file team index, member = slot }), so a
-- member's information names another member of the file by his place (VRFW.share.card_ref).
local function members_by_card(words)
  local places = {}
  for team = 0, S.TEAMS - 1 do
    for slot = 0, S.MEMBERS - 1 do
      local handle = words[S.wi(0, S.member_off(team, slot))]
      local card_id = handle ~= 0 and not is_shadow(handle) and VRFW.save.card_keys.of(handle) or nil
      if card_id and not places[card_id] then places[card_id] = { team = team, member = slot } end
    end
  end
  return function(card_id) return places[card_id] end
end

-- The words of the team a command names: template `template` when it names one (the template bank), else dock team set
-- `set` (the team dock); `blank` gives an empty template the words of a new one. Nil and why when there are none.
local function target_words(set, template, blank)
  if template ~= nil then return Templates.TemplateWords(template, blank) end
  local words = Templates.DockWords(set)
  if not words then return nil, "the shown team cannot be read" end
  return words
end

-- The kit of the first team of the set `words` (0 = none): what a kit combination's 0 stands for.
local function team_kit(words)
  return words[word_at(0, FIELD.kit)]
end

-- What the team of stable key `key` (its set `words`) wears in place of its kit, as the file keeps it: its kit design
-- (four kits in the player's colours, docs/framework/kit-colours.md), { name, looks = { [look] = kit reference with its
-- `colours` } }, or its kit combination (docs/framework/kit-combination.md), { [look] = kit reference }, the team's kit
-- written as itself. Both nil when it wears its own kit.
local function kit_choice_to_file(needed, key, words)
  if key == nil then return nil, nil end
  local ok, choice = pcall(VRFW.call_export, "VRFW", "KitCombination.TeamChoice", key)
  if not ok then
    info(string.format("kit choice of %s not read: %s", key, tostring(choice)))
    return nil, nil
  end
  if type(choice) ~= "table" then return nil, nil end
  local looks = {}
  if choice.design ~= nil then
    for look, worn in pairs(choice.design.looks) do
      looks[look] = Files.reference(needed, "kit", "kits", worn.kit)
      looks[look].colours = worn.colours
    end
    return { name = choice.design.name, looks = looks }, nil
  end
  for look, kit in pairs(choice.combination) do
    kit = kit ~= 0 and kit or team_kit(words)
    if kit == 0 then
      info(string.format("kit combination of %s not written: the team has no kit", key))
      return nil, nil
    end
    looks[look] = Files.reference(needed, "kit", "kits", kit)
  end
  return nil, looks
end

-- The import notices of a kit design and a kit combination not worn, by the reason VRFW's KitCombination.WearFileChoice
-- gives.
local KIT_DESIGN_NOTICE = {
  missing = "basicqol_team_file_import_kit_design_missing",
  full = "basicqol_team_file_import_kit_design_full",
}
local KIT_COMBINATION_NOTICE = { missing = "basicqol_team_file_import_kit_combination_missing" }

-- The kit combination of the file, `source`, on a team that wears kit `team` now: { [look] = kit } with 0 for that kit;
-- nil when every look wears it. A kit this game does not have leaves its look out.
local function combination_of_file(read, source, team)
  local combination, is_whole = {}, true
  for look, reference in pairs(source) do
    local kit = type(reference) == "table" and read.resolve("kit", reference) or nil
    combination[look] = kit == team and 0 or kit
    is_whole = is_whole and kit == team
  end
  return not is_whole and combination or nil
end

-- The team of stable key `key` (its set `words`) wears the kit design or the kit combination of the file's `body` (kits
-- resolved in this game); a file without one leaves it its own kit. The text key of the notice that tells the player it
-- was not worn; nil when there is nothing to tell.
local function wear_file_kit_choice(read, body, key, words)
  local choice, notices = nil, nil
  if type(body.kit_design) == "table" and type(body.kit_design.looks) == "table" then
    local looks = {}
    for look, reference in pairs(body.kit_design.looks) do
      if type(reference) == "table" then looks[look] = { kit = read.resolve("kit", reference), colours = reference.colours } end
    end
    choice, notices = { design = { name = body.kit_design.name, looks = looks } }, KIT_DESIGN_NOTICE
  elseif type(body.kit_combination) == "table" then
    local combination = combination_of_file(read, body.kit_combination, team_kit(words))
    choice, notices = combination and { combination = combination }, KIT_COMBINATION_NOTICE
  end
  if not choice then return nil end
  local ok, worn, why, told = pcall(VRFW.call_export, "VRFW", "KitCombination.WearFileChoice", key, choice)
  if ok and worn == true then return nil end
  info(string.format("the file's kit choice is not worn by %s: %s", tostring(key), tostring(ok and why or worn)))
  return ok and notices[told] or nil
end

--- CMND_BASICQOL_TEAM_FILE_EXPORT (team set[, save ticket[, the members' team records[, template]]]): true, file and
--- area (nil for a picked file); false and why. With `template` the file is that template's team, docked or not. The
--- kit design or the kit combination the team wears goes with it.
function TeamFile.Export(set, ticket, loadouts, template)
  local words, why = target_words(set, template)
  if not words then return false, tostring(why) end
  local needed, teams = {}, {}
  local records = unpack_loadouts(loadouts)
  local member_of = members_by_card(words)
  for team = 0, S.TEAMS - 1 do
    teams[#teams + 1] = team_to_file(needed, words, team, records, member_of)
  end
  if #teams == 0 then return false, "empty" end
  local key = template ~= nil and Templates.Key(template) or template == nil and Templates.LoadoutKey(set) or nil
  local design, combination = kit_choice_to_file(needed, key, words)
  return Files.write({
    kind = FILE_KIND,
    body = { version = BODY_VERSION, members_per_team = S.MEMBERS, teams = teams,
      kit_design = design, kit_combination = combination },
    name = teams[1].name,
    file_stem = "team_" .. tostring(template or Templates.OfDock(int(set, -1)) or 0),
    needed = needed,
    exporter = Header.exporter(),
    ticket = ticket,
  })
end

--- CMND_BASICQOL_TEAM_FILE_NAME (team set[, template]): the name of the shown team (or of the template), the area its
--- files go to, the folder the player sees for it and the extension of team files.
function TeamFile.Name(set, template)
  local words = target_words(set, template)
  local area = Files.area(FILE_KIND)
  return words and clean_name(team_name(words, 0)) or "", area, Files.shown_folder(area), Files.extension(FILE_KIND)
end

--- CMND_BASICQOL_TEAM_FILE_EMPTY (team set[, template]): true when the shown team (or the template) has no member and
--- no name.
function TeamFile.Empty(set, template)
  local words, why = target_words(set, template)
  if not words then return why == "empty" end
  return S.unused_set(words, 0) == true
end

--- CMND_BASICQOL_TEAM_FILE_LIST: the count of the area's team files (newest first) and the folder the player sees.
function TeamFile.List()
  local count, area = Files.list(FILE_KIND)
  return count, Files.shown_folder(area)
end

--- CMND_BASICQOL_TEAM_FILE_ENTRY (index): the file and its label.
function TeamFile.Entry(index)
  return Files.entry(FILE_KIND, index)
end

-- The read file: listed entry `index`, or the file of open pick `ticket` when there is one.
local function read_file(index, ticket)
  if ticket ~= nil then return Files.read_picked(FILE_KIND, ticket) end
  return Files.read(FILE_KIND, index)
end

--- CMND_BASICQOL_TEAM_FILE_CHECK (index[, open ticket]): true, checksum ok, missing mods text, team name and whether a
--- migration converted the file (tell the player once, then CMND_BASICQOL_TEAM_FILE_SEAL); false and why.
function TeamFile.Check(index, ticket)
  local read, why = read_file(index, ticket)
  if not read then return false, tostring(why) end
  local first = type(read.body.teams) == "table" and read.body.teams[1] or nil
  local team_name = type(first) == "table" and clean_name(first.name) or ""
  return true, read.checksum_ok, table.concat(read.missing, ", "), team_name, read.migrated
end

--- CMND_BASICQOL_TEAM_FILE_SEAL (index[, open ticket]): the migrated file is marked as told (VRFW.share.seal): true,
--- false when it had no mark; false and why.
function TeamFile.Seal(index, ticket)
  local sealed, why
  if ticket ~= nil then
    sealed, why = Files.seal_picked(FILE_KIND, ticket)
  else
    sealed, why = Files.seal(FILE_KIND, index)
  end
  if sealed == nil then return false, tostring(why) end
  return sealed
end

-- The handles of the save's players by chara_param id, each with its get order.
local function owned_players()
  local by_param = {}
  local ok, columns = pcall(VRFW.character.saved_columns, { "handle", "param", "get_order" })
  if not ok or type(columns) ~= "table" or type(columns.handle) ~= "table" then return by_param end
  for i, handle in ipairs(columns.handle) do
    local param = u32(columns.param[i])
    local list = by_param[param] or {}
    list[#list + 1] = { handle = handle, order = columns.get_order[i] or 0 }
    by_param[param] = list
  end
  return by_param
end

-- What the save's own docks already use: field offset -> id -> the item handle stored with it (0 when the field has none).
local function values_in_use()
  local in_use = { [FIELD.coach] = {}, [FIELD.formation] = {}, [FIELD.kit] = {}, [FIELD.emblem] = {}, [FIELD.tactics] = {} }
  for set = S.FIRST_DOCK, S.LAST_DOCK do
    local words = Templates.DockWords(set)
    for team = 0, words and S.TEAMS - 1 or -1 do
      local function field(offset) return words[word_at(team, offset)] end
      in_use[FIELD.coach][field(FIELD.coach)] = 0
      in_use[FIELD.formation][field(FIELD.formation)] = 0
      in_use[FIELD.emblem][field(FIELD.emblem)] = 0
      in_use[FIELD.kit][field(FIELD.kit)] = field(FIELD.kit_item)
      for k = 0, TACTIC_COUNT - 1 do
        in_use[FIELD.tactics][field(FIELD.tactics + k * 4)] = field(FIELD.tactic_items + k * 4)
      end
    end
  end
  return in_use
end

-- Writes file team `source` over team `team` of `words`: the members placed ({ handle, info, card, name }: the importer's
-- card and the file member's information), the members the save does not own, fields kept. Only the places are taken:
-- each placed card plays as the importer has him (a member's loadout and information describe the exporter's card; only
-- what a provider's `apply` takes is written back, after the dock: apply_member_info).
local function file_to_team(read, source, words, team, owned, in_use)
  local placed, skipped, kept = {}, {}, 0
  local function put(offset, value) words[word_at(team, offset)] = value end
  for slot = 0, S.MEMBERS - 1 do
    S.clear_member(words, 0, team, slot)
    words[S.wi(0, S.member_off(team, slot)) + NUMBER_WORD] = lshift(band(int(source.positions[slot + 1], 0), 0xFF), 16)
  end
  for k = 0, AURA_SLOT_COUNT * 2 - 1 do put(FIELD.aura_slots + k * 4, 0) end
  put(FIELD.captain_character, 0)
  put(FIELD.captain_handle, 0)
  local name_words = B.read_words(B.padded(clean_name(source.name), S.NAME_LEN), 0, S.NAME_LEN / 4)
  for k = 1, #name_words do words[word_at(team, FIELD.name) + k - 1] = name_words[k] end
  local handle_of_slot, taken = {}, {}
  for _, member in ipairs(type(source.member) == "table" and source.member or {}) do
    local slot = int(type(member) == "table" and member.slot, -1)
    if slot >= 0 and slot < S.MEMBERS and handle_of_slot[slot] == nil then
      local param = read.resolve("chara", member.chara)
      local name = type(member.chara) == "table" and type(member.chara.name) == "string" and member.chara.name or "?"
      local chosen
      for _, player in ipairs(owned[param] or {}) do
        if not taken[player.handle] and (chosen == nil or player.order == member.order) then chosen = player end
      end
      if chosen then
        taken[chosen.handle] = true
        handle_of_slot[slot] = chosen.handle
        local at = S.wi(0, S.member_off(team, slot))
        words[at] = chosen.handle
        words[at + NUMBER_WORD] = bor(band(int(member.number, 0), 0xFFFF), lshift(band(int(source.positions[slot + 1], 0), 0xFF), 16))
        placed[#placed + 1] = { handle = chosen.handle, info = member.info, card = param, name = name }
        if slot == int(source.captain, -1) then
          put(FIELD.captain_character, param)
          put(FIELD.captain_handle, chosen.handle)
        end
      else
        skipped[#skipped + 1] = { card = param, name = name }
      end
    end
  end
  for _, aura in ipairs(type(source.auras) == "table" and source.auras or {}) do
    local k, handle = int(aura.slot, 0) - 1, handle_of_slot[int(aura.member, -1)]
    local skill = read.resolve("move", aura)
    if k >= 0 and k < AURA_SLOT_COUNT and handle and skill ~= 0 then
      put(FIELD.aura_slots + k * 8, handle)
      put(FIELD.aura_slots + k * 8 + 4, skill)
    end
  end
  -- A coach, formation, kit, emblem or tactic is written only when one of the save's own teams already uses it.
  local function put_in_use(offset, item_offset, id_kind, reference)
    if type(reference) ~= "table" then return end
    local id = read.resolve(id_kind, reference)
    local item = id ~= 0 and in_use[offset >= FIELD.tactics and FIELD.tactics or offset][id] or nil
    if item == nil then
      kept = kept + 1
      return
    end
    put(offset, id)
    if item_offset then put(item_offset, item) end
  end
  put_in_use(FIELD.coach, nil, "chara", source.coach)
  put_in_use(FIELD.formation, nil, "formation", source.formation)
  put_in_use(FIELD.kit, FIELD.kit_item, "kit", source.kit)
  put_in_use(FIELD.emblem, nil, "emblem", source.emblem)
  for _, tactic in ipairs(type(source.tactics) == "table" and source.tactics or {}) do
    local k = int(type(tactic) == "table" and tactic.slot, 0) - 1
    if k >= 0 and k < TACTIC_COUNT then
      put_in_use(FIELD.tactics + k * 4, FIELD.tactic_items + k * 4, "tactic", tactic)
    end
  end
  return placed, skipped, kept
end

-- The names the game shows for file members `members` ({ card, name }), each character once, in the order of the file.
local function shown_names(members)
  local cards, seen = {}, {}
  for _, member in ipairs(members) do
    local key = member.card ~= 0 and member.card or member.name
    if not seen[key] then
      seen[key] = true
      cards[#cards + 1] = member
    end
  end
  local list = {}
  for _, member in ipairs(cards) do
    if member.card ~= 0 then list[#list + 1] = member.card end
  end
  local okl, lang = pcall(VRFW.files.game_language)
  if not okl or type(lang) ~= "string" or lang == "" then lang = VRFW.names.language(nil) end
  local okn, by_card = pcall(VRFW.names.shown_card_names, list, lang)
  if not okn then info("members' names not read: " .. tostring(by_card)) end
  by_card = okn and type(by_card) == "table" and by_card or {}
  local out = {}
  for _, member in ipairs(cards) do
    local name = by_card[member.card]
    out[#out + 1] = (type(name) == "string" and name ~= "") and name or member.name
  end
  return out
end

-- Writes back into the importer's placed cards what the [[VRFW.Share.MemberInfo]] providers' `apply` takes from each
-- member's information (the card look): the notices of the answers not applied, { { text = text key, names } } in the
-- order of the file, and how many answers were not applied.
local function apply_member_info(placed)
  local by_text, order, count = {}, {}, 0
  for _, member in ipairs(placed) do
    for _, refused in ipairs(Files.member_apply(FILE_KIND, member.handle, member.info)) do
      count = count + 1
      info(string.format("%s of %s not applied: %s", refused.field, member.name, refused.why))
      if refused.notice then
        if by_text[refused.notice] == nil then
          by_text[refused.notice] = {}
          order[#order + 1] = refused.notice
        end
        local list = by_text[refused.notice]
        list[#list + 1] = member
      end
    end
  end
  local notices = {}
  for _, text in ipairs(order) do notices[#notices + 1] = { text = text, names = shown_names(by_text[text]) } end
  return notices, count
end

-- Why the file body cannot be imported into this game's teams; nil when it can.
local function layout_problem(body)
  if int(body.members_per_team, -1) ~= S.MEMBERS or type(body.teams) ~= "table" then
    return "the file's team layout is not this game's"
  end
  for _, source in ipairs(body.teams) do
    if type(source) ~= "table" or type(source.positions) ~= "table" or #source.positions ~= S.MEMBERS then
      return "the file has no slot positions"
    end
  end
  return nil
end

--- CMND_BASICQOL_TEAM_FILE_APPLY (index, team set[, open ticket[, template]]): true, members placed, members skipped,
--- their shown names (each once), fields kept and the notices of member information not applied ({ { text = text key,
--- names } }); false and why. Of a member's data only what a provider's `apply` takes is written (the card look, when his
--- card has it). With `template` the file goes into that template, docked or not, as a new team (its own stable id).
--- The file's kit design (kept in the slot's designs) or kit combination is worn by the new team; the seventh result is
--- the text key of the notice when it could not be worn (nil when worn or the file has none).
function TeamFile.Apply(index, set, ticket, template)
  local read, why = read_file(index, ticket)
  if not read then return false, tostring(why) end
  local problem = layout_problem(read.body)
  if problem then return false, problem end
  local current, current_why = target_words(set, template, true)
  if not current then return false, tostring(current_why) end
  local words = S.copy_words(current)
  local owned, in_use = owned_players(), values_in_use()
  local placed, skipped, kept = {}, {}, 0
  for _, source in ipairs(read.body.teams) do
    local team = int(source.index, -1)
    if team >= 0 and team < S.TEAMS then
      local team_placed, team_skipped, team_kept = file_to_team(read, source, words, team, owned, in_use)
      kept = kept + team_kept
      for _, member in ipairs(team_placed) do placed[#placed + 1] = member end
      for _, member in ipairs(team_skipped) do skipped[#skipped + 1] = member end
    end
  end
  S.settle_positions(words, 0)
  S.recount(words, 0)
  local ok, key
  if template ~= nil then
    ok, key = Templates.WriteTemplate(template, words)
  else
    ok, key = Templates.WriteDock(set, words)
  end
  if not ok then return false, tostring(key) end
  local not_applied, refused = apply_member_info(placed)
  local kit_notice = wear_file_kit_choice(read, read.body, key, words)
  info(string.format("import %s into %s: %d member(s) placed, %d not owned, %d field(s) kept, %d member answer(s) not applied",
    read.file, template ~= nil and ("template " .. tostring(template)) or ("team set " .. tostring(set)), #placed, #skipped, kept, refused))
  return true, #placed, #skipped, shown_names(skipped), kept, not_applied, kit_notice
end
