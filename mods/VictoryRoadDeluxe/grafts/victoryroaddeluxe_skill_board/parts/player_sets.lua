-- The player sets part of victoryroaddeluxe_skill_board_menu, ported from CharacterReforged's skill table: the «Player
-- sets» button opens the shown player's saved builds in the active team, a page at a time (L1 / R1); while card
-- builds run it lists the player's dock slots instead (build slot N = team
-- dock N, two cells a row with the team crests, then the saved builds; section «the dock slots»). A set keeps the six moves, the Spirit and the Mix, the five equipment items, the
-- custom passive, the configured passives and the team kit (a set saved before 2026-11-30 may keep a staff role: it is
-- read and kept, never put on the player, since the team slot gives the role). Runtime: Features/PlayerSets/Scripts/player_sets.lua
-- and the team loadout store; layout: player_sets_layout.toml.
-- The part runs as its own function so its locals do not count against the screen chunk's 200.
local function player_sets_part()
  local S = Board.SETS
  local K, L = S.keys, S.layers
  local CMD = {
    STORE_STATE = @crc:CMND_VRFW_TEAM_LOADOUT_STATE@,
    MATCH = @crc:CMND_VICTORYROADDELUXE_PLAYER_SET_MATCH@,
    MIGRATION_PACK = @crc:CMND_VICTORYROADDELUXE_PLAYER_SET_MIGRATION_PACK@,
    MIGRATION_DONE = @crc:CMND_VICTORYROADDELUXE_PLAYER_SET_MIGRATION_DONE@,
    EXPORT = @crc:CMND_VICTORYROADDELUXE_PLAYER_SET_EXPORT@,
    PAGES = @crc:CMND_VICTORYROADDELUXE_PLAYER_SET_PAGES@,
    AREA = @crc:CMND_VICTORYROADDELUXE_PLAYER_SET_AREA@,
    IMPORT_LIST = @crc:CMND_VICTORYROADDELUXE_PLAYER_SET_IMPORT_LIST@,
    IMPORT_ENTRY = @crc:CMND_VICTORYROADDELUXE_PLAYER_SET_IMPORT_ENTRY@,
    IMPORT_READ = @crc:CMND_VICTORYROADDELUXE_PLAYER_SET_IMPORT_READ@,
    ITEM_PARAM = @crc:CMND_GET_ITEM_PARAM@,              -- (item, 0) -> its name
    TEAM_INFO = @crc:CMND_GET_TEAM_SET_INFO@,            -- (dock, dock type, 7) -> has, kit
    CHARA_INFO = @crc:CMND_GET_CHARA_INFO@,              -- (handle, 10) -> the player's name
    SKILL_INFO = @crc:CMND_GET_SOCCER_SKILL_INFO@,       -- (move, 4) -> known, name text
    FUSION_GET = @crc:CMND_VICTORYROADDELUXE_MIXIMAX_FUSION_GET@, -- (card, set) -> exists, _, pm1, pm2, _, _, partner
  }
  local TEXT = {
    BUTTON = @crc:VictoryRoadDeluxe.PlayerSetButton@, NO_TEAM = @crc:VictoryRoadDeluxe.PlayerSetNoTeam@,
    BUTTON_GUIDE = @crc:VictoryRoadDeluxe.PlayerSetButtonGuide@,
    BUTTON_LOCKED = @crc:VictoryRoadDeluxe.PlayerSetButtonLocked@, EMPTY = @crc:VictoryRoadDeluxe.PlayerSetEmpty@,
    DELETE = @crc:VictoryRoadDeluxe.PlayerSetDelete@, RENAME = @crc:VictoryRoadDeluxe.PlayerSetRename@,
    NAME_TITLE = @crc:VictoryRoadDeluxe.PlayerSetNameTitle@, SUMMARY_PASSIVE = @crc:VictoryRoadDeluxe.PlayerSetSummaryPassive@,
    ASK_DELETE = @crc:VictoryRoadDeluxe.PlayerSetAskDelete@,
    ASK_NAME = @crc:VictoryRoadDeluxe.PlayerSetAskName@, KEYBOARD_FAILED = @crc:VictoryRoadDeluxe.PlayerSetKeyboardFailed@,
    LOADED_SKIPPED = @crc:VictoryRoadDeluxe.PlayerSetLoadedSkipped@, PASSIVE_SLOT = @crc:VictoryRoadDeluxe.PlayerSetPassiveSlot@,
    TRAINING = @crc:VictoryRoadDeluxe.CardBuildTraining@, LEARNED = @crc:VictoryRoadDeluxe.CardBuildLearned@,
    SKIP = {
      row = @crc:VictoryRoadDeluxe.PlayerSetSkipRow@, notown = @crc:VictoryRoadDeluxe.PlayerSetSkipNotOwned@,
      inuse = @crc:VictoryRoadDeluxe.PlayerSetSkipInUse@, fail = @crc:VictoryRoadDeluxe.PlayerSetSkipFailed@,
      locked = @crc:VictoryRoadDeluxe.PlayerSetSkipLocked@,
    },
    EXPORT = @crc:VictoryRoadDeluxe.PlayerSetExport@, IMPORT = @crc:VictoryRoadDeluxe.PlayerSetImport@,
    EXPORT_DONE = @crc:VictoryRoadDeluxe.PlayerSetExportDone@, EXPORT_FAILED = @crc:VictoryRoadDeluxe.PlayerSetExportFailed@,
    IMPORT_NONE = @crc:VictoryRoadDeluxe.PlayerSetImportNone@,
    IMPORT_GUIDE = @crc:VictoryRoadDeluxe.PlayerSetImportGuide@, IMPORT_BAD = @crc:VictoryRoadDeluxe.PlayerSetImportBad@,
    IMPORT_CHECKSUM = @crc:VictoryRoadDeluxe.PlayerSetImportChecksum@,
    IMPORT_OTHER = @crc:VictoryRoadDeluxe.PlayerSetImportOtherPlayer@, IMPORT_SKIPPED = @crc:VictoryRoadDeluxe.PlayerSetImportSkipped@,
    IMPORT_NO_PARTNER = @crc:VictoryRoadDeluxe.PlayerSetImportNoPartner@,
    IMPORT_MIXIMAX_REFUSED = @crc:VictoryRoadDeluxe.PlayerSetImportMiximaxRefused@,
    -- the dock slots while card builds run (build slot N = team dock N)
    DOCK_ROW = @crc:VictoryRoadDeluxe.CardBuildDockRow@, DOCK_ABSENT = @crc:VictoryRoadDeluxe.CardBuildDockAbsent@,
    DOCK_UNNAMED = @crc:VictoryRoadDeluxe.CardBuildDockUnnamed@, SAVED_ROW = @crc:VictoryRoadDeluxe.CardBuildSavedRow@,
    COPY = @crc:VictoryRoadDeluxe.CardBuildCopy@, DOCK_GUIDE = @crc:VictoryRoadDeluxe.CardBuildGuide@,
    SAVED_GUIDE = @crc:VictoryRoadDeluxe.CardBuildSavedGuide@, ASK_COPY = @crc:VictoryRoadDeluxe.CardBuildAskCopy@,
    ASK_IMPORT = @crc:VictoryRoadDeluxe.CardBuildAskImport@, PAGES = @crc:VictoryRoadDeluxe.CardBuildPages@,
  }
  -- The card builds module (Features/PlayerSets/all_scripts/100_victoryroaddeluxe_card_builds.lua): the codec, the store and the writers.
  -- The patch files build it after this chunk has run, so it is read at each use, never while the chunk loads (a
  -- nil index here stops the whole screen script).
  local Builds = setmetatable({}, {__index = function(_, key) return VictoryRoadDeluxe.card_builds[key] end})
  local P = {list = nil, migrated = false}

  local function call(command, ...)
    local answer = table.pack(pcall(VRFW.host.command, command, ...))
    if not answer[1] then
      return nil
    end
    return table.unpack(answer, 2, answer.n)
  end

  local function text(id, ...)
    return Board.sets_text(id, ...)
  end

  local function move_name(move)
    if move == nil or move == 0 then
      return "-"
    end
    local known, name_id = call(CMD.SKILL_INFO, move, 4)
    local name = known and name_id ~= nil and call(VRFW.commands.SKILL_NAME, name_id) or nil
    return type(name) == "string" and name ~= "" and name or string.format("%08X", VRFW.ids.unsigned(move))
  end

  local function item_name(item)
    local name = call(CMD.ITEM_PARAM, item, 0)
    return type(name) == "string" and name ~= "" and name or string.format("%08X", VRFW.ids.unsigned(item))
  end

  local function player_name()
    local a, b = call(CMD.CHARA_INFO, chara, 10)
    return type(b) == "string" and b or type(a) == "string" and a or string.format("%08X", VRFW.ids.unsigned(chara))
  end

  -- -------------------------------------------------------------------------------------------- the store
  -- The card's sets are usable on a slot no mode reserved (the store answers), online too.
  local function usable()
    return call(CMD.STORE_STATE) == true
  end

  -- The old per-player file's sets go into the store once per visit, as soon as a team is active.
  local function migrate_old_sets()
    if P.migrated or not usable() then
      return
    end
    P.migrated = true
    local pack, count = call(CMD.MIGRATION_PACK)
    if type(pack) ~= "string" or pack == "" then
      return
    end
    local written, kept, saved = call(Builds.store().IMPORT, pack)
    local marked = call(CMD.MIGRATION_DONE, saved == true, tonumber(written) or 0, tonumber(kept) or 0)
    Board.log("old player sets:", tostring(count), "line(s),", tostring(written), "written,", tostring(kept), "kept, marked",
      tostring(marked))
  end

  -- Saved set `index` of the shown player (his card's build, or his set in the active team) and its stored text; nil
  -- when the slot is empty.
  local function read(index)
    migrate_old_sets()
    return Builds.build(chara, index)
  end

  -- The ENCODE / EXPORT values of `set` after the name: moves, Spirit, equipment, custom passive, passives, configured.
  local function build_values(set)
    local v = {}
    for k = 1, Builds.MOVE_SLOTS do v[#v + 1] = set.moves[k] or 0 end
    v[#v + 1] = set.spirit or 0
    for k = 1, Builds.EQUIP_SLOTS do v[#v + 1] = set.equip[k] or 0 end
    v[#v + 1] = set.custom or 0
    return v
  end

  local function passive_values(set, v)
    for _, list in ipairs({set.passives, set.configured}) do
      for k = 1, Builds.PASSIVE_SLOTS do
        v[#v + 1] = list ~= nil and (list[k] or 0) or 0
      end
    end
    return v
  end

  -- Saves `set` named `name` as slot `index`; true when kept.
  local function write(index, set, name)
    migrate_old_sets()
    local stored, match = Builds.encode(chara, set, name)
    if stored == nil then
      Board.log("player set", index, "not encoded")
      return false
    end
    return call(Builds.store().PUT, chara, index, stored, match) == true
  end

  local function delete(index)
    return call(Builds.store().PUT, chara, index, "", "") == true
  end

  -- -------------------------------------------------------------------------------------------- the current build
  -- The shown player's build as a set: closed rows count as empty.
  local function current()
    local set = Builds.current(chara)
    for row = 1, Builds.MOVE_SLOTS do
      if Board.locked(row) then set.moves[row] = 0 end
    end
    local has, kit = call(CMD.TEAM_INFO, dock_number, dock_type, 7)
    set.kit = (has and type(kit) == "number") and VRFW.ids.unsigned(kit) or 0
    return set
  end

  local function first_move(set)
    for k = 1, Builds.MOVE_SLOTS do
      if (set.moves[k] or 0) ~= 0 then
        return set.moves[k]
      end
    end
    return 0
  end

  -- -------------------------------------------------------------------------------------------- the pages

  -- The readers the set preview (parts/set_preview.lua) names a set's contents with.

  local function key(text_id, glyph, input, act)
    return {text = text_id, glyph = glyph, input = input, act = act}
  end

  -- Up / Down skip the padding rows.
  local function vertical(list, selected, direction)
    local to = selected + direction
    while list[to + 1] ~= nil and list[to + 1].kind == "pad" do
      to = to + direction
    end
    return list[to + 1] ~= nil and to or false
  end

  -- -------------------------------------------------------------------------------------------- the keyboard
  -- The game keyboard (VRFW.question.name) with the set name's title as its guide line; the name, nil when cancelled,
  -- false when it never opened. A name only in the keyboard's live buffer is kept when the player confirms it.
  local function ask_name(initial)
    return VRFW.question.name(initial, {title = TEXT.NAME_TITLE, guide = TEXT.NAME_TITLE,
      confirm = function(live) return VRFW.question.ask(text(TEXT.ASK_NAME, live)) end})
  end

  -- -------------------------------------------------------------------------------------------- loading a set
  -- The inventory handle of an owned copy of `item` nobody wears; 0 and the skip reason when there is none.
  local function skip_text(reason, kind, value)
    local label
    if kind == "move" then
      label = move_name(value)
    elseif kind == "item" then
      label = item_name(value)
    elseif kind == "custom" then
      label = text(TEXT.SUMMARY_PASSIVE, item_name(value))
    elseif kind == "passive_slot" then
      label = text(TEXT.PASSIVE_SLOT, value)
    elseif kind == "training" then
      label = text(TEXT.TRAINING)
    elseif kind == "learned" then
      label = text(TEXT.LEARNED)
    end
    return text(TEXT.SKIP[reason] or TEXT.SKIP.fail, label)
  end

  -- Puts `set` on the shown player. While card builds run it is copied into the active team's dock: a move he has not
  -- unlocked is kept there with its slot locked, so it is no part left out.
  local function load(set)
    local skipped = {}
    local function skip(reason, kind, value)
      if not (kind == "move" and reason == "notown") then
        skipped[#skipped + 1] = skip_text(reason, kind, value)
      end
    end
    if Board.read_only() then
      skip("locked", "move", first_move(set))
    end
    Builds.copy(chara, set, skip, {moves = not Board.read_only()})
    Board.log("player set load", set.name, "skipped", #skipped)
    if #skipped > 0 then
      Board.sound("REFUSED")
      VRFW.menu_input.while_off(Board.MENU, VRFW.question.notice, text(TEXT.LOADED_SKIPPED, table.concat(skipped, ", ")))
    else
      Board.sound("DECIDE")
    end
  end

  -- -------------------------------------------------------------------------------------------- share files
  -- The miximax of build `slot` of the shown player (nil = none): the export values partner card, his name, pm1, pm2.
  local function miximax_values(slot)
    if slot == nil then
      return 0, "", 0, 0
    end
    local exists, _, move1, move2, _, _, partner = call(CMD.FUSION_GET, chara, slot)
    if exists ~= true or type(partner) ~= "number" or partner == 0 then
      return 0, "", 0, 0
    end
    local name = funcLuaCommand(VRFW.commands.GET_CHARA_NAME_TEXT, partner)
    return partner, type(name) == "string" and name or "", tonumber(move1) or 0, tonumber(move2) or 0
  end

  -- Writes `set` (build `slot` of the shown player, nil = none: the vanilla build) to a share file the player names,
  -- with the set's miximax and its partner (owner 2026-12-21, rule 10 of docs/plans/bank-sets.md 5b).
  local function export_set(set, slot)
    local name = player_name()
    local level = funcLuaCommand(VRFW.commands.CHARA_STATUS, chara, 0) or 0
    local file_name = set.name ~= "" and (name .. " - " .. set.name) or name
    local result, ticket = VRFW.file_pick.save({area = call(CMD.AREA), name = file_name, ext = "vrmod",
      title = text(TEXT.EXPORT)})
    if result == "cancelled" then
      return
    end
    local v = build_values(set)
    v[#v + 1] = set.role or -1
    v[#v + 1] = set.name
    passive_values(set, v)
    v[#v + 1] = set.kit or 0
    v[#v + 1] = set.mix or 0
    v[28] = result == "picked" and ticket or nil
    -- the staff layout's choices (set.configured is the player layout's); a set holding one list sends none
    if set.passives ~= nil and set.configured_staff ~= nil then
      for k = 1, Builds.PASSIVE_SLOTS do v[28 + k] = set.configured_staff[k] or 0 end
    end
    v[29 + Builds.PASSIVE_SLOTS], v[30 + Builds.PASSIVE_SLOTS], v[31 + Builds.PASSIVE_SLOTS], v[32 + Builds.PASSIVE_SLOTS] =
      miximax_values(slot)
    local ok, file, area = call(CMD.EXPORT, chara, name, level, table.unpack(v, 1, 32 + Builds.PASSIVE_SLOTS))
    Board.log("player set export", set.name, tostring(ok), tostring(file))
    if ok == true and type(file) == "string" then
      Board.sound("DECIDE")
      VRFW.question.notice(text(TEXT.EXPORT_DONE, area ~= nil and ("modloader_exports/" .. tostring(area) .. "/" .. file) or file))
    else
      Board.sound("REFUSED")
      VRFW.question.notice(text(TEXT.EXPORT_FAILED))
    end
  end

  -- The listed share file the player takes from the game's own list -> its index; nil when none is taken.
  local function import_from_list()
    local count, area = call(CMD.IMPORT_LIST)
    if type(count) ~= "number" or count <= 0 then
      Board.sound("REFUSED")
      VRFW.question.notice(text(TEXT.IMPORT_NONE, "modloader_exports/" .. tostring(area or "")))
      return nil
    end
    local files = {}
    for index = 0, count - 1 do
      local file, label = call(CMD.IMPORT_ENTRY, index)
      if type(file) == "string" then
        files[#files + 1] = {index = index, file = file, name = type(label) == "string" and label or file}
      end
    end
    Board.sound("DECIDE")
    local pick = Board.sets_list(files, 0, {guide = text(TEXT.IMPORT_GUIDE),
      row = function(k, e, selected)
        Board.sets_row_base(L.row, k, {name = e.name}, selected)
      end,
      focus = function(e)
        Board.sets_panel(e.name, e.file)
      end,
      keys = function()
        return {key(TEXT.IMPORT, K.glyph_enter, K.enter, "pick")}
      end,
      act = function()
        return "close"
      end})
    return files[pick + 1] ~= nil and files[pick + 1].index or nil
  end

  -- A move of a share file this install knows; ok false when it does not.
  local function known_move(id)
    if id == 0 then
      return 0, true
    end
    local known = call(CMD.SKILL_INFO, id, 4)
    return known and id or 0, known == true
  end

  local function known_item(id)
    if id == 0 then
      return 0, true
    end
    local name = call(CMD.ITEM_PARAM, id, 0)
    local known = type(name) == "string" and name ~= ""
    return known and id or 0, known
  end

  -- A share file the player picks, read and checked: the set and the parts left out ({ text }); nil when none was read
  -- (the reason was already said).
  local function read_share()
    local result, ticket = VRFW.file_pick.open({area = call(CMD.AREA), ext = "vrmod", title = text(TEXT.IMPORT)})
    if result == "cancelled" then
      return
    end
    local listed = -1
    if result ~= "picked" then
      ticket = nil
      listed = import_from_list()
      if listed == nil then
        return
      end
    end
    local r = table.pack(call(CMD.IMPORT_READ, listed, chara, ticket))
    if r[1] ~= true then
      Board.sound("REFUSED")
      VRFW.question.notice(text(TEXT.IMPORT_BAD))
      return
    end
    local v = {}
    for k = 6, 36 do v[k - 5] = tonumber(r[k]) or 0 end
    local file_param, checksum_ok, missing = VRFW.ids.unsigned(tonumber(r[3]) or 0), r[4] == true, r[5]
    if not checksum_ok and not VRFW.question.ask(text(TEXT.IMPORT_CHECKSUM)) then
      Board.sound("BACK")
      return
    end
    local mine = VRFW.ids.unsigned(funcLuaCommand(VRFW.commands.CHARA_STATUS, chara, Board.HALF_LOCK.card_field) or 0)
    local other = file_param ~= 0 and file_param ~= mine
    local skipped, bad = {}, false
    if type(missing) == "string" and missing ~= "" then
      skipped[#skipped + 1] = missing
    end
    local set = {name = type(r[2]) == "string" and r[2] or "", moves = {}, equip = {}}
    local function take_move(raw)
      local id, ok = known_move(VRFW.ids.unsigned(raw))
      if not ok then
        bad = true
        skipped[#skipped + 1] = string.format("%08X", VRFW.ids.unsigned(raw))
      end
      return id
    end
    for k = 1, Builds.MOVE_SLOTS do set.moves[k] = take_move(v[k]) end
    set.spirit = take_move(v[7])
    set.mix = take_move(v[26])
    if other and bad then
      Board.sound("REFUSED")
      VRFW.question.notice(text(TEXT.IMPORT_OTHER))
      return
    end
    for k = 1, Builds.EQUIP_SLOTS + 1 do
      local id, ok = known_item(VRFW.ids.unsigned(v[7 + k]))
      if k <= Builds.EQUIP_SLOTS then set.equip[k] = id else set.custom = id end
      if not ok then skipped[#skipped + 1] = string.format("%08X", VRFW.ids.unsigned(v[7 + k])) end
    end
    if v[14] >= 0 and v[14] <= S.roles.last then
      set.role = v[14]
    end
    if v[15] >= 0 then
      set.passives, set.configured = {}, {}
      for k = 1, Builds.PASSIVE_SLOTS do
        set.passives[k], set.configured[k] = VRFW.ids.unsigned(v[14 + k]), VRFW.ids.unsigned(v[19 + k])
      end
      -- the staff layout's choices; -1: the file keeps one list (set.configured then his own kind's)
      if v[27] >= 0 then
        set.configured_staff = {}
        for k = 1, Builds.PASSIVE_SLOTS do set.configured_staff[k] = VRFW.ids.unsigned(v[26 + k]) end
      end
    end
    set.kit = VRFW.ids.unsigned(v[25])
    -- the set's miximax: its partner's card in this bank (-1: the file names one this bank lacks; 0: none), stored
    -- after the set is loaded, so the Mix slot takes the carrier only with the pair
    local partner = tonumber(r[37]) or 0
    if partner ~= 0 then
      set.mix = 0
      set.miximax = {hdl = partner > 0 and VRFW.ids.unsigned(partner) or nil, name = type(r[38]) == "string" and r[38] or "",
        move = known_move(VRFW.ids.unsigned(tonumber(r[39]) or 0))}
    end
    Board.log("player set file read", set.name, "other", tostring(other), "skipped", #skipped)
    return set, skipped
  end

  -- -------------------------------------------------------------------------------------------- the saved builds' actions
  -- Renames or deletes the saved build of cell `e` (a «Guardadas» cell).
  local function act(action, e)
    local index = e.index
    if action == "rename" then
      Board.sound("DECIDE")
      local name = ask_name(e.set.name)
      if name == false then
        Board.sound("REFUSED")
        VRFW.question.notice(text(TEXT.KEYBOARD_FAILED))
      elseif name ~= nil then
        Board.sound(write(index, e.set, VRFW.text_fold.cut(name, S.set_name.cut)) and "DECIDE" or "REFUSED")
      end
    elseif action == "delete" then
      if VRFW.question.ask(text(TEXT.ASK_DELETE, index + 1)) then
        Board.sound(delete(index) and "REMOVE" or "REFUSED")
      else
        Board.sound("BACK")
      end
    end
  end

  -- -------------------------------------------------------------------------------------------- the dock slots
  -- While card builds run the list shows build slot N = what the shown player wears in team dock N (kept by itself,
  -- docs/plans/mods/victoryroaddeluxe-card-builds.md), two cells a row with the team's crest (10 a page; the build he
  -- wears now with the row's check mark), then the card's saved builds («Guardadas»: builds of teams that are gone,
  -- builds saved by hand). Up / Down the rows, Left / Right (L3 or the D-pad) the columns, L1 / R1 the pages; the focused
  -- build shows whole as the summary on the right (owner 2026-11-29, design A); export and import are footer keys.
  local DOCK = {read = nil, saved = {}, page = 1, changed = false}

  local function dock_read()
    DOCK.read = Builds.dock_slots(chara) or {capacity = 0, slots = {}}
    DOCK.saved = Builds.library_slots(chara)
  end

  -- The cells a page holds: `cell_rows` rows of `columns` cells.
  local function cells_per_page()
    return S.list.cell_rows * S.list.columns
  end

  -- The team pages and the saved builds' pages.
  local function dock_pages()
    local per = cells_per_page()
    local saved_pages = #DOCK.saved > 0 and VRFW.dock_slots.pages(#DOCK.saved, per) or 0
    return VRFW.dock_slots.pages(DOCK.read.capacity, per), saved_pages
  end

  local function team_name(number)
    return VRFW.team_loadout.dock_name(number) or text(TEXT.DOCK_UNNAMED, number)
  end

  local function dock_label(number)
    return text(TEXT.DOCK_ROW, number, team_name(number))
  end

  -- The build of a dock slot's value: the vanilla build is an empty one.
  local function dock_set(value)
    if value == Builds.VANILLA then
      local moves = {}
      for k = 1, Builds.MOVE_SLOTS do moves[k] = 0 end
      return {name = "", moves = moves, equip = {}, spirit = 0, mix = 0, custom = 0, vanilla = true}
    end
    return Builds.decode(value, chara)
  end

  -- True when the shown player has not unlocked `move` for board slot `slot` (shown locked).
  local function locked(move, slot)
    return Builds.locked(chara, slot, move)
  end

  -- The preview's readers for a team's build: its locked moves, and the teams that hold the same build.
  local function dock_names(slot)
    return {move = move_name, item = item_name, equipment = equipment, locked = locked,
      used_in = function()
        local lines = {}
        for _, number in ipairs(slot.shared or {slot.number}) do lines[#lines + 1] = dock_label(number) end
        return lines
      end}
  end

  local function dock_cell(number)
    local slot = DOCK.read.slots[number]
    local e = {kind = "dock", dock = number, current = number == DOCK.read.active,
      crest = VRFW.team_loadout.dock_emblem(number)}
    if slot ~= nil and slot.value ~= nil then
      e.set, e.names, e.stored, e.shared = dock_set(slot.value), dock_names(slot), slot.value, slot.shared
    end
    e.name = dock_label(number)
    e.grey = e.set == nil                  -- a dock without him: «N · team» in the game's disabled row look
    e.check = e.current                    -- the build he wears now
    return e
  end

  local function saved_cell(index, position)
    local set, stored = read(index)
    return {kind = "saved", index = index, set = set, grey = set == nil, stored = stored,
      names = {move = move_name, item = item_name, equipment = equipment, locked = locked},
      name = text(TEXT.SAVED_ROW, position, set ~= nil and set.name or text(TEXT.EMPTY))}
  end

  -- The cell of list row `e` in the selected column (nil past the row's last cell).
  local function cell_of(e)
    return e ~= nil and e.kind == "cells" and e.cells[Board.sets_half() + 1] or nil
  end

  -- The guide line: the hint, then the page count «Builds p/n» between its keys.
  local function dock_guide()
    local team_pages, saved_pages = dock_pages()
    local line = text(DOCK.page > team_pages and TEXT.SAVED_GUIDE or TEXT.DOCK_GUIDE)
    if team_pages + saved_pages > 1 then
      line = line .. "          <CMD_FUNCL1>  " .. text(TEXT.PAGES, DOCK.page, team_pages + saved_pages)
        .. "  <CMD_FUNCR1>"
    end
    return line
  end

  -- The page's cells, `columns` to a list row.
  local function dock_list()
    local team_pages, saved_pages = dock_pages()
    DOCK.page = math.max(1, math.min(DOCK.page, team_pages + saved_pages))
    local per, cells = cells_per_page(), {}
    if DOCK.page <= team_pages then
      local first, last = VRFW.dock_slots.page_range(DOCK.page, per, DOCK.read.capacity)
      for number = first, last do cells[#cells + 1] = dock_cell(number) end
    else
      local first, last = VRFW.dock_slots.page_range(DOCK.page - team_pages, per, #DOCK.saved)
      for k = first, last do cells[#cells + 1] = saved_cell(DOCK.saved[k], k) end
    end
    local list, columns = {}, S.list.columns
    for first = 1, #cells, columns do
      local row = {kind = "cells", cells = {}}
      for c = 1, columns do row.cells[c] = cells[first + c - 1] end
      list[#list + 1] = row
    end
    P.list = list
    return list
  end

  local function dock_row(k, e, selected)
    if e.kind == "cells" then
      if selected and e.cells[Board.sets_half() + 1] == nil then
        Board.sets_set_half(0)              -- a row shorter than the selected column: its first cell
      end
      Board.sets_cell_row(k, e.cells, selected, Board.sets_half())
    else
      Board.sets_row_base(L.row, k, {name = ""}, selected)
    end
  end

  -- The focused cell's build as the summary on the right (its lines, moves, Spirit and Mix), or what the cell is.
  local function dock_focus(e)
    local cell = cell_of(e)
    if P.mode ~= nil then
      P.mode.guide = dock_guide()
    end
    if cell == nil or cell.set == nil then
      Board.sets_preview_hide()
    end
    if cell ~= nil and cell.kind == "dock" and cell.set == nil then
      Board.sets_panel(cell.name, text(TEXT.DOCK_ABSENT))
    elseif cell == nil or cell.set == nil then
      Board.sets_panel(cell ~= nil and cell.name or "", text(TEXT.BUTTON_GUIDE))
    else
      Board.sets_summary_show(cell.name, cell.set, cell.names, cell.current == true)
    end
  end

  -- The footer keys: copy onto this team (a build he does not wear here), export the focused build, import a share
  -- file into this team; rename and delete a saved build.
  local function dock_keys(e)
    local cell = cell_of(e)
    local has_set = cell ~= nil and cell.set ~= nil
    local list = {}
    if has_set and not cell.current then
      list[#list + 1] = key(TEXT.COPY, K.glyph_enter, K.enter, "copy")
    end
    if has_set and not cell.set.vanilla then
      list[#list + 1] = key(TEXT.EXPORT, K.glyph_func2, K.func2, "export")
    end
    list[#list + 1] = key(TEXT.IMPORT, K.glyph_func4, K.func4, "import")
    if has_set and cell.kind == "saved" then
      list[#list + 1] = key(TEXT.RENAME, K.glyph_func1, K.func1, "rename")
      list[#list + 1] = key(TEXT.DELETE, K.glyph_func3, K.func3, "delete")
    end
    return list
  end

  -- Left / Right move between the columns of a row of cells.
  local function dock_side(list, selected)
    local e = list[selected + 1]
    if e == nil or e.kind ~= "cells" then
      return nil
    end
    local half = Board.sets_half()
    if Board.sets_key(K.right) and e.cells[half + 2] ~= nil then
      Board.sets_set_half(half + 1)
      return true
    elseif Board.sets_key(K.left) and half > 0 then
      Board.sets_set_half(half - 1)
      return true
    end
    return nil
  end

  -- Copies `cell`'s build onto the shown player in the active team.
  local function copy_build(cell)
    if not VRFW.question.ask(text(TEXT.ASK_COPY)) then
      Board.sound("BACK")
      return
    end
    if cell.set.vanilla then
      Builds.vanilla(chara)
      Board.sound("DECIDE")
    else
      load(cell.set)
    end
    DOCK.changed = true
  end

  -- The miximax of an imported set file (`m` = set.miximax of read_share; nil = none) with the importer's own card of
  -- its partner, his pure card (owner 2026-12-21): stored as a pair made on the board; a bank without that partner or a
  -- pair the rules refuse leaves the set without it, with a notice.
  local function import_miximax(m)
    if m == nil then
      return
    end
    if m.hdl == nil or m.move == 0 then
      Board.log("player set import: miximax partner not in the bank", m.name)
      VRFW.question.notice(text(TEXT.IMPORT_NO_PARTNER, m.name))
      return
    end
    local code = Board.spirit_store_miximax({hdl = m.hdl, move = m.move, set = 0, pure = true})
    Board.log("player set import: miximax with", VRFW.ids.hex_text(m.hdl), "code", code)
    if code ~= 0 then
      VRFW.question.notice(text(TEXT.IMPORT_MIXIMAX_REFUSED, m.name))
    end
  end

  local function import_into_team()
    local set, skipped = read_share()
    if set == nil then
      return
    end
    if not VRFW.question.ask(text(TEXT.ASK_IMPORT)) then
      Board.sound("BACK")
      return
    end
    if #skipped > 0 then
      VRFW.question.notice(text(TEXT.IMPORT_SKIPPED, table.concat(skipped, ", ")))
    end
    load(set)
    DOCK.changed = true
    import_miximax(set.miximax)
  end

  local function dock_act(action, e)
    local cell = cell_of(e)
    if action == "copy" and cell ~= nil then
      copy_build(cell)
    elseif action == "export" then
      if cell ~= nil and cell.set ~= nil and not cell.set.vanilla then
        export_set(cell.set, cell.kind == "saved" and cell.index or (DOCK.read.slots[cell.dock] or {}).build)
      else
        Board.sound("REFUSED")
      end
    elseif action == "import" then
      import_into_team()
    elseif (action == "rename" or action == "delete") and cell ~= nil then
      act(action, cell)
    end
    dock_read()
    return "stay"
  end

  -- The dock slots list (card builds on): opens on the active team's page with its cell selected.
  local function open_docks()
    dock_read()
    local active, per, columns = DOCK.read.active, cells_per_page(), S.list.columns
    DOCK.page = active ~= nil and VRFW.dock_slots.page_of(active, per) or 1
    local list = dock_list()
    local init, half = 0, 0
    if active ~= nil then
      local place = (active - 1) % per
      init, half = math.floor(place / columns), place % columns
    end
    Board.sets_set_half(half)
    local mode = {row = dock_row, focus = dock_focus, keys = dock_keys, act = dock_act, refresh = dock_list,
      side = dock_side, vert = vertical, guide = dock_guide()}
    mode.turn = function(direction)
      local team_pages, saved_pages = dock_pages()
      local pages = team_pages + saved_pages
      if pages <= 1 then
        return false
      end
      DOCK.page = (DOCK.page - 1 + direction) % pages + 1
      mode.guide = dock_guide()
      return true
    end
    P.mode = mode
    Board.sets_preview_hide()
    local view = Board.detail_view_current()
    Board.detail_view(S.summary.detail_view)   -- the summary's window, up under the player plate
    Board.sets_list(list, init, mode)
    P.mode = nil
    Board.sets_preview_hide()
    Board.detail_view(view)
    if DOCK.changed then                   -- the board shows what he wears now once the list is closed
      DOCK.changed = false
      Board.refresh()
    end
  end

  --- Opens the shown player's set list (inside the screen's action coroutine) and loads the set he picks.
  function Board.player_sets_open()
    if Board.closing then
      return
    end
    pcall(VRFW.team_loadout.sync, "player sets")      -- the team's sets shown are those of the active team
    if not usable() then
      Board.sound("REFUSED")
      VRFW.menu_input.while_off(Board.MENU, VRFW.question.notice, text(TEXT.NO_TEAM))
      return
    end
    Board.sound("DECIDE")
    open_docks()
  end

  -- -------------------------------------------------------------------------------------------- the button
  local button = {hover = false}
  local LOCK = S.builds_button

  local function button_guide()
    return text(LOCK.locked and TEXT.BUTTON_LOCKED or TEXT.BUTTON_GUIDE)
  end

  local setup_layer = Board.setup_layer
  function Board.setup_layer(layer, instance)
    if layer ~= L.button then
      return setup_layer(layer, instance)
    end
    funcLuaMenuCommand(@crc:CMND_SET_DRAW_PRIORITY@, layer, instance, S.priority.button, true)
    local label = text(TEXT.BUTTON)
    if LOCK.locked then
      label = LOCK.locked_mark .. label .. "[C]"
      funcLuaMenuCommand(VRFW.commands.SET_LAYER_MODEL_ALPHA, layer, instance, 0, LOCK.locked_alpha)
    end
    funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, layer, @crc:_text_cmd01@, label, instance)
    -- no key glyph on the button: it opens with Enter or a click
    funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, layer, @crc:_text_btn01@, "", instance)
    funcLuaMenuCommand(@crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@, layer, instance, @crc:cursor@, false)
    return true
  end

  local open_layer = Board.open_layer
  function Board.open_layer(layer, instance)
    if layer ~= L.button then
      return open_layer(layer, instance)
    end
    funcLuaMenuCommand(@crc:CMND_PLAY_ANIME_TYPE@, layer, instance, @crc:Focus@, 2, @crc:button@)
    return true
  end

  local function button_hover(on)
    if button.hover == on then
      return
    end
    button.hover = on
    funcLuaMenuCommand(@crc:CMND_PLAY_ANIME_TYPE@, L.button, 0, @crc:Focus@, on and 0 or 2, @crc:button@)
    if on then
      Board.sound("MOVE")
      Board.sets_guide_line(button_guide())
    else
      Board.guide()
    end
  end

  Board.sets_add_zone({
    id = "player_sets",
    layer = L.button,
    hover = button_hover,
    locked = LOCK.locked,
    guide = button_guide,
    click = function()
      if LOCK.locked then
        Board.sound("REFUSED")
        return
      end
      Board.run(Board.player_sets_open)
    end,
  })

end
player_sets_part()
