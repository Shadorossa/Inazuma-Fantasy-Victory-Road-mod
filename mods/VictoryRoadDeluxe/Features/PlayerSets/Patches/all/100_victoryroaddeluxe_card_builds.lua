-- lua_patch.scope: lazy
-- Card builds (docs/plans/mods/victoryroaddeluxe-card-builds.md): build slot N of a card is what he wears in team dock N
-- (moves, Spirit, Mix, equipment with the outfit, custom passive, configured passives, training split, card look, the
-- chosen technique powers), kept by itself in the team loadout field "VictoryRoadDeluxe.build"; the card's library keeps
-- the builds of no dock («Guardadas»). Move levels are never part of a build: they belong to the card and the move (owner
-- 2026-11-27); the power chosen for a move at its last grade is (owner 2026-12-14). Online too (owner 2026-12-09). This
-- library loads on first use; the field registration and the switch notice live in
-- 100_victoryroaddeluxe_card_builds_setup.lua (VictoryRoadDeluxe.card_builds_setup), which calls B.field and B.show_notes.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
if VictoryRoadDeluxe.card_builds == nil then
  local S = VictoryRoadDeluxe.card_builds_setup
  -- The slots of a build: the card loadout VictoryRoadDeluxe declares (Features/PlayerSets/card_loadout.toml,
  -- VRFW.CardLoadout), asked from the script host once, at the first read of B.MOVE_SLOTS, EQUIP_SLOTS, PASSIVE_SLOTS,
  -- SPIRIT_SLOT or MIX_SLOT (no command at load); SPIRIT_SLOT / MIX_SLOT are the board slots of the Spirit and Mix rows
  -- (BOARD_PLACE / BOARD_RESET).
  local LOADOUT_FIELDS = { MOVE_SLOTS = true, EQUIP_SLOTS = true, PASSIVE_SLOTS = true, SPIRIT_SLOT = true, MIX_SLOT = true }
  local B = setmetatable({
    FIELD = S.FIELD,                                 -- the team loadout field of a dock's live build
    VANILLA = "vanilla",                             -- the field value of a dock with the vanilla build
    SLOT_CLOSED = "locked",                          -- BOARD_CAN_PLACE's reason for a move slot his level has not opened
    ENCODE_VALUES = 40,                              -- the positional values of PLAYER_SET_ENCODE after handle and name
    BOARD_ROW_VALUES = 3,                            -- BOARD_ROWS answers move, start move and opening level per slot
  }, { __index = function(t, k)
    if not LOADOUT_FIELDS[k] then return nil end
    local has, moves, spirit, mix, equipment, passives = VRFW.host.command(VRFW.commands.VRFW_CARD_LOADOUT)
    if has ~= true then error("VictoryRoadDeluxe card builds: no active mod declares a VRFW.CardLoadout") end
    t.MOVE_SLOTS, t.SPIRIT_SLOT, t.MIX_SLOT, t.EQUIP_SLOTS, t.PASSIVE_SLOTS = moves, spirit, mix, equipment, passives
    return rawget(t, k)
  end })
  --- Card builds of Victory Road Deluxe: the build of a player, writing one, the vanilla build and the build library.
  VictoryRoadDeluxe.card_builds = B

  local C = nil
  -- The command ids, built on first use (no command is read while the chunk loads).
  local function cmd()
    if C == nil then
      local V = VRFW.commands
      C = {
        BOARD_READ = V.VICTORYROADDELUXE_BOARD_READ,
        BOARD_PLACE = V.VICTORYROADDELUXE_BOARD_PLACE,
        BOARD_RESET = V.VICTORYROADDELUXE_BOARD_RESET,
        BOARD_ROWS = V.VICTORYROADDELUXE_BOARD_ROWS,
        BOARD_TAKE_CHOSEN = V.VICTORYROADDELUXE_BOARD_TAKE_CHOSEN,
        CUSTOM_PASSIVE = V.VICTORYROADDELUXE_CUSTOM_PASSIVE,
        ENCODE = V.VICTORYROADDELUXE_PLAYER_SET_ENCODE,
        ENCODE_MANY = V.VICTORYROADDELUXE_PLAYER_SET_ENCODE_MANY,
        DECODE = V.VICTORYROADDELUXE_PLAYER_SET_DECODE,
        TRAINING_POINTS = V.VICTORYROADDELUXE_TRAINING_POINTS,
        TRAINING_WRITE = V.VICTORYROADDELUXE_TRAINING_WRITE,
        BOARD_CAN_PLACE = V.VICTORYROADDELUXE_BOARD_CAN_PLACE,
        LEVEL_GET = V.VICTORYROADDELUXE_HISSATSU_USES,
        LEARNED_GET = V.VICTORYROADDELUXE_BOARD_LEARNED,
        LEARNED_SET = V.VICTORYROADDELUXE_BOARD_LEARNED_SET,
        POWERS = V.VICTORYROADDELUXE_HISSATSU_POWERS,
        CHANGE_PARTNER = V.VICTORYROADDELUXE_CHANGE_PARTNER,
        SKILL_INFO = V.GET_SOCCER_SKILL_INFO,
        SKILL_NAME = V.SKILL_NAME,
        ITEM_PARAM = V.GET_ITEM_PARAM,
        CHARA_INFO = V.GET_CHARA_INFO,
        PASSIVE_INFO = V.VRFW_PASSIVE_CONFIG_INFO,
        PASSIVE_SLOT = V.VRFW_PASSIVE_CONFIG_SLOT,
        PASSIVE_SET = V.VRFW_PASSIVE_CONFIG_SET,
        PASSIVE_PLACE = V.VRFW_PASSIVE_CONFIG_PLACE,
        PASSIVE_CHOICES = V.VRFW_PASSIVE_CONFIG_CHOICES,
        PASSIVE_CHOICES_PUT = V.VRFW_PASSIVE_CONFIG_CHOICES_PUT,
        INVENTORY_OF_SLOT = V.INVENTORY_OF_SLOT,
        ITEM_OF_INVENTORY = V.ITEM_OF_INVENTORY,
        FREE_COPY = V.VRFW_ITEM_FREE_COPY,
        REMOVE_EQUIP = V.REMOVE_EQUIP,
        EQUIP_ITEM = V.EQUIP_ITEM,
        -- the card's sets (one set system, docs/plans/mods/victoryroaddeluxe-player-sets.md)
        CARD = { GET = V.VRFW_PLAYER_BUILD_GET, PUT = V.VRFW_PLAYER_BUILD_PUT, FIND = V.VRFW_PLAYER_BUILD_FIND },
        LIST = V.VRFW_PLAYER_BUILD_LIST,
        SKINS_DECLARED = V.VRFW_CARD_SKIN_DECLARED,
        SKIN_WORN = V.VRFW_CARD_SKIN_WORN,
        SKIN_WEAR = V.VRFW_CARD_SKIN_WEAR,
      }
    end
    return C
  end

  local function call(id, ...)
    local answer = table.pack(pcall(VRFW.host.command, id, ...))
    if not answer[1] then
      return nil
    end
    return table.unpack(answer, 2, answer.n)
  end

  local u32 = VRFW.ids.unsigned
  local hex = VRFW.ids.hex_text

  local log = VRFW.logger.new("VRD card builds")
  B.log = log

  --- The menu_text row of text key `key` with {1}, {2}... filled from the arguments.
  function B.text(key, ...)
    return VRFW.text_fold.fill_template(VRFW.host.text(key), ...)
  end

  local function ids(list, count)
    local out = {}
    for k = 1, count do
      out[k] = u32(type(list) == "table" and list[k] or 0)
    end
    return out
  end

  -- ------------------------------------------------------------------------------------------ the codec and the store
  --- The store the set lists read: { GET, PUT, FIND } of the card's sets.
  function B.store()
    return cmd().CARD
  end

  -- The positional values of PLAYER_SET_ENCODE after handle and name for build `set` (nil gaps where a part is absent).
  local function encode_values(set)
    local v = {}
    for k = 1, B.MOVE_SLOTS do v[#v + 1] = set.moves[k] or 0 end
    v[#v + 1] = set.spirit or 0
    for k = 1, B.EQUIP_SLOTS do v[#v + 1] = set.equip[k] or 0 end
    v[#v + 1] = set.custom or 0
    for _, list in ipairs({ set.passives, set.configured }) do
      for k = 1, B.PASSIVE_SLOTS do v[#v + 1] = list ~= nil and (list[k] or 0) or 0 end
    end
    -- choices that were not read are none in the text, never five defaults
    local has_passives = set.passives ~= nil and set.configured ~= nil
    if not has_passives then
      for k = 14, 23 do v[k] = nil end
    end
    v[24] = set.role or -1
    v[25] = set.kit or 0
    v[26] = set.mix or 0
    v[27] = set.training
    v[28] = set.training_pos or 0
    v[29] = set.learned
    v[30] = set.look
    v[31] = set.powers
    -- the staff layout's choices (v[19..23] are the player layout's); none without the passives or in a set that holds
    -- one list only (a build kept before 2026-12-18, whose list is his own kind's)
    if has_passives and set.configured_staff ~= nil then
      for k = 1, B.PASSIVE_SLOTS do v[31 + k] = set.configured_staff[k] or 0 end
    end
    local pending = {}
    for part, worn in pairs(set.pending or {}) do pending[#pending + 1] = part .. "=" .. worn end
    table.sort(pending)
    v[37] = #pending > 0 and table.concat(pending, "\29") or nil
    v[38] = set.away
    v[39] = set.partial and 1 or nil
    v[40] = set.change
    return v
  end

  --- `set` named `name` as the text the store keeps and its match; nil when the player has no saved record.
  function B.encode(handle, set, name)
    local v = encode_values(set)
    local stored, match = call(cmd().ENCODE, handle, name or "", table.unpack(v, 1, B.ENCODE_VALUES))
    if type(stored) ~= "string" or stored == "" then
      return nil
    end
    return stored, type(match) == "string" and match or ""
  end

  -- the passive slots `list` of player `handle` re-placed under his slot rules (as they are when nobody answers)
  local function placed(handle, list)
    local r = { call(cmd().PASSIVE_PLACE, handle, table.unpack(list, 1, B.PASSIVE_SLOTS)) }
    if type(r[1]) ~= "number" then
      return list
    end
    return ids(r, B.PASSIVE_SLOTS)
  end

  --- The set of stored text `stored` for player `handle`; nil when it is no set of his.
  function B.decode(stored, handle)
    if type(stored) ~= "string" or stored == "" then
      return nil
    end
    local r = table.pack(call(cmd().DECODE, stored, handle))
    if r[1] ~= true then
      return nil
    end
    local set = { name = r[2] or "", moves = ids(r[3], B.MOVE_SLOTS), spirit = u32(r[4]), equip = ids(r[5], B.EQUIP_SLOTS),
      custom = u32(r[6]), kit = u32(r[10]), mix = u32(r[11]) }
    if type(r[7]) == "table" then
      -- a build kept under other slot rules: each passive goes to a slot of its kind (the passive configuration)
      set.passives, set.configured = placed(handle, ids(r[7], B.PASSIVE_SLOTS)), placed(handle, ids(r[8], B.PASSIVE_SLOTS))
    end
    if type(r[9]) == "number" and r[9] >= 0 then
      set.role = r[9]
    end
    if type(r[12]) == "string" and r[12] ~= "" then
      set.training, set.training_pos = r[12], tonumber(r[13]) or 0
    end
    if type(r[14]) == "string" then
      set.learned = r[14]
    end
    if type(r[15]) == "string" then
      set.look = r[15]
    end
    if type(r[16]) == "string" then
      set.powers = r[16]
    end
    if type(r[17]) == "table" then
      set.configured_staff = ids(r[17], B.PASSIVE_SLOTS)
    end
    for entry in tostring(r[18] or ""):gmatch("[^\29]+") do
      local part, worn = entry:match("^([^=]+)=(.*)$")
      if part ~= nil then
        set.pending = set.pending or {}
        set.pending[part] = worn
      end
    end
    if type(r[19]) == "string" and r[19] ~= "" then
      set.away = r[19]
    end
    set.partial = r[20] == true or nil
    set.change = type(r[21]) == "string" and r[21] or nil
    return set
  end

  --- Build `slot` of player `handle`'s card (a set or an extra build) as B.decode gives it, with `match` (the store's
  --- match text), and the stored text itself; nil when the slot holds no build of his.
  function B.build(handle, slot)
    local stored, match = call(cmd().CARD.GET, handle, slot)
    local set = B.decode(stored, handle)
    if set ~= nil then
      set.match = type(match) == "string" and match or ""
    end
    return set, stored
  end

  --- The grade card `handle` holds for `move` (a move level belongs to the card and the move, never to a build), 0 when none.
  function B.card_grade(handle, move)
    local _, grade = call(cmd().LEVEL_GET, handle, move)
    return math.max(tonumber(grade) or 0, 0)
  end

  --- The card's saved builds («Guardadas»: builds of no dock) from the lowest library slot ({ n, ... }).
  function B.library_slots(handle)
    local out = {}
    for n in tostring(call(cmd().LIST, handle) or ""):gmatch("%d+") do
      out[#out + 1] = tonumber(n)
    end
    return out
  end

  --- The dock slots of the card (slot N = dock N, its first appearance there): { capacity, active, slots = { [number] =
  --- { number, appearance, key, value, build, shared = { numbers of the docks with the very same build } } },
  --- appearances = { [number] = { every team slot of him in that dock, by appearance } } }; nil when no team is usable.
  --- Teams that are gone leave their builds in the library first.
  function B.dock_slots(handle)
    local TL = VRFW.team_loadout
    if TL == nil or VRFW.dock_slots == nil then
      return nil
    end
    -- the team source's list read once for both (999 templates take milliseconds to list)
    local teams = TL.teams_now()
    TL.keep_gone_teams(B.FIELD, B.VANILLA, teams)
    local read = TL.dock_slots(handle, B.FIELD, teams)
    if read == nil then
      return nil
    end
    local values, by_number, appearances = {}, {}, {}
    for _, slot in ipairs(read.slots) do
      appearances[slot.number] = appearances[slot.number] or {}
      appearances[slot.number][slot.appearance] = slot
      if slot.appearance == 1 then
        by_number[slot.number] = slot
        values[slot.number] = slot.value ~= B.VANILLA and slot.value or nil
      end
    end
    for number, group in pairs(VRFW.dock_slots.shared(values)) do
      by_number[number].shared = group
    end
    return { capacity = read.capacity, active = read.active, slots = by_number, appearances = appearances }
  end

  -- ------------------------------------------------------------------------------------------ extra builds
  -- Extra builds (docs/framework/build-store.md): builds from slot [config.limits] extra_build_first up, one per fusion
  -- partner, usable in any team; made by a miximax or a change mode (player builds v2 phase 3 calls these).

  --- The text key of the automatic name of an extra build of each kind (the setup declares them).
  B.EXTRA_NAMES = S.EXTRA_NAMES

  -- The build text and match part of what player `handle` wears now, or nil and why.
  local function worn_text(handle)
    if VRFW.team_loadout == nil then
      return nil, "no team loadouts"
    end
    local set = B.worn(handle)
    local text, match = nil, nil
    if set ~= nil then text, match = B.encode(handle, set, "") end
    if text == nil then
      return nil, "his build cannot be read"
    end
    return text, match
  end

  --- Makes the extra build of kind `kind` ("miximax" / "change") of player `handle` with partner card `partner`, copied
  --- from what he wears now (owner 2026-11-28: the new build starts as the base's). Answers its slot and "made"; "set"
  --- when he has that partner's build already: it holds his other fusion, so the new one gets a normal set (two teams, two
  --- sets of the same partner). nil and why when refused.
  function B.create_extra(handle, kind, partner)
    local text, match = worn_text(handle)
    if text == nil then
      return nil, match
    end
    local slot, how = VRFW.team_loadout.extra_create(handle, kind, partner, text, match)
    if how == "exists" then
      slot, how = VRFW.team_loadout.set_create(handle, text, match)
      if slot ~= nil then how = "set" end
    end
    log("extra build", kind, "of", hex(handle), "with", hex(partner or 0), "->", tostring(slot), tostring(how))
    return slot, how
  end

  --- Makes a new set of player `handle` copied from what he wears now (a pair that may not hold his own card: the
  --- miximax partner, owner 2026-12-02). Answers its slot, or nil and why.
  function B.create_copy(handle)
    local text, match = worn_text(handle)
    if text == nil then
      return nil, match
    end
    local slot, why = VRFW.team_loadout.set_create(handle, text, match)
    log("set copy of", hex(handle), "->", tostring(slot), tostring(why))
    return slot, why
  end

  --- After an undone pair answered its own build `slot` of player `handle` (CMND_VICTORYROADDELUXE_MIXIMAX_CLEAR's second
  --- answer; -1 / nil = none): the build stays as a normal set with everything he wears but the pair, and his team slots
  --- play it (owner 2026-12-30: undoing a miximax never empties the set). Answers the set's slot, nil when none.
  function B.keep_extra(handle, slot)
    slot = tonumber(slot) or -1
    if slot < 0 then return nil end
    local set = VRFW.team_loadout.extra_keep(handle, slot)
    log("pair build", slot, "of", hex(handle), "kept without its pair as set", tostring(set))
    return set
  end

  --- The name of extra build `b` (an entry of VRFW.team_loadout.extra_builds): its own, else the automatic name of its
  --- kind with the partner's name.
  function B.extra_name(b)
    if b.name ~= nil then
      return b.name
    end
    local key = B.EXTRA_NAMES[b.kind]
    if key == nil then
      log("extra build", tostring(b.slot), "has no name text for kind", tostring(b.kind))
      return tostring(b.kind)
    end
    -- a partner who left the bank is named by his card id
    local partner = b.partner_handle ~= nil and B.player_name(b.partner_handle) or tostring(b.partner or "")
    return B.text(key, partner)
  end

  --- The extra builds of player `handle` from the lowest slot, each with its `label` (B.extra_name).
  function B.extra_builds(handle)
    local TL = VRFW.team_loadout
    local list = TL ~= nil and TL.extra_builds(handle) or {}
    for _, b in ipairs(list) do b.label = B.extra_name(b) end
    return list
  end

  --- True when player `handle` has not unlocked `move` for board slot `slot` (1..6 moves, 7 Spirit, 8 Mix): the board
  --- refuses it because his level has not opened that slot yet.
  function B.locked(handle, slot, move)
    if move == nil or move == 0 then
      return false
    end
    local ok, why = call(cmd().BOARD_CAN_PLACE, handle, slot, move)
    return ok ~= true and why == B.SLOT_CLOSED
  end

  --- The move of board slot `slot` (1..6 moves, 7 Spirit, 8 Mix) of `set`.
  function B.slot_move(set, slot)
    if slot == B.SPIRIT_SLOT then
      return set.spirit or 0
    elseif slot == B.MIX_SLOT then
      return set.mix or 0
    end
    return set.moves[slot] or 0
  end

  -- Puts `move` on board slot `slot` of `set`.
  local function set_slot_move(set, slot, move)
    if slot == B.SPIRIT_SLOT then
      set.spirit = move
    elseif slot == B.MIX_SLOT then
      set.mix = move
    else
      set.moves[slot] = move
    end
  end

  -- Each slot of `from` whose move the player has not unlocked goes onto `set` (where it stays locked on him); `set`.
  local function carry_locked(set, from, handle)
    for slot = 1, B.MIX_SLOT do
      local move = B.slot_move(from, slot)
      if move ~= 0 and move ~= B.slot_move(set, slot) and B.locked(handle, slot, move) then
        set_slot_move(set, slot, move)
      end
    end
    return set
  end

  --- The name of move `move` (its id when it has none).
  function B.move_name(move)
    local known, name_id = call(cmd().SKILL_INFO, move, 4)
    local name = known and name_id ~= nil and call(cmd().SKILL_NAME, name_id) or nil
    return type(name) == "string" and name ~= "" and name or hex(move)
  end

  --- The name of item `item` (its id when it has none).
  function B.item_name(item)
    local name = call(cmd().ITEM_PARAM, item, 0)
    return type(name) == "string" and name ~= "" and name or hex(item)
  end

  --- The player's name (his handle when it cannot be read).
  function B.player_name(handle)
    local a, b = call(cmd().CHARA_INFO, handle, 10)
    return type(b) == "string" and b or type(a) == "string" and a or hex(handle)
  end

  --- The text of one part a build write left out (`reason` of the writers' skip, `kind` and its id).
  function B.skip_text(reason, kind, value, stat)
    if reason == B.FLOOR or reason == B.WAITS then return B.text("VictoryRoadDeluxe.CardBuildSkippedFloor", B.item_name(value), stat) end
    local label = kind == "item" and B.item_name(value) or kind == "custom" and B.item_name(value)
      or kind == "move" and B.move_name(value) or kind == "learned" and B.text("VictoryRoadDeluxe.CardBuildLearned")
      or B.text("VictoryRoadDeluxe.CardBuildTraining")
    return B.text("VictoryRoadDeluxe.CardBuildSkipped" .. (reason == "inuse" and "InUse" or ""), label)
  end

  -- ------------------------------------------------------------------------------------------ reading a player
  -- The items on his equipment slots (0 = empty); a slot the game does not answer is nil, never an empty one.
  local function equipment(handle)
    local out = {}
    for slot = 0, B.EQUIP_SLOTS - 1 do
      local inventory = call(cmd().INVENTORY_OF_SLOT, handle, slot)
      if inventory == 0 then
        out[slot + 1] = 0
      elseif type(inventory) == "number" then
        local item = call(cmd().ITEM_OF_INVENTORY, inventory, 0)
        out[slot + 1] = type(item) == "number" and u32(item) or nil
      end
    end
    return out
  end

  --- The items on the player's equipment slots (0 when empty or unreadable).
  function B.equipment(handle)
    return ids(equipment(handle), B.EQUIP_SLOTS)
  end

  local skins_declared = nil
  --- The card look (VRFW card skin) the player wears: its key, "" for the card's own look; nil while no mod declares
  --- a card skin (the set keeps no look then). The outfit and the alternate styles are items of equipment slot 5.
  function B.card_look(handle)
    if skins_declared == nil then
      skins_declared = call(cmd().SKINS_DECLARED) == true
    end
    if not skins_declared then
      return nil
    end
    local key = call(cmd().SKIN_WORN, handle)
    return type(key) == "string" and key or ""
  end

  -- The item on the player's custom passive slot (0 when empty); nil when it cannot be read or the slot is off.
  local function custom_passive(handle)
    local status, _, item = call(cmd().CUSTOM_PASSIVE, handle, 0, 0)
    return status == 1 and u32(item) or nil
  end

  --- The item on the player's custom passive slot (0 when empty or unreadable).
  function B.custom_passive(handle)
    return custom_passive(handle) or 0
  end

  -- A dock switch reads each player once: his build as read at the switch start, dropped once a write changes him
  -- (begin / finish of the team loadout field). nil outside a switch: every read asks the game.
  local reads = nil

  -- A copy of build `set` (its callers change the copy they get).
  local function copy_set(set)
    local out = {}
    for k, v in pairs(set) do
      if type(v) == "table" then
        local t = {}
        for i, x in pairs(v) do t[i] = x end
        out[k] = t
      else
        out[k] = v
      end
    end
    return out
  end

  -- What a write changed on the player is read again by the next read.
  local function written(handle)
    if reads ~= nil then reads[handle] = nil end
  end

  -- The player's build as the game holds it now. A part nobody answers (its option or its mod is off, a failed read) is
  -- nil, never an empty part: a set must not lose what could not be read.
  local function read(handle)
    local answer = table.pack(call(cmd().BOARD_READ, handle))
    local set = { name = "", equip = equipment(handle), custom = custom_passive(handle), look = B.card_look(handle) }
    if answer[1] == true then
      set.moves, set.spirit, set.mix = {}, u32(answer[9]), u32(answer[10])
      for row = 1, B.MOVE_SLOTS do set.moves[row] = u32(answer[2 + row]) end
    else
      log("board of", hex(handle), "not read:", tostring(answer[2]))
    end
    local passive_ok = call(cmd().PASSIVE_INFO, handle)
    if passive_ok == true then
      set.passives = {}
      for slot = 0, B.PASSIVE_SLOTS - 1 do
        local id = call(cmd().PASSIVE_SLOT, handle, slot)
        set.passives[slot + 1] = type(id) == "number" and u32(id) or 0
      end
      -- the set's own choices are the stored ones of both layouts, player and staff, whatever his place (a player
      -- outside the team reads them too, and a choice of a slot not open yet is kept): they never depend on the team
      -- position (owner 2026-12-09) nor on the role badge he wears now, which follows the team slot and may already be
      -- the next team's when a dock switch keeps this one (owner log 2026-12-17: a manager's passives reset)
      local player = table.pack(call(cmd().PASSIVE_CHOICES, handle, "player"))
      local staff = table.pack(call(cmd().PASSIVE_CHOICES, handle, "staff"))
      if player[1] == true and staff[1] == true then
        set.configured = ids({ table.unpack(player, 2, 1 + B.PASSIVE_SLOTS) }, B.PASSIVE_SLOTS)
        set.configured_staff = ids({ table.unpack(staff, 2, 1 + B.PASSIVE_SLOTS) }, B.PASSIVE_SLOTS)
      end
    end
    local ok, split, pos = call(cmd().TRAINING_POINTS, handle)
    if ok == true and type(split) == "string" then
      set.training, set.training_pos = split, tonumber(pos) or 0
    end
    local learned_ok, learned = call(cmd().LEARNED_GET, handle)
    if learned_ok == true and type(learned) == "string" then
      set.learned = learned
    end
    local powers_ok, powers = call(cmd().POWERS, handle)
    if powers_ok == true and type(powers) == "string" then
      set.powers = powers
    end
    local change = call(cmd().CHANGE_PARTNER, handle)
    set.change = type(change) == "string" and change or nil
    return set
  end

  -- A copy of the player's build as read (its unread parts nil), read once per switch.
  local function current_parts(handle)
    local set = reads ~= nil and reads[handle] or nil
    if set == nil then
      set = read(handle)
      if reads ~= nil then reads[handle] = set end
    end
    return copy_set(set)
  end

  -- Build `set` with its unread moves and items as empty slots.
  local function filled(set)
    set.moves, set.equip = ids(set.moves, B.MOVE_SLOTS), ids(set.equip, B.EQUIP_SLOTS)
    set.spirit, set.mix, set.custom = set.spirit or 0, set.mix or 0, set.custom or 0
    return set
  end

  --- The player's build now: moves, Spirit, Mix, equipment, custom passive, passives and training split (a copy the
  --- caller may change; an unreadable move or item reads as an empty slot).
  function B.current(handle)
    return filled(current_parts(handle))
  end

  -- True when the split text holds no trained point.
  local function untrained(split)
    return split == nil or not tostring(split):find("[1-9]")
  end
  --- The training split of an untrained player (TRAINING_WRITE): nine zeros.
  B.UNTRAINED = ("0,"):rep(8) .. "0"

  --- True when player `handle` wears nothing a vanilla player lacks: no Spirit or Mix move, no move on a board slot other
  --- than that slot's start move (a vanilla player's moves are his start moves, which change with his level), and no
  --- equipment, custom passive, configured passive, training, move learned by a book, chosen technique power or card
  --- look of a skin (move levels are the card's). This is his pure card, the one a team slot with no set plays (owner
  --- 2026-12-21).
  --- `rows` = the answer of BOARD_ROWS for him when already read.
  function B.is_vanilla(set, handle, rows)
    if (set.spirit or 0) ~= 0 or (set.mix or 0) ~= 0 then return false end
    if set.look ~= nil and set.look ~= "" then return false end
    if set.away ~= nil then return false end        -- moves of a mod that is not installed wait in the set
    rows = rows or table.pack(call(cmd().BOARD_ROWS, handle))
    if rows[1] ~= true then return false end         -- a board that cannot be read keeps what he wears
    for slot = 1, B.MOVE_SLOTS do
      local move, start = u32(set.moves[slot] or 0), u32(rows[3 + (slot - 1) * B.BOARD_ROW_VALUES] or 0)
      if move ~= 0 and move ~= start then return false end
    end
    for k = 1, B.EQUIP_SLOTS do
      if (set.equip[k] or 0) ~= 0 then return false end
    end
    for _, list in ipairs({ set.configured or {}, set.configured_staff or {} }) do
      for k = 1, B.PASSIVE_SLOTS do
        if (list[k] or 0) ~= 0 then return false end
      end
    end
    return (set.custom or 0) == 0 and untrained(set.training) and (set.learned or "") == "" and (set.powers or "") == ""
  end

  -- ------------------------------------------------------------------------------------------ the set and the player
  -- A set keeps what the player chose, not what he happens to wear: a part that could not be put on him (its only copy is
  -- on another player, the item is gone, its option is off) stays in the set and is tried again at every entry in the
  -- team (owner 2026-12-23). `set.pending` = { [part] = what he wears in its place, as text }: while that place holds the
  -- same, the part still waits; once it holds something else the player changed it, and the change counts. A part
  -- nobody answers for (its option is off) is noted with what the build he wore before says he has there.

  -- What each player wears in the parts nobody answers for, as the builds he wore say ({ [charaStHdl] = { [part] = text } }).
  local unseen = {}

  -- The parts of a build a write can leave out: { name, list, slot } for one of a list, { name, key } for the others.
  local parts_list = nil
  local function parts()
    if parts_list == nil then
      parts_list = {}
      for slot = 1, B.MOVE_SLOTS do parts_list[#parts_list + 1] = { name = "move" .. slot, list = "moves", slot = slot } end
      for slot = 1, B.EQUIP_SLOTS do parts_list[#parts_list + 1] = { name = "equip" .. slot, list = "equip", slot = slot } end
      for _, key in ipairs({ "spirit", "mix", "change", "custom", "learned", "powers", "training", "look", "configured", "configured_staff" }) do
        parts_list[#parts_list + 1] = { name = key, key = key }
      end
    end
    return parts_list
  end

  -- The part name of board slot `slot` (1..6 moves, Spirit, Mix).
  local function board_part(slot)
    return slot == B.SPIRIT_SLOT and "spirit" or slot == B.MIX_SLOT and "mix" or "move" .. slot
  end

  local function part_value(set, part)
    if part.key ~= nil then return set[part.key] end
    return set[part.list] ~= nil and set[part.list][part.slot] or nil
  end

  -- Puts part `part` of build `from` on build `set` (the training position goes with its split).
  local function take_part(set, part, from)
    local value = part_value(from, part)
    if part.key == nil then
      set[part.list] = set[part.list] or {}
      set[part.list][part.slot] = value
      return
    end
    set[part.key] = value
    if part.key == "training" then set.training_pos = from.training_pos end
  end

  -- Part value `value` as text ("" for none).
  local function part_text(value)
    if type(value) == "table" then
      local out = {}
      for k = 1, B.PASSIVE_SLOTS do out[k] = VRFW.ids.decimal_text(value[k] or 0) end
      return table.concat(out, ",")
    end
    return type(value) == "number" and VRFW.ids.decimal_text(value) or value or ""
  end

  -- True when part value `value` holds nothing (no move, no item, no trained point, no choice).
  local function part_empty(part, value)
    if part.key == "look" or part.key == "learned" or part.key == "powers" or part.key == "change" then return (value or "") == "" end
    return not part_text(value):find("[1-9]")
  end

  -- What the player wears in part `part` of `now`, as `pending` notes it: a move slot on its start move, which changes
  -- with his level, reads as an empty one. `board` = { rows = BOARD_ROWS } read here once when a move slot asks.
  local function place_text(handle, now, part, board)
    local value = part_value(now, part)
    if part.list == "moves" and (value or 0) ~= 0 then
      board.rows = board.rows or table.pack(call(cmd().BOARD_ROWS, handle))
      local start = board.rows[1] == true and u32(board.rows[3 + (part.slot - 1) * B.BOARD_ROW_VALUES] or 0) or 0
      if value == start then value = 0 end
    end
    return part_text(value)
  end

  -- True when part texts `a` and `b` say the same (an empty part is written in several ways).
  local function same_text(part, a, b)
    return a == b or (part_empty(part, a) and part_empty(part, b))
  end

  -- True when part `part` of `now` still holds what the note `left` says.
  local function still_waits(handle, now, part, left, board)
    return same_text(part, left, part_text(part_value(now, part))) or same_text(part, left, place_text(handle, now, part, board))
  end

  -- True when board move `move` of part `part` is on another board slot of `now`.
  local function on_other_slot(now, part, move)
    for slot = 1, B.MIX_SLOT do
      if board_part(slot) ~= part.name and B.slot_move(now, slot) == move then return true end
    end
    return false
  end

  -- True when set `kept` is a partial one (of an earlier version) he was never dressed in: he plays his pure card.
  local function undressed(handle, now, kept)
    return kept.partial == true and now.moves ~= nil and B.is_vanilla(filled(copy_set(now)), handle)
  end

  -- Completes partial set `set` (B.decode) with what he wears in `now`: every part it does not say, and its empty
  -- equipment slots.
  local function complete(set, now)
    for _, part in ipairs(parts()) do
      local value = part_value(set, part)
      if value == nil or (part.list == "equip" and value == 0) then
        local worn = part_value(now, part)
        if worn ~= nil and part.key ~= "configured" and part.key ~= "configured_staff" then take_part(set, part, now) end
      end
    end
    if now.passives ~= nil then
      set.passives = now.passives
      if set.configured == nil then set.configured, set.configured_staff = now.configured, now.configured_staff end
    end
    set.partial = nil
  end

  -- Build `now` read from the player, completed with the parts of his set `kept` (the build he was dressed in, nil = none)
  -- that are not on him: a part that was not read, a part that still waits, a move slot his level has not opened, the
  -- moves of a mod that is not installed. nil when neither his board nor a set gives his moves.
  local function with_kept(handle, now, kept)
    if kept == nil then
      return now.moves ~= nil and now or nil
    end
    if undressed(handle, now, kept) then return kept end
    local pending, waiting, board = {}, kept.pending or {}, {}
    local board_read = now.moves ~= nil
    for _, part in ipairs(parts()) do
      local worn, wanted = part_value(now, part), part_value(kept, part)
      local left = waiting[part.name]
      local moved = left ~= nil and board_read and (wanted or 0) ~= 0
        and (part.list == "moves" or part.key == "spirit" or part.key == "mix") and on_other_slot(now, part, wanted)
      if worn == nil or (left ~= nil and not moved and still_waits(handle, now, part, left, board)) then
        take_part(now, part, kept)
        pending[part.name] = left
      elseif kept.away ~= nil and part.list == "moves" and (wanted or 0) == 0 and place_text(handle, now, part, board) == "0" then
        now.moves[part.slot] = 0                     -- a move put away comes back only to an empty slot, not to a start move
      end
      if worn == nil then
        unseen[handle] = unseen[handle] or {}
        unseen[handle][part.name] = left or part_text(wanted)
      end
    end
    if now.passives == nil then now.passives = kept.passives end
    now.pending = next(pending) ~= nil and pending or nil
    now.away = kept.away
    if board_read then now = carry_locked(now, kept, handle) end
    return now
  end

  --- The build player `handle` wears with the parts of his set that are not on him (they wait for their item, option or
  --- mod); nil when his moves cannot be read and he wears no set.
  function B.worn(handle)
    local TL = VRFW.team_loadout
    local kept = TL ~= nil and TL.worn_values({ handle }, B.FIELD)[handle] or nil
    return with_kept(handle, current_parts(handle), B.decode(kept, handle))
  end

  -- True when build `set` says what part `part` must hold: a bare build does for every part it leaves out, except a look,
  -- the partner of a change mode and the one passive layout an older set did not keep.
  local function says(set, part)
    if part_value(set, part) ~= nil then return true end
    if not set.bare or part.key == "look" or part.key == "change" then return false end
    return (part.key ~= "configured" and part.key ~= "configured_staff") or (set.configured == nil and set.configured_staff == nil)
  end

  -- Notes on build `set`, just written on the player, the parts of `refused` ({ [part name] = true }) that are not on him
  -- (`all` = a writer failed: every part is compared), and the ones nobody answered for in `seen` (his build as read
  -- before the write) whose value differs from the build he wore before. He is read again only for refused parts.
  local function settle(handle, set, refused, all, seen)
    local before, board, pending = unseen[handle] or {}, {}, {}
    local now = (all or next(refused) ~= nil) and current_parts(handle) or seen
    for _, part in ipairs(parts()) do
      local worn, wanted = part_value(now, part), part_value(set, part)
      local text = part_text(wanted)
      local left_out = (all or refused[part.name]) and not part_empty(part, wanted)
      if worn == nil then
        local left = before[part.name] or ""
        if left_out or (says(set, part) and not same_text(part, left, text)) then pending[part.name] = left end
      elseif left_out and text ~= part_text(worn) then
        pending[part.name] = place_text(handle, now, part, board)
      end
    end
    set.pending = next(pending) ~= nil and pending or nil
  end

  -- ------------------------------------------------------------------------------------------ writing a build
  -- The inventory handle of an owned copy of `item` he can wear, else 0 and why. The game is only asked: a copy added
  -- and deleted to find the handle takes the player's own copy when the stack is at its maximum.
  local function free_handle(item)
    local inventory, why = call(cmd().FREE_COPY, item)
    if type(inventory) ~= "number" or inventory == 0 then
      return 0, why or "fail"
    end
    return inventory, nil
  end

  -- The board's refusal reasons as skip reasons.
  local PLACE_SKIP = { locked = "row", no_free_copy = "inuse", missing = "missing" }
  --- The skip reason of an item taken off because it leaves a stat below 0 (owner 2026-12-30); it leaves the set too.
  B.FLOOR = "floor"
  --- The same while another part of the build is missing, which may make up for it: the item waits in the set.
  B.WAITS = "waits"
  --- The skip kinds with no notice: a card look that could not be worn, a change partner who is not in the bank.
  B.QUIET = { look = true, partner = true }
  --- The skip reason of a move whose mod is no longer installed (BOARD_CAN_PLACE "missing").
  B.MISSING = "missing"
  --- The one notice of the moves taken off because their mod is gone.
  B.MISSING_TEXT = "VictoryRoadDeluxe.SkillBoardMovesRemoved"

  -- The board never holds one move on two slots: a slot whose move the build puts on another slot, and which takes a
  -- move of its own from the build, is emptied first so the move can go to its new slot.
  local function free_moved_slots(handle, now, want)
    for slot = 1, B.MIX_SLOT do
      local held, own = now[slot], want[slot] or 0
      if held ~= 0 and own ~= 0 and own ~= held then
        for other = 1, B.MIX_SLOT do
          if other ~= slot and want[other] == held then
            if call(cmd().BOARD_PLACE, handle, slot, 0) == true then now[slot] = 0 end
            break
          end
        end
      end
    end
  end

  -- Each writer gets `cur`, the player's build read once before the write (B.current).
  local function write_moves(handle, set, skip, cur)
    local now = {}
    for slot = 1, B.MOVE_SLOTS do now[slot] = u32(cur.moves[slot] or 0) end
    now[B.SPIRIT_SLOT], now[B.MIX_SLOT] = u32(cur.spirit or 0), u32(cur.mix or 0)
    local want = {}
    for slot = 1, B.MOVE_SLOTS do want[slot] = set.moves[slot] end
    want[B.SPIRIT_SLOT], want[B.MIX_SLOT] = set.spirit, set.mix
    free_moved_slots(handle, now, want)
    local rows = nil                                 -- BOARD_ROWS, read once when an empty slot of a bare build needs it
    for slot = 1, B.MIX_SLOT do
      local move = want[slot] or 0
      -- a stored empty slot keeps the current one, except in a bare build (a set), where it plays the card's default
      -- for that slot (owner 2026-12-09): his start move, an empty Spirit / Mix. Else the Spirit / Mix of one set stayed
      -- on the player in every set whose own slot is empty, and their records kept it. The Spirit / Mix slot is emptied
      -- with a placement of nothing: BOARD_RESET gives those rows a recruit's seed (row_default), a move of his learn
      -- list the set never had
      if move == 0 and set.bare and now[slot] ~= 0 and slot > B.MOVE_SLOTS then
        call(cmd().BOARD_PLACE, handle, slot, 0)
      elseif move == 0 and set.bare and now[slot] ~= 0 then
        rows = rows or table.pack(call(cmd().BOARD_ROWS, handle))
        local start = u32(rows[3 + (slot - 1) * B.BOARD_ROW_VALUES] or 0)
        if rows[1] ~= true or now[slot] ~= start then call(cmd().BOARD_RESET, handle, slot) end
      elseif move ~= 0 and move ~= now[slot] then
        local placed, why = call(cmd().BOARD_PLACE, handle, slot, move)
        if placed ~= true then
          -- a move whose mod is gone leaves a truly empty slot, as one that never had a move
          -- and a move another player holds one too: he lets go of his old move, which that player may wait for
          if why == B.MISSING or (why == "no_free_copy" and set.bare and now[slot] ~= 0) then
            call(cmd().BOARD_PLACE, handle, slot, 0)
          end
          skip(PLACE_SKIP[why] or "fail", "move", move, board_part(slot))
          log("place refused", hex(handle), slot, hex(move), tostring(why))
        end
      end
    end
  end

  local function write_equipment(handle, set, skip, cur)
    local now = cur.equip
    for slot = 0, B.EQUIP_SLOTS - 1 do
      local want = set.equip[slot + 1] or 0
      if want ~= now[slot + 1] and (want ~= 0 or set.bare) then
        if now[slot + 1] ~= 0 then
          call(cmd().REMOVE_EQUIP, handle, slot)
        end
        if want ~= 0 then
          local inventory, why = free_handle(want)
          if inventory == 0 then
            skip(why, "item", want, "equip" .. (slot + 1))
          else
            call(cmd().EQUIP_ITEM, handle, inventory, slot)
            local worn = call(cmd().INVENTORY_OF_SLOT, handle, slot)
            local item = type(worn) == "number" and worn ~= 0 and call(cmd().ITEM_OF_INVENTORY, worn, 0) or 0
            if u32(item) ~= want then
              skip("fail", "item", want, "equip" .. (slot + 1))
            end
          end
        end
      end
    end
  end

  -- The custom passive: a free copy of the stored item on the slot; a stored empty slot keeps the current one, or
  -- empties it for a bare build.
  local function write_custom_passive(handle, set, skip, cur)
    local now = cur.custom or 0
    if set.custom == now or (set.custom == 0 and not set.bare) then
      return
    end
    local inventory, why = 0, nil
    if set.custom ~= 0 then
      inventory, why = free_handle(set.custom)
      if inventory == 0 then
        -- he lets go of the old one, which the player who holds this one may wait for
        if set.bare and now ~= 0 then call(cmd().CUSTOM_PASSIVE, handle, 1, 0) end
        skip(why, "custom", set.custom, "custom")
        return
      end
    end
    local status = call(cmd().CUSTOM_PASSIVE, handle, 1, inventory)
    if status ~= 1 then
      skip(type(status) == "number" and status < 0 and "locked" or "fail", "custom", set.custom, "custom")
    end
  end

  -- The set's passive choices, written whole, both layouts (player and staff) whatever his place, so a player outside
  -- the team keeps them too: a bare build (a set) without any is the card's defaults (no choice). A set holding one list
  -- only (kept before 2026-12-18, or a share file's) gives the layout of his own kind now, the other one kept.
  local function write_passives(handle, set, skip, cur)
    if cur.configured == nil then
      return
    end
    local none = { 0, 0, 0, 0, 0 }
    local writes
    if set.configured_staff ~= nil then
      writes = { { "player", set.configured or none, cur.configured }, { "staff", set.configured_staff, cur.configured_staff } }
    elseif set.configured ~= nil then
      writes = { { "own", set.configured, nil } }
    elseif set.bare then
      writes = { { "player", none, cur.configured }, { "staff", none, cur.configured_staff } }
    else
      return
    end
    for _, w in ipairs(writes) do
      local layout, want, now = w[1], w[2], w[3]
      local same = now ~= nil
      for k = 1, B.PASSIVE_SLOTS do same = same and (want[k] or 0) == (now[k] or 0) end
      if not same then
        local args = {}
        for k = 1, B.PASSIVE_SLOTS do args[k] = want[k] or 0 end
        if call(cmd().PASSIVE_CHOICES_PUT, handle, layout, table.unpack(args, 1, B.PASSIVE_SLOTS)) ~= true then
          skip("fail", "passive_slot", 0, layout == "staff" and "configured_staff" or "configured")
        end
      end
    end
  end

  local function write_training(handle, set, skip, cur)
    local want, pos = set.training, set.training_pos or 0
    -- a bare build (a set) with no split of its own is untrained: else the split of the set he wore stayed on him
    if want == nil and set.bare and not (untrained(cur.training) and (cur.training_pos or 0) == 0) then
      want, pos = B.UNTRAINED, 0
    end
    if want == nil or (want == cur.training and pos == (cur.training_pos or 0)) then
      return
    end
    local ok, why = call(cmd().TRAINING_WRITE, handle, want, pos)
    if ok ~= true and why ~= "training off" then
      skip("fail", "training", 0, "training")
      log("training not written", hex(handle), tostring(why))
    end
  end

  -- The moves learned by a book: the set's list (nil keeps the player's own, except in a bare build: none).
  local function write_learned(handle, set, skip, cur)
    local want = set.learned
    if want == nil and set.bare then want = "" end
    if want == nil or want == (cur.learned or "") then
      return
    end
    local ok, why = call(cmd().LEARNED_SET, handle, want)
    if ok ~= true then
      skip("fail", "learned", 0, "learned")
      log("learned moves not written", hex(handle), tostring(why))
    end
  end

  -- The chosen technique powers: the set's (nil keeps the player's own, except in a bare build: none).
  local function write_powers(handle, set, skip, cur)
    local want = set.powers
    if want == nil and set.bare then want = "" end
    if want == nil or want == (cur.powers or "") then
      return
    end
    local ok, why = call(cmd().POWERS, handle, want)
    if ok ~= true then
      skip("fail", "powers", 0, "powers")
      log("technique powers not written", hex(handle), tostring(why))
    end
  end

  -- The card look: the set's skin (a set without a look, made before looks were kept, leaves his look as it is). A
  -- look that cannot be worn (a skin of a mod that is off) waits in the set, without a notice: it changes no play.
  local function write_look(handle, set, skip, cur)
    if set.look == nil or cur.look == nil or set.look == cur.look then
      return
    end
    local ok = call(cmd().SKIN_WEAR, handle, set.look)
    if ok ~= true then
      skip("fail", "look", 0, "look")
      log("card look not worn", hex(handle), set.look, tostring(ok))
    end
  end

  -- The partner of the set's change mode, once its Mix move is on him: a partner who is not in the bank waits in the set.
  local function write_change(handle, set, skip, cur)
    if (set.change or "") == "" or set.change == cur.change then
      return
    end
    if call(cmd().CHANGE_PARTNER, handle, set.change) ~= true then
      skip("fail", "partner", 0, "change")
      log("change partner not on", hex(handle), set.change)
    end
  end

  --- Takes off player `handle` every item that leaves a stat of his below 0, and tells it in one notice (the training
  --- took points away, or the item that made up for it went). Call only from a coroutine that may show a window.
  function B.floor_notice(handle)
    local lines = {}
    VRFW.worn_items.take_overdrawn(handle, function(item, _, stat)
      lines[#lines + 1] = B.skip_text(B.FLOOR, "item", item, stat)
    end)
    if #lines == 0 then return end
    written(handle)
    VRFW.question.notice(B.player_name(handle) .. ": " .. table.concat(lines, ", "))
  end

  --- Writes `set` on the player. skip(reason, kind, value, part[, stat]) hears every part left out (part = its name in
  --- `set.pending`), and `set.pending` notes the ones that are not on him afterwards; opts.moves = false leaves the
  --- moves as they are (a read-only board). A set with `bare` also empties what it leaves empty (the vanilla build).
  --- opts.keep_floored: an item that leaves a stat below 0 waits in the set in place of leaving it.
  --- Only the parts that differ from what he wears are written (one read of him first; opts.now = that read when the
  --- caller has it).
  function B.write(handle, set, skip, opts)
    local refused, failed = {}, false
    local heard = skip or function() end
    skip = function(reason, kind, value, part)
      refused[part] = true
      heard(reason, kind, value, part)
    end
    local seen = opts ~= nil and opts.now or current_parts(handle)
    local cur = filled(copy_set(seen))
    local steps = {
      learned = function() write_learned(handle, set, skip, cur) end,
      moves = function() if not (opts ~= nil and opts.moves == false) then write_moves(handle, set, skip, cur) end end,
      change = function() write_change(handle, set, skip, cur) end,
      equipment = function() write_equipment(handle, set, skip, cur) end,
      custom = function() write_custom_passive(handle, set, skip, cur) end,
      passives = function() write_passives(handle, set, skip, cur) end,
      training = function() write_training(handle, set, skip, cur) end,
      look = function() write_look(handle, set, skip, cur) end,
      powers = function() write_powers(handle, set, skip, cur) end,
    }
    for _, name in ipairs({ "learned", "moves", "change", "equipment", "custom", "passives", "training", "look", "powers" }) do
      local ok, err = pcall(steps[name])
      if not ok then
        failed = true
        log("write", name, "failed for", hex(handle), tostring(err))
      end
    end
    local whole = not failed and not (opts ~= nil and opts.keep_floored) and refused.training == nil
    for slot = 1, B.EQUIP_SLOTS do whole = whole and refused["equip" .. slot] == nil end
    VRFW.worn_items.take_overdrawn(handle, function(item, slot, stat)
      local part = "equip" .. (slot + 1)
      if whole then set.equip[slot + 1] = 0 else refused[part] = true end
      heard(whole and B.FLOOR or B.WAITS, "item", item, part, stat)
    end)
    written(handle)
    settle(handle, set, refused, failed, seen)
  end

  --- Puts the player on the vanilla build: no move learned by a book, his start moves, empty Spirit and Mix rows, no
  --- equipment, no custom passive, default passives, no training, no chosen technique power, his card's own look. Move
  --- levels are the card's and stay.
  --- A player already vanilla is not written; else only the board slots off their start move are reset.
  function B.vanilla(handle)
    local seen = current_parts(handle)
    local cur = filled(copy_set(seen))
    local rows = table.pack(call(cmd().BOARD_ROWS, handle))
    if B.is_vanilla(cur, handle, rows) then
      return
    end
    if cur.learned ~= "" then
      call(cmd().LEARNED_SET, handle, "")
      seen.learned = ""
    end
    for slot = 1, B.MIX_SLOT do
      local move = u32(B.slot_move(cur, slot))
      local start = slot <= B.MOVE_SLOTS and u32(rows[3 + (slot - 1) * B.BOARD_ROW_VALUES] or 0) or 0
      if rows[1] ~= true or (move ~= 0 and move ~= start) then   -- a board that cannot be read is reset whole
        call(cmd().BOARD_RESET, handle, slot)
      end
    end
    local bare = { moves = {}, equip = {}, custom = 0, spirit = 0, mix = 0, look = "", bare = true,
      configured = { 0, 0, 0, 0, 0 }, configured_staff = { 0, 0, 0, 0, 0 } }
    B.write(handle, bare, function(reason, kind, value)
      log("vanilla:", hex(handle), kind, hex(value), reason)
    end, { moves = false, now = seen })
  end

  -- Keeps build text `value` at once as the build player `handle` wears now (VRFW TL.keep_build); nil = nothing to keep.
  local function keep_worn_build(handle, value)
    local TL = VRFW.team_loadout
    if TL ~= nil and value ~= nil and TL.keep_build(handle, value) then
      log("build copied onto", hex(handle), "and kept as the build he wears")
    end
  end

  --- Copies build `set` (another dock's or a saved one) onto the player (B.write; skip and opts as
  --- there) and keeps it as the build he wears at once, the parts that could not be put on him included: a move he has not
  --- unlocked stays locked in its slot until he unlocks it (owner 2026-11-23), any other part waits (`set.pending`).
  function B.copy(handle, set, skip, opts)
    B.write(handle, set, skip, opts)
    local worn = with_kept(handle, current_parts(handle), set)
    keep_worn_build(handle, worn ~= nil and B.encode(handle, worn, "") or nil)
  end

  --- Copies the vanilla build onto the player and keeps it as the build he wears at once: a part that
  --- waited in it goes too.
  function B.copy_vanilla(handle)
    B.vanilla(handle)
    keep_worn_build(handle, "")
  end

  -- ------------------------------------------------------------------------------------------ the dock field
  -- The build value of build `set` of player `handle` for a dock record: "" (the empty build) when it is his pure card,
  -- so a team slot with no set keeps none (owner 2026-12-21: a set is made only once he wears something); nil when the
  -- pure check cannot read him.
  local function pure_value(set, handle)
    return B.is_vanilla(set, handle) and "" or nil
  end

  -- The text of the player's current build for a dock record (no line break: the codec writes one-line JSON).
  local function collect(member)
    local set = B.worn(member.handle)
    if set == nil then return nil end                -- nothing read: the record keeps what it holds
    return pure_value(set, member.handle) or (B.encode(member.handle, set, ""))
  end

  -- One value of PLAYER_SET_ENCODE_MANY's packed text: "n<number>", "s<text>", "" for none.
  local function packed_value(value)
    if type(value) == "number" then
      return "n" .. tostring(value)
    elseif type(value) == "string" then
      return "s" .. value
    end
    return ""
  end

  -- The current builds of players `members` ({ { handle } }) for dock records, { [handle] = text }, encoded in one
  -- PLAYER_SET_ENCODE_MANY call (a team copy: one call and one log line, not one per player).
  local function collect_many(members)
    local out = {}
    if #members == 0 then
      return out
    end
    local players, handles = {}, {}
    for i, member in ipairs(members) do handles[i] = member.handle end
    local TL = VRFW.team_loadout
    local kept = TL ~= nil and TL.worn_values(handles, B.FIELD) or {}
    for _, h in ipairs(handles) do
      local set = with_kept(h, current_parts(h), B.decode(kept[h], h))
      out[h] = set ~= nil and pure_value(set, h) or nil
      if set ~= nil and out[h] == nil then
        local v = encode_values(set)
        local fields = { string.format("%08X", u32(h)), "s" }
        for k = 1, B.ENCODE_VALUES do
          fields[#fields + 1] = packed_value(v[k])
        end
        players[#players + 1] = table.concat(fields, "\31")
      end
    end
    if #players == 0 then
      return out
    end
    local answer = call(cmd().ENCODE_MANY, table.concat(players, "\30"))
    for entry in tostring(answer or ""):gmatch("[^\30]+") do
      local h, stored = entry:match("^(%x+)\31([^\31]*)")
      if h ~= nil and stored ~= "" then
        out[tonumber(h, 16)] = stored
      end
    end
    return out
  end

  local function same_pending(a, b)
    for part, worn in pairs(a) do
      if b[part] ~= worn then return false end
    end
    for part in pairs(b) do
      if a[part] == nil then return false end
    end
    return true
  end

  --- Puts note `text` of player `handle` among the notes of this switch (nil drops his): a player written again in the
  --- same switch keeps one note, his last. `lasting` = the text without the items that wait for a held one, which stays
  --- when he is dressed again with that item.
  function B.note(handle, text, lasting)
    S.notes = S.notes or {}
    for i, entry in ipairs(S.notes) do
      if entry.handle == handle then
        if text == nil then table.remove(S.notes, i) else entry.text, entry.lasting = text, lasting end
        return
      end
    end
    if text ~= nil then S.notes[#S.notes + 1] = { handle = handle, text = text, lasting = lasting } end
  end

  -- The parts told in the notes of this switch ({ ["<handle>:<part>"] = true }): a card refused a part twice in one switch
  -- (written again once the others let go of theirs) is still told once.
  local told = {}
  -- The players with a note of this switch, and the parts they were refused because another player holds them
  -- ({ [charaStHdl] = { [move or item] = true } }).
  local noted, wants = {}, {}
  -- The items that left the set of each player in this switch, as the words of his note ({ [charaStHdl] = text }).
  local floored = {}

  -- The items of this switch other teams' players may hold: { { handle, item, new } } (S.held, asked with the notes);
  -- `new` = he was not waiting for it before this switch: it is told when nobody can give it.
  local function hold(handle, item, new)
    S.held = S.held or {}
    S.held[#S.held + 1] = { handle = handle, item = item, new = new }
  end

  -- Forgets the items asked for player `handle`: he is written again.
  local function drop_held(handle)
    for i = #(S.held or {}), 1, -1 do
      if S.held[i].handle == handle then table.remove(S.held, i) end
    end
  end

  -- The items of `list` (S.held) become lines of the notes, the ones told before only with `all`: another player keeps
  -- them. The lines name no handle: a note of the player (B.note) takes none of these away.
  local function note_held(list, all)
    for _, h in ipairs(list) do
      S.notes = S.notes or {}
      if h.new or all then table.insert(S.notes, { text = B.player_name(h.handle) .. ": " .. B.skip_text("inuse", "item", h.item) }) end
    end
  end

  -- The items of S.held a player of no team in use wears, once the player says yes, are taken off him and the players
  -- whose sets name them are dressed again (owner 2026-12-30); the other ones are lines of the notes.
  local function give_held()
    local W, asked, kept, lines, taken = VRFW.worn_items, {}, {}, {}, {}
    local held = S.held or {}
    S.held = nil
    for _, h in ipairs(held) do
      local wearer, slot = W.idle_wearer(h.item, h.handle, taken)
      if wearer ~= nil then
        taken[wearer .. ":" .. slot] = true
        asked[#asked + 1] = { handle = h.handle, wearer = wearer, slot = slot }
        lines[#lines + 1] = B.text("VictoryRoadDeluxe.CardBuildHeldLine", B.item_name(h.item), B.player_name(wearer), B.player_name(h.handle))
      else
        kept[#kept + 1] = h
      end
    end
    note_held(kept)
    if #asked == 0 or not VRFW.question.ask(B.text("VictoryRoadDeluxe.CardBuildHeldAsk", table.concat(lines, "\n"))) then return end
    for _, a in ipairs(asked) do W.take(a.wearer, a.slot) end
    local dressed = {}
    for _, a in ipairs(asked) do
      if not dressed[a.handle] then
        dressed[a.handle] = true
        for i = #(S.notes or {}), 1, -1 do
          local note = S.notes[i]
          if note.handle == a.handle then
            table.remove(S.notes, i)
            if note.lasting ~= nil then table.insert(S.notes, i, { text = note.lasting }) end
          end
        end
        VRFW.team_loadout.wear_again(a.handle)
      end
    end
    -- what is still missing is told, not asked for again now; the lines above said it for the ones nobody could give
    for _, h in ipairs(S.held or {}) do
      local said = false
      for _, k in ipairs(kept) do said = said or (k.handle == h.handle and k.item == h.item) end
      if not said then note_held({ h }, true) end
    end
    S.held = nil
  end

  -- True when player `member` wears a part another player was refused in this switch.
  local function holds(member)
    local now = current_parts(member.handle)
    for handle, values in pairs(wants) do
      if handle ~= member.handle then
        for slot = 1, B.MIX_SLOT do
          if now.moves ~= nil and values[B.slot_move(now, slot)] then return true end
        end
        for slot = 1, B.EQUIP_SLOTS do
          if values[now.equip[slot]] then return true end
        end
        if values[now.custom] then return true end
      end
    end
    return false
  end

  -- Answers BLOCKED when another player holds a part, and the value to keep when the parts that wait changed. A part is
  -- told once: not again while it waits in the set, again when it was on him since (owner 2026-12-23). An item another
  -- player holds is asked for at every switch it is missing in. Without a `team` a screen dresses him in a set to look at.
  local function apply(_, member, value, team)
    -- the empty set ("", a set made by «+») is the card's defaults, like the vanilla build: no line of a bad build
    local empty = value == B.VANILLA or value == ""
    local set = not empty and B.decode(value, member.handle) or nil
    if set == nil then
      if not empty then log("dock record of", hex(member.handle), "is no build of his: vanilla") end
      B.vanilla(member.handle)
      return
    end
    local partial = set.partial
    if partial then complete(set, current_parts(member.handle)) end
    set.bare = true                                  -- a dock record is the whole build: what it lacks is emptied
    local waited = set.pending or {}
    local skipped, logged, missing, refused = {}, {}, false, {}
    wants[member.handle] = nil
    drop_held(member.handle)
    local gone, waits = {}, {}
    B.write(member.handle, set, function(reason, kind, v, part, stat)
      logged[#logged + 1] = kind .. " " .. hex(v) .. " " .. reason
      if reason == "inuse" then refused[v] = true end
      local tell = hex(member.handle) .. ":" .. part
      if reason == B.FLOOR then
        gone[#gone + 1] = B.skip_text(reason, kind, v, stat)
        return
      end
      if kind == "item" and reason == "inuse" and team ~= nil then
        hold(member.handle, v, waited[part] == nil or told[tell] == true)
        told[tell] = told[tell] or waited[part] == nil
        return
      end
      if waited[part] ~= nil and not told[tell] then return end
      told[tell] = true
      if kind == "move" and reason == B.MISSING then
        missing = true
      -- a move he has not unlocked stays locked in its slot; a card look changes no play
      elseif not (kind == "move" and reason == "notown") and not B.QUIET[kind] then
        local list = reason == B.WAITS and waits or skipped
        list[#list + 1] = B.skip_text(reason, kind, v, stat)
      end
    end, { keep_floored = team == nil })
    -- an item that left the set in this switch stays in his note when he is written again
    if #gone > 0 then floored[member.handle] = table.concat(gone, ", ") end
    if floored[member.handle] ~= nil then skipped[#skipped + 1] = floored[member.handle] end
    if #logged > 0 then log("dock build of", hex(member.handle), "left out:", table.concat(logged, ", ")) end
    -- a note of an earlier switch that no screen has shown yet stays
    if #skipped + #waits > 0 or noted[member.handle] then
      local function note_of(list) return #list > 0 and B.player_name(member.handle) .. ": " .. table.concat(list, ", ") or nil end
      local lasting = note_of(skipped)
      for _, line in ipairs(waits) do skipped[#skipped + 1] = line end
      B.note(member.handle, note_of(skipped), lasting)
      noted[member.handle] = true
    end
    if missing then B.note("missing", B.text(B.MISSING_TEXT)) end
    local keep = nil
    if partial or #gone > 0 or not same_pending(waited, set.pending or {}) then keep = B.encode(member.handle, set, set.name) end
    if next(refused) == nil then return nil, keep end
    wants[member.handle] = refused
    return VRFW.team_loadout ~= nil and VRFW.team_loadout.BLOCKED or "blocked", keep
  end

  -- True when build text `value` is a partial set (the codec's JSON key).
  local function is_partial(value)
    return value:find('"partial"', 1, true) ~= nil
  end

  -- True when build text `value` holds a part that waits to be put on (the codec's JSON key) or is a partial set.
  local function unfinished(value)
    return value:find('"pending"', 1, true) ~= nil or is_partial(value)
  end

  -- True when player `member`, who wears the team slot of build text `value`, was never dressed in it: a partial set
  -- that took its place while he already wore the team (undressed).
  local function never_worn(member, value)
    if not is_partial(value) then return false end
    local set = B.decode(value, member.handle)
    return set ~= nil and undressed(member.handle, current_parts(member.handle), set)
  end

  -- A team slot with no set or an empty set: his pure card (owner 2026-12-21, replaces «a player entering a team with
  -- no set gets a new empty set» of 2026-12-09). What he wore stays in the set of the team he wore it in (the switch
  -- keeps it before he enters). A player of a save made without the mod who has no set yet keeps, once, what he was given
  -- in the game: it becomes his set in this team slot (the second answer, the value to keep).
  local function default(member, team)
    local h = member.handle
    local now = B.current(h)
    if not B.is_vanilla(now, h) then
      if call(cmd().BOARD_TAKE_CHOSEN, h) == true and #VRFW.team_loadout.sets(h) == 0 then
        log("player", hex(h), "keeps in", tostring(team.key), "what he was given in the game before the mod")
        return nil, B.encode(h, now, "")
      end
      log("empty set of", hex(h), "in", tostring(team.key), ": the card's defaults")
    end
    B.vanilla(h)
  end

  local function leave(member)
    B.vanilla(member.handle)
  end

  --- Shows the parts this switch left out (the setup's notes) as one notice, after the question of the items other
  --- teams' players hold, on screen `screen`; the setup's Step
  --- resumes it (VictoryRoadDeluxe.card_builds_setup.notice_co).
  function B.show_notes(screen)
    if not S.waiting() or S.notice_co ~= nil then
      return
    end
    S.notice_co = coroutine.create(function()
      VRFW.menu_input.while_off(VRFW.crc32(screen), function()
        give_held()
        local lines = {}
        for _, entry in ipairs(S.notes or {}) do lines[#lines + 1] = entry.text end
        S.notes = nil
        if #lines > 0 then VRFW.question.notice(B.text("VictoryRoadDeluxe.CardBuildLeftOut", table.concat(lines, "\n"))) end
      end)
    end)
  end

  --- The callbacks of the team loadout field B.FIELD (the setup registers them and calls them through this table).
  B.field = { collect = collect, collect_many = collect_many, apply = apply, default = default, leave = leave,
    begin = function() reads, told, noted, wants, floored = {}, {}, {}, {}, {} end, finish = function() reads = nil end,
    unfinished = unfinished, undressed = never_worn, holds = holds }
end
