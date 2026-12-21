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
    ENCODE_VALUES = 36,                              -- the positional values of PLAYER_SET_ENCODE after handle and name
    BOARD_ROW_VALUES = 3,                            -- BOARD_ROWS answers move, start move and opening level per slot
    EQUIPPED_COUNT = 556568075,                      -- retail command: (inventory handle) -> the copies worn
  }, { __index = function(t, k)
    if not LOADOUT_FIELDS[k] then return nil end
    local has, moves, spirit, mix, equipment, passives = VRFW.host.command(VRFW.commands.VRFW_CARD_LOADOUT)
    if has ~= true then error("VictoryRoadDeluxe card builds: no active mod declares a VRFW.CardLoadout") end
    t.MOVE_SLOTS, t.SPIRIT_SLOT, t.MIX_SLOT, t.EQUIP_SLOTS, t.PASSIVE_SLOTS = moves, spirit, mix, equipment, passives
    return rawget(t, k)
  end })
  --- Card builds of Victory Road Deluxe: the build of a player, writing one, the vanilla build and the build library.
  VictoryRoadDeluxe.card_builds = B
  -- The field's value in a record text ("<field key>=<value>" lines), matched on the text after a line break.
  B.FIELD_PATTERN = "\n" .. B.FIELD:gsub("%p", "%%%0") .. "=([^\n]*)"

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
        ADD_ITEM = V.ADD_ITEM_ONLY,
        DELETE_ITEM = V.DELETE_ITEM,
        ITEM_COUNT = V.GET_ITEM_NUM,
        REMOVE_EQUIP = V.REMOVE_EQUIP,
        EQUIP_ITEM = V.EQUIP_ITEM,
        -- the card's sets (one set system, docs/plans/mods/victoryroaddeluxe-player-sets.md)
        CARD = { GET = V.VRFW_PLAYER_BUILD_GET, PUT = V.VRFW_PLAYER_BUILD_PUT, FIND = V.VRFW_PLAYER_BUILD_FIND,
                 IMPORT = V.VRFW_PLAYER_BUILD_IMPORT },
        LIST = V.VRFW_PLAYER_BUILD_LIST,
        TEAM_RECORD = V.VRFW_TEAM_LOADOUT_GET,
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
  --- The store the set lists read: { GET, PUT, FIND, IMPORT } of the card's sets.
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
    if set.passives == nil then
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
    if set.passives ~= nil and set.configured_staff ~= nil then
      for k = 1, B.PASSIVE_SLOTS do v[31 + k] = set.configured_staff[k] or 0 end
    end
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
    local text, match = B.encode(handle, B.current(handle), "")
    if text == nil then
      return nil, "his build cannot be read"
    end
    return text, match
  end

  --- Makes the extra build of kind `kind` ("miximax" / "change") of player `handle` with partner card `partner`, copied
  --- from what he wears now (owner 2026-11-28: the new build starts as the base's). Answers its slot and "made" /
  --- "exists" (that fusion's build is kept: its slot), or nil and why.
  function B.create_extra(handle, kind, partner)
    local text, match = worn_text(handle)
    if text == nil then
      return nil, match
    end
    local slot, how = VRFW.team_loadout.extra_create(handle, kind, partner, text, match)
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

  --- After an undone pair answered build `slot` of player `handle` to delete (CMND_VICTORYROADDELUXE_MIXIMAX_CLEAR's
  --- second answer; -1 / nil = none): that set only existed for the pair, it goes and his team slots play his pure card,
  --- written on him at once (owner 2026-12-21). Answers true when one was deleted.
  function B.drop_extra(handle, slot)
    slot = tonumber(slot) or -1
    if slot < 0 then return false end
    local deleted = VRFW.team_loadout.extra_delete(handle, slot)
    log("pair build", slot, "of", hex(handle), "deleted with its pair:", tostring(deleted))
    return deleted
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
  function B.skip_text(reason, kind, value)
    local label = kind == "item" and B.item_name(value) or kind == "custom" and B.item_name(value)
      or kind == "move" and B.move_name(value) or kind == "learned" and B.text("VictoryRoadDeluxe.CardBuildLearned")
      or B.text("VictoryRoadDeluxe.CardBuildTraining")
    return B.text("VictoryRoadDeluxe.CardBuildSkipped" .. (reason == "inuse" and "InUse" or ""), label)
  end

  -- ------------------------------------------------------------------------------------------ reading a player
  local function equipment(handle)
    local out = {}
    for slot = 0, B.EQUIP_SLOTS - 1 do
      local inventory = call(cmd().INVENTORY_OF_SLOT, handle, slot)
      local item = type(inventory) == "number" and inventory ~= 0 and call(cmd().ITEM_OF_INVENTORY, inventory, 0) or 0
      out[slot + 1] = u32(item)
    end
    return out
  end
  B.equipment = equipment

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

  --- The item on the player's custom passive slot (0 when empty or unreadable).
  function B.custom_passive(handle)
    local status, _, item = call(cmd().CUSTOM_PASSIVE, handle, 0, 0)
    return status == 1 and u32(item) or 0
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

  -- The player's build as the game holds it now.
  local function read(handle)
    local answer = table.pack(call(cmd().BOARD_READ, handle))
    local read_ok = answer[1] == true
    local set = { name = "", moves = {}, equip = equipment(handle), custom = B.custom_passive(handle),
      look = B.card_look(handle) }
    for row = 1, B.MOVE_SLOTS do
      set.moves[row] = read_ok and u32(answer[2 + row]) or 0
    end
    set.spirit = read_ok and u32(answer[9]) or 0
    set.mix = read_ok and u32(answer[10]) or 0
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
    return set
  end

  --- The player's build now: moves, Spirit, Mix, equipment, custom passive, passives and training split (a copy the
  --- caller may change).
  function B.current(handle)
    local set = reads ~= nil and reads[handle] or nil
    if set == nil then
      set = read(handle)
      if reads ~= nil then reads[handle] = set end
    end
    return copy_set(set)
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

  -- ------------------------------------------------------------------------------------------ writing a build
  -- A copy of `item` no player wears yet (retail stacks one item kind): its inventory handle, else 0 and why.
  local function free_handle(item)
    local owned = call(cmd().ITEM_COUNT, item)
    if type(owned) ~= "number" or owned <= 0 then
      return 0, "notown"
    end
    local inventory = call(cmd().ADD_ITEM, item, 1, false)
    call(cmd().DELETE_ITEM, item, 1)
    if type(inventory) ~= "number" or inventory == 0 or u32(call(cmd().ITEM_OF_INVENTORY, inventory, 0)) ~= u32(item) then
      return 0, "fail"                      -- the delete emptied the stack the add opened
    end
    local worn = call(B.EQUIPPED_COUNT, inventory)
    if type(worn) == "number" and worn >= owned then
      return 0, "inuse"
    end
    return inventory, nil
  end
  B.free_handle = free_handle

  -- The board's refusal reasons as skip reasons.
  local PLACE_SKIP = { locked = "row", no_free_copy = "inuse", missing = "missing" }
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
          if why == B.MISSING then call(cmd().BOARD_PLACE, handle, slot, 0) end
          skip(PLACE_SKIP[why] or "fail", "move", move)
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
            skip(why, "item", want)
          else
            call(cmd().EQUIP_ITEM, handle, inventory, slot)
            local worn = call(cmd().INVENTORY_OF_SLOT, handle, slot)
            local item = type(worn) == "number" and worn ~= 0 and call(cmd().ITEM_OF_INVENTORY, worn, 0) or 0
            if u32(item) ~= want then
              skip("fail", "item", want)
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
        skip(why, "custom", set.custom)
        return
      end
    end
    local status = call(cmd().CUSTOM_PASSIVE, handle, 1, inventory)
    if status ~= 1 then
      skip(type(status) == "number" and status < 0 and "locked" or "fail", "custom", set.custom)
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
          skip("fail", "passive_slot", 0)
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
      skip("fail", "training", 0)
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
      skip("fail", "learned", 0)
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
      skip("fail", "powers", 0)
      log("technique powers not written", hex(handle), tostring(why))
    end
  end

  -- The card look: the set's skin (a set without a look, made before looks were kept, leaves his look as it is). A
  -- look that cannot be worn (a skin of a mod that is off) is logged only: it changes no play.
  local function write_look(handle, set, cur)
    if set.look == nil or cur.look == nil or set.look == cur.look then
      return
    end
    local ok = call(cmd().SKIN_WEAR, handle, set.look)
    if ok ~= true then
      log("card look not worn", hex(handle), set.look, tostring(ok))
    end
  end

  --- Writes `set` on the player. skip(reason, kind, value) hears every part left out; opts.moves = false leaves the
  --- moves as they are (a read-only board). A set with `bare` also empties what it leaves empty (the vanilla build).
  --- Only the parts that differ from what he wears are written (one read of him first; opts.now = that read when the
  --- caller has it).
  function B.write(handle, set, skip, opts)
    skip = skip or function() end
    local cur = opts ~= nil and opts.now or B.current(handle)
    local steps = {
      learned = function() write_learned(handle, set, skip, cur) end,
      moves = function() if not (opts ~= nil and opts.moves == false) then write_moves(handle, set, skip, cur) end end,
      equipment = function() write_equipment(handle, set, skip, cur) end,
      custom = function() write_custom_passive(handle, set, skip, cur) end,
      passives = function() write_passives(handle, set, skip, cur) end,
      training = function() write_training(handle, set, skip, cur) end,
      look = function() write_look(handle, set, cur) end,
      powers = function() write_powers(handle, set, skip, cur) end,
    }
    for _, name in ipairs({ "learned", "moves", "equipment", "custom", "passives", "training", "look", "powers" }) do
      local ok, err = pcall(steps[name])
      if not ok then
        log("write", name, "failed for", hex(handle), tostring(err))
      end
    end
    written(handle)
  end

  --- Puts the player on the vanilla build: no move learned by a book, his start moves, empty Spirit and Mix rows, no
  --- equipment, no custom passive, default passives, no training, no chosen technique power, his card's own look. Move
  --- levels are the card's and stay.
  --- A player already vanilla is not written; else only the board slots off their start move are reset.
  function B.vanilla(handle)
    local cur = B.current(handle)
    local rows = table.pack(call(cmd().BOARD_ROWS, handle))
    if B.is_vanilla(cur, handle, rows) then
      return
    end
    if cur.learned ~= "" then
      call(cmd().LEARNED_SET, handle, "")
      cur.learned = ""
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
    end, { moves = false, now = cur })
  end

  -- Record text `record` with the field's line holding `value` (added when it has none).
  local function with_field(record, value)
    local lines, prefix, found = {}, B.FIELD .. "=", false
    for line in tostring(record or ""):gmatch("[^\n]+") do
      if line:sub(1, #prefix) == prefix then
        line, found = prefix .. value, true
      end
      lines[#lines + 1] = line
    end
    if not found then
      lines[#lines + 1] = prefix .. value
    end
    return table.concat(lines, "\n")
  end

  --- Copies build `set` (another dock's or a saved one) onto the player in the team he wears (B.write; skip and opts as
  --- there) and keeps it as that dock's build at once, moves he has not unlocked included: their slots stay locked on
  --- him and the dock's build holds them until he unlocks them (owner 2026-11-23).
  function B.copy(handle, set, skip, opts)
    B.write(handle, set, skip, opts)
    local TL = VRFW.team_loadout
    local set_now = TL ~= nil and TL.playing_set() or nil
    local key = set_now ~= nil and TL.team_key(set_now) or nil
    if key == nil then
      return
    end
    local value = B.encode(handle, carry_locked(B.current(handle), set, handle), "")
    local record = TL.collect(handle, { key = key, set = set_now })
    if value ~= nil and TL.keep(key, handle, with_field(record, value), true) then
      log("build copied onto", hex(handle), "in", key, "and kept as its build")
    end
  end

  -- ------------------------------------------------------------------------------------------ the dock field
  -- A dock build keeps a move the player has not unlocked (a build copied from another dock): the slot stays locked on
  -- him, and the dock's build holds the move until he unlocks it, when the next entry in the dock places it. `set` is his
  -- current build, `team` the dock: each board slot (Spirit and Mix included) of the dock's kept build whose move he
  -- cannot place yet goes back on `set`.
  local function keep_locked_moves(set, handle, team)
    local kept = team ~= nil and team.key ~= nil and call(cmd().TEAM_RECORD, team.key, handle) or nil
    local before = type(kept) == "string" and B.decode(("\n" .. kept):match(B.FIELD_PATTERN), handle) or nil
    if before == nil then
      return set
    end
    return carry_locked(set, before, handle)
  end

  -- The build value of build `set` of player `handle` for a dock record: "" (the empty build) when it is his pure card,
  -- so a team slot with no set keeps none (owner 2026-12-21: a set is made only once he wears something); nil when the
  -- pure check cannot read him.
  local function pure_value(set, handle)
    return B.is_vanilla(set, handle) and "" or nil
  end

  -- The text of the player's current build for a dock record (no line break: the codec writes one-line JSON).
  local function collect(member, team)
    local set = keep_locked_moves(B.current(member.handle), member.handle, team)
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
  local function collect_many(members, team)
    local out = {}
    if #members == 0 then
      return out
    end
    local players = {}
    for _, member in ipairs(members) do
      local h = member.handle
      local set = keep_locked_moves(B.current(h), h, team)
      out[h] = pure_value(set, h)
      if out[h] == nil then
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

  --- Puts note `text` of player `handle` among the notes of this switch (nil drops his): a player written again in the
  --- same switch keeps one note, his last.
  function B.note(handle, text)
    S.notes = S.notes or {}
    for i, entry in ipairs(S.notes) do
      if entry.handle == handle then
        if text == nil then table.remove(S.notes, i) else entry.text = text end
        return
      end
    end
    if text ~= nil then S.notes[#S.notes + 1] = { handle = handle, text = text } end
  end

  local function apply(_, member, value, team)
    -- the empty set ("", a set made by «+») is the card's defaults, like the vanilla build: no line of a bad build
    local empty = value == B.VANILLA or value == ""
    local set = not empty and B.decode(value, member.handle) or nil
    if set == nil then
      if not empty then log("dock record of", hex(member.handle), "is no build of his: vanilla") end
      B.vanilla(member.handle)
      return
    end
    set.bare = true                                  -- a dock record is the whole build: what it lacks is emptied
    local skipped, logged, missing, blocked = {}, {}, false, false
    B.write(member.handle, set, function(reason, kind, v)
      logged[#logged + 1] = kind .. " " .. hex(v) .. " " .. reason
      blocked = blocked or reason == "inuse"
      if kind == "move" and reason == B.MISSING then
        missing = true
      elseif not (kind == "move" and reason == "notown") then  -- a move he has not unlocked stays locked in its slot
        skipped[#skipped + 1] = B.skip_text(reason, kind, v)
      end
    end)
    if #logged > 0 then log("dock build of", hex(member.handle), "left out:", table.concat(logged, ", ")) end
    B.note(member.handle, #skipped > 0 and (B.player_name(member.handle) .. ": " .. table.concat(skipped, ", ")) or nil)
    if missing then B.note_missing(member, team) end
    if blocked then
      return VRFW.team_loadout ~= nil and VRFW.team_loadout.BLOCKED or "blocked"
    end
  end

  --- A dock build held a move whose mod is gone: the dock's record is written again from the player's board (the move
  --- left out, its slot empty) and one notice joins the notes of this switch.
  function B.note_missing(member, team)
    local TL = VRFW.team_loadout
    local value = team ~= nil and team.key ~= nil and TL ~= nil and collect(member, team) or nil
    if value ~= nil and TL.keep(team.key, member.handle, with_field(TL.collect(member.handle, team), value), true) then
      log("dock build of", hex(member.handle), "in", team.key, "kept without its missing moves")
    end
    B.note("missing", B.text(B.MISSING_TEXT))
  end

  -- A team slot with no set or an empty set: his pure card (owner 2026-12-21, replaces «a player entering a team with
  -- no set gets a new empty set» of 2026-12-09). What he wore stays in the set of the team he wore it in (the switch
  -- keeps it before he enters).
  local function default(member, team)
    local h = member.handle
    if not B.is_vanilla(B.current(h), h) then
      log("empty set of", hex(h), "in", tostring(team.key), ": the card's defaults")
    end
    B.vanilla(h)
  end

  local function leave(member)
    B.vanilla(member.handle)
  end

  --- Shows the parts this switch left out (the setup's notes) as one notice on screen `screen`; the setup's Step
  --- resumes it (VictoryRoadDeluxe.card_builds_setup.notice_co).
  function B.show_notes(screen)
    if S.notes == nil or #S.notes == 0 or S.notice_co ~= nil then
      return
    end
    local lines = {}
    for _, entry in ipairs(S.notes) do lines[#lines + 1] = entry.text end
    S.notes = nil
    S.notice_co = coroutine.create(function()
      VRFW.menu_input.while_off(VRFW.crc32(screen), VRFW.question.notice,
        B.text("VictoryRoadDeluxe.CardBuildLeftOut", table.concat(lines, "\n")))
    end)
  end

  --- The callbacks of the team loadout field B.FIELD (the setup registers them and calls them through this table).
  B.field = { collect = collect, collect_many = collect_many, apply = apply, default = default, leave = leave,
    begin = function() reads = {} end, finish = function() reads = nil end }
end
