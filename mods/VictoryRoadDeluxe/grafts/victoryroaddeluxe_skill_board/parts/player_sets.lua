-- The player sets part of victoryroaddeluxe_skill_board_menu, ported from CharacterReforged's skill table: the «Player
-- sets» button opens the shown player's saved builds in the active team, a page at a time (L1 / R1), with the
-- export and import row under them; while card builds run it lists the player's dock slots instead (build slot N = team
-- dock N, two cells a row with the team crests, then the saved builds; section «the dock slots»). A set keeps the six moves, the Spirit and the Mix, the five equipment items, the
-- custom passive, the configured passives, the staff role and the team kit. Runtime: Framework/Scripts/PlayerSets/player_sets.lua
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
    GET_ROLE = @crc:CMND_VICTORYROADDELUXE_GET_ROLE@,
    SET_ROLE = @crc:CMND_VICTORYROADDELUXE_SET_ROLE@,
    ADD_ITEM = @crc:CMND_ADD_ITEM_ONLY@,                 -- (item, count, flag) -> the inventory handle
    DELETE_ITEM = @crc:CMND_DELETE_ITEM@,                -- (item, count)
    ITEM_PARAM = @crc:CMND_GET_ITEM_PARAM@,              -- (item, 0) -> its name
    TEAM_INFO = @crc:CMND_GET_TEAM_SET_INFO@,            -- (dock, dock type, 7) -> has, kit
    CHARA_INFO = @crc:CMND_GET_CHARA_INFO@,              -- (handle, 10) -> the player's name
    SKILL_INFO = @crc:CMND_GET_SOCCER_SKILL_INFO@,       -- (move, 4) -> known, name text
  }
  local TEXT = {
    BUTTON = @crc:VictoryRoadDeluxe.PlayerSetButton@, NO_TEAM = @crc:VictoryRoadDeluxe.PlayerSetNoTeam@,
    BUTTON_GUIDE = @crc:VictoryRoadDeluxe.PlayerSetButtonGuide@, GUIDE = @crc:VictoryRoadDeluxe.PlayerSetGuide@,
    NUMBER = @crc:VictoryRoadDeluxe.PlayerSetNumber@, EMPTY = @crc:VictoryRoadDeluxe.PlayerSetEmpty@,
    LOAD = @crc:VictoryRoadDeluxe.PlayerSetLoad@, DELETE = @crc:VictoryRoadDeluxe.PlayerSetDelete@,
    RENAME = @crc:VictoryRoadDeluxe.PlayerSetRename@, SAVE = K.save_text,
    NAME_TITLE = @crc:VictoryRoadDeluxe.PlayerSetNameTitle@, SUMMARY_PASSIVE = @crc:VictoryRoadDeluxe.PlayerSetSummaryPassive@,
    ASK_OVERWRITE = @crc:VictoryRoadDeluxe.PlayerSetAskOverwrite@, ASK_DELETE = @crc:VictoryRoadDeluxe.PlayerSetAskDelete@,
    ASK_NAME = @crc:VictoryRoadDeluxe.PlayerSetAskName@, KEYBOARD_FAILED = @crc:VictoryRoadDeluxe.PlayerSetKeyboardFailed@,
    LOADED_SKIPPED = @crc:VictoryRoadDeluxe.PlayerSetLoadedSkipped@, PASSIVE_SLOT = @crc:VictoryRoadDeluxe.PlayerSetPassiveSlot@,
    TRAINING = @crc:VictoryRoadDeluxe.CardBuildTraining@, LEARNED = @crc:VictoryRoadDeluxe.CardBuildLearned@,
    SKIP = {
      row = @crc:VictoryRoadDeluxe.PlayerSetSkipRow@, notown = @crc:VictoryRoadDeluxe.PlayerSetSkipNotOwned@,
      inuse = @crc:VictoryRoadDeluxe.PlayerSetSkipInUse@, fail = @crc:VictoryRoadDeluxe.PlayerSetSkipFailed@,
      locked = @crc:VictoryRoadDeluxe.PlayerSetSkipLocked@,
    },
    EXPORT = @crc:VictoryRoadDeluxe.PlayerSetExport@, IMPORT = @crc:VictoryRoadDeluxe.PlayerSetImport@,
    EXPORT_DESCRIPTION = @crc:VictoryRoadDeluxe.PlayerSetExportDescription@,
    IMPORT_DESCRIPTION = @crc:VictoryRoadDeluxe.PlayerSetImportDescription@,
    EXPORT_DONE = @crc:VictoryRoadDeluxe.PlayerSetExportDone@, EXPORT_FAILED = @crc:VictoryRoadDeluxe.PlayerSetExportFailed@,
    EXPORT_EMPTY = @crc:VictoryRoadDeluxe.PlayerSetExportEmpty@, IMPORT_NONE = @crc:VictoryRoadDeluxe.PlayerSetImportNone@,
    IMPORT_GUIDE = @crc:VictoryRoadDeluxe.PlayerSetImportGuide@, IMPORT_BAD = @crc:VictoryRoadDeluxe.PlayerSetImportBad@,
    IMPORT_CHECKSUM = @crc:VictoryRoadDeluxe.PlayerSetImportChecksum@,
    IMPORT_OTHER = @crc:VictoryRoadDeluxe.PlayerSetImportOtherPlayer@,
    IMPORT_DONE = @crc:VictoryRoadDeluxe.PlayerSetImportDone@, IMPORT_SKIPPED = @crc:VictoryRoadDeluxe.PlayerSetImportSkipped@,
    -- the dock slots while card builds run (build slot N = team dock N)
    DOCK_ROW = @crc:VictoryRoadDeluxe.CardBuildDockRow@, DOCK_ABSENT = @crc:VictoryRoadDeluxe.CardBuildDockAbsent@,
    DOCK_UNNAMED = @crc:VictoryRoadDeluxe.CardBuildDockUnnamed@, SAVED_ROW = @crc:VictoryRoadDeluxe.CardBuildSavedRow@,
    COPY = @crc:VictoryRoadDeluxe.CardBuildCopy@, DOCK_GUIDE = @crc:VictoryRoadDeluxe.CardBuildGuide@,
    SAVED_GUIDE = @crc:VictoryRoadDeluxe.CardBuildSavedGuide@, ASK_COPY = @crc:VictoryRoadDeluxe.CardBuildAskCopy@,
    ASK_IMPORT = @crc:VictoryRoadDeluxe.CardBuildAskImport@, PAGES = @crc:VictoryRoadDeluxe.CardBuildPages@,
  }
  -- Extension points of the set rows and of the export / import row (Interface/Menus/SkillBoard/player_sets_hosts.toml), key CMD_FUNC2.
  local HOST = {ROW = "VictoryRoadDeluxe.player_sets.row_action", FILE = "VictoryRoadDeluxe.player_sets.file_action"}
  -- The card builds module (Characters/PlayerSets/all_scripts/victoryroaddeluxe_card_builds.lua): the codec, the store and the writers.
  -- The patch files build it after this chunk has run, so it is read at each use, never while the chunk loads (a
  -- nil index here stops the whole screen script).
  local Builds = setmetatable({}, {__index = function(_, key) return VictoryRoadDeluxe.card_builds[key] end})
  local P = {page = 1, selected = 0, list = nil, layout = nil, migrated = false}

  local function call(command, ...)
    local answer = table.pack(pcall(VRFW.host.command, command, ...))
    if not answer[1] then
      return nil
    end
    return table.unpack(answer, 2, answer.n)
  end

  local function text(id, values)
    return Board.sets_text(id, values)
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
  -- Saved sets live per card while card builds run, else per team: usable offline, on a slot no mode reserved, and
  -- with a team active for the team's sets.
  local function usable()
    if VRFW.team_dock.online() then
      return false
    end
    local ok, _, key = call(CMD.STORE_STATE)
    return ok == true and (Builds.on() or (type(key) == "string" and key ~= ""))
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

  -- Saved set `index` of the shown player (his card's build, or his set in the active team); nil when the slot is empty.
  local function read(index)
    migrate_old_sets()
    local stored, match = call(Builds.store().GET, chara, index)
    local set = Builds.decode(stored, chara)
    if set ~= nil then
      set.match = type(match) == "string" and match or ""
    end
    return set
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

  -- Every saved match build `set` fits, one per line.
  local function match_text(set)
    local v = build_values(set)
    v[#v + 1] = set.mix or 0
    for k = 1, Builds.PASSIVE_SLOTS do
      v[#v + 1] = set.configured ~= nil and (set.configured[k] or 0) or nil
    end
    v[20] = set.role or -1
    local found = call(CMD.MATCH, table.unpack(v, 1, 20))
    return type(found) == "string" and found or ""
  end

  -- -------------------------------------------------------------------------------------------- the current build
  local function role()
    local r = call(CMD.GET_ROLE, chara)
    return type(r) == "number" and r or -1
  end
  Board.sets_role = role

  -- The shown player's build as a set: closed rows count as empty.
  local function current()
    local set = Builds.current(chara)
    for row = 1, Builds.MOVE_SLOTS do
      if Board.locked(row) then set.moves[row] = 0 end
    end
    local r = role()
    if r >= 0 and r <= S.roles.last then
      set.role = r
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
  local function layout()
    if P.layout == nil then
      local per, _, slots = call(CMD.PAGES)
      per, slots = tonumber(per), tonumber(slots)
      if per == nil or slots == nil then
        Board.log("player set pages missing")
        per, slots = S.list.file_row, 0
      end
      per = math.max(1, math.min(math.floor(per), S.list.file_row))
      slots = math.max(0, math.floor(slots))
      P.layout = {per = per, pages = math.max(1, math.ceil(slots / per)), slots = slots}
    end
    return P.layout
  end

  local function current_page()
    local o = layout()
    local found = tonumber(call(Builds.store().FIND, chara, match_text(current()))) or -1
    return (found >= 0 and found < o.slots) and math.floor(found / o.per) + 1 or 1
  end

  local function guide_line()
    local o = layout()
    local line = text(TEXT.GUIDE)
    if o.pages > 1 then
      local word = text(K.page_word)
      line = line .. "     <CMD_FUNCL1>   " .. (word ~= "" and (word .. " ") or "") .. P.page .. "/" .. o.pages
        .. "   <CMD_FUNCR1>"
    end
    return line
  end

  -- The first entry of extension point `host` available for `ctx`, or nil.
  local function host_action(host, ctx)
    for _, entry in ipairs(Board.host_entries(host)) do
      local entry_ctx = {key = entry.key}
      for k, v in pairs(ctx) do entry_ctx[k] = v end
      if Board.host_call(entry, "available", entry_ctx) == true then
        return {entry = entry, ctx = entry_ctx}
      end
    end
    return nil
  end

  local function row_action(e)
    return e ~= nil and e.index ~= nil and host_action(HOST.ROW, {chara = chara, set = e.index, filled = e.set ~= nil})
      or nil
  end

  local function action_text(action, phase)
    local answer = Board.host_call(action.entry, phase, action.ctx)
    if type(answer) == "number" then
      return answer
    end
    local label = action.entry.text
    return type(label) == "number" and label or type(label) == "string" and label ~= "" and VRFW.crc32(label) or 0
  end

  local function build_list()
    local here = {}
    for m in match_text(current()):gmatch("[^\n]+") do here[m] = true end
    local o = layout()
    P.page = math.max(1, math.min(P.page, o.pages))
    local list = {}
    for index = (P.page - 1) * o.per, math.min(P.page * o.per, o.slots) - 1 do
      local set = read(index)
      local title = text(TEXT.NUMBER, index + 1)
      local e = {index = index, set = set, current = set ~= nil and here[set.match] == true}
      if set == nil then
        e.name = title .. " · " .. text(TEXT.EMPTY)
      else
        e.name = set.name ~= "" and (title .. " · " .. set.name) or title
        local action = row_action(e)
        local state = action ~= nil and Board.host_call(action.entry, "row_text", action.ctx) or nil
        if type(state) == "string" and state ~= "" then
          e.name = e.name .. "  " .. state
        end
      end
      list[#list + 1] = e
    end
    while #list < S.list.file_row do
      list[#list + 1] = {kind = "pad", name = ""}
    end
    list[#list + 1] = {kind = "file", names = {text(TEXT.EXPORT), text(TEXT.IMPORT)}}
    P.list = list
    return list
  end

  -- -------------------------------------------------------------------------------------------- rows and panel
  local function face(k, kit)
    local LIST = S.list
    local param = funcLuaCommand(VRFW.commands.CHARA_STATUS, chara, Board.HALF_LOCK.card_field) or 0
    local key = funcLuaCommand(VRFW.commands.CHARA_STATUS, chara, 1) or 0
    local keeper_ok, keeper = pcall(MENU_DEF.IsKeeper, param)
    VRFW.face_icon.forget(L.row, k, LIST.icon_mesh)
    VRFW.face_icon.face(L.row, k, {handle = chara, kind = 255, chara = key}, LIST.icon_mesh, LIST.icon_slot,
      {kit = kit or 0, keeper = keeper_ok and keeper == true})
  end

  local function draw_row(k, e, selected)
    if e.kind == "file" then
      Board.sets_file_row(k, e.names, selected, Board.sets_half())
      return
    end
    Board.sets_row_base(L.row, k, {name = e.name, grey = e.set == nil, check = e.current}, selected)
    if e.set ~= nil then
      pcall(face, k, e.set.kit)
    end
  end

  local function file_kind()
    return Board.sets_half() == 0 and "export" or "import"
  end

  -- The readers the set preview (parts/set_preview.lua) names a set's contents with.
  local preview_names = {move = move_name, item = item_name, equipment = equipment}

  local function focus(e)
    if P.mode ~= nil then
      P.mode.guide = guide_line()
    end
    if e == nil or e.kind ~= nil or e.set == nil then
      Board.sets_preview_hide()
    end
    if e == nil or e.kind == "pad" then
      Board.sets_panel("", text(TEXT.BUTTON_GUIDE))
    elseif e.kind == "file" then
      local export = file_kind() == "export"
      Board.sets_panel(e.names[export and 1 or 2], text(export and TEXT.EXPORT_DESCRIPTION or TEXT.IMPORT_DESCRIPTION,
        P.selected + 1))
    else
      P.selected = e.index
      if e.set == nil then
        Board.sets_panel(e.name, text(TEXT.BUTTON_GUIDE))
      else
        local page_guide = Board.sets_preview_show(e.name, e.set, preview_names)
        if P.mode ~= nil then
          P.mode.guide = P.mode.guide .. "     " .. page_guide
        end
      end
    end
  end

  local function key(text_id, glyph, input, act)
    return {text = text_id, glyph = glyph, input = input, act = act}
  end

  local function keys(e)
    if e ~= nil and e.kind == "pad" then
      return {}
    elseif e ~= nil and e.kind == "file" then
      local kind = file_kind()
      local list = {key(kind == "export" and TEXT.EXPORT or TEXT.IMPORT, K.glyph_enter, K.enter, kind)}
      local action = host_action(HOST.FILE, {chara = chara})
      local label = action ~= nil and action_text(action, "text") or 0
      if label ~= 0 then
        list[#list + 1] = key(label, K.glyph_func2, K.func2, "file_action")
      end
      return list
    elseif e == nil or e.set == nil then
      return {key(TEXT.SAVE, K.glyph_enter, K.enter, "save")}
    end
    local list = {key(TEXT.LOAD, K.glyph_enter, K.enter, "load"), key(TEXT.SAVE, K.glyph_func4, K.func4, "save"),
      key(TEXT.RENAME, K.glyph_func1, K.func1, "rename"), key(TEXT.DELETE, K.glyph_func3, K.func3, "delete")}
    local action = row_action(e)
    local label = action ~= nil and action_text(action, "text") or 0
    if label ~= 0 then
      list[#list + 1] = key(label, K.glyph_func2, K.func2, "row_action")
    end
    return list
  end

  -- Up / Down skip the padding rows; Left / Right move between export and import on the last row and
  -- turn the set preview's page on a saved set (L2 / R2 too).
  local function vertical(list, selected, direction)
    local to = selected + direction
    while list[to + 1] ~= nil and list[to + 1].kind == "pad" do
      to = to + direction
    end
    return list[to + 1] ~= nil and to or false
  end

  local function side(list, selected)
    local e = list[selected + 1]
    if e ~= nil and e.kind == nil and e.set ~= nil then
      return Board.sets_preview_turn(e.set) or nil
    elseif e == nil or e.kind ~= "file" then
      return nil
    end
    local half = Board.sets_half()
    if half == 0 and Board.sets_key(K.right) then
      Board.sets_set_half(1)
      return true
    elseif half == 1 and Board.sets_key(K.left) then
      Board.sets_set_half(0)
      return true
    end
    return nil
  end

  -- -------------------------------------------------------------------------------------------- the keyboard
  -- The game keyboard as the save slot screen's rename opens it; the name, nil when cancelled, false when it never opened.
  local function ask_name(initial)
    local KB = S.keyboard
    if funcLuaCommand(VRFW.commands.KEYBOARD_BUSY) == true then
      funcLuaCommand(KB.force_end, "")
      coroutine.yield()
    end
    local opened = false
    for _ = 1, KB.open_tries do
      funcLuaCommand(VRFW.commands.KEYBOARD_OPEN, 0, initial or "", TEXT.NAME_TITLE, 0, KB.max_length, 0, 0, 0, 0, 0, 0,
        true, true, 2, text(TEXT.NAME_TITLE), 0, false, false)
      for _ = 1, KB.open_wait_frames do
        if funcLuaCommand(VRFW.commands.KEYBOARD_BUSY) == true then
          opened = true
          break
        end
        coroutine.yield()
      end
      if opened then
        break
      end
    end
    if not opened then
      return false
    end
    local live = ""
    while funcLuaCommand(VRFW.commands.KEYBOARD_BUSY) == true do
      local typed = funcLuaCommand(VRFW.commands.KEYBOARD_TEXT)   -- the live buffer: the final text is not reliable
      if type(typed) == "string" and typed ~= "" then
        live = typed
      end
      coroutine.yield()
    end
    local typed = funcLuaCommand(VRFW.commands.KEYBOARD_TEXT)
    local cancelled = funcLuaCommand(KB.cancelled) == true
    if (type(typed) ~= "string" or typed == "") and live ~= "" then
      return VRFW.question.ask(text(TEXT.ASK_NAME, live)) and live or nil
    end
    if cancelled or type(typed) ~= "string" or typed == "" or funcLuaCommand(KB.only_spaces, typed) == true then
      return nil
    end
    return typed
  end

  local function save(index)
    local set = current()
    local first = first_move(set)
    local name = ask_name(first ~= 0 and move_name(first) or text(TEXT.NUMBER, index + 1))
    if type(name) ~= "string" or name == "" then
      name = first ~= 0 and move_name(first) or text(TEXT.NUMBER, index + 1)
    end
    local ok = write(index, set, VRFW.text_fold.cut(name, S.keyboard.name_cut))
    Board.log("player set save", index, name, ok)
    Board.sound(ok and "DECIDE" or "REFUSED")
  end

  -- -------------------------------------------------------------------------------------------- loading a set
  -- The inventory handle of an owned copy of `item` nobody wears; 0 and the skip reason when there is none.
  -- The staff role: a free badge copy for the equip (retail shares stacks), given back when the role is refused.
  local function set_role(wanted)
    local item = S.roles.items[wanted]
    if item ~= nil then
      call(CMD.ADD_ITEM, item, 1, false)
    end
    local status, now = call(CMD.SET_ROLE, chara, wanted)
    if status ~= 1 and item ~= nil then
      call(CMD.DELETE_ITEM, item, 1)
    end
    Board.log("role", wanted, "status", tostring(status), "now", tostring(now))
    return status, now
  end
  Board.sets_set_role = set_role

  local function skip_text(reason, kind, value)
    local label
    if kind == "move" then
      label = move_name(value)
    elseif kind == "item" then
      label = item_name(value)
    elseif kind == "custom" then
      label = text(TEXT.SUMMARY_PASSIVE, item_name(value))
    elseif kind == "role" then
      label = text(S.roles.names[value + 1])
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
    local copying = Builds.on()
    local function skip(reason, kind, value)
      if not (copying and kind == "move" and reason == "notown") then
        skipped[#skipped + 1] = skip_text(reason, kind, value)
      end
    end
    if Board.read_only() then
      skip("locked", "move", first_move(set))
    end
    local writer = copying and Builds.copy or Builds.write
    writer(chara, set, skip, {moves = not Board.read_only()})
    local now = role()
    if set.role ~= nil and now >= 0 and now ~= set.role and set_role(set.role) ~= 1 then
      skip("fail", "role", set.role)
    end
    Board.log("player set load", set.name, "skipped", #skipped)
    if #skipped > 0 then
      Board.sound("REFUSED")
      VRFW.menu_input.while_off(Board.MENU, VRFW.question.notice, text(TEXT.LOADED_SKIPPED, table.concat(skipped, ", ")))
    else
      Board.sound("DECIDE")
    end
  end

  -- -------------------------------------------------------------------------------------------- share files
  -- Writes `set` to a share file the player names.
  local function export_set(set)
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
    v[#v + 1] = result == "picked" and ticket or nil
    local ok, file, area = call(CMD.EXPORT, chara, name, level, table.unpack(v, 1, 28))
    Board.log("player set export", set.name, tostring(ok), tostring(file))
    if ok == true and type(file) == "string" then
      Board.sound("DECIDE")
      VRFW.question.notice(text(TEXT.EXPORT_DONE, area ~= nil and ("modloader_exports/" .. tostring(area) .. "/" .. file) or file))
    else
      Board.sound("REFUSED")
      VRFW.question.notice(text(TEXT.EXPORT_FAILED))
    end
  end

  local function export(index)
    local set = read(index)
    if set == nil then
      Board.sound("REFUSED")
      VRFW.question.notice(text(TEXT.EXPORT_EMPTY, index + 1))
      return
    end
    export_set(set)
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
    for k = 6, 31 do v[k - 5] = tonumber(r[k]) or 0 end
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
    end
    set.kit = VRFW.ids.unsigned(v[25])
    Board.log("player set file read", set.name, "other", tostring(other), "skipped", #skipped)
    return set, skipped
  end

  -- Imports a share file into saved set `index`.
  local function import(index)
    local set, skipped = read_share()
    if set == nil then
      return
    end
    if read(index) ~= nil and not VRFW.question.ask(text(TEXT.ASK_OVERWRITE, index + 1)) then
      Board.sound("BACK")
      return
    end
    local name = set.name ~= "" and set.name or text(TEXT.NUMBER, index + 1)
    local ok = write(index, set, name)
    Board.log("player set import", index, name, "ok", tostring(ok))
    Board.sound(ok and "DECIDE" or "REFUSED")
    if not ok then
      VRFW.question.notice(text(TEXT.IMPORT_BAD))
    elseif #skipped > 0 then
      VRFW.question.notice(text(TEXT.IMPORT_SKIPPED, table.concat(skipped, ", ")))
    else
      VRFW.question.notice(text(TEXT.IMPORT_DONE, index + 1))
    end
  end

  -- -------------------------------------------------------------------------------------------- the list's actions
  local function act(action, e)
    local index = e ~= nil and e.index or nil
    if action == "export" then
      export(P.selected)
    elseif action == "import" then
      import(P.selected)
    elseif action == "load" then
      Board.sound("DECIDE")
      return "close"
    elseif action == "file_action" or action == "row_action" then
      local found = action == "file_action" and host_action(HOST.FILE, {chara = chara}) or row_action(e)
      local done = found ~= nil and Board.host_call(found.entry, "press", found.ctx) == true
      Board.sound(done and "DECIDE" or "REFUSED")
    elseif action == "save" then
      if e.set ~= nil and not VRFW.question.ask(text(TEXT.ASK_OVERWRITE, index + 1)) then
        Board.sound("BACK")
      else
        save(index)
      end
    elseif action == "rename" then
      Board.sound("DECIDE")
      local name = ask_name(e.set.name)
      if name == false then
        Board.sound("REFUSED")
        VRFW.question.notice(text(TEXT.KEYBOARD_FAILED))
      elseif name ~= nil then
        Board.sound(write(index, e.set, VRFW.text_fold.cut(name, S.keyboard.name_cut)) and "DECIDE" or "REFUSED")
      end
    elseif action == "delete" then
      if VRFW.question.ask(text(TEXT.ASK_DELETE, index + 1)) then
        Board.sound(delete(index) and "REMOVE" or "REFUSED")
      else
        Board.sound("BACK")
      end
    end
    return "stay"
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
    return text(TEXT.DOCK_ROW, {NUMBER = number, TEAM = team_name(number)})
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
    local set = read(index)
    return {kind = "saved", index = index, set = set, grey = set == nil, stored = call(Builds.store().GET, chara, index),
      names = {move = move_name, item = item_name, equipment = equipment, locked = locked},
      name = text(TEXT.SAVED_ROW, {NUMBER = position, NAME = set ~= nil and set.name or text(TEXT.EMPTY)})}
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
      line = line .. "          <CMD_FUNCL1>  " .. text(TEXT.PAGES, {PAGE = DOCK.page, PAGES = team_pages + saved_pages})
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
  end

  local function dock_act(action, e)
    local cell = cell_of(e)
    if action == "copy" and cell ~= nil then
      copy_build(cell)
    elseif action == "export" then
      if cell ~= nil and cell.set ~= nil and not cell.set.vanilla then
        export_set(cell.set)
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
    Board.sets_preview_reset()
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
    P.layout = nil
    if Builds.on() then
      open_docks()
      return
    end
    P.page = current_page()
    local list = build_list()
    local init = 0
    for k, e in ipairs(list) do
      if e.current then init = k - 1 end
    end
    P.selected = list[init + 1].index or 0
    Board.sets_set_half(0)
    local mode = {row = draw_row, focus = focus, keys = keys, act = act, refresh = build_list, side = side, vert = vertical,
      guide = guide_line()}
    mode.turn = function(direction)
      local o = layout()
      if o.pages <= 1 then
        return false
      end
      P.page = (P.page - 1 + direction) % o.pages + 1
      mode.guide = guide_line()
      return true
    end
    P.mode = mode
    Board.sets_preview_reset()
    local pick, action = Board.sets_list(list, init, mode)
    P.mode = nil
    Board.sets_preview_hide()
    local picked = P.list ~= nil and P.list[pick + 1] or nil
    if action == "load" and picked ~= nil and picked.index ~= nil then
      local set = read(picked.index)
      if set ~= nil then
        load(set)
        Board.refresh()
      end
    end
  end

  -- -------------------------------------------------------------------------------------------- the button
  local button = {hover = false}

  local setup_layer = Board.setup_layer
  function Board.setup_layer(layer, instance)
    if layer ~= L.button then
      return setup_layer(layer, instance)
    end
    funcLuaMenuCommand(@crc:CMND_SET_DRAW_PRIORITY@, layer, instance, S.priority.button, true)
    funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, layer, @crc:_text_cmd01@, text(TEXT.BUTTON), instance)
    -- no key glyph on the button: it opens with Enter or a click (L2 is the role picker's, parts/role_medal.lua)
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
      Board.sets_guide_line(text(TEXT.BUTTON_GUIDE))
    else
      Board.guide()
    end
  end

  Board.sets_add_zone({
    id = "player_sets",
    layer = L.button,
    hover = button_hover,
    guide = function()
      return text(TEXT.BUTTON_GUIDE)
    end,
    click = function()
      Board.run(Board.player_sets_open)
    end,
  })

end
player_sets_part()
