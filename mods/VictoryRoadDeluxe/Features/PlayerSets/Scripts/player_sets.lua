-- Player sets: named builds of one player kept in the framework's team loadout store, per team
-- (docs/framework/team-loadout.md section 6); this script is their codec, their share files and the import of the old
-- per-player file. Commands in Features/PlayerSets/player_sets_feature.toml; the skill board's set list is their screen
-- (graft victoryroaddeluxe_skill_board, parts/player_sets.lua).

VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.PlayerSets = VictoryRoadDeluxe.PlayerSets or {}

local info, _, err = VRFW.logger("player sets")
local u32 = VRFW.ids.unsigned
local BuildClean = require "lib/build_clean"
local GameModeChange = require "lib/game_mode_change"
local ChangedMoves = require "lib/changed_set_moves"
local Files = VRFW.share

-- An id as 8 hex digits: the form of the store's handle keys and of the saved matches.
local function hex8(value)
  return string.format("%08X", u32(value))
end

-- The per-player file of the slot (versions 1-4: each player's sets for every team; version 5: moved into the store).
local OLD_SETS_FILE = "ss_player_sets.json"
local OLD_SETS_DONE_VERSION = 5
-- The slots of a set: the card loadout VictoryRoadDeluxe declares (Features/PlayerSets/card_loadout.toml). The commands'
-- positional values below are written for it (6 moves, Spirit, 5 equipment, 5 passives): another loadout needs a new
-- wire format of those commands, so a different one stops here.
local LOADOUT = VRFW.card_loadout.required("VictoryRoadDeluxe player sets")
assert(LOADOUT.moves == 6 and LOADOUT.equipment == 5 and LOADOUT.passives == 5,
  "VictoryRoadDeluxe player sets: the commands' values are written for 6 moves, 5 equipment and 5 passives, not the card loadout " .. tostring(LOADOUT.key))
local MOVE_SLOTS, EQUIP_SLOTS_COUNT, PASSIVE_SLOTS = LOADOUT.moves, LOADOUT.equipment, LOADOUT.passives
local NAME_MAX = 40
-- The values after `handle, name` in ENCODE: the moves, Spirit, the equipment, custom passive, the passives, the configured
-- passives, role.
local ENCODE_VALUES = MOVE_SLOTS + 1 + EQUIP_SLOTS_COUNT + 1 + PASSIVE_SLOTS * 2 + 1
-- The roles a set keeps: 0 none, 1 coach, 2 manager.
local ROLE_LAST = 2
local FILE_KIND = "character"
-- The equipment kinds of the five equipment slots, in slot order (the share file's keys).
local EQUIP_SLOTS = { "shoes", "misanga", "pendant", "special", "costume" }

local function integer_of(value) return VRFW.value.integer(value, nil) end

local layout_said = false
-- Sets per page, pages and slots of each team (options.toml [config.player_sets]); 1, 1, 0 and one error without them.
local function set_layout()
  local per = integer_of(VRFW.config("player_sets.sets_per_page"))
  local slots = integer_of(VRFW.config("player_sets.slots"))
  if per == nil or slots == nil or per < 1 or slots < 0 then
    if not layout_said then
      layout_said = true
      err("config [player_sets] needs sets_per_page >= 1 and slots >= 0 (read " .. tostring(per) .. ", " .. tostring(slots) .. ")")
    end
    return 1, 1, 0
  end
  return per, math.max(1, math.ceil(slots / per)), slots
end

-- The area of the player's export folder the share files go to (options.toml [config.player_sets] export_area).
local function export_area()
  local area = VRFW.config("player_sets.export_area")
  if type(area) ~= "string" or area == "" then
    err("config [player_sets] needs export_area")
    return "vrmod/characters"
  end
  return area
end

-- `text` without control characters and without the brackets of the game's text tags, at most NAME_MAX characters.
local function clean_name(text)
  if type(text) ~= "string" then return "" end
  local out, count, i, length = {}, 0, 1, #text
  while i <= length and count < NAME_MAX do
    local byte = text:byte(i)
    local width = byte < 0x80 and 1 or byte >= 0xF0 and 4 or byte >= 0xE0 and 3 or byte >= 0xC0 and 2 or 1
    local character = text:sub(i, i + width - 1)
    local code_point
    if width == 1 then
      code_point = byte
    elseif width == 2 then
      code_point = (byte % 0x20) * 64 + ((text:byte(i + 1) or 0x80) % 0x40)
    end
    i = i + width
    local control = code_point and (code_point < 0x20 or (code_point >= 0x7F and code_point <= 0x9F))
    if not control and character ~= "[" and character ~= "]" then
      out[#out + 1] = character
      count = count + 1
    end
  end
  return table.concat(out)
end

-- The chara_param id of saved player `handle`, nil when the handle answers no saved record.
local function param_of(handle)
  local ok, record = pcall(VRFW.character.record, u32(handle))
  if not ok or type(record) ~= "table" or record.param == nil then return nil end
  return u32(record.param)
end

-- The miximax part of a set file (owner 2026-12-21, rule 10 of docs/plans/bank-sets.md 5b): the partner by his card
-- (a chara reference, so a mod's card resolves on another install) and his stable card id, his name, and the moves he
-- passes on; nil when `partner` is no saved card.
local function miximax_part(needed, partner, name, moves)
  local param = param_of(partner)
  if not param then return nil end
  local part = { partner = Files.reference(needed, "chara", "miximax", param), name = clean_name(name),
    id = VRFW.save.card_keys.of(partner), moves = {} }
  for _, m in ipairs(moves) do
    if u32(m) ~= 0 then part.moves[#part.moves + 1] = Files.reference(needed, "move", "miximax", m) end
  end
  return part
end

-- The importer's bank card of partner card `param` for base `base`: the card with the file's stable id `id` when it is
-- a card of that partner here, else his first card in the bank (the lowest get order); nil when the bank holds none.
local function partner_card(param, id, base)
  local Keys = VRFW.save.card_keys
  local own = Keys.handle(id)
  if own ~= nil and own ~= base and param_of(own) == param then return own end
  local prefix = string.format("%08X:", param)
  local best, best_order
  for card_id, handle in pairs(Keys.handles()) do
    if card_id:sub(1, #prefix) == prefix and handle ~= base then
      local order = tonumber(card_id:sub(#prefix + 1))
      if order ~= nil and (best_order == nil or order < best_order) then best, best_order = handle, order end
    end
  end
  return best
end

local function hex_list(values)
  local out = {}
  for k, v in ipairs(values) do out[k] = hex8(v) end
  return "[" .. table.concat(out, ", ") .. "]"
end

local function id_list(values, count)
  local out = {}
  for k = 1, count do out[k] = u32(type(values) == "table" and tonumber(values[k]) or 0) end
  return out
end

-- The moves of mods that are not installed, as a build keeps them (BuildClean.without_missing); nil when `j` holds none.
local function away_from(j)
  if type(j) ~= "table" then return nil end
  return { moves = id_list(j.moves, MOVE_SLOTS), learned = type(j.learned) == "string" and j.learned or "" }
end

local change_carrier_id = nil
-- The change mode's Mix move (the Spirit part's; 0 while it declares none).
local function change_carrier()
  if change_carrier_id == nil then
    local ok, _, _, id = pcall(VRFW.call_script, "VictoryRoadDeluxe.ChangeMode.On")
    if not ok then return 0 end
    change_carrier_id = u32(id or 0)
  end
  return change_carrier_id
end

-- The change partner (a card id) a build with Mix move `mix` keeps: `id`, nil when its Mix holds no change mode.
local function change_partner(mix, id)
  if type(id) ~= "string" or id == "" or (mix or 0) == 0 or mix ~= change_carrier() then return nil end
  return id
end

-- The parts of a build that could not be put on the player ({ [part] = what he wears in its place, as text }); nil when none.
local function pending_from(j)
  local out = {}
  for part, worn in pairs(type(j) == "table" and j or {}) do
    if type(part) == "string" and part:match("^[%w_]+$") and type(worn) == "string" then out[part] = worn end
  end
  return next(out) ~= nil and out or nil
end

-- The pending parts as the one text of the codec commands: "<part>=<worn>" joined by "\29".
local function pending_text(pending)
  local parts = {}
  for part, worn in pairs(pending or {}) do parts[#parts + 1] = part .. "=" .. worn end
  table.sort(parts)
  return table.concat(parts, "\29")
end

local function pending_of_text(text)
  local out = {}
  for entry in tostring(text or ""):gmatch("[^\29]+") do
    local part, worn = entry:match("^([^=]+)=(.*)$")
    if part ~= nil then out[part] = worn end
  end
  return pending_from(out)
end

-- A stored set (the JSON the store keeps) as the set table. The stored format names the Spirit `hiper`: sets written
-- since CharacterReforged read unchanged. `mix` nil = a set written before 2026-12-15, when an empty Mix was left out: its
-- Mix may still take the game's mode change of the card (RewriteBuild); a set written since says 0. `partial` true = a set
-- of an earlier version, which did not keep every part: the parts it lacks and its empty equipment slots are the ones the
-- player wears when he is first dressed in it (100_victoryroaddeluxe_card_builds.lua completes it then).
local function set_from_json(j)
  if type(j) ~= "table" then return nil end
  local set = {
    name = type(j.name) == "string" and j.name or "",
    moves = id_list(j.moves, MOVE_SLOTS),
    spirit = u32(tonumber(j.hiper) or 0),
    equip = id_list(j.equip, EQUIP_SLOTS_COUNT),
    sixsense = u32(tonumber(j.sixsense) or 0),
    mix = j.mix ~= nil and u32(tonumber(j.mix) or 0) or nil,
  }
  if type(j.passives) == "table" then set.passives = id_list(j.passives, PASSIVE_SLOTS) end
  if type(j.passive_cfg) == "table" then set.passive_cfg = id_list(j.passive_cfg, PASSIVE_SLOTS) end
  -- the staff layout's choices (a build kept since 2026-12-18): `passive_cfg` is then the player layout's; a text
  -- without it is older, its `passive_cfg` the choices of the layout of his own kind then
  if type(j.passive_cfg_staff) == "table" then set.passive_cfg_staff = id_list(j.passive_cfg_staff, PASSIVE_SLOTS) end
  if tonumber(j.role) then set.role = integer_of(j.role) end
  if tonumber(j.kit) then set.kit = u32(tonumber(j.kit)) end
  if type(j.training) == "string" and j.training:match("^[-%d,]+$") then
    set.training, set.training_pos = j.training, integer_of(j.training_pos) or 0
  end
  if type(j.learned) == "string" and j.learned:match("^[%x;]*$") then set.learned = j.learned end
  set.away = away_from(j.away)
  set.pending = pending_from(j.pending)
  if type(j.look) == "string" then set.look = j.look end
  if type(j.powers) == "string" and j.powers:match("^[%x=;]*$") then set.powers = j.powers end
  if j.partial == true then set.partial = true end
  if type(j.change) == "string" and j.change ~= "" then set.change = j.change end
  return set
end

-- The sets of one player of the old file: a JSON list (null = empty) or an object keyed "1".."N".
local function sets_from_json(value)
  local sets = {}
  if type(value) ~= "table" then return sets end
  for key, j in pairs(value) do
    local index = type(key) == "number" and key or tonumber(key)
    if index and index >= 1 and index == math.floor(index) then
      local set = set_from_json(j)
      if set then set.partial = true end
      sets[index] = set
    end
  end
  return sets
end

local function set_to_json(set)
  local j = { name = set.name, moves = set.moves, hiper = set.spirit, mix = set.mix, equip = set.equip, sixsense = set.sixsense }
  if set.passives then j.passives = set.passives end
  if set.passive_cfg then j.passive_cfg = set.passive_cfg end
  if set.passive_cfg_staff then j.passive_cfg_staff = set.passive_cfg_staff end
  if set.role then j.role = set.role end
  if set.kit and set.kit ~= 0 then j.kit = set.kit end
  if set.training then
    j.training = set.training
    if (set.training_pos or 0) ~= 0 then j.training_pos = set.training_pos end
  end
  if set.learned then j.learned = set.learned end
  if set.away then j.away = set.away end
  if set.pending and next(set.pending) ~= nil then j.pending = set.pending end
  if set.look then j.look = set.look end
  if set.powers and set.powers ~= "" then j.powers = set.powers end
  if set.partial then j.partial = true end
  j.change = change_partner(set.mix, set.change)
  return j
end

-- The version of the moves a build text holds: a text without it is older than the set moves that gave way to others
-- (VictoryRoadDeluxe.ChangedSetMove), which change in it once (take_changed_moves).
local MOVES_VERSION = 2

-- The set moves of `set`, a build of card `param`, that gave way to others in its learn list: the new ones take their slots
-- and their chosen powers. Answers whether anything changed.
local function take_changed_moves(set, param)
  local holds = false
  for _, move in ipairs(set.moves) do holds = holds or ChangedMoves.is_before(move) end
  local changed = holds and ChangedMoves.of(param)
  if not changed then return false end
  local slots = {}
  for k, move in ipairs(set.moves) do slots[k] = move end
  if not ChangedMoves.in_list(changed, set.moves) then return false end
  for k, move in ipairs(slots) do
    if set.moves[k] ~= move and set.powers then
      set.powers = set.powers:gsub("%x+", function(word)
        return u32(tonumber(word, 16) or 0) == move and #word == 8 and hex8(set.moves[k]) or nil
      end)
    end
  end
  return true
end

-- The text the store keeps for a set: its JSON with the player's chara_param id.
local function set_text(param_id, set)
  local j = set_to_json(set)
  j.param_id, j.moves_version = param_id, MOVES_VERSION
  return VRFW.json.encode(j)
end

-- The one comparison of a saved set and a build (the page search and the «current» mark): moves, Spirit, equipment and
-- custom passive, plus the Mix, the configured passives and the role each when `keep` names it.
local function match_of(set, keep)
  local parts = { hex_list(set.moves), hex8(set.spirit), hex_list(set.equip), hex8(set.sixsense) }
  if keep.mix then parts[#parts + 1] = "x" .. hex8(set.mix or 0) end
  if keep.cfg then parts[#parts + 1] = "c" .. hex_list(set.passive_cfg) end
  if keep.role then parts[#parts + 1] = "r" .. tostring(set.role) end
  return table.concat(parts, "|")
end

-- A saved set's match: a set without a Mix, configured passives or role fits any of them.
local function saved_match(set)
  return match_of(set, { mix = (set.mix or 0) ~= 0, cfg = set.passive_cfg ~= nil, role = set.role ~= nil })
end

local function describe(handle, set)
  return string.format("%s set %q moves %s spirit %s mix %s equip %s custom passive %s passives %s configured %s staff %s role %s training %s look %s powers %s pending %s",
    hex8(handle), set.name, hex_list(set.moves), hex8(set.spirit), hex8(set.mix or 0), hex_list(set.equip),
    hex8(set.sixsense), set.passives and hex_list(set.passives) or "none",
    set.passive_cfg and hex_list(set.passive_cfg) or "none",
    set.passive_cfg_staff and hex_list(set.passive_cfg_staff) or "none", tostring(set.role), tostring(set.training or "none"),
    tostring(set.look or "none"), tostring(set.powers or "none"),
    set.pending and pending_text(set.pending):gsub("\29", " ") or "none")
end

--- CMND_VICTORYROADDELUXE_PLAYER_SET_PAGES () -> sets per page, pages, slots of each team.
function VictoryRoadDeluxe.PlayerSets.Pages()
  return set_layout()
end

--- CMND_VICTORYROADDELUXE_PLAYER_SET_AREA () -> the area the share files go to.
function VictoryRoadDeluxe.PlayerSets.Area()
  return export_area()
end

-- The build of player `h` named `name` from PLAYER_SET_ENCODE's positional values `raw`: the text the store keeps, its
-- match and the set; nil when the handle has no saved player.
local function encode_set(h, name, raw)
  local param_id = param_of(h)
  if not param_id then return nil end
  local values = {}
  for k = 1, ENCODE_VALUES + 2 do
    if type(raw[k]) == "number" then values[k] = integer_of(raw[k]) end
  end
  local function id(k) return values[k + 1] and u32(values[k + 1]) or 0 end
  local set = { name = clean_name(name), moves = {}, equip = {} }
  for k = 0, 5 do set.moves[k + 1] = id(k) end
  set.spirit = id(6)
  for k = 0, 4 do set.equip[k + 1] = id(7 + k) end
  set.sixsense = id(12)
  if values[14] ~= nil then
    set.passives, set.passive_cfg = {}, {}
    for k = 0, PASSIVE_SLOTS - 1 do
      set.passives[k + 1] = id(13 + k)
      set.passive_cfg[k + 1] = id(13 + PASSIVE_SLOTS + k)
    end
  end
  local role = values[ENCODE_VALUES]
  if role and role >= 0 and role <= ROLE_LAST then set.role = role end
  local kit = values[ENCODE_VALUES + 1]
  if kit and kit ~= 0 then set.kit = u32(kit) end
  set.mix = id(ENCODE_VALUES + 1)
  local split = raw[ENCODE_VALUES + 3]
  if type(split) == "string" and split:match("^[-%d,]+$") then
    set.training, set.training_pos = split, integer_of(raw[ENCODE_VALUES + 4]) or 0
  end
  local learned = raw[ENCODE_VALUES + 5]
  if type(learned) == "string" and learned:match("^[%x;]*$") then set.learned = learned end
  local look = raw[ENCODE_VALUES + 6]
  if type(look) == "string" then set.look = look end
  local powers = raw[ENCODE_VALUES + 7]
  if type(powers) == "string" and powers:match("^[%x=;]*$") then set.powers = powers end
  if set.passives ~= nil and type(raw[ENCODE_VALUES + 8]) == "number" then
    set.passive_cfg_staff = {}
    for k = 1, PASSIVE_SLOTS do set.passive_cfg_staff[k] = u32(integer_of(raw[ENCODE_VALUES + 7 + k]) or 0) end
  end
  local after_staff = ENCODE_VALUES + 7 + PASSIVE_SLOTS
  set.pending = pending_of_text(raw[after_staff + 1])
  if type(raw[after_staff + 2]) == "string" and raw[after_staff + 2] ~= "" then
    local ok, away = pcall(VRFW.json.decode, raw[after_staff + 2])
    if ok then set.away = away_from(away) end
  end
  if raw[after_staff + 3] == 1 then set.partial = true end
  if type(raw[after_staff + 4]) == "string" then set.change = raw[after_staff + 4] end
  return set_text(param_id, set), saved_match(set), set
end

--- CMND_VICTORYROADDELUXE_PLAYER_SET_ENCODE (handle, name, m1..m6, spirit, e1..e5, custom passive[, p1..p5, c1..c5,
--- role, kit, mix, training split "d0,...,d8", training position, learned moves "MOVE;..." in hex, card look (worn
--- card skin key, "" = the card's own look), chosen technique powers "MOVE=N;..." (hex moves), s1..s5, pending parts
--- "<part>=<worn>" joined by "\29", moves put away (the text DECODE answers), 1 = a partial set, change partner's card id]) -> the text the store
--- keeps and its match; false, "" when the handle has no saved player. c1..c5 are the player layout's passive choices and
--- s1..s5 the staff layout's (both kept with the passives; a text without s1..s5 keeps c1..c5 as his own kind's).
function VictoryRoadDeluxe.PlayerSets.Encode(handle, name, ...)
  local h = u32(handle)
  local text, match, set = encode_set(h, name, { ... })
  if not text then return false, "" end
  info("encode " .. describe(h, set))
  return text, match
end

-- One value of a packed text: "n<number>" a number, "s<text>" a text, "" none.
local function unpacked_value(field)
  local kind, rest = field:sub(1, 1), field:sub(2)
  if kind == "n" then return tonumber(rest) end
  if kind == "s" then return rest end
  return nil
end

--- CMND_VICTORYROADDELUXE_PLAYER_SET_ENCODE_MANY (players: per player "<hex handle>\31s<name>\31<value>..." with the
--- values of PLAYER_SET_ENCODE as "n<number>" / "s<text>" / "" for none, joined by "\30") -> per player
--- "<hex handle>\31<text>\31<match>" joined by "\30" (a player with no saved record left out), how many: a team's
--- builds in one call and one log line.
function VictoryRoadDeluxe.PlayerSets.EncodeMany(players)
  local out = {}
  for entry in tostring(players or ""):gmatch("[^\30]+") do
    local fields = {}
    for field in (entry .. "\31"):gmatch("([^\31]*)\31") do fields[#fields + 1] = field end
    local h = tonumber(fields[1] or "", 16)
    if h ~= nil then
      local raw = {}
      for k = 3, #fields do raw[k - 2] = unpacked_value(fields[k]) end
      local text, match = encode_set(u32(h), unpacked_value(fields[2] or "") or "", raw)
      if text then out[#out + 1] = fields[1] .. "\31" .. text .. "\31" .. match end
    end
  end
  info(string.format("encode %d player(s) in one call", #out))
  return table.concat(out, "\30"), #out
end

--- CMND_VICTORYROADDELUXE_PLAYER_SET_DECODE (text, handle) -> true, name, moves, spirit, equip, custom passive,
--- passives | false, configured | false, role | -1, kit, mix, training split | "", training position, learned moves | nil,
--- card look | nil, chosen technique powers | nil, staff configured | false (false: a build kept before 2026-12-18,
--- whose configured are his own kind's), pending parts "<part>=<worn>" joined by "\29" ("" = every part is on him),
--- moves put away because their mod is not installed (an opaque text for ENCODE, "" = none), true for a partial set (one of
--- an earlier version, to be completed with what he wears), the card id of its change partner | nil; false, "" when the text is no set of this player.
function VictoryRoadDeluxe.PlayerSets.Decode(text, handle)
  local param_id = param_of(handle)
  if not param_id or type(text) ~= "string" then return false, "" end
  local ok, j = pcall(VRFW.json.decode, text)
  if not ok or type(j) ~= "table" or u32(integer_of(j.param_id) or 0) ~= param_id then return false, "" end
  local set = (set_from_json(j))
  return true, set.name, set.moves, set.spirit, set.equip, set.sixsense, set.passives or false, set.passive_cfg or false,
    set.role or -1, set.kit or 0, set.mix or 0, set.training or "", set.training_pos or 0, set.learned, set.look, set.powers,
    set.passive_cfg_staff or false, pending_text(set.pending), set.away and VRFW.json.encode(set.away) or "",
    set.partial == true, set.change
end

-- Build text `text` of player `handle` read as a set; nil when it is no build of his.
local function own_set(text, handle)
  local param_id = param_of(u32(handle))
  if not param_id or type(text) ~= "string" or text == "" then return nil end
  local ok, j = pcall(VRFW.json.decode, text)
  if not ok or type(j) ~= "table" or u32(integer_of(j.param_id) or 0) ~= param_id then return nil end
  return set_from_json(j), param_id
end

--- The training split "d0,...,d8" build text `text` of player `handle` keeps ("" = untrained); nil when the text is no
--- build of his. Read by the miximax stat transfer for the partner set a pair locks.
function VictoryRoadDeluxe.PlayerSets.Training(text, handle)
  local set = own_set(text, handle)
  return set ~= nil and (set.training or "") or nil
end

--- The move on the Mix slot build text `text` of player `handle` keeps (0 = none); nil when the text is no build of his.
--- Read by the partner locks: a pair holds while the Mix slot of the base's set holds its carrier.
function VictoryRoadDeluxe.PlayerSets.Mix(text, handle)
  if text == "" then return param_of(u32(handle)) and 0 or nil end
  local set = own_set(text, handle)
  return set ~= nil and (set.mix or 0) or nil
end

--- Build text `text` of player `handle` with move `mix` on its Mix slot (0 = empty): the new text and its match; nil when
--- the text is no build of his.
function VictoryRoadDeluxe.PlayerSets.WithMix(text, handle, mix)
  local set, param_id = own_set(text, handle)
  if set == nil then return nil end
  set.mix = u32(mix or 0)
  if set.pending then set.pending.mix, set.pending.change = nil, nil end
  return set_text(param_id, set), saved_match(set)
end

--- [[VRFW.TeamLoadout.Field]] rewriter (exported): build text `text` with every move whose mod is gone put away
--- (one whose mod is back, put back), its set moves that gave way to others changed once (VictoryRoadDeluxe.ChangedSetMove) and, in a text that never said its Mix (`mix` nil), the game's mode change of its card (owner 2026-12-15), the partner stored for card id `card_id` in one whose change mode names none, and its match; nil when nothing
--- changes or the text is no build. One notice when a move was taken off, once per move. The skill table that could not be read takes nothing off
--- (VRFW.move_kinds.exists).
function VictoryRoadDeluxe.RewriteBuild(text, card_id)
  local ok, j = pcall(VRFW.json.decode, text)
  if not ok or type(j) ~= "table" then return nil end
  local read = set_from_json(j)
  local param = integer_of(j.param_id) or 0
  local took = (tonumber(j.moves_version) or 1) < MOVES_VERSION and take_changed_moves(read, param)
  local set, removed, back = BuildClean.without_missing(read, VRFW.move_kinds.exists)
  local partner = nil
  if set.change == nil and (set.mix or 0) ~= 0 and set.mix == change_carrier() then
    local okp, id = pcall(VRFW.call_script, "VictoryRoadDeluxe.ChangeMode.StoredPartner", card_id)
    partner = okp and change_partner(set.mix, id) or nil
  end
  local mode = set.mix == nil and GameModeChange.of(param) or 0
  if mode == set.spirit then mode = 0 end
  if removed == 0 and back == 0 and mode == 0 and not took and partner == nil then return nil end
  local card = hex8(param)
  if took then info(string.format("build of card %s: its set moves that changed give way to the new ones", card)) end
  if mode ~= 0 then
    set.mix = mode
    info(string.format("build of card %s: its empty Mix takes the game's mode change %s", card, hex8(mode)))
  end
  if partner ~= nil then
    set.change = partner
    info(string.format("build of card %s: its change mode names its partner %s", card, partner))
  end
  if back > 0 then info(string.format("build of card %s: %d move(s) back with their mod", card, back)) end
  if removed > 0 then
    info(string.format("build of card %s: %d move(s) of a mod that is gone put away", card, removed))
    local gone = { set.away.learned }
    for _, m in ipairs(set.away.moves) do gone[#gone + 1] = hex8(m) end
    pcall(VRFW.call_script, "VictoryRoadDeluxe.PartnerGone.QueueMovesRemoved", table.concat(gone, ";"))
  end
  return set_text(param, set), saved_match(set)
end

--- [[VRFW.TeamLoadout.Field]] converter (exported) of the build a team slot kept up to 0.3.1, the record line
--- `CharacterReforged.player_set` = "m:<6 moves>;h:<Spirit>;x:<Mix>;s:<custom passive>;c:<5 passive choices>;r:<role>" (ids
--- in hex): the build text and match of card `card` (card id "<chara_param hex>:<n>"), nil when the line holds no build.
--- That version kept no equipment, training or learned moves per team, so the set is partial; a Mix it did not hold is
--- not said (set_from_json).
function VictoryRoadDeluxe.FormerBuild(line, card)
  local param = tonumber(tostring(card):match("^(%x+):") or "", 16)
  local part = {}
  for key, value in tostring(line):gmatch("(%a):([^;]*)") do part[key] = value end
  if param == nil or part.m == nil then return nil end
  local function hex_ids(text, count)
    local out = {}
    for word in tostring(text or ""):gmatch("[^,]+") do out[#out + 1] = tonumber(word, 16) or 0 end
    return id_list(out, count)
  end
  local mix = hex_ids(part.x, 1)[1]
  local set = { name = "", moves = hex_ids(part.m, MOVE_SLOTS), spirit = hex_ids(part.h, 1)[1], mix = mix ~= 0 and mix or nil,
    equip = id_list(nil, EQUIP_SLOTS_COUNT), sixsense = hex_ids(part.s, 1)[1], passives = id_list(nil, PASSIVE_SLOTS),
    passive_cfg = hex_ids(part.c, PASSIVE_SLOTS), partial = true }
  local role = integer_of(part.r)
  if role and role >= 0 and role <= ROLE_LAST then set.role = role end
  take_changed_moves(set, param)
  return set_text(param, set), saved_match(set)
end

--- CMND_VICTORYROADDELUXE_PLAYER_SET_MATCH (m1..m6, spirit, e1..e5, custom passive, mix[, c1..c5], role | -1) -> every
--- saved match this build fits, one per line.
function VictoryRoadDeluxe.PlayerSets.Match(...)
  local v = { ... }
  local set = { moves = {}, equip = {} }
  for k = 1, 6 do set.moves[k] = u32(tonumber(v[k]) or 0) end
  set.spirit = u32(tonumber(v[7]) or 0)
  for k = 1, 5 do set.equip[k] = u32(tonumber(v[7 + k]) or 0) end
  set.sixsense = u32(tonumber(v[13]) or 0)
  set.mix = u32(tonumber(v[14]) or 0)
  if tonumber(v[15]) ~= nil then set.passive_cfg = id_list({ v[15], v[16], v[17], v[18], v[19] }, PASSIVE_SLOTS) end
  local role = integer_of(v[20])
  if role and role >= 0 then set.role = role end
  local keys = {}
  for _, cfg in ipairs(set.passive_cfg and { true, false } or { false }) do
    for _, with_role in ipairs(set.role and { true, false } or { false }) do
      keys[#keys + 1] = match_of(set, { mix = true, cfg = cfg, role = with_role })
      keys[#keys + 1] = match_of(set, { mix = false, cfg = cfg, role = with_role })
    end
  end
  return table.concat(keys, "\n")
end

-- The old per-player file of the slot. Reading a version 1-4 file keeps its sets as `pending`; once the game holds the
-- slot's players they become sets of their cards (import_old_sets) and version 5 is written, with the game's save.
local OLD_SETS = VRFW.save.doc.new(OLD_SETS_FILE, {
  version = OLD_SETS_DONE_VERSION,
  stage = true,
  log = "player sets",
  default = function() return { version = OLD_SETS_DONE_VERSION } end,
  migrate = function(j, slot)
    local players, count = {}, 0
    if type(j.players) == "table" then
      for key, entry in pairs(j.players) do
        if type(key) == "string" and type(entry) == "table" then
          players[key] = { param_id = integer_of(entry.param_id) or 0, sets = sets_from_json(entry.sets) }
          count = count + 1
        end
      end
    end
    info(string.format("slot %s: %s version %s -> %d: the sets of %d player(s) go to the team loadout store",
      tostring(slot), OLD_SETS_FILE, tostring(j.version), OLD_SETS_DONE_VERSION, count))
    return { version = OLD_SETS_DONE_VERSION, pending = players }
  end,
})

-- The old file's sets as lines for VRFW's TeamLoadout.BuildImport and their count; a player whose handle is another
-- card's now is left out.
local function old_sets_pack(pending)
  local lines, gone = {}, 0
  for key, entry in pairs(pending) do
    local h = tonumber(key, 16)
    if h and param_of(h) == u32(entry.param_id) then
      for index, set in pairs(entry.sets) do
        take_changed_moves(set, u32(entry.param_id))
        lines[#lines + 1] = string.format("%s\t%d\t%s\t%s", hex8(h), index, set_text(u32(entry.param_id), set), saved_match(set))
      end
    else
      gone = gone + 1
    end
  end
  table.sort(lines)
  return table.concat(lines, "\n"), #lines, gone
end

-- The sets of the old per-player file become sets of their cards in the team loadout store, once per slot; the file
-- stays as it is while the store cannot keep them.
local function import_old_sets()
  local doc, slot = OLD_SETS:get()
  if type(doc) ~= "table" or type(doc.pending) ~= "table" then return end
  local pack, count, gone = old_sets_pack(doc.pending)
  local written, kept, saved = 0, 0, true
  if count > 0 then written, kept, saved = VRFW.call_export("VRFW", "TeamLoadout.BuildImport", pack) end
  if saved ~= true then return end
  doc.pending = nil
  local ok, where = OLD_SETS:put(doc, slot)
  info(string.format("slot %s: old player sets moved into the team loadout store (%d written, %d there already or without a free set slot, %d player(s) who left); %s",
    tostring(slot), written, kept, gone, ok and "marked as moved" or ("not marked: " .. tostring(where))))
end

VRFW.on("save:loaded:post", function()
  local ok, why = pcall(import_old_sets)
  if not ok then err("old player sets not moved: " .. tostring(why)) end
  return nil
end)

local function own_id()
  return VRFW.mod or "VictoryRoadDeluxe"
end

local function own_version()
  local ok, manifest = pcall(VRFW.files.toml, "mod.toml")
  return ok and type(manifest) == "table" and type(manifest.version) == "string" and manifest.version or "?"
end

--- CMND_VICTORYROADDELUXE_PLAYER_SET_EXPORT (handle, player name, level, m1..m6, spirit, e1..e5, custom passive, role,
--- set name, p1..p5, c1..c5, kit, mix, save ticket | nil[, s1..s5][, partner, partner name, pm1, pm2]) -> true, file,
--- area | false, why. c1..c5 are the player layout's passive choices, s1..s5 the staff layout's (file key
--- `passive_cfg_staff`; without them the file keeps one list, read as the choices of his own kind). `partner` is the
--- card of the set's miximax (nil or 0 = none) and pm1, pm2 the moves he passes on.
function VictoryRoadDeluxe.PlayerSets.Export(handle, player_name, level, ...)
  local h = u32(handle)
  local param_id = param_of(h)
  if not param_id then return false, "no saved player for handle " .. hex8(h) end
  local values = { ... }
  local needed = {}
  local me = own_id()
  local set = { moves = {}, equip = {} }
  for k = 1, 6 do
    local id = u32(values[k] or 0)
    if id ~= 0 then
      local entry = Files.reference(needed, "move", "moves", id)
      entry.slot = k
      set.moves[#set.moves + 1] = entry
    end
  end
  for t = 1, 5 do
    local id = u32(values[7 + t] or 0)
    if id ~= 0 then set.equip[EQUIP_SLOTS[t]] = Files.reference(needed, "item", "items", id) end
  end
  if next(set.equip) == nil then set.equip = nil end   -- an empty table would be written as `[]`
  local sixsense = u32(values[13] or 0)
  if sixsense ~= 0 then set.sixsense = Files.reference(needed, "item", "items", sixsense) end
  local set_name = type(values[15]) == "string" and clean_name(values[15]) or ""
  if set_name ~= "" then set.name = set_name end
  local passives, configured = {}, {}
  for k = 1, PASSIVE_SLOTS do
    local id, chosen = u32(values[15 + k] or 0), u32(values[20 + k] or 0)
    if id ~= 0 then
      local entry = Files.reference(needed, "passive", "passives", id)
      entry.slot = k
      passives[#passives + 1] = entry
    end
    if chosen ~= 0 then
      local entry = Files.reference(needed, "passive", "passives", chosen)
      entry.slot = k
      configured[#configured + 1] = entry
    end
  end
  if #passives > 0 then set.passives = passives end
  if #configured > 0 then set.passive_cfg = configured end
  if values[29] ~= nil then
    -- the staff layout's choices: kept even when all are defaults, so the file says it holds both lists
    local staff = {}
    for k = 1, PASSIVE_SLOTS do
      local chosen = u32(values[28 + k] or 0)
      if chosen ~= 0 then
        local entry = Files.reference(needed, "passive", "passives", chosen)
        entry.slot = k
        staff[#staff + 1] = entry
      end
    end
    set.passive_cfg_staff = staff
    if set.passive_cfg == nil then set.passive_cfg = {} end
  end
  local kit = u32(values[26] or 0)
  if kit ~= 0 then set.kit = Files.reference(needed, "kit", "kits", kit) end
  -- This mod's parts of a set: the Spirit, the Mix and the role.
  local mine = {}
  local spirit = u32(values[7] or 0)
  if spirit ~= 0 then mine.aura = Files.reference(needed, "move", "aura", spirit) end
  local mix = u32(values[27] or 0)
  if mix ~= 0 then mine.mix = Files.reference(needed, "move", "mix", mix) end
  local role = integer_of(values[14])
  if role and role >= 0 and role <= ROLE_LAST then mine.role = role end
  local mix_at = 29 + PASSIVE_SLOTS   -- the miximax values after s1..s5
  if u32(values[mix_at] or 0) ~= 0 then
    mine.miximax = miximax_part(needed, u32(values[mix_at]), values[mix_at + 1], { values[mix_at + 2], values[mix_at + 3] })
  end
  if next(mine) ~= nil then
    set.mods = { [me] = mine }
    local parts = {}
    for part in pairs(mine) do parts[#parts + 1] = part end
    Files.need(needed, me, own_version(), parts)
  end
  local character = Files.reference(needed, "chara", "characters", param_id)
  character.name = clean_name(player_name)
  character.level = integer_of(level)
  character.set = set
  return Files.write({
    kind = FILE_KIND,
    body = character,
    name = set_name ~= "" and (character.name .. " - " .. set_name) or character.name,
    file_stem = "player_" .. hex8(param_id),
    needed = needed,
    area = export_area(),
    exporter = me .. "@" .. own_version(),
    ticket = values[28],
  })
end

--- CMND_VICTORYROADDELUXE_PLAYER_SET_IMPORT_LIST () -> count, area (the area's player set files, newest first).
function VictoryRoadDeluxe.PlayerSets.ImportList()
  return Files.list(export_area(), FILE_KIND)
end

--- CMND_VICTORYROADDELUXE_PLAYER_SET_IMPORT_ENTRY (i) -> file, label.
function VictoryRoadDeluxe.PlayerSets.ImportEntry(index)
  return Files.entry(export_area(), FILE_KIND, index)
end

--- CMND_VICTORYROADDELUXE_PLAYER_SET_IMPORT_READ (listed index, handle[, open ticket]) -> true, set name, chara_param,
--- checksum ok, missing, m1..m6, spirit, e1..e5, custom passive, role | -1, p1..p5 (-1 = none), c1..c5, kit, mix,
--- s1..s5 (-1 = the file keeps one list: c1..c5 are his own kind's choices), partner (the importer's bank card of the
--- set's miximax partner; 0 = the file holds no miximax, -1 = it holds one whose partner card this bank lacks), partner
--- name, pm1, pm2 | false, why. With an open ticket the picked file is read, else listed entry `index`.
function VictoryRoadDeluxe.PlayerSets.ImportRead(index, handle, ticket)
  local read, why
  if ticket ~= nil then
    read, why = Files.read_picked(FILE_KIND, ticket)
  else
    read, why = Files.read(export_area(), FILE_KIND, index)
  end
  if not read then return false, tostring(why) end
  local resolve = read.resolve
  local character = read.body
  local set = type(character.set) == "table" and character.set or {}
  local out = {}
  local moves = {}
  for _, m in ipairs(type(set.moves) == "table" and set.moves or {}) do
    local k = integer_of(type(m) == "table" and m.slot)
    if k and k >= 1 and k <= 6 then moves[k] = u32(resolve("move", m)) end
  end
  for k = 1, 6 do out[#out + 1] = moves[k] or 0 end
  local parts = type(set.mods) == "table" and set.mods or {}
  local mine = type(parts[own_id()]) == "table" and parts[own_id()] or {}
  out[#out + 1] = u32(resolve("move", mine.aura))
  local equip = type(set.equip) == "table" and set.equip or {}
  for t = 1, 5 do out[#out + 1] = u32(resolve("item", equip[EQUIP_SLOTS[t]])) end
  out[#out + 1] = u32(resolve("item", set.sixsense))
  local role = integer_of(mine.role)
  out[#out + 1] = (role and role >= 0 and role <= ROLE_LAST) and role or -1
  local passives, configured = {}, {}
  local has_passives = type(set.passives) == "table" or type(set.passive_cfg) == "table"
  for _, x in ipairs(type(set.passives) == "table" and set.passives or {}) do
    local k = integer_of(type(x) == "table" and x.slot)
    if k and k >= 1 and k <= PASSIVE_SLOTS then passives[k] = u32(resolve("passive", x)) end
  end
  for _, x in ipairs(type(set.passive_cfg) == "table" and set.passive_cfg or {}) do
    local k = integer_of(type(x) == "table" and x.slot)
    if k and k >= 1 and k <= PASSIVE_SLOTS then configured[k] = u32(resolve("passive", x)) end
  end
  for k = 1, PASSIVE_SLOTS do out[#out + 1] = has_passives and (passives[k] or 0) or -1 end
  for k = 1, PASSIVE_SLOTS do out[#out + 1] = has_passives and (configured[k] or 0) or 0 end
  out[#out + 1] = u32(resolve("kit", set.kit))
  out[#out + 1] = u32(resolve("move", mine.mix))
  local staff = {}
  for _, x in ipairs(type(set.passive_cfg_staff) == "table" and set.passive_cfg_staff or {}) do
    local k = integer_of(type(x) == "table" and x.slot)
    if k and k >= 1 and k <= PASSIVE_SLOTS then staff[k] = u32(resolve("passive", x)) end
  end
  local has_staff = has_passives and type(set.passive_cfg_staff) == "table"
  for k = 1, PASSIVE_SLOTS do out[#out + 1] = has_staff and (staff[k] or 0) or -1 end
  -- the set's miximax (files before 2026-12-21 hold none): his partner's card in this bank, his name and his moves
  local mix_part = type(mine.miximax) == "table" and mine.miximax or nil
  local partner, partner_name, passed = 0, "", {}
  if mix_part ~= nil then
    local param = u32(resolve("chara", mix_part.partner))
    partner = param ~= 0 and partner_card(param, mix_part.id, u32(handle)) or nil
    partner = partner or -1
    partner_name = type(mix_part.name) == "string" and clean_name(mix_part.name) or ""
    for k, m in ipairs(type(mix_part.moves) == "table" and mix_part.moves or {}) do passed[k] = u32(resolve("move", m)) end
  end
  out[#out + 1] = partner
  out[#out + 1] = partner_name
  out[#out + 1] = passed[1] or 0
  out[#out + 1] = passed[2] or 0
  local set_name = type(set.name) == "string" and clean_name(set.name) or ""
  local param_id = u32(character.id or 0)
  local missing = table.concat(read.missing, ", ")
  info(string.format("import read %s: chara %s for %s, checksum %s, missing [%s]", read.file, hex8(param_id),
    hex8(u32(handle)), read.checksum_ok and "ok" or "BAD", missing))
  return true, set_name, param_id, read.checksum_ok, missing, table.unpack(out)
end
